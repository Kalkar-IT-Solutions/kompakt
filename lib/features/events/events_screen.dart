import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/calendar_file.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/link_launcher.dart';
import 'package:kalkar_kompakt/core/sharer.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/correction_sheet.dart';
import 'package:kalkar_kompakt/features/community/report_sheet.dart';
import 'package:kalkar_kompakt/features/community/review_card.dart';
import 'package:kalkar_kompakt/features/events/calendar_marks.dart';
import 'package:kalkar_kompakt/features/events/events_providers.dart';
import 'package:kalkar_kompakt/features/events/my_calendar.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/partners/partner_slot_view.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:kalkar_kompakt/theme/app_symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Events and council meetings by day, filtered by kind, or the user's own
/// calendar: saved events and the pickups of their district. The next
/// seven days with something on show at once.
class EventsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(eventFilterProvider);
    return DestinationPage(
      kennung: l10n.place,
      title: l10n.navEvents,
      slivers: [
        const SliverToBoxAdapter(child: _FilterBar()),
        const SliverToBoxAdapter(child: ReviewCard()),
        SliverToBoxAdapter(
          child: filter == EventFilter.mine
              ? const _MyCalendar()
              : const _TownCalendar(),
        ),
        const SliverToBoxAdapter(child: ReportInvite(kind: ReportKind.event)),
        SliverToBoxAdapter(child: SourceNote(l10n.eventsSource)),
        const SliverToBoxAdapter(child: PartnerSlotView(PartnerSlot.events)),
      ],
    );
  }
}

class _TownCalendar extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(eventFilterProvider);
    final ortsteil = ref.watch(currentOrtsteilProvider);
    return switch (ref.watch(filteredEventsProvider)) {
      AsyncData(:final value) when value.isEmpty =>
        filter == EventFilter.ortsteil && ortsteil != null
            ? _Empty(
                text: l10n.eventsOrtsteilEmpty(ortsteil.name),
                detail: l10n.eventsOrtsteilEmptyDetail,
              )
            : _Empty(text: l10n.eventsNone, detail: l10n.eventsNoneDetail),
      AsyncData(:final value) => _Days(
        key: ValueKey(filter),
        entries: [for (final e in value) (e.day, EventRow(event: e))],
        withMarks: filter != EventFilter.council,
      ),
      AsyncError(error: final FetchFailure f) => PageSection(
        children: [
          HorizontStatusLine(
            HorizontStatus.critical,
            l10n.eventsUnavailable(failureText(f, l10n)),
          ),
        ],
      ),
      _ => PageSection(
        children: [HorizontStatusLine(HorizontStatus.neutral, l10n.loading)],
      ),
    };
  }
}

class _Empty extends StatelessWidget {
  const new({required this.text, required this.detail});

  final String text;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: HzSpace.s32),
    child: HorizontEmptyHint(
      icon: AppSymbols.events,
      text: text,
      detail: detail,
    ),
  );
}

/// [entries] under their days, with the holidays and school holidays up to
/// the last entry among them (a mark comes before the dates of its day).
/// What began before today and still runs (an exhibition) stands first
/// under "Läuft gerade".
class _Days extends ConsumerStatefulWidget {
  const new({required this.entries, required this.withMarks, super.key});

  final List<(CalendarDate, Widget)> entries;
  final bool withMarks;

  /// How many days show before "n weitere anzeigen".
  static const int count = 7;

  @override
  ConsumerState<_Days> createState() => _DaysState();
}

class _DaysState extends ConsumerState<_Days> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final today = CalendarDate.of(ref.watch(clockProvider).now());
    final breaks = ref.watch(schoolBreaksProvider).value ?? const [];
    final entries = widget.entries;
    final running = <Widget>[];
    final days = SplayTreeMap<CalendarDate, List<Widget>>(
      (a, b) => a.compareTo(b),
    );
    void add(CalendarDate day, Widget row) => day.isBefore(today)
        ? running.add(row)
        : days.putIfAbsent(day, () => []).add(row);
    if (widget.withMarks && entries.isNotEmpty) {
      for (final m in marksBetween(today, entries.last.$1, breaks)) {
        add(m.first, CalendarMarkRow(mark: m));
      }
    }
    for (final (day, row) in entries) {
      add(day, row);
    }
    // Only days with something on count; the holidays between are a line.
    bool isQuiet(List<Widget> rows) => rows.every((r) => r is CalendarMarkRow);
    final shown = <(CalendarDate, List<Widget>)>[];
    var full = 0;
    var rest = 0;
    for (final MapEntry(key: day, value: rows) in days.entries) {
      final quiet = isQuiet(rows);
      if (_isOpen || full < _Days.count) {
        final last = shown.lastOrNull;
        if (quiet && last != null && isQuiet(last.$2)) {
          last.$2.addAll(rows);
        } else {
          shown.add((day, [...rows]));
        }
      } else if (!quiet) {
        rest += rows.where((r) => r is! CalendarMarkRow).length;
      }
      if (!quiet) full++;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (running.isNotEmpty)
          PageSection(
            title: l10n.eventsRunning,
            children: [ShortList(rows: running, count: 2)],
          ),
        for (final (day, rows) in shown)
          if (isQuiet(rows))
            Padding(
              padding: const EdgeInsets.only(top: HzSpace.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in rows.cast<CalendarMarkRow>())
                    CalendarMarkRow(mark: r.mark, isAlone: true),
                ],
              ),
            )
          else
            PageSection(
              key: ValueKey(day),
              title: [
                if (day.daysSince(today) < 2)
                  l10n.daysUntil(day.daysSince(today)),
                f.weekday(day.atLocal()),
              ].join(horizontMetaSeparator),
              children: [RowCard(rows: rows)],
            ),
        if (rest > 0)
          Padding(
            padding: const EdgeInsets.only(top: HzSpace.s8),
            child: MoreButton(
              count: rest,
              onPressed: () => setState(() => _isOpen = true),
            ),
          ),
      ],
    );
  }
}

class _FilterBar extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final chosen = ref.watch(eventFilterProvider);
    // Without an Ortsteil there is no such view; it falls back to all.
    final filter = chosen == EventFilter.ortsteil && ortsteil == null
        ? EventFilter.all
        : chosen;
    final options = [
      (EventFilter.all, l10n.eventsFilterAll),
      if (ortsteil != null) (EventFilter.ortsteil, ortsteil.name),
      (EventFilter.council, l10n.eventsFilterCouncil),
      (EventFilter.mine, l10n.eventsFilterMine),
    ];
    // Chips that wrap onto a second line when the Ortsteil's name or a
    // large text needs it; a segmented row ran off a phone's edge.
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s16),
      child: Wrap(
        spacing: HzSpace.s8,
        runSpacing: HzSpace.s8,
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              label: Text(label),
              showCheckmark: false,
              selected: filter == value,
              onSelected: (_) =>
                  ref.read(eventFilterProvider.notifier).select(value),
            ),
        ],
      ),
    );
  }
}

/// The user's own calendar: saved events and pickups.
class _MyCalendar extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final agenda = ref.watch(myCalendarProvider).value;
    final hasDistrict =
        ref.watch(wasteSettingsProvider).value?.districtId != null;
    if (agenda == null) {
      return PageSection(
        children: [HorizontStatusLine(HorizontStatus.neutral, l10n.loading)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hasDistrict)
          Padding(
            padding: const EdgeInsets.only(top: HzSpace.s16),
            child: HorizontNotice(
              HorizontStatus.info,
              onTap: () => openArea(context, AppRoutes.waste),
              child: Text(l10n.mineNoDistrict),
            ),
          ),
        if (agenda.isEmpty)
          _Empty(text: l10n.mineEmpty, detail: l10n.mineEmptyDetail)
        else
          _Days(
            entries: [
              for (final entry in agenda)
                (
                  entry.day,
                  switch (entry) {
                    EventEntry(:final event) => EventRow(event: event),
                    PickupEntry(:final pickup) => _PickupRow(pickup: pickup),
                  },
                ),
            ],
            withMarks: false,
          ),
      ],
    );
  }
}

/// A pickup in the own calendar; tapping it opens the waste page.
class _PickupRow extends StatelessWidget {
  const new({required this.pickup});

  final WastePickup pickup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NavRow(
      label: pickup.types.map((t) => t.nameIn(l10n.localeName)).join(', '),
      value: l10n.minePickup,
      onTap: () => openArea(context, AppRoutes.waste),
    );
  }
}

/// A public holiday or school holidays between the dates. Nothing to open
/// or save. On a day of its own it is one line without a card.
class CalendarMarkRow extends StatelessWidget {
  const new({required this.mark, this.isAlone = false, super.key});

  final CalendarMark mark;
  final bool isAlone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final (name, kind) = switch (mark) {
      HolidayMark(:final holiday) => (
        l10n.holidayName(holiday.name),
        l10n.markHoliday,
      ),
      SchoolBreakMark(:final kind, :final first, :final last) => (
        l10n.schoolBreakName(kind.name),
        '${l10n.markSchoolBreak}$horizontMetaSeparator'
            '${f.shortDate(first)} – ${f.shortDate(last)}',
      ),
    };
    if (isAlone) {
      final when = switch (mark) {
        HolidayMark() => f.shortDate(mark.first),
        SchoolBreakMark(:final first, :final last) =>
          '${f.shortDate(first)} – ${f.shortDate(last)}',
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: HzSpace.s2),
        child: MetaText('$when$horizontMetaSeparator$name'),
      );
    }
    return MergeSemantics(
      child: RowInset(
        vertical: HzSpace.s12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: HorizontTheme.of(context).colors.textMuted),
            ),
            MetaText(kind),
          ],
        ),
      ),
    );
  }
}

/// One date: title, time and place; the page, sharing and the own calendar
/// on a tap. The star keeps it in the app's calendar.
class EventRow extends ConsumerWidget {
  const new({required this.event, this.withDay = false, super.key});

  final TownEvent event;

  /// Names the day too, where no heading does (on the map).
  final bool withDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final url = event.url;
    final when = eventWhen(context, event);
    final target = CorrectionTarget(
      CorrectionType.event,
      eventKey(event),
      event.title,
    );
    return FoldRow(
      title: event.title,
      trailing: Padding(
        padding: const EdgeInsetsDirectional.only(end: HzSpace.s4),
        child: _SaveButton(event: event),
      ),
      lines: [
        MetaText(
          [
            if (withDay) when else eventTime(context, event),
            ?event.place,
          ].join(horizontMetaSeparator),
        ),
        if (event.kind == EventKind.council || event.isReported)
          MetaText(
            [
              if (event.kind == EventKind.council) l10n.eventKindCouncil,
              if (event.isReported) l10n.reportedByUsers,
            ].join(horizontMetaSeparator),
          ),
        CorrectionNote(target: target),
      ],
      details: [
        if (event.ortsteile.contains('umgebung')) MetaText(l10n.eventNearby),
        if (url != null)
          ActionRow(
            label: l10n.openLink,
            detail: url.host,
            symbol: HorizontSymbols.openInNew,
            onTap: (_) => openLink(context, ref, url),
          ),
        ActionRow(
          label: l10n.eventToCalendar,
          symbol: HorizontSymbols.calendarToday,
          onTap: (origin) => ref
              .read(sharerProvider)
              .calendar(
                'termin-kalkar.ics',
                calendarFile([
                  (
                    title: event.title,
                    day: event.day,
                    lastDay: switch (event.end) {
                      final DateTime end => CalendarDate.of(end),
                      null => null,
                    },
                    start: event.isAllDay ? null : event.start,
                    end: event.isAllDay ? null : event.end,
                    place: event.place,
                    url: url,
                    alarmMinutes: null,
                  ),
                ], stamp: ref.read(clockProvider).now()),
                origin: origin,
              ),
        ),
        ActionRow(
          label: l10n.shareAction,
          symbol: HorizontSymbols.share,
          onTap: (origin) => ref
              .read(sharerProvider)
              .text(
                [event.title, when, ?event.place, ?url?.toString()].join('\n'),
                origin: origin,
              ),
        ),
        CorrectionLink(target: target, reportId: event.reportId),
      ],
    );
  }
}

/// Star outline: not in the calendar; filled: in it ("an", not decoration).
class _SaveButton extends ConsumerWidget {
  const new({required this.event});

  final TownEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = HorizontTheme.of(context).colors;
    final isSaved =
        ref.watch(savedEventsProvider).value?.contains(savedEventKey(event)) ??
        false;
    return IconButton(
      tooltip: isSaved ? l10n.eventSaved : l10n.eventSave,
      isSelected: isSaved,
      icon: Icon(HorizontSymbols.star, color: c.textMuted),
      selectedIcon: Icon(HorizontSymbols.starFill, color: c.accentText),
      onPressed: () => ref.read(savedEventsProvider.notifier).toggle(event),
    );
  }
}

/// `11:00`, `ganztägig` or, over several days, the span.
String eventTime(BuildContext context, TownEvent event) {
  final f = formatsFor(Localizations.localeOf(context).toString());
  final end = event.end;
  if (end != null && CalendarDate.of(end) != event.day) {
    return eventWhen(context, event);
  }
  return event.isAllDay
      ? AppLocalizations.of(context).eventAllDay
      : f.time(event.start);
}

/// `Sa. 28.11. · 11:00` or `Sa. 28.11. · ganztägig`.
String eventWhen(BuildContext context, TownEvent event) {
  final l10n = AppLocalizations.of(context);
  final f = formatsFor(Localizations.localeOf(context).toString());
  final day = f.shortDate(event.day);
  final end = event.end;
  final lastDay = end == null ? null : CalendarDate.of(end);
  final range = lastDay != null && lastDay != event.day
      ? '$day – ${f.shortDate(lastDay)}'
      : day;
  final time = event.isAllDay ? l10n.eventAllDay : f.time(event.start);
  return '$range$horizontMetaSeparator$time';
}

/// Opens [url] with the system and says so when it could not.
Future<void> openLink(BuildContext context, WidgetRef ref, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  final colors = HorizontTheme.of(context).colors;
  final failed = AppLocalizations.of(context).openLinkFailed;
  if (!await ref.read(linkLauncherProvider).open(url)) {
    messenger.showSnackBar(
      horizontMessageSnackBar(colors, failed, status: HorizontStatus.critical),
    );
  }
}
