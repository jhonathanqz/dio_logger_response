## 1.1.1

- Documentation: complete README rewrite with examples and options reference.
- Lower the `dio` constraint to `^5.4.0` (the changelog for 1.1.0 incorrectly said `^5.11.1`).

## 1.1.0

### Fixed

- `DioLoggerRequest` called `handler.next` twice per event (once directly and
  once through `super`), which throws `StateError: The handler has already
  been called` with current Dio 5 releases.
- Logging no longer throws on non-JSON or non-encodable bodies, and failures
  inside the logger (or a custom printer) can no longer break a request.
- `FormData`, streamed requests/responses and binary bodies are described
  instead of printed with `toString()`; streams are never consumed.
- Long lines are split (`maxLineWidth`) so they are not truncated by the
  platform console.
- Multi-line error messages keep the box layout.

### Added

- Options: `enabled`, `debugOnly`, `logRequest`, `logRequestHeaders`,
  `logRequestBody`, `logResponse`, `logResponseHeaders`, `logResponseBody`,
  `logError`, `logErrorStackTrace`, `logDuration`, `prettyPrintJson`,
  `maxBodyLength`, `maxLineWidth`, `useColors`, `redactedHeaders`,
  `redactionMask`, `requestFilter` and `logPrinter`.
- Pretty-printed JSON, request duration, sensitive header masking.
- `DioLogPrinter`, `DioLogLevel`, `ConsoleLogPrinter` and
  `developerLogPrinter` for custom output.
- API documentation, unit tests and a runnable example.

### Changed

- Nothing is logged in release builds by default (`debugOnly: true`).
- Sensitive headers (`Authorization`, `Cookie`, ...) are masked by default.
- New output layout.
- The package is now pure Dart (no Flutter SDK dependency); it still works in
  Flutter apps. Requires Dart 3 and `dio` `^5.4.0`.
- pubspec: added `issue_tracker` and `topics`.

### Deprecated

- `dioLoggerRequestInterceptor`: use `DioLoggerRequest()` instead.

## 1.0.4

- Update readme

## 1.0.3

- - Update method print to requests interceptor, add new properties and configure new interceptor

## 1.0.2

- - Update method print to requests interceptor and add new properties

## 1.0.1

- - Update method print to requests interceptor

## 1.0.0

- - Lançamento inicial do package
