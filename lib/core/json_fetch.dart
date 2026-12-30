import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/feedback/feedback_entry.dart';

/// The one HTTP client of the app; tests override it with a `MockClient`.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

const _timeout = Duration(seconds: 15);

/// Reads [uri] as JSON. Never throws: every failure becomes a
/// [FetchFailure], logged with its cause first.
Future<Result<Object?, FetchFailure>> fetchJson(
  http.Client client,
  Uri uri,
) async {
  try {
    final response = await client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);
    if (response.statusCode != 200) {
      _log('HTTP ${response.statusCode} for $uri');
      _note(uri, response.statusCode);
      return Err(StatusFailure(response.statusCode));
    }
    return Ok(jsonDecode(utf8.decode(response.bodyBytes)));
  } on FormatException catch (e, s) {
    _log('Malformed JSON from $uri', e, s);
    _note(uri, 'format');
    return const Err(FormatFailure());
  } on TimeoutException catch (e, s) {
    _log('Timeout for $uri', e, s);
    _note(uri, 'timeout');
    return const Err(NetworkFailure());
  } on http.ClientException catch (e, s) {
    _log('Network error for $uri', e, s);
    _note(uri, 'network');
    return const Err(NetworkFailure());
  }
}

/// Sends [body] as JSON to [uri] and reads the answer as JSON. A 2xx is
/// success; anything else is a [StatusFailure] with the code. Never throws.
Future<Result<Object?, FetchFailure>> postJson(
  http.Client client,
  Uri uri,
  Object body,
) async {
  try {
    final response = await client
        .post(
          uri,
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode > 299) {
      _log('HTTP ${response.statusCode} for POST $uri');
      _note(uri, response.statusCode);
      return Err(StatusFailure(response.statusCode));
    }
    return Ok(jsonDecode(utf8.decode(response.bodyBytes)));
  } on FormatException catch (e, s) {
    _log('Malformed JSON from $uri', e, s);
    _note(uri, 'format');
    return const Err(FormatFailure());
  } on TimeoutException catch (e, s) {
    _log('Timeout for $uri', e, s);
    _note(uri, 'timeout');
    return const Err(NetworkFailure());
  } on http.ClientException catch (e, s) {
    _log('Network error for $uri', e, s);
    _note(uri, 'network');
    return const Err(NetworkFailure());
  }
}

/// A JSON number as double, or null for anything else.
double? jsonDouble(Object? value) => value is num ? value.toDouble() : null;

/// A JSON string as an instant, or null when it is missing or malformed.
DateTime? jsonInstant(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

void _log(String message, [Object? error, StackTrace? stack]) =>
    developer.log(message, name: 'fetch', error: error, stackTrace: stack);

/// For the diagnosis of a report: which server failed and how. The rest of
/// the address could name a stop or an entry, so it stays out.
void _note(Uri uri, Object why) => noteStep('fetch failed', '${uri.host} $why');
