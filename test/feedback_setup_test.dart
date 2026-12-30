import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/features/weather/weather_notifier.dart';
import 'package:kalkar_kompakt/feedback/feedback_setup.dart';
import 'package:kalkar_kompakt/feedback/feedback_style.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('where somebody lives stands only in the part that is off', () async {
    final scope = ProviderContainer(
      retry: (_, _) => null,
      overrides: testOverrides(
        settings: const WasteSettings(districtId: '1', isReminderOn: true),
        ortsteil: 'wissel',
      ),
    );
    addTearDown(scope.dispose);
    feedbackScope = scope;
    addTearDown(() => feedbackScope = null);
    await scope.read(selectedOrtsteilProvider.future);
    await scope.read(localInfoProvider.future);
    scope.listen(weatherProvider, (_, _) {}, onError: (_, _) {});
    await scope.pump();

    final parts = feedbackSetup.parts();
    expect(parts.where((p) => !p.isOn).map((p) => p.id), ['place']);
    FeedbackPart part(String id) => parts.firstWhere((p) => p.id == id);

    final state = (await part('state').content())! as Map<String, Object?>;
    expect(state, containsPair('ortsteilChosen', true));
    expect(state, containsPair('reminder', true));
    expect((state['sources']! as Map).keys, contains('weather'));
    expect(jsonEncode(state).toLowerCase(), isNot(contains('wissel')));
    expect(part('state').preview!(state).facts, isNotEmpty);

    final place = (await part('place').content())! as Map<String, Object?>;
    expect(place['ortsteil'], 'Wissel');
    expect(jsonDecode(jsonEncode(place)), isA<Map<String, Object?>>());
    expect(part('place').preview!(place).facts, isNotEmpty);
  });

  test('a source tells since when it has data and why not', () {
    expect(
      feedbackSource(const AsyncError(StatusFailure(503), StackTrace.empty)),
      'failed: 503',
    );
    expect(feedbackSource(const AsyncLoading()), 'loading');
    expect(feedbackSource(const AsyncData(<int>[1, 2])), 'ok, 2');
    final reading = Reading<int>(
      value: 1,
      fetchedAt: DateTime.utc(2026, 12, 30, 8),
      refreshFailure: const NetworkFailure(),
    );
    expect(
      feedbackSource(AsyncData(reading)),
      '2026-12-30T08:00:00.000Z failed: network',
    );
  });

  test(
    'without the app there is no diagnosis but the last steps and crashes',
    () {
      expect(kIsWeb, isFalse);
      expect(feedbackSetup.parts().map((p) => p.id), ['steps', 'crashes']);
    },
  );
}
