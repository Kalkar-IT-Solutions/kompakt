import 'package:flutter/foundation.dart';

/// Why a public data source could not be read. Carries a stable code and
/// typed params; the words come from the localisations.
@immutable
sealed class FetchFailure implements Exception {
  const new();
}

/// No answer: offline, timeout, DNS, or (in the browser) blocked by CORS.
final class NetworkFailure extends FetchFailure {
  const new();

  @override
  bool operator ==(Object other) => other is NetworkFailure;

  @override
  int get hashCode => (NetworkFailure).hashCode;
}

/// The service answered with a status other than 200.
final class StatusFailure extends FetchFailure {
  const new(this.statusCode);

  final int statusCode;

  @override
  bool operator ==(Object other) =>
      other is StatusFailure && other.statusCode == statusCode;

  @override
  int get hashCode => statusCode.hashCode;
}

/// The answer was not the JSON the parser expects.
final class FormatFailure extends FetchFailure {
  const new();

  @override
  bool operator ==(Object other) => other is FormatFailure;

  @override
  int get hashCode => (FormatFailure).hashCode;
}
