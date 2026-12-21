import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../services/api_service.dart';

/// Shown when a value is missing (no phone number, no date, ...).
const String kNotAvailable = 'Not available';

/// Turns any error into a short, polite message that is safe to show users.
///
/// Messages written by the server for people ("Invalid email or password")
/// are shown as they are; technical details (stack traces, HTML error pages,
/// "SocketException ...") are replaced by a friendly explanation.
String userMessage(Object error, {String fallback = 'Something went wrong. Please try again.'}) {
  if (error is ApiHttpException) {
    if (error.isAuthExpired) return 'Your session has expired. Please log in again.';
    final message = error.serverMessage?.trim() ?? '';
    if (message.isNotEmpty && !_looksTechnical(message)) return message;
    if (error.statusCode == 404) return 'This service is not available right now. Please try again later.';
    if (error.statusCode >= 500) return 'Our server is having a problem. Please try again in a few minutes.';
    return fallback;
  }

  if (error is SocketException || error is http.ClientException) {
    return 'No internet connection. Please check your connection and try again.';
  }
  if (error is TimeoutException) {
    return 'The server is taking too long to respond. Please try again.';
  }
  if (error is FormatException) {
    return 'We could not read the server response. Please try again shortly.';
  }

  final text = error.toString().replaceFirst(RegExp(r'^(Exception|Error):\s*'), '').trim();
  if (text.isEmpty || _looksTechnical(text)) return fallback;
  return text.length > 160 ? '${text.substring(0, 160)}…' : text;
}

/// Shows [value] or [kNotAvailable] when it is null, empty or "null".
String orNotAvailable(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty || text == 'null' ? kNotAvailable : text;
}

bool _looksTechnical(String text) {
  final lower = text.toLowerCase();
  const markers = [
    'exception',
    'socket',
    'failed host lookup',
    'connection refused',
    'handshake',
    '<html',
    '<!doctype',
    'stack trace',
    "type '",
    'is not a subtype',
    'null check operator',
    'unexpected character',
    'sqlstate',
    'pdo',
    'fatal error',
    'uncaught',
  ];
  return markers.any(lower.contains);
}
