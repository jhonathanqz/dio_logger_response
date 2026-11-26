import 'package:dio/dio.dart';

import 'body_formatter.dart';
import 'log_printer.dart';

/// Decides whether a request (and its response or error) should be logged.
typedef DioLogFilter = bool Function(RequestOptions options);

/// Whether the program was compiled in release (product) mode.
///
/// Same definition as Flutter's `kReleaseMode`, available without depending
/// on the Flutter SDK.
const bool _isReleaseMode = bool.fromEnvironment('dart.vm.product');

/// Key used in [RequestOptions.extra] to remember when a request started.
const String _startTimeKey = 'dio_logger_request_start_us';

/// A Dio interceptor that prints requests, responses and errors.
///
/// ```dart
/// final dio = Dio()..interceptors.add(DioLoggerRequest());
/// ```
///
/// Everything is configurable:
///
/// ```dart
/// dio.interceptors.add(
///   DioLoggerRequest(
///     logResponseHeaders: true,
///     maxBodyLength: 2000,
///     redactedHeaders: {...DioLoggerRequest.defaultRedactedHeaders, 'x-token'},
///     requestFilter: (options) => !options.path.contains('/health'),
///     logPrinter: (message, level) => myLogger.info(message),
///   ),
/// );
/// ```
///
/// The interceptor never alters the request, response or error, never
/// consumes streamed bodies, and logging failures are swallowed so they cannot
/// break your network calls. Add it last in `dio.interceptors` to see the
/// final request after other interceptors (auth, headers...) ran.
class DioLoggerRequest extends InterceptorsWrapper {
  /// Creates the logger interceptor.
  ///
  /// When [logPrinter] is `null`, a [ConsoleLogPrinter] configured with
  /// [maxLineWidth] and [useColors] is used.
  DioLoggerRequest({
    this.enabled = true,
    this.debugOnly = true,
    this.logRequest = true,
    this.logRequestHeaders = true,
    this.logRequestBody = true,
    this.logResponse = true,
    this.logResponseHeaders = false,
    this.logResponseBody = true,
    this.logError = true,
    this.logErrorStackTrace = false,
    this.logDuration = true,
    this.prettyPrintJson = true,
    this.maxBodyLength,
    this.maxLineWidth = 800,
    this.useColors = true,
    Iterable<String> redactedHeaders = defaultRedactedHeaders,
    this.redactionMask = '***',
    this.requestFilter,
    DioLogPrinter? logPrinter,
  })  : assert(maxBodyLength == null || maxBodyLength >= 0),
        assert(maxLineWidth > 0),
        redactedHeaders = Set.unmodifiable(
          redactedHeaders.map((header) => header.toLowerCase()),
        ),
        logPrinter = logPrinter ??
            ConsoleLogPrinter(
              maxLineWidth: maxLineWidth,
              useColors: useColors,
            ).call,
        _formatter = BodyFormatter(
          prettyPrintJson: prettyPrintJson,
          maxBodyLength: maxBodyLength,
        );

  /// Header names masked by default (compared case-insensitively).
  static const Set<String> defaultRedactedHeaders = {
    'authorization',
    'proxy-authorization',
    'cookie',
    'set-cookie',
    'x-api-key',
  };

  /// Master switch. When `false` nothing is logged.
  final bool enabled;

  /// When `true` (default) nothing is logged in release builds
  /// (`dart.vm.product`, i.e. Flutter's `kReleaseMode`), so tokens and
  /// payloads never reach production device logs. Set to `false` to log in
  /// every mode.
  final bool debugOnly;

  /// Whether outgoing requests are logged.
  final bool logRequest;

  /// Whether request headers are included in the request log.
  final bool logRequestHeaders;

  /// Whether the request body (`RequestOptions.data`) is included.
  final bool logRequestBody;

  /// Whether successful responses are logged.
  final bool logResponse;

  /// Whether response headers are included in response and error logs.
  final bool logResponseHeaders;

  /// Whether the response body is included in response and error logs.
  final bool logResponseBody;

  /// Whether errors ([DioException]) are logged.
  final bool logError;

  /// Whether the error stack trace is included in error logs.
  final bool logErrorStackTrace;

  /// Whether the elapsed time between request and response/error is printed.
  final bool logDuration;

  /// Whether JSON bodies (maps, lists and JSON strings) are indented.
  final bool prettyPrintJson;

  /// Bodies longer than this many characters are truncated. `null` (default)
  /// means no limit.
  final int? maxBodyLength;

  /// Maximum line width for the default [ConsoleLogPrinter]; longer lines are
  /// split. Ignored when a custom [logPrinter] is given.
  final int maxLineWidth;

  /// Whether the default [ConsoleLogPrinter] uses ANSI colors. Ignored when a
  /// custom [logPrinter] is given.
  final bool useColors;

  /// Lower-cased header names whose values are replaced by [redactionMask].
  /// Pass an empty set to disable redaction.
  final Set<String> redactedHeaders;

  /// Text printed instead of a redacted header value.
  final String redactionMask;

  /// Optional filter: requests for which it returns `false` are not logged
  /// (neither their response nor their error).
  final DioLogFilter? requestFilter;

  /// Receives every formatted log block.
  final DioLogPrinter logPrinter;

  final BodyFormatter _formatter;

  static const String _top =
      '┌──────────────────────────────────────────────────────────────────────';
  static const String _bottom =
      '└──────────────────────────────────────────────────────────────────────';

  bool get _isActive => enabled && !(debugOnly && _isReleaseMode);

  bool _shouldLog(RequestOptions options) {
    if (!_isActive) return false;
    final filter = requestFilter;
    if (filter == null) return true;
    try {
      return filter(options);
    } catch (_) {
      return true;
    }
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    try {
      if (_shouldLog(options)) {
        if (logDuration) {
          options.extra[_startTimeKey] = DateTime.now().microsecondsSinceEpoch;
        }
        if (logRequest) {
          _emit(_formatRequest(options), DioLogLevel.request);
        }
      }
    } catch (_) {
      // Logging must never break the request.
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    try {
      if (logResponse && _shouldLog(response.requestOptions)) {
        _emit(_formatResponse(response), DioLogLevel.response);
      }
    } catch (_) {
      // Logging must never break the response.
    }
    handler.next(response);
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) {
    try {
      if (logError && _shouldLog(err.requestOptions)) {
        _emit(_formatError(err), DioLogLevel.error);
      }
    } catch (_) {
      // Logging must never break error propagation.
    }
    handler.next(err);
  }

  void _emit(List<String> lines, DioLogLevel level) {
    logPrinter([_top, ...lines, _bottom].join('\n'), level);
  }

  List<String> _formatRequest(RequestOptions options) {
    final lines = <String>['│ [DIO] Request: ${options.method} ${options.uri}'];
    if (logRequestHeaders && options.headers.isNotEmpty) {
      _section(lines, 'Headers', _formatHeaders(options.headers));
    }
    if (logRequestBody) {
      final body = _formatter.format(options.data);
      if (body != null) _section(lines, 'Body', body);
    }
    return lines;
  }

  List<String> _formatResponse(Response<dynamic> response) {
    final options = response.requestOptions;
    final lines = <String>[
      '│ [DIO] Response: ${_status(response)}',
      '│ ${options.method} ${options.uri}${_duration(options)}',
    ];
    _appendResponseDetails(lines, response);
    return lines;
  }

  List<String> _formatError(DioException err) {
    final options = err.requestOptions;
    final lines = <String>[
      '│ [DIO] Error: ${err.type.name}',
      '│ ${options.method} ${options.uri}${_duration(options)}',
    ];
    final response = err.response;
    if (response != null) lines.add('│ Status: ${_status(response)}');
    if (err.message != null) _field(lines, 'Message', '${err.message}');
    if (err.error != null) _field(lines, 'Error', '${err.error}');
    if (response != null) _appendResponseDetails(lines, response);
    if (logErrorStackTrace) {
      _section(lines, 'Stack trace', err.stackTrace.toString().trimRight());
    }
    return lines;
  }

  void _appendResponseDetails(List<String> lines, Response<dynamic> response) {
    if (logResponseHeaders && !response.headers.isEmpty) {
      _section(
        lines,
        'Headers',
        _formatHeaders({
          for (final entry in response.headers.map.entries)
            entry.key: entry.value.join(', '),
        }),
      );
    }
    if (logResponseBody) {
      final body = _formatter.format(
        response.data,
        responseType: response.requestOptions.responseType,
      );
      if (body != null) _section(lines, 'Body', body);
    }
  }

  String _formatHeaders(Map<String, dynamic> headers) {
    return headers.entries.map((entry) {
      final value = redactedHeaders.contains(entry.key.toLowerCase())
          ? redactionMask
          : entry.value;
      return '${entry.key}: $value';
    }).join('\n');
  }

  /// Adds `label: value`, keeping the box prefix on continuation lines.
  static void _field(List<String> lines, String label, String value) {
    final valueLines = value.trimRight().split('\n');
    lines.add('│ $label: ${valueLines.first}');
    for (final line in valueLines.skip(1)) {
      lines.add('│   $line');
    }
  }

  static void _section(List<String> lines, String title, String content) {
    lines.add('├─ $title');
    for (final line in content.split('\n')) {
      lines.add('│   $line');
    }
  }

  static String _status(Response<dynamic> response) {
    final message = response.statusMessage;
    return [
      '${response.statusCode ?? '-'}',
      if (message != null && message.isNotEmpty) message,
    ].join(' ');
  }

  String _duration(RequestOptions options) {
    if (!logDuration) return '';
    final start = options.extra[_startTimeKey];
    if (start is! int) return '';
    final elapsed = DateTime.now().microsecondsSinceEpoch - start;
    return ' (${(elapsed / 1000).round()} ms)';
  }
}

/// Ready-made instance kept for backwards compatibility.
@Deprecated(
  'Use DioLoggerRequest() instead, which supports configuration. '
  'Will be removed in 2.0.0.',
)
final InterceptorsWrapper dioLoggerRequestInterceptor = DioLoggerRequest();
