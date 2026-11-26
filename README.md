<div align="center" id="top">

<h1>Dio Logger Request</h1>

<p><strong>A configurable, safe and readable logger for <a href="https://pub.dev/packages/dio">Dio</a>: requests, responses and errors with pretty JSON, header redaction, timing and filtering.</strong></p>

<p>
  <a href="https://pub.dev/packages/dio_logger_request"><img src="https://img.shields.io/pub/v/dio_logger_request.svg?label=pub&color=blue" alt="pub version"></a>
  <a href="https://pub.dev/packages/dio_logger_request/score"><img src="https://img.shields.io/pub/likes/dio_logger_request?color=blue" alt="pub likes"></a>
  <a href="https://pub.dev/packages/dio_logger_request/score"><img src="https://img.shields.io/pub/points/dio_logger_request?color=blue" alt="pub points"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-purple.svg" alt="MIT license"></a>
  <a href="https://dart.dev"><img src="https://img.shields.io/badge/Dart-3.0%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3"></a>
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-compatible-02569B?logo=flutter&logoColor=white" alt="Flutter compatible"></a>
</p>

</div>

`dio_logger_request` is a `Dio` interceptor that prints every request,
response and error in a readable box, so you can see what your app sends and
receives without opening a proxy or DevTools. It is **pure Dart**: it works
in Flutter apps (Android, iOS, web, desktop) as well as in Dart CLI and server
projects.

By default it is **safe to leave in your code**: it logs nothing in release
builds, masks credentials in headers, never consumes streamed bodies, never
modifies your requests, and a failure inside the logger can never break a
network call.

## Features

- Requests, responses and errors in readable boxes, colored by type (blue,
  green, red).
- Pretty-printed JSON (maps, lists and JSON strings).
- Safe with any body: plain text, invalid JSON, `FormData` (fields and files
  are listed), streams (never consumed) and binary data (size only).
- Sensitive headers masked by default (`Authorization`, `Cookie`,
  `Set-Cookie`, ...), with a configurable list and mask.
- Request duration in milliseconds.
- Long lines split so they are not cut by the platform console (Android
  logcat, for example).
- Disabled in release builds by default (`debugOnly: true`).
- Every section can be toggled: request, headers, bodies, response, error,
  stack trace, duration.
- Filter out noisy endpoints, truncate large bodies, disable colors.
- Pluggable output: send logs to `package:logger`, `package:logging`,
  `dart:developer`, a file or a crash reporter.
- Never alters requests or responses and never throws.

## Table of contents

- [Installation](#installation)
- [Quick start](#quick-start)
- [Console output](#console-output)
- [Usage examples](#usage-examples)
  - [Default setup](#default-setup)
  - [Flutter app with a singleton Dio](#flutter-app-with-a-singleton-dio)
  - [Interceptor ordering with an auth interceptor](#interceptor-ordering-with-an-auth-interceptor)
  - [Only errors, in a production-like setup](#only-errors-in-a-production-like-setup)
  - [Filtering health checks and noisy endpoints](#filtering-health-checks-and-noisy-endpoints)
  - [Custom redaction](#custom-redaction)
  - [Sending logs to a custom logger](#sending-logs-to-a-custom-logger)
  - [Writing logs to a file or a crash reporter](#writing-logs-to-a-file-or-a-crash-reporter)
  - [Truncating large bodies](#truncating-large-bodies)
  - [Disabling colors](#disabling-colors)
  - [FormData and uploads](#formdata-and-uploads)
  - [Using the logger in tests](#using-the-logger-in-tests)
- [Options reference](#options-reference)
- [Public types reference](#public-types-reference)
- [Security note](#security-note)
- [FAQ and troubleshooting](#faq-and-troubleshooting)
- [Migrating from 1.0.x](#migrating-from-10x)
- [Contributing](#contributing)
- [License](#license)

## Installation

Add the package with the CLI:

```sh
dart pub add dio_logger_request
# or, in a Flutter project
flutter pub add dio_logger_request
```

or add it to your `pubspec.yaml` manually:

```yaml
dependencies:
  dio: ^5.4.0
  dio_logger_request: ^1.1.1
```

Then import it:

```dart
import 'package:dio_logger_request/dio_logger_request.dart';
```

## Quick start

```dart
import 'package:dio/dio.dart';
import 'package:dio_logger_request/dio_logger_request.dart';

final dio = Dio()..interceptors.add(DioLoggerRequest());
```

That's it. Add the logger **last** in `dio.interceptors` so it prints the
final request, after your other interceptors (auth tokens, custom headers,
...) have run.

## Console output

This is the real output of [`example/lib/main.dart`](example/lib/main.dart)
(ANSI colors removed): a `GET` with an `Authorization` header, a `POST` with a
JSON body and a request that fails with a `404`.

```text
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Request: GET https://jsonplaceholder.typicode.com/todos/1
├─ Headers
│   Authorization: ***
└──────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Response: 200 OK
│ GET https://jsonplaceholder.typicode.com/todos/1 (125 ms)
├─ Body
│   {
│     "userId": 1,
│     "id": 1,
│     "title": "delectus aut autem",
│     "completed": false
│   }
└──────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Request: POST https://jsonplaceholder.typicode.com/posts
├─ Headers
│   content-type: application/json
├─ Body
│   {
│     "title": "foo",
│     "userId": 1
│   }
└──────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Response: 201 Created
│ POST https://jsonplaceholder.typicode.com/posts (160 ms)
├─ Body
│   {
│     "title": "foo",
│     "userId": 1,
│     "id": 101
│   }
└──────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Request: GET https://jsonplaceholder.typicode.com/this-route-does-not-exist
└──────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Error: badResponse
│ GET https://jsonplaceholder.typicode.com/this-route-does-not-exist (27 ms)
│ Status: 404 Not Found
│ Message: This exception was thrown because the response has a status code of 404 and RequestOptions.validateStatus was configured to throw for this status code.
│   The status code of 404 has the following meaning: "Client error - the request contains bad syntax or cannot be fulfilled"
│   Read more about status codes at https://developer.mozilla.org/en-US/docs/Web/HTTP/Status
│   In order to resolve this exception you typically have either to verify and fix your request code or you have to fix the server code.
├─ Body
│   {}
└──────────────────────────────────────────────────────────────────────
```

When `maxBodyLength` is set, long bodies end with a marker such as:

```text
│   ... (truncated, 27520 characters in total)
```

In the console, requests are printed in blue, responses in green and errors
in red.

## Usage examples

### Default setup

```dart
final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
  ..interceptors.add(DioLoggerRequest());
```

With the defaults you get: request headers and body, response body (not its
headers), errors without stack trace, durations, pretty JSON, colors,
sensitive headers masked, and no logs at all in release builds.

### Flutter app with a singleton Dio

Create one `Dio` for the whole app, for example in a service class registered
with [`get_it`](https://pub.dev/packages/get_it) (or any other DI solution):

```dart
import 'package:dio/dio.dart';
import 'package:dio_logger_request/dio_logger_request.dart';
import 'package:get_it/get_it.dart';

final getIt = GetIt.instance;

class ApiClient {
  ApiClient()
      : dio = Dio(
          BaseOptions(
            baseUrl: 'https://api.example.com',
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 20),
          ),
        ) {
    dio.interceptors.add(
      DioLoggerRequest(
        logResponseHeaders: true,
        maxBodyLength: 4000,
      ),
    );
  }

  final Dio dio;

  Future<Map<String, dynamic>> fetchProfile() async {
    final response = await dio.get<Map<String, dynamic>>('/me');
    return response.data!;
  }
}

void setupDependencies() {
  getIt.registerLazySingleton<ApiClient>(ApiClient.new);
}

// Anywhere in the app:
// final profile = await getIt<ApiClient>().fetchProfile();
```

Because `debugOnly` is `true` by default, this produces logs in debug and
profile builds and nothing in release builds; no `kDebugMode` check is needed.

### Interceptor ordering with an auth interceptor

Dio runs interceptors in the order they were added. Add the logger **after**
interceptors that change the request, so the log shows what is really sent
(with the token masked):

```dart
class AuthInterceptor extends InterceptorsWrapper {
  AuthInterceptor(this.readToken);

  final Future<String?> Function() readToken;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await readToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
  ..interceptors.addAll([
    AuthInterceptor(() async => secureStorage.read(key: 'token')),
    DioLoggerRequest(), // last: sees the final headers
  ]);
```

Output:

```text
│ [DIO] Request: GET https://api.example.com/me
├─ Headers
│   Authorization: ***
```

If the logger is added *before* the auth interceptor, the `Authorization`
header is not in the log because it does not exist yet at that point.

Note that if an earlier interceptor resolves an error itself (for example a
refresh-token interceptor that retries a `401` and calls `handler.resolve`),
interceptors added after it do not receive that error. A retry made with
`dio.fetch(...)` goes through the interceptor chain again, so it is logged as
a new request.

### Only errors, in a production-like setup

Log failures only, in every build mode, without bodies, and forward them to
your own logger:

```dart
dio.interceptors.add(
  DioLoggerRequest(
    debugOnly: false, // also log in release builds
    logRequest: false,
    logResponse: false,
    logResponseBody: false, // error response bodies may contain user data
    logErrorStackTrace: true,
    logPrinter: (message, level) => appLogger.error(message),
  ),
);
```

You can also toggle logging per flavor or environment with `enabled`:

```dart
const isStaging = String.fromEnvironment('FLAVOR') == 'staging';

dio.interceptors.add(
  DioLoggerRequest(enabled: isStaging, debugOnly: false),
);
```

### Filtering health checks and noisy endpoints

`requestFilter` receives the `RequestOptions`; return `false` to skip the
request **and** its response or error:

```dart
const noisyPaths = ['/health', '/metrics', '/analytics/events'];

dio.interceptors.add(
  DioLoggerRequest(
    requestFilter: (options) =>
        !noisyPaths.any((path) => options.path.startsWith(path)),
  ),
);
```

Other filters you may find useful:

```dart
// Only log calls to your own API.
requestFilter: (options) => options.uri.host == 'api.example.com',

// Skip polling requests marked with an `extra` flag.
requestFilter: (options) => options.extra['silent'] != true,
// ...
await dio.get<void>('/poll', options: Options(extra: {'silent': true}));

// Skip a sensitive endpoint entirely.
requestFilter: (options) => !options.path.startsWith('/auth/login'),
```

If the filter throws, the request is logged as if the filter returned `true`.

### Custom redaction

Header names are compared case-insensitively. Extend the defaults:

```dart
DioLoggerRequest(
  redactedHeaders: {
    ...DioLoggerRequest.defaultRedactedHeaders,
    'x-refresh-token',
    'x-device-id',
  },
  redactionMask: '[REDACTED]',
);
```

Replace them entirely:

```dart
DioLoggerRequest(redactedHeaders: {'x-session'});
```

Or disable redaction (for local debugging only):

```dart
DioLoggerRequest(redactedHeaders: const <String>{});
```

Redaction applies to request and response headers. URLs, query parameters and
bodies are printed as they are; see the [Security note](#security-note).

### Sending logs to a custom logger

A `logPrinter` receives each complete block (one string, possibly with several
lines, **without** ANSI color codes) and its `DioLogLevel`.

**`dart:developer`** (IDE debug console and DevTools, no truncation):

```dart
DioLoggerRequest(logPrinter: developerLogPrinter);
```

**[`package:logger`](https://pub.dev/packages/logger):**

```dart
import 'package:logger/logger.dart';

final logger = Logger();

dio.interceptors.add(
  DioLoggerRequest(
    logPrinter: (message, level) {
      switch (level) {
        case DioLogLevel.request:
        case DioLogLevel.response:
          logger.d(message);
        case DioLogLevel.error:
          logger.e(message);
      }
    },
  ),
);
```

**[`package:logging`](https://pub.dev/packages/logging):**

```dart
import 'package:logging/logging.dart';

final log = Logger('HTTP');

dio.interceptors.add(
  DioLoggerRequest(
    logPrinter: (message, level) => level == DioLogLevel.error
        ? log.severe(message)
        : log.fine(message),
  ),
);
```

**Keep the console format, but redirect the lines** with `ConsoleLogPrinter`:

```dart
DioLoggerRequest(
  logPrinter: ConsoleLogPrinter(
    maxLineWidth: 400,
    useColors: false,
    output: (line) => stderr.writeln(line), // dart:io
  ).call,
);
```

**Several destinations at once:**

```dart
final console = ConsoleLogPrinter();

DioLoggerRequest(
  logPrinter: (message, level) {
    console(message, level);
    developerLogPrinter(message, level);
  },
);
```

### Writing logs to a file or a crash reporter

**File** (`dart:io`, not available on the web):

```dart
import 'dart:io';

final logFile = File('${appDocumentsDir.path}/http.log');
final sink = logFile.openWrite(mode: FileMode.append);

dio.interceptors.add(
  DioLoggerRequest(
    useColors: false, // ignored by custom printers, shown for clarity
    logPrinter: (message, level) {
      sink.writeln('${DateTime.now().toIso8601String()} [${level.name}]');
      sink.writeln(message);
    },
  ),
);

// Close the sink when you no longer need it: await sink.close();
```

**Crash reporter**: attach failed HTTP calls as breadcrumbs/log lines so they
show up next to crash reports. The example below uses Firebase Crashlytics;
the same pattern works for Sentry, Bugsnag, etc.

```dart
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

dio.interceptors.add(
  DioLoggerRequest(
    debugOnly: false,
    logRequest: false,
    logResponse: false,
    logRequestBody: false,
    logResponseBody: false,
    logPrinter: (message, level) =>
        FirebaseCrashlytics.instance.log(message),
  ),
);
```

### Truncating large bodies

```dart
DioLoggerRequest(maxBodyLength: 2000);
```

Bodies longer than 2000 characters are cut and end with
`... (truncated, N characters in total)`. To hide bodies completely:

```dart
DioLoggerRequest(logRequestBody: false, logResponseBody: false);
```

Compact (non-indented) JSON is also shorter:

```dart
DioLoggerRequest(prettyPrintJson: false);
```

### Disabling colors

Some consoles (certain IDE run panels, CI logs, Xcode, log files) do not
interpret ANSI escape codes and show them as `[34m...[0m`. Turn colors off:

```dart
DioLoggerRequest(useColors: false);
```

`useColors` and `maxLineWidth` configure the default printer only. Custom
`logPrinter`s always receive text without colors.

### FormData and uploads

`FormData` is never encoded or consumed by the logger; its fields and files
are listed instead:

```dart
final formData = FormData.fromMap({
  'description': 'Profile picture',
  'file': await MultipartFile.fromFile(
    imagePath,
    filename: 'avatar.png',
    contentType: DioMediaType('image', 'png'),
  ),
});

await dio.post<void>('/upload', data: formData);
```

Output (real format, captured with a 2048-byte file):

```text
┌──────────────────────────────────────────────────────────────────────
│ [DIO] Request: POST https://api.example.com/upload
├─ Body
│   <FormData boundary: --dio-boundary-0282050923>
│   fields:
│     description: Profile picture
│   files:
│     file: avatar.png (image/png, 2048 bytes)
└──────────────────────────────────────────────────────────────────────
```

Other special bodies:

| Body | Logged as |
| --- | --- |
| `Stream` request data | `<stream: not logged>` |
| `ResponseType.stream` response | `<stream response: not logged>` |
| `Uint8List`, or `List<int>` with `ResponseType.bytes` | `<binary: N bytes>` |
| `Map` / `List` / JSON string | Pretty JSON (or compact with `prettyPrintJson: false`) |
| Non-JSON string | As is |
| Anything else | `toString()` |

### Using the logger in tests

Capture the formatted blocks in a list and assert on them:

```dart
import 'package:dio/dio.dart';
import 'package:dio_logger_request/dio_logger_request.dart';
import 'package:test/test.dart';

void main() {
  test('logs the request', () async {
    final logs = <String>[];
    final dio = Dio()
      ..httpClientAdapter = myFakeAdapter // any HttpClientAdapter mock
      ..interceptors.add(
        DioLoggerRequest(
          debugOnly: false,
          logDuration: false, // stable output
          logPrinter: (message, level) => logs.add(message),
        ),
      );

    await dio.get<void>('https://api.example.com/ping');

    expect(logs.first, contains('[DIO] Request: GET https://api.example.com/ping'));
  });
}
```

To test the exact console lines (chunking, colors), use `ConsoleLogPrinter`
with a custom `output`:

```dart
final lines = <String>[];
final printer = ConsoleLogPrinter(
  maxLineWidth: 10,
  useColors: false,
  output: lines.add,
);

printer('a' * 25, DioLogLevel.request);
// lines == ['aaaaaaaaaa', 'aaaaaaaaaa', 'aaaaa']
```

To keep test output clean, add the logger with `enabled: false` or don't add
it at all.

## Options reference

All parameters of the `DioLoggerRequest` constructor are optional and named.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `enabled` | `bool` | `true` | Master switch. When `false` nothing is logged. |
| `debugOnly` | `bool` | `true` | Logs nothing in release builds (`dart.vm.product`, the same flag as Flutter's `kReleaseMode`). Set to `false` to log in every mode. |
| `logRequest` | `bool` | `true` | Log outgoing requests. |
| `logRequestHeaders` | `bool` | `true` | Include request headers in the request log. |
| `logRequestBody` | `bool` | `true` | Include the request body (`RequestOptions.data`). |
| `logResponse` | `bool` | `true` | Log successful responses. |
| `logResponseHeaders` | `bool` | `false` | Include response headers in response and error logs. |
| `logResponseBody` | `bool` | `true` | Include the response body in response and error logs. |
| `logError` | `bool` | `true` | Log errors (`DioException`). |
| `logErrorStackTrace` | `bool` | `false` | Include the error stack trace in error logs. |
| `logDuration` | `bool` | `true` | Print the elapsed time between the request and its response or error. |
| `prettyPrintJson` | `bool` | `true` | Indent JSON bodies (maps, lists and JSON strings). |
| `maxBodyLength` | `int?` | `null` | Truncate bodies longer than this many characters. `null` means no limit. Must be `>= 0`. |
| `maxLineWidth` | `int` | `800` | Split console lines longer than this. Default printer only. Must be `> 0`. |
| `useColors` | `bool` | `true` | Use ANSI colors (blue request, green response, red error). Default printer only. |
| `redactedHeaders` | `Iterable<String>` | `DioLoggerRequest.defaultRedactedHeaders` | Header names (case-insensitive) whose values are replaced by `redactionMask`. Pass an empty set to disable redaction. |
| `redactionMask` | `String` | `'***'` | Text printed instead of a redacted header value. |
| `requestFilter` | `DioLogFilter?` (`bool Function(RequestOptions)`) | `null` | Return `false` to skip a request, its response and its error. `null` logs everything. |
| `logPrinter` | `DioLogPrinter?` (`void Function(String, DioLogLevel)`) | `null` (uses `ConsoleLogPrinter(maxLineWidth: maxLineWidth, useColors: useColors)`) | Receives every formatted log block. |

`DioLoggerRequest.defaultRedactedHeaders` is:

```dart
{'authorization', 'proxy-authorization', 'cookie', 'set-cookie', 'x-api-key'}
```

## Public types reference

### `DioLoggerRequest`

The interceptor (`extends InterceptorsWrapper`). Add it to
`dio.interceptors`. All constructor parameters are exposed as `final` fields
with the same names.

### `DioLogPrinter`

```dart
typedef DioLogPrinter = void Function(String message, DioLogLevel level);
```

Receives one fully formatted block. `message` may contain several lines
separated by `\n` and never contains ANSI color codes.

### `DioLogLevel`

```dart
enum DioLogLevel { request, response, error }
```

The kind of event the message describes: an outgoing request, a successful
response, or a failed request (`DioException`).

### `DioLogFilter`

```dart
typedef DioLogFilter = bool Function(RequestOptions options);
```

The type of `requestFilter`.

### `ConsoleLogPrinter`

The default printer. Writes each line to the console, optionally colored, and
splits lines longer than `maxLineWidth`.

```dart
const ConsoleLogPrinter({
  int maxLineWidth = 800,
  bool useColors = true,
  void Function(String line) output = print,
});
```

- `call(String message, DioLogLevel level)`: matches `DioLogPrinter`, so pass
  `ConsoleLogPrinter(...).call` as a `logPrinter`.
- `output`: called once per (chunked) line; defaults to `print`.
- `static Iterable<String> chunkLine(String line, int width)`: splits a line
  into pieces of at most `width` characters.

### `developerLogPrinter`

```dart
void developerLogPrinter(String message, DioLogLevel level);
```

A `DioLogPrinter` that writes through `dart:developer`'s `log` with the name
`DIO`, level `800` for requests/responses and `1000` (`SEVERE`) for errors.
Output appears in the IDE debug console and the DevTools Logging view without
truncation, but **not** in a plain `flutter run` / `dart run` terminal.

### `dioLoggerRequestInterceptor` (deprecated)

A ready-made `DioLoggerRequest()` instance kept for backwards compatibility.
Use `DioLoggerRequest()` instead; it will be removed in 2.0.0.

## Security note

HTTP logs can contain credentials and personal data. The defaults are
designed to limit the risk:

- Nothing is logged in release builds unless you set `debugOnly: false`.
- `Authorization`, `Proxy-Authorization`, `Cookie`, `Set-Cookie` and
  `X-Api-Key` header values are masked.

What is **not** masked: URLs (including query parameters such as
`?token=...`), request bodies and response bodies. For sensitive endpoints
(login, payments, personal data), use `requestFilter` to skip them or
`logRequestBody: false` / `logResponseBody: false`. If you enable logging in
production (`debugOnly: false`), log errors only and avoid bodies, and keep in
mind that device logs (logcat, Console.app) can be read by other tools.

## FAQ and troubleshooting

**Colors show up as escape codes like `[32m` or `\x1B[31m`.**
Your console does not support ANSI colors. Use `useColors: false`, or switch
to `logPrinter: developerLogPrinter` when debugging from an IDE.

**Logs are cut or missing lines in Android logcat.**
Logcat truncates long lines (around 1000 characters) and may drop messages
when a lot is printed at once. The default printer splits lines at
`maxLineWidth: 800`; lower it if lines are still cut (for example
`maxLineWidth: 400`). For very large bodies, set `maxBodyLength`, or use
`logPrinter: developerLogPrinter` and read the logs in the IDE debug console
or DevTools, which do not truncate.

**Nothing is logged in my release build.**
That is the default (`debugOnly: true`). Pass `debugOnly: false` to log in
release builds (see [Only errors, in a production-like setup](#only-errors-in-a-production-like-setup)).
Profile builds are not release builds, so they are logged.

**Nothing is logged at all, even in debug.**
Check that `enabled` is `true`, that `requestFilter` does not return `false`
for that request, that `logRequest` / `logResponse` / `logError` are on, and
that the interceptor was added to the same `Dio` instance that makes the call.
With `developerLogPrinter`, logs appear in the IDE / DevTools, not in the
terminal.

**The `Authorization` header is missing from the request log.**
The logger was added before the interceptor that sets it. Add
`DioLoggerRequest()` last.

**An error is not logged.**
An interceptor added before the logger probably handled it
(`handler.resolve(...)` or `handler.reject(...)` stops the remaining
interceptors). Move the logger earlier for errors, or log inside that
interceptor.

**Durations are missing.**
`logDuration` must be `true`, and the request must have been logged by this
interceptor (the start time is recorded in `onRequest`).

**Can I use it together with Dio's `LogInterceptor`?**
Yes, but you will get duplicated output. Usually you want one or the other.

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

## Contributing

Issues and pull requests are welcome on
[GitHub](https://github.com/jhonathanqz/dio_logger_response).

1. Fork the repository and create a branch.
2. Make your change and add tests in `test/`.
3. Make sure everything passes:

   ```sh
   dart pub get
   dart format .
   dart analyze
   dart test
   ```

4. Describe the change in `CHANGELOG.md` and open a pull request.

Bug reports are easier to fix with the package and Dio versions, the
platform, the logger configuration and a sample of the output.

If this package helps you, consider giving it a like on
[pub.dev](https://pub.dev/packages/dio_logger_request) or
<a href="https://buymeacoffee.com/jhonathanqr" target="_blank">buying the author a coffee</a>.

## License

This project is licensed under the MIT license. See [LICENSE](LICENSE) for
details.

Developed by <a href="https://github.com/jhonathanqz" target="_blank">Jhonathan Queiroz</a>.

<a href="#top">Back to top</a>
