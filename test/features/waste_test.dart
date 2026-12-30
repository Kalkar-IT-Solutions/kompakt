import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/core/notifications/notification_gateway.dart';
import 'package:kalkar_kompakt/core/notifications/scheduled_reminder.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar_repository.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/features/waste/waste_reminders.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';

import '../helpers.dart';

WasteCalendar _seed() => parseWasteCalendar(
  jsonDecode(File('assets/seed/waste.json').readAsStringSync()),
)!;

const _today = CalendarDate(2026, 10, 27);

void main() {
  group('seed', () {
    test('has two districts, every street once, and dates in its period', () {
      final calendar = _seed();
      expect(calendar.districts.map((d) => d.id), ['1', '2']);
      final streets = calendar.districts.expand((d) => d.areas).toList();
      expect(streets.toSet(), hasLength(streets.length));
      for (final c in calendar.collections) {
        expect(c.date.isBefore(calendar.validFrom), isFalse);
        expect(calendar.validTo.isBefore(c.date), isFalse);
      }
    });

    test(
      'district 1 empties Restabfall on Mondays, district 2 on Tuesdays',
      () {
        final calendar = _seed();
        // The first entry is the Grünschnitt deadline on 28.10.
        final first1 = calendar
            .pickups('1', from: _today)
            .firstWhere((p) => p.types.any((t) => t.id == 'restabfall'));
        final first2 = calendar
            .pickups('2', from: _today)
            .firstWhere((p) => p.types.any((t) => t.id == 'restabfall'));
        expect(first1.date, const CalendarDate(2026, 11, 2));
        expect(first1.types.map((t) => t.id), ['restabfall', 'papier']);
        expect(first2.date, const CalendarDate(2026, 11, 3));
      },
    );

    test('2027: moved days, and four-weekly bins only when asked for', () {
      final calendar = _seed();
      expect(calendar.validTo, const CalendarDate(2027, 12, 31));
      List<String> on(String district, int month, int day, {bool all = false}) {
        final date = CalendarDate(2027, month, day);
        return [
          for (final p in calendar.pickups(
            district,
            from: date,
            includeOptional: all,
            limit: 1,
          ))
            if (p.date == date)
              for (final t in p.types) t.id,
        ];
      }

      // Holy Week: a Saturday and a Monday instead of Monday and Tuesday.
      expect(on('1', 3, 20), ['restabfall', 'papier']);
      expect(on('2', 3, 20), ['papier']);
      expect(on('2', 3, 22), ['restabfall']);
      // After Ascension Day, with the hazardous waste collection in Kalkar.
      expect(on('1', 5, 7), ['bioabfall', 'schadstoffmobil_kalkar']);
      expect(on('1', 12, 27, all: true), [
        'restabfall',
        'restabfall_60l_vierwoechentlich',
        'papier',
      ]);
      expect(on('1', 12, 27), ['restabfall', 'papier']);
    });

    test('2027: the regular rounds have no gap', () {
      final calendar = _seed();
      for (final (type, count) in [
        ('restabfall', 26),
        ('restabfall_container_woechentlich', 26),
        ('restabfall_60l_vierwoechentlich', 13),
        ('bioabfall', 26),
        ('papier', 13),
        ('verpackungen', 13),
        ('glas', 7),
      ]) {
        for (final d in calendar.districts) {
          final dates = calendar.collections.where(
            (c) =>
                c.districtId == d.id &&
                c.typeId == type &&
                const CalendarDate(2026, 12, 31).isBefore(c.date),
          );
          expect(dates.map((c) => c.date).toSet(), hasLength(count));
        }
      }
    });

    test('weekly containers only when asked for', () {
      final calendar = _seed();
      bool hasContainer(List<WastePickup> p) => p.any(
        (x) => x.types.any((t) => t.id == 'restabfall_container_woechentlich'),
      );
      expect(hasContainer(calendar.pickups('1', from: _today)), isFalse);
      expect(
        hasContainer(
          calendar.pickups('1', from: _today, includeOptional: true),
        ),
        isTrue,
      );
    });
  });

  group('street search', () {
    test('finds streets by part of the name, prefix matches first', () {
      final matches = _seed().findStreets('graben');
      expect(matches, isNotEmpty);
      expect(matches.first.street.toLowerCase(), startsWith('graben'));
    });

    test('needs two letters', () {
      expect(_seed().findStreets('g'), isEmpty);
    });
  });

  group('reminders', () {
    const pickups = [
      WastePickup(
        date: CalendarDate(2026, 10, 27),
        types: [WasteType(id: 'a', name: 'Restabfall')],
      ),
      WastePickup(
        date: CalendarDate(2026, 11, 2),
        types: [WasteType(id: 'b', name: 'Altpapier')],
      ),
    ];

    List<ScheduledReminder> plan(DateTime now) => wasteReminders(
      pickups: pickups,
      now: now,
      title: (p) => p.types.first.name,
      body: 'Bezirk 1',
    );

    test('come at 19:00 the evening before, only those still ahead', () {
      final at1830 = plan(DateTime(2026, 10, 26, 18, 30));
      expect(at1830.map((r) => r.fireAt), [
        DateTime(2026, 10, 26, wasteReminderHour),
        DateTime(2026, 11, 1, wasteReminderHour),
      ]);
      expect(plan(DateTime(2026, 10, 26, 19, 30)), hasLength(1));
    });

    test('ids are stable and change with time or text', () {
      final a = plan(DateTime(2026, 10, 26));
      final b = plan(DateTime(2026, 10, 26));
      expect(a.map((r) => r.id), b.map((r) => r.id));
      expect(a.first.id, isNot(a.last.id));
      final edited = ScheduledReminder(
        fireAt: a.first.fireAt,
        title: 'Bioabfall',
        body: a.first.body,
      );
      expect(edited.id, isNot(a.first.id));
    });

    test('sync schedules what is missing and cancels what is stale', () async {
      final gateway = FakeNotificationGateway();
      final first = plan(DateTime(2026, 10, 26));
      await syncReminders(gateway, first);
      expect(gateway.pending.keys, unorderedEquals(first.map((r) => r.id)));
      await syncReminders(gateway, first);
      expect(gateway.pending, hasLength(2));
      await syncReminders(gateway, first.skip(1).toList());
      expect(gateway.pending.keys, [first.last.id]);
    });
  });

  group('settings', () {
    ProviderContainer container(FakeNotificationGateway gateway) =>
        ProviderContainer.test(
          retry: (_, _) => null,
          overrides: [
            clockProvider.overrideWithValue(FixedClock(testNow)),
            deviceLocaleProvider.overrideWithValue(const Locale('de')),
            languageRepositoryProvider.overrideWithValue(
              InMemoryLanguageRepository(),
            ),
            assetBundleProvider.overrideWithValue(FileAssetBundle()),
            wasteSettingsRepositoryProvider.overrideWithValue(
              InMemoryWasteSettingsRepository(),
            ),
            notificationGatewayProvider.overrideWithValue(gateway),
          ],
        );

    test('a denied permission keeps the reminder off', () async {
      final c = container(FakeNotificationGateway(isPermitted: false));
      await c.read(wasteSettingsProvider.future);
      final outcome = await c
          .read(wasteSettingsProvider.notifier)
          .setReminder(isOn: true);
      expect(outcome, ReminderSwitchOutcome.denied);
      expect(c.read(wasteSettingsProvider).value?.isReminderOn, isFalse);
    });

    test('district and reminder lead to reminders on the device', () async {
      final gateway = FakeNotificationGateway();
      final c = container(gateway);
      final notifier = c.read(wasteSettingsProvider.notifier);
      await c.read(wasteSettingsProvider.future);
      await notifier.selectDistrict('1');
      await notifier.setReminder(isOn: true);
      await c.read(wasteReminderSyncProvider.future);
      expect(gateway.pending, isNotEmpty);
      final first = gateway.pending.values.reduce(
        (a, b) => a.fireAt.isBefore(b.fireAt) ? a : b,
      );
      // The Grünschnitt deadline on 28.10. comes first.
      expect(first.fireAt, DateTime(2026, 10, 27, wasteReminderHour));
      expect(first.title, 'Morgen: Anmeldeschluss Grünschnitt, 12 Uhr');
      expect(first.body, 'Abfuhr in Bezirk 1');

      await notifier.setReminder(isOn: false);
      await c.read(wasteReminderSyncProvider.future);
      expect(gateway.pending, isEmpty);
    });
  });
}
