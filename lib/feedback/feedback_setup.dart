import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/appearance.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_providers.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/features/info/pharmacies.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/map/map_points.dart';
import 'package:kalkar_kompakt/features/map/map_topics.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_repository.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_notifier.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_notifier.dart';
import 'package:kalkar_kompakt/features/weather/forecast.dart';
import 'package:kalkar_kompakt/features/weather/weather_notifier.dart';
import 'package:kalkar_kompakt/feedback/feedback_crashes.dart';
import 'package:kalkar_kompakt/feedback/feedback_device.dart';
import 'package:kalkar_kompakt/feedback/feedback_log.dart';
import 'package:kalkar_kompakt/feedback/feedback_style.dart';
import 'package:kalkar_kompakt/feedback/feedback_view.dart';
import 'package:material_ui/material_ui.dart';

/// The state of the app, for language and diagnosis; `startFeedback` sets it.
ProviderContainer? feedbackScope;

/// Everything about the feedback that belongs to Kalkar Kompakt. The other
/// files here, except `feedback_entry.dart`, are the same in every app and are
/// replaced as a whole.
final FeedbackSetup feedbackSetup = FeedbackSetup(
  app: 'kalkar-kompakt',
  name: 'Kalkar Kompakt',
  version: const String.fromEnvironment('APP_VERSION', defaultValue: 'dev'),
  german: () =>
      (feedbackScope?.read(appLocaleProvider) ??
              PlatformDispatcher.instance.locale)
          .languageCode ==
      'de',
  formal: true,
  style: _style,
  kept: () => feedbackText(
    'Ihr Ortsteil und Ihre Straße gehen nur mit, wenn Sie sie unter Diagnose '
        'anhängen.',
    'Your district and street only go along if you attach them under '
        'diagnostics.',
  ),
  beta: Uri.parse(
    _android
        ? 'https://play.google.com/apps/testing/de.kalkarit.kompakt'
        : 'https://testflight.apple.com/join/KFKCDTay',
  ),
  store: Uri.parse(
    _android
        ? 'https://play.google.com/store/apps/details?id=de.kalkarit.kompakt'
        : 'https://apps.apple.com/app/id6851368591',
  ),
  supported: !kIsWeb,
  parts: () => [
    FeedbackLog.part,
    if (FeedbackCrashes.supported) FeedbackCrashes.part,
    if (feedbackScope case final scope?) ...[_state(scope), _place(scope)],
  ],
);

bool get _android => defaultTargetPlatform == TargetPlatform.android;

/// The sources the pages have asked so far.
final Map<String, ProviderBase<AsyncValue<Object?>>> _sources = {
  'warnings': warningsProvider,
  'weather': weatherProvider,
  'forecast': forecastProvider,
  'pollen': pollenProvider,
  'river': waterLevelProvider,
  'roads': roadsProvider,
  'events': upcomingEventsProvider,
  'community': communityProvider,
  'town': townInfoProvider,
  'pharmacies': pharmaciesProvider,
  'map': mapPointsProvider,
  'waste': wasteCalendarProvider,
};

FeedbackPart _state(ProviderContainer scope) => FeedbackPart(
  id: 'state',
  title: feedbackText('Gerät und Daten', 'Device and data'),
  detail: feedbackText(
    'Modell, System, Bildschirm, Einstellungen und welche Quellen gerade '
        'Daten liefern. Ohne Ortsteil und Straße.',
    'Model, system, screen, settings and which sources deliver data right '
        'now. Without district and street.',
  ),
  icon: HorizontSymbols.settings,
  preview: (content) {
    final j = content as Map;
    final sources = j['sources'] as Map;
    final failed = [
      for (final MapEntry(:key, :value) in sources.entries)
        if ('$value'.contains('failed')) '$key',
    ];
    return FeedbackPreview(
      facts: {
        ...FeedbackDevice.facts(j),
        feedbackText('Quellen geladen', 'Sources loaded'):
            '${sources.length - failed.length} / ${sources.length}',
        feedbackText('Erinnerung an die Abfuhr', 'Collection reminder'):
            j['reminder'],
      },
      list: failed,
    );
  },
  content: () async {
    final waste = await scope.read(wasteSettingsProvider.future);
    final gateway = scope.read(notificationGatewayProvider);
    return {
      ...FeedbackDevice.state,
      'appLanguage': (await scope.read(languageProvider.future)).name,
      'appearance': (await scope.read(appearanceProvider.future)).name,
      'ortsteilChosen': scope.read(selectedOrtsteilProvider).value != null,
      'streetChosen': waste.districtId != null,
      'reminder': waste.isReminderOn,
      'optionalWaste': waste.isOptionalShown,
      if (gateway.isSupported)
        'remindersPending': (await gateway.pendingIds()).length,
      if (scope.read(mapTopicProvider.exists))
        'mapTopic': scope.read(mapTopicProvider).name,
      'sources': {
        for (final MapEntry(:key, :value) in _sources.entries)
          if (scope.read(value.exists)) key: feedbackSource(scope.read(value)),
      },
    };
  },
);

/// Whether a source has data, since when, and why not.
@visibleForTesting
String feedbackSource(AsyncValue<Object?> state) {
  String failed(Object? e) => switch (e) {
    NetworkFailure() => 'failed: network',
    StatusFailure(:final statusCode) => 'failed: $statusCode',
    FormatFailure() => 'failed: format',
    _ => 'failed: ${e.runtimeType}',
  };
  return switch (state) {
    AsyncError(:final error) => failed(error),
    AsyncValue(value: Reading<Object?>(:final fetchedAt, :final refreshFailure))
        when state.hasValue =>
      [
        fetchedAt.toUtc().toIso8601String(),
        if (refreshFailure != null) failed(refreshFailure),
      ].join(' '),
    AsyncValue(value: final List<Object?> list) => 'ok, ${list.length}',
    _ when state.hasValue => 'ok',
    _ => 'loading',
  };
}

/// Where somebody lives: only for reports about wrong dates, off at first.
FeedbackPart _place(ProviderContainer scope) => FeedbackPart(
  id: 'place',
  title: feedbackText('Ortsteil und Abfuhrtermine', 'District and collections'),
  detail: feedbackText(
    'Ihr Ortsteil, Ihre Straße im Abfallkalender und die nächsten Termine '
        'dort. Hilft, wenn ein Termin nicht stimmt.',
    'Your district, your street in the waste calendar and the next dates '
        'there. Helps when a date is wrong.',
  ),
  icon: HorizontSymbols.delete,
  personal: true,
  preview: (content) {
    final j = content as Map;
    return FeedbackPreview(
      facts: {
        'Ortsteil': ?j['ortsteil'],
        feedbackText('Straße', 'Street'): ?j['street'],
        feedbackText('Termine', 'Dates'): (j['pickups'] as List).length,
      },
      list: [for (final p in (j['pickups'] as List).take(3)) '$p'],
    );
  },
  content: () async {
    final settings = await scope.read(wasteSettingsProvider.future);
    final ortsteil = scope.read(currentOrtsteilProvider)?.name;
    final id = settings.districtId;
    if (ortsteil == null && id == null) return null;
    final calendar = await scope.read(wasteCalendarProvider.future);
    return {
      'ortsteil': ortsteil,
      'streetId': id,
      'street': calendar.district(id)?.nameIn('de'),
      'calendarTo': '${calendar.validTo}',
      'pickups': [
        if (id != null)
          for (final p in calendar.pickups(
            id,
            from: CalendarDate.of(scope.read(clockProvider).now()),
            includeOptional: settings.isOptionalShown,
            limit: 10,
          ))
            '${p.date} ${p.types.map((t) => t.nameIn('de')).join(', ')}',
      ],
    };
  },
);

/// The red brick of the town hall, a solid course from step to step.
FeedbackStyle _style(BuildContext context) {
  final c = HorizontTheme.of(context).colors;
  final theme = Theme.of(context);
  return FeedbackStyle(
    fill: c.accent,
    onFill: c.onAccent,
    text: c.accentText,
    highlight: c.accentText,
    line: 6,
    dash: (12, 3),
    corner: 20,
    start: HorizontSymbols.editNote,
    heading: theme.textTheme.titleLarge,
  );
}
