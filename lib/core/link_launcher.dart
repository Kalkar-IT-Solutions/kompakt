import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens web, phone and mail links with the system; tests record instead.
abstract interface class LinkLauncher {
  /// Whether the system took the link.
  Future<bool> open(Uri uri);
}

final class SystemLinkLauncher implements LinkLauncher {
  const new();

  @override
  Future<bool> open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}

final linkLauncherProvider = Provider<LinkLauncher>(
  (ref) => const SystemLinkLauncher(),
);
