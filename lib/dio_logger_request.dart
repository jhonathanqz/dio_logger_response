/// A configurable [Dio](https://pub.dev/packages/dio) interceptor that logs
/// requests, responses and errors.
///
/// ```dart
/// import 'package:dio/dio.dart';
/// import 'package:dio_logger_request/dio_logger_request.dart';
///
/// final dio = Dio()..interceptors.add(DioLoggerRequest());
/// ```
library;

export 'src/dio_log_main.dart';
export 'src/log_printer.dart';
