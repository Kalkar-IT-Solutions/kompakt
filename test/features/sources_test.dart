import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/sources/sources.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

SourceList _bundled() =>
    parseSources(jsonDecode(File(sourcesPath).readAsStringSync()));

void main() {
  const tall = Size(375, 6000);

  test('every source is complete in both languages', () {
    final names = <String>{};
    for (final group in _bundled().groups) {
      expect(group.sources, isNotEmpty, reason: group.id);
      for (final s in group.sources) {
        expect(names.add(s.name), isTrue, reason: '${s.name} twice');
        for (final t in [s.de, s.en]) {
          for (final text in [t.what, t.way, t.reuse]) {
            expect(text.trim(), isNotEmpty, reason: s.name);
          }
        }
        // A free licence can be looked up, everything else must not
        // promise one.
        if (s.licence.use == Reuse.free) {
          expect(s.licence.url, isNotNull, reason: s.name);
        }
      }
    }
  });

  testWidgets('a source opens and leads to its site and licence', (
    tester,
  ) async {
    final links = RecordingLinkLauncher();
    await pumpApp(
      tester,
      size: tall,
      overrides: testOverrides(links: links),
      route: AppRoutes.settings,
    );
    await unfold(tester, 'Quellen');
    expect(find.text('Selbst nutzen'), findsNothing);
    await unfold(tester, 'PEGELONLINE');
    expect(find.text('Selbst nutzen'), findsOneWidget);
    await tester.tap(find.text('Lizenz lesen'));
    await tester.pumpAndSettle();
    expect(links.opened.single.host, 'www.govdata.de');
  });

  testWidgets('the choice leaves only what may be used', (tester) async {
    await pumpApp(tester, size: tall, route: AppRoutes.sources);
    expect(find.text('NINA'), findsOneWidget);
    await tester.tap(find.text('Frei nutzbar'));
    await tester.pumpAndSettle();
    expect(find.text('NINA'), findsNothing);
    expect(find.text('Keine Lizenz genannt'), findsNothing);
    expect(find.text('OpenStreetMap'), findsOneWidget);
    // An area without a free source goes with its title.
    expect(find.text('Warnungen & Notdienst'), findsNothing);
  });
}
