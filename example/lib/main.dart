import 'package:dio/dio.dart';
import 'package:dio_logger_request/dio_logger_request.dart';

Future<void> main() async {
  // 1. Default configuration: requests, responses and errors are printed,
  //    JSON is pretty-printed, sensitive headers are masked and nothing is
  //    logged in release builds.
  final dio = Dio(BaseOptions(baseUrl: 'https://jsonplaceholder.typicode.com'))
    ..interceptors.add(DioLoggerRequest());

  await dio.get<dynamic>(
    '/todos/1',
    options: Options(headers: {'Authorization': 'Bearer secret-token'}),
  );

  await dio.post<dynamic>('/posts', data: {'title': 'foo', 'userId': 1});

  try {
    await dio.get<dynamic>('/this-route-does-not-exist');
  } on DioException {
    // The error was already logged by the interceptor.
  }

  // 2. Custom configuration with a custom printer and a filter.
  final quiet =
      Dio(BaseOptions(baseUrl: 'https://jsonplaceholder.typicode.com'))
        ..interceptors.add(
          DioLoggerRequest(
            logRequestHeaders: false,
            logResponseHeaders: true,
            maxBodyLength: 300,
            requestFilter: (options) => !options.path.startsWith('/comments'),
            logPrinter: (message, level) {
              // Forward to your own logger here.
              // ignore: avoid_print
              print('[${level.name.toUpperCase()}]\n$message');
            },
          ),
        );

  await quiet.get<dynamic>('/posts'); // logged, body truncated to 300 chars
  await quiet.get<dynamic>('/comments/1'); // filtered out, not logged
}
