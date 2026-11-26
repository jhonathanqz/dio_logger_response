import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Converts request/response payloads into printable text without ever
/// throwing and without consuming streams.
///
/// Internal helper: not exported from the package.
class BodyFormatter {
  /// Creates a formatter.
  const BodyFormatter({required this.prettyPrintJson, this.maxBodyLength});

  /// Whether JSON is indented.
  final bool prettyPrintJson;

  /// Optional maximum number of characters before the text is truncated.
  final int? maxBodyLength;

  static const _indent = '  ';

  /// Returns a printable representation of [data], or `null` when there is
  /// nothing to print (null or empty).
  String? format(Object? data, {ResponseType? responseType}) {
    final String? text;
    try {
      text = _format(data, responseType);
    } catch (e) {
      return '<unable to format body: $e>';
    }
    if (text == null || text.isEmpty) return null;
    return _truncate(text);
  }

  String? _format(Object? data, ResponseType? responseType) {
    if (data == null) return null;
    if (data is ResponseBody) {
      return '<stream response: not logged>';
    }
    if (data is Stream) {
      return '<stream: not logged>';
    }
    if (data is FormData) {
      return _formatFormData(data);
    }
    if (data is Uint8List ||
        (data is List<int> && responseType == ResponseType.bytes)) {
      return '<binary: ${(data as List<int>).length} bytes>';
    }
    if (data is Map || data is List) {
      return _encodeJson(data);
    }
    if (data is String) {
      return _formatString(data);
    }
    return data.toString();
  }

  String _formatString(String data) {
    if (!prettyPrintJson) return data;
    final trimmed = data.trimLeft();
    if (!(trimmed.startsWith('{') || trimmed.startsWith('['))) return data;
    try {
      return _encodeJson(jsonDecode(data));
    } on FormatException {
      return data;
    }
  }

  String _encodeJson(Object? value) {
    final encoder = prettyPrintJson
        ? const JsonEncoder.withIndent(_indent, _toEncodable)
        : const JsonEncoder(_toEncodable);
    try {
      return encoder.convert(value);
    } on JsonUnsupportedObjectError {
      return value.toString();
    }
  }

  static Object? _toEncodable(Object? value) => value.toString();

  String _formatFormData(FormData data) {
    final buffer = StringBuffer('<FormData boundary: ${data.boundary}>');
    if (data.fields.isNotEmpty) {
      buffer.write('\nfields:');
      for (final field in data.fields) {
        buffer.write('\n$_indent${field.key}: ${field.value}');
      }
    }
    if (data.files.isNotEmpty) {
      buffer.write('\nfiles:');
      for (final entry in data.files) {
        final file = entry.value;
        buffer.write(
          '\n$_indent${entry.key}: ${file.filename ?? '<no filename>'} '
          '(${file.contentType ?? 'unknown type'}, ${file.length} bytes)',
        );
      }
    }
    return buffer.toString();
  }

  String _truncate(String text) {
    final max = maxBodyLength;
    if (max == null || text.length <= max) return text;
    return '${text.substring(0, max)}'
        '\n... (truncated, ${text.length} characters in total)';
  }
}
