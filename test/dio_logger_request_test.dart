import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio_logger_request/dio_logger_request.dart';
import 'package:test/test.dart';

/// Answers every request with whatever [handler] returns, without network.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final FutureOr<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    // Drain the request body so FormData/streams are actually sent.
    await requestStream?.drain<void>();
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(Object? data, {int status = 200}) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      statusMessage: status == 200 ? 'OK' : 'Not Found',
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        'set-cookie': ['session=abc'],
      },
    );

class LogEntry {
  LogEntry(this.message, this.level);
  final String message;
  final DioLogLevel level;
  @override
  String toString() => '[$level]\n$message';
}

/// Creates a Dio instance wired to [adapter] and a logger that records output.
(Dio, List<LogEntry>) createDio(
  FakeAdapter adapter, {
  DioLoggerRequest Function(DioLogPrinter printer)? logger,
}) {
  final logs = <LogEntry>[];
  void printer(String message, DioLogLevel level) =>
      logs.add(LogEntry(message, level));
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
    ..httpClientAdapter = adapter
    ..interceptors.add(
      logger?.call(printer) ?? DioLoggerRequest(logPrinter: printer),
    );
  return (dio, logs);
}

Iterable<String> messagesOf(List<LogEntry> logs, DioLogLevel level) =>
    logs.where((e) => e.level == level).map((e) => e.message);

void main() {
  group('request/response flow', () {
    test('passes the request through exactly once and logs both sides',
        () async {
      final adapter = FakeAdapter((_) => jsonBody({'id': 1, 'name': 'Ana'}));
      final (dio, logs) = createDio(adapter);

      final response = await dio.post<Map<String, dynamic>>(
        '/users',
        queryParameters: {'page': 2},
        data: {'name': 'Ana'},
      );

      expect(response.data, {'id': 1, 'name': 'Ana'});
      expect(adapter.requests, hasLength(1));
      expect(logs.map((e) => e.level), [
        DioLogLevel.request,
        DioLogLevel.response,
      ]);

      final request = logs.first.message;
      expect(
        request,
        contains('[DIO] Request: POST https://api.example.test/users?page=2'),
      );
      expect(request, contains('"name": "Ana"'));

      final resp = logs.last.message;
      expect(resp, contains('[DIO] Response: 200 OK'));
      expect(resp, contains('"id": 1'));
      expect(resp, matches(RegExp(r'\(\d+ ms\)')));
    });

    test('works with other interceptors before and after it', () async {
      final calls = <String>[];
      final adapter = FakeAdapter((_) => jsonBody({'ok': true}));
      final logs = <LogEntry>[];
      final dio = Dio()
        ..httpClientAdapter = adapter
        ..interceptors.addAll([
          InterceptorsWrapper(
            onRequest: (o, h) {
              calls.add('before');
              h.next(o);
            },
          ),
          DioLoggerRequest(logPrinter: (m, l) => logs.add(LogEntry(m, l))),
          InterceptorsWrapper(
            onRequest: (o, h) {
              calls.add('after');
              h.next(o);
            },
            onResponse: (r, h) {
              calls.add('response');
              h.next(r);
            },
          ),
        ]);

      await dio.get<dynamic>('https://api.example.test/ping');
      expect(calls, ['before', 'after', 'response']);
      expect(logs, hasLength(2));
    });

    test('deprecated global interceptor still works', () async {
      final adapter = FakeAdapter((_) => jsonBody({'ok': true}));
      final dio = Dio()
        ..httpClientAdapter = adapter
        // ignore: deprecated_member_use_from_same_package
        ..interceptors.add(dioLoggerRequestInterceptor);
      final prints = <String>[];
      final response = await runZoned(
        () => dio.get<dynamic>('https://api.example.test/'),
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, line) => prints.add(line),
        ),
      );
      expect(response.data, {'ok': true});
      expect(prints.join('\n'), contains('[DIO] Request: GET'));
    });
  });

  group('errors', () {
    test('logs bad responses and still rethrows the DioException', () async {
      final adapter = FakeAdapter(
        (_) => jsonBody({'error': 'missing'}, status: 404),
      );
      final (dio, logs) = createDio(adapter);

      await expectLater(
        dio.get<dynamic>('/missing'),
        throwsA(
          isA<DioException>()
              .having((e) => e.type, 'type', DioExceptionType.badResponse),
        ),
      );

      final error = messagesOf(logs, DioLogLevel.error).single;
      expect(error, contains('[DIO] Error: badResponse'));
      expect(error, contains('Status: 404 Not Found'));
      expect(error, contains('"error": "missing"'));
      // Multi-line dio messages keep the box prefix on every line.
      for (final line in error.split('\n')) {
        expect(
            line,
            anyOf(startsWith('│'), startsWith('├'), startsWith('┌'),
                startsWith('└')));
      }
    });

    test('logs connection errors that have no response', () async {
      final adapter = FakeAdapter((options) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'host unreachable',
        );
      });
      final (dio, logs) = createDio(adapter);

      await expectLater(
        dio.get<dynamic>('/x'),
        throwsA(isA<DioException>()),
      );
      final error = messagesOf(logs, DioLogLevel.error).single;
      expect(error, contains('[DIO] Error: connectionError'));
      expect(error, contains('host unreachable'));
      expect(error, isNot(contains('Status:')));
    });

    test('logErrorStackTrace adds the stack trace', () async {
      final adapter = FakeAdapter((_) => jsonBody({}, status: 404));
      final (dio, logs) = createDio(
        adapter,
        logger: (p) =>
            DioLoggerRequest(logPrinter: p, logErrorStackTrace: true),
      );
      await expectLater(dio.get<dynamic>('/'), throwsA(isA<DioException>()));
      expect(messagesOf(logs, DioLogLevel.error).single,
          contains('├─ Stack trace'));
    });
  });

  group('bodies', () {
    test('non-JSON string bodies are printed as-is', () async {
      final adapter = FakeAdapter(
        (_) => ResponseBody.fromString(
          '{not json at all',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/plain'],
          },
        ),
      );
      final (dio, logs) = createDio(adapter);

      final response = await dio.post<String>('/text', data: 'plain text');
      expect(response.data, '{not json at all');
      expect(logs.first.message, contains('plain text'));
      expect(logs.last.message, contains('{not json at all'));
    });

    test('JSON strings are pretty-printed, or kept compact when disabled',
        () async {
      final adapter = FakeAdapter((_) => jsonBody({'a': 1}));
      var (dio, logs) = createDio(adapter);
      await dio.post<dynamic>('/', data: '{"b":[1,2]}');
      expect(logs.first.message, contains('"b": ['));

      (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(logPrinter: p, prettyPrintJson: false),
      );
      await dio.post<dynamic>('/', data: {'b': 1});
      expect(logs.first.message, contains('{"b":1}'));
      expect(logs.last.message, contains('{"a":1}'));
    });

    test('non-encodable objects inside maps do not crash', () async {
      final adapter = FakeAdapter((_) => jsonBody({}));
      final (dio, logs) = createDio(adapter);
      await dio.post<dynamic>(
        '/',
        data: {'when': DateTime.utc(2024)},
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      expect(logs.first.message, contains('2024-01-01'));
    });

    test('FormData fields and files are described without breaking upload',
        () async {
      final adapter = FakeAdapter((_) => jsonBody({'uploaded': true}));
      final (dio, logs) = createDio(adapter);

      final response = await dio.post<dynamic>(
        '/upload',
        data: FormData.fromMap({
          'description': 'avatar',
          'file': MultipartFile.fromBytes(
            [1, 2, 3, 4],
            filename: 'avatar.png',
            contentType: DioMediaType('image', 'png'),
          ),
        }),
      );

      expect(response.data, {'uploaded': true});
      final request = logs.first.message;
      expect(request, contains('description: avatar'));
      expect(request, contains('file: avatar.png (image/png, 4 bytes)'));
    });

    test('stream responses are not consumed by the logger', () async {
      final adapter = FakeAdapter(
        (_) => ResponseBody.fromString('streamed content', 200),
      );
      final (dio, logs) = createDio(adapter);

      final response = await dio.get<ResponseBody>(
        '/download',
        options: Options(responseType: ResponseType.stream),
      );
      final content =
          await utf8.decodeStream(response.data!.stream.cast<List<int>>());
      expect(content, 'streamed content');
      expect(logs.last.message, contains('<stream response: not logged>'));
    });

    test('stream request bodies are not consumed by the logger', () async {
      final adapter = FakeAdapter((_) => jsonBody({}));
      final (dio, logs) = createDio(adapter);
      final bytes = utf8.encode('payload');
      await dio.post<dynamic>(
        '/',
        data: Stream.value(bytes),
        options: Options(headers: {Headers.contentLengthHeader: bytes.length}),
      );
      expect(logs.first.message, contains('<stream: not logged>'));
    });

    test('binary responses print only their size', () async {
      final adapter = FakeAdapter(
        (_) => ResponseBody.fromBytes(List.filled(10, 7), 200),
      );
      final (dio, logs) = createDio(adapter);
      final response = await dio.get<List<int>>(
        '/bin',
        options: Options(responseType: ResponseType.bytes),
      );
      expect(response.data, hasLength(10));
      expect(logs.last.message, contains('<binary: 10 bytes>'));
    });

    test('maxBodyLength truncates long bodies', () async {
      final adapter = FakeAdapter(
        (_) => ResponseBody.fromString('x' * 500, 200),
      );
      final (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(logPrinter: p, maxBodyLength: 50),
      );
      await dio.get<dynamic>('/');
      expect(logs.last.message, contains('${'x' * 50}\n'));
      expect(logs.last.message, isNot(contains('x' * 51)));
      expect(logs.last.message, contains('truncated, 500 characters'));
    });
  });

  group('headers', () {
    test('sensitive headers are redacted case-insensitively', () async {
      final adapter = FakeAdapter((_) => jsonBody({}));
      final (dio, logs) = createDio(
        adapter,
        logger: (p) =>
            DioLoggerRequest(logPrinter: p, logResponseHeaders: true),
      );

      await dio.get<dynamic>(
        '/',
        options: Options(headers: {
          'Authorization': 'Bearer secret',
          'X-API-KEY': 'key',
          'Accept-Language': 'pt-BR',
        }),
      );

      final request = logs.first.message;
      expect(request, isNot(contains('secret')));
      expect(request, contains('Authorization: ***'));
      expect(request, contains('X-API-KEY: ***'));
      expect(request, contains('Accept-Language: pt-BR'));
      final response = logs.last.message;
      expect(response, contains('set-cookie: ***'));
      expect(response, contains('content-type: application/json'));
    });

    test('custom redaction list and mask', () async {
      final adapter = FakeAdapter((_) => jsonBody({}));
      final (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(
          logPrinter: p,
          redactedHeaders: {'X-Token'},
          redactionMask: '<hidden>',
        ),
      );
      await dio.get<dynamic>(
        '/',
        options: Options(headers: {
          'x-token': 't',
          'Authorization': 'visible',
        }),
      );
      expect(logs.first.message, contains('x-token: <hidden>'));
      expect(logs.first.message, contains('Authorization: visible'));
    });

    test('response headers are hidden by default', () async {
      final adapter = FakeAdapter((_) => jsonBody({}));
      final (dio, logs) = createDio(adapter);
      await dio.get<dynamic>('/');
      expect(logs.last.message, isNot(contains('content-type')));
    });
  });

  group('toggles and filters', () {
    test('enabled: false logs nothing but requests still work', () async {
      final adapter = FakeAdapter((_) => jsonBody({'ok': true}));
      final (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(logPrinter: p, enabled: false),
      );
      final response = await dio.get<dynamic>('/');
      expect(response.data, {'ok': true});
      expect(logs, isEmpty);
    });

    test('debugOnly keeps logging outside release mode', () async {
      final adapter = FakeAdapter((_) => jsonBody({}));
      final (dio, logs) = createDio(adapter);
      await dio.get<dynamic>('/');
      expect(logs, isNotEmpty);
    });

    test('section toggles', () async {
      final adapter = FakeAdapter((_) => jsonBody({'secret': 1}, status: 404));
      final (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(
          logPrinter: p,
          logRequestHeaders: false,
          logRequestBody: false,
          logResponseBody: false,
          logDuration: false,
        ),
      );
      await expectLater(
        dio.post<dynamic>('/',
            data: {'body': 1}, options: Options(headers: {'h': 'v'})),
        throwsA(isA<DioException>()),
      );
      expect(logs.first.message, isNot(contains('Headers')));
      expect(logs.first.message, isNot(contains('"body"')));
      expect(logs.last.message, isNot(contains('secret')));
      expect(logs.last.message, isNot(contains(' ms)')));
    });

    test('logRequest / logResponse / logError switches', () async {
      final adapter = FakeAdapter(
        (o) => o.path == '/fail' ? jsonBody({}, status: 404) : jsonBody({}),
      );
      final (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(
          logPrinter: p,
          logRequest: false,
          logError: false,
        ),
      );
      await dio.get<dynamic>('/ok');
      await expectLater(dio.get<dynamic>('/fail'), throwsA(anything));
      expect(logs.map((e) => e.level), [DioLogLevel.response]);

      final (dio2, logs2) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(logPrinter: p, logResponse: false),
      );
      await dio2.get<dynamic>('/ok');
      expect(logs2.map((e) => e.level), [DioLogLevel.request]);
    });

    test('requestFilter skips request, response and error', () async {
      final adapter = FakeAdapter(
        (o) => o.path == '/health' ? jsonBody({}, status: 404) : jsonBody({}),
      );
      final (dio, logs) = createDio(
        adapter,
        logger: (p) => DioLoggerRequest(
          logPrinter: p,
          requestFilter: (options) => options.path != '/health',
        ),
      );
      await expectLater(dio.get<dynamic>('/health'), throwsA(anything));
      expect(logs, isEmpty);
      await dio.get<dynamic>('/users');
      expect(logs, hasLength(2));
    });

    test('a throwing printer never breaks the request', () async {
      final adapter = FakeAdapter((_) => jsonBody({'ok': true}));
      final dio = Dio()
        ..httpClientAdapter = adapter
        ..interceptors.add(
          DioLoggerRequest(logPrinter: (_, __) => throw StateError('boom')),
        );
      final response = await dio.get<dynamic>('https://api.example.test/');
      expect(response.data, {'ok': true});
    });
  });

  group('ConsoleLogPrinter', () {
    test('splits long lines into chunks of maxLineWidth', () {
      final lines = <String>[];
      ConsoleLogPrinter(maxLineWidth: 10, useColors: false, output: lines.add)
          .call('${'a' * 25}\nshort', DioLogLevel.request);
      expect(lines, ['a' * 10, 'a' * 10, 'a' * 5, 'short']);
    });

    test('colors lines by level', () {
      final lines = <String>[];
      final printer = ConsoleLogPrinter(output: lines.add);
      printer('req', DioLogLevel.request);
      printer('res', DioLogLevel.response);
      printer('err', DioLogLevel.error);
      expect(lines, [
        '\x1B[34mreq\x1B[0m',
        '\x1B[32mres\x1B[0m',
        '\x1B[31merr\x1B[0m',
      ]);
    });

    test('default interceptor printer chunks with maxLineWidth', () async {
      final adapter = FakeAdapter((_) => jsonBody({'v': 'y' * 300}));
      final dio = Dio()
        ..httpClientAdapter = adapter
        ..interceptors
            .add(DioLoggerRequest(maxLineWidth: 100, useColors: false));
      final prints = <String>[];
      await runZoned(
        () => dio.get<dynamic>('https://api.example.test/'),
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, line) => prints.add(line),
        ),
      );
      expect(prints, isNotEmpty);
      expect(prints.every((l) => l.length <= 100), isTrue);
      expect(prints.join(), contains('y' * 250));
      expect(prints.any((l) => l.contains('\x1B[')), isFalse);
    });
  });
}
