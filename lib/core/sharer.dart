import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands text or a file to the system's share sheet; tests record instead.
/// `origin` is where the sheet points on an iPad.
abstract interface class Sharer {
  Future<void> text(String text, {Rect? origin});

  /// On the web without a share sheet the file is downloaded.
  Future<void> calendar(String name, String ics, {Rect? origin});
}

final class SystemSharer implements Sharer {
  const new();

  @override
  Future<void> text(String text, {Rect? origin}) => SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: origin),
  );

  @override
  Future<void> calendar(String name, String ics, {Rect? origin}) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(utf8.encode(ics), mimeType: 'text/calendar')],
          fileNameOverrides: [name],
          sharePositionOrigin: origin,
        ),
      );
}

final sharerProvider = Provider<Sharer>((ref) => const SystemSharer());
