import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';

/// The bundle the seed data ships in; tests override it.
final assetBundleProvider = Provider<AssetBundle>((ref) => rootBundle);

/// Reads a bundled JSON file; malformed JSON is a [FormatFailure]. A
/// missing asset is a build bug and throws.
Future<Result<Object?, FetchFailure>> loadSeedJson(
  AssetBundle bundle,
  String path,
) async {
  try {
    return Ok(jsonDecode(await bundle.loadString(path)));
  } on FormatException {
    return const Err(FormatFailure());
  }
}
