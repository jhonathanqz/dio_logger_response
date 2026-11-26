import 'dart:developer' as developer;

/// The kind of event a log message describes.
enum DioLogLevel {
  /// An outgoing request.
  request,

  /// A successful response.
  response,

  /// A failed request (a `DioException`).
  error,
}

/// A function that receives one fully formatted log block.
///
/// [message] may contain several lines separated by `\n` and never contains
/// ANSI color codes. Use it to forward logs to your own logger
/// (`package:logging`, `package:logger`, a file, a crash reporter, ...).
///
/// ```dart
/// DioLoggerRequest(
///   logPrinter: (message, level) => myLogger.info(message),
/// );
/// ```
typedef DioLogPrinter = void Function(String message, DioLogLevel level);

/// The default printer: writes each line to the console, optionally colored,
/// splitting lines longer than [maxLineWidth] into several chunks.
///
/// Chunking avoids the truncation that happens when very long lines are
/// written with `print` on some platforms (for example Android's logcat cuts
/// lines at roughly 1000 characters).
class ConsoleLogPrinter {
  /// Creates a console printer.
  ///
  /// [output] defaults to `print`; it is called once per (chunked) line.
  const ConsoleLogPrinter({
    this.maxLineWidth = 800,
    this.useColors = true,
    this.output = _defaultOutput,
  }) : assert(maxLineWidth > 0, 'maxLineWidth must be positive');

  /// Maximum number of characters written per line. Longer lines are split.
  final int maxLineWidth;

  /// Whether to wrap lines in ANSI colors (blue request, green response,
  /// red error).
  final bool useColors;

  /// Sink that receives each line.
  final void Function(String line) output;

  /// Prints [message] for [level]. Matches the [DioLogPrinter] signature, so
  /// `ConsoleLogPrinter().call` can be passed as a `logPrinter`.
  void call(String message, DioLogLevel level) {
    for (final line in message.split('\n')) {
      for (final chunk in chunkLine(line, maxLineWidth)) {
        output(useColors ? _colorize(chunk, level) : chunk);
      }
    }
  }

  /// Splits [line] into pieces of at most [width] characters.
  ///
  /// An empty line yields a single empty string.
  static Iterable<String> chunkLine(String line, int width) sync* {
    if (line.length <= width) {
      yield line;
      return;
    }
    for (var start = 0; start < line.length; start += width) {
      final end = start + width < line.length ? start + width : line.length;
      yield line.substring(start, end);
    }
  }

  static String _colorize(String text, DioLogLevel level) {
    final code = switch (level) {
      DioLogLevel.request => '34', // blue
      DioLogLevel.response => '32', // green
      DioLogLevel.error => '31', // red
    };
    return '\x1B[${code}m$text\x1B[0m';
  }

  // ignore: avoid_print
  static void _defaultOutput(String line) => print(line);
}

/// A [DioLogPrinter] that writes through `dart:developer`'s `log`.
///
/// Messages show up in the IDE debug console and DevTools logging view,
/// are not truncated, and errors are tagged with the `SEVERE` level (1000).
/// Note that they do not appear in a plain `flutter run` / `dart run`
/// terminal.
void developerLogPrinter(String message, DioLogLevel level) {
  developer.log(
    message,
    name: 'DIO',
    level: level == DioLogLevel.error ? 1000 : 800,
  );
}
