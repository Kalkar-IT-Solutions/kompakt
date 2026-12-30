import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/app.dart';
import 'package:kalkar_kompakt/feedback/feedback_entry.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  registerHorizontLicenses();
  // No automatic retries: a failed source shows its failure and a retry
  // button, and pull to refresh asks again.
  final scope = ProviderContainer(retry: (_, _) => null);
  unawaited(startFeedback(scope));
  runApp(
    UncontrolledProviderScope(
      container: scope,
      child: const KalkarKompaktApp(),
    ),
  );
}
