<div align="center" id="top">
  <img src="https://cdn-icons-png.flaticon.com/512/1276/1276470.png" alt="request" height=100 />

&#xa0;

</div>

<h1 align="center">Dio Logger Request</h1>

<p align="center">
  <a href="https://pub.dev/packages/dio_logger_request"><img src="https://img.shields.io/pub/v/dio_logger_request.svg" alt="pub version"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#about">About</a> &#xa0; | &#xa0;
  <a href="#features">Features</a> &#xa0; | &#xa0;
  <a href="#getting-started">Getting started</a> &#xa0; | &#xa0;
  <a href="#configuration">Configuration</a> &#xa0; | &#xa0;
  <a href="#license">License</a> &#xa0; | &#xa0;
  <a href="https://github.com/jhonathanqz" target="_blank">Author</a>
</p>

<a href="https://buymeacoffee.com/jhonathanqr" target="_blank">
  <img src="https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png" alt="Buy Me A Coffee" style="height: 41px !important;width: 174px !important;">
</a>

## About

A small, configurable [Dio](https://pub.dev/packages/dio) interceptor that
prints requests, responses and errors to the console. Pure Dart: works in
Flutter apps (mobile, desktop, web) and in Dart CLI/server projects.

## Features

- Logs requests, responses and errors in readable boxes (colored by default).
- Pretty-printed JSON (maps, lists and JSON strings).
- Safe with any body: plain text, invalid JSON, `FormData` (fields and files
  are listed), streams (never consumed) and binary data (size only).
- Masks sensitive headers (`Authorization`, `Cookie`, `Set-Cookie`, ...).
- Request duration.
- Long lines are split so they are not truncated by the platform console.
- Disabled in release builds by default.
- Toggle each section, filter requests, truncate long bodies, or send the
  output to your own logger.
- Never changes your requests and never breaks them, even if logging fails.

## Getting started

```yaml
dependencies:
  dio_logger_request: ^1.1.0
```

```dart
import 'package:dio/dio.dart';
import 'package:dio_logger_request/dio_logger_request.dart';

final dio = Dio()..interceptors.add(DioLoggerRequest());
```

Add the logger **last** so it prints the final request, after other
interceptors (auth tokens, custom headers...) have run.

Sample output:

```text
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Request: GET https://jsonplaceholder.typicode.com/todos/1
├─ Headers
│   Authorization: ***
└──────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Response: 200 OK
│ GET https://jsonplaceholder.typicode.com/todos/1 (137 ms)
├─ Body
│   {
│     "userId": 1,
│     "id": 1,
│     "title": "delectus aut autem",
│     "completed": false
│   }
└──────────────────────────────────────────────────────────────────────
```

## Configuration

```dart
dio.interceptors.add(
  DioLoggerRequest(
    logResponseHeaders: true,
    maxBodyLength: 2000,
    redactedHeaders: {...DioLoggerRequest.defaultRedactedHeaders, 'x-token'},
    requestFilter: (options) => !options.path.contains('/health'),
  ),
);
```

| Option | Default | Description |
| --- | --- | --- |
| `enabled` | `true` | Master switch. |
| `debugOnly` | `true` | Logs nothing in release builds (`dart.vm.product`, same as Flutter's `kReleaseMode`). Set to `false` to log in every mode. |
| `logRequest` | `true` | Log outgoing requests. |
| `logRequestHeaders` | `true` | Include request headers. |
| `logRequestBody` | `true` | Include the request body. |
| `logResponse` | `true` | Log successful responses. |
| `logResponseHeaders` | `false` | Include response headers (responses and errors). |
| `logResponseBody` | `true` | Include the response body (responses and errors). |
| `logError` | `true` | Log `DioException`s. |
| `logErrorStackTrace` | `false` | Include the error stack trace. |
| `logDuration` | `true` | Print the elapsed time of each call. |
| `prettyPrintJson` | `true` | Indent JSON bodies. |
| `maxBodyLength` | `null` | Truncate bodies longer than this many characters. |
| `maxLineWidth` | `800` | Split console lines longer than this (default printer only). |
| `useColors` | `true` | ANSI colors (default printer only). |
| `redactedHeaders` | `DioLoggerRequest.defaultRedactedHeaders` | Header names (case-insensitive) whose values are masked. Pass `{}` to disable. |
| `redactionMask` | `'***'` | Replacement for masked values. |
| `requestFilter` | `null` | `bool Function(RequestOptions)`; return `false` to skip a request, its response and its error. |
| `logPrinter` | `ConsoleLogPrinter` | `void Function(String message, DioLogLevel level)` receiving each formatted block. |

### Custom output

Send the logs anywhere by passing a `logPrinter`. The message has no ANSI
colors and may span several lines:

```dart
DioLoggerRequest(
  logPrinter: (message, level) {
    if (level == DioLogLevel.error) {
      myLogger.severe(message);
    } else {
      myLogger.info(message);
    }
  },
);
```

Built-in printers:

- `ConsoleLogPrinter` (default) writes with `print`, line by line, splitting
  long lines. Configure it through `maxLineWidth` / `useColors`, or pass
  `ConsoleLogPrinter(output: myFunction).call` to redirect the lines.
- `developerLogPrinter` uses `dart:developer`'s `log`: output goes to the IDE
  debug console / DevTools without truncation (but not to the plain
  `flutter run` terminal).

```dart
DioLoggerRequest(logPrinter: developerLogPrinter);
```

### Security note

Request URLs (including query parameters) and bodies are printed as they are.
Avoid logging sensitive payloads, keep `debugOnly: true`, or use
`requestFilter` / `logRequestBody: false` for sensitive endpoints.

## Migrating from 1.0.x

`DioLoggerRequest()` keeps working without changes. Differences in behavior:

- Nothing is logged in release builds by default. Use `debugOnly: false` to
  restore the previous behavior.
- `Authorization`, `Proxy-Authorization`, `Cookie`, `Set-Cookie` and
  `X-Api-Key` header values are masked. Use `redactedHeaders: {}` to show them.
- The output layout changed.
- The global `dioLoggerRequestInterceptor` is deprecated: use
  `DioLoggerRequest()` instead.
- The package no longer depends on the Flutter SDK (it still works in Flutter
  apps).

## License

This project is licensed under the MIT license. See [LICENSE](LICENSE) for
details.

Developed by <a href="https://github.com/jhonathanqz" target="_blank">Jhonathan Queiroz</a>.

<a href="#top">Back to top</a>
