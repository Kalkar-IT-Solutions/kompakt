import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/holidays.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';

/// The school holidays of North Rhine-Westphalia; their names come from
/// the ARB (`schoolBreakName`) under [name].
enum SchoolBreak { herbst, weihnacht, oster, pfingst, sommer }

/// A day or span the calendar marks without being an event: a public
/// holiday or school holidays.
@immutable
sealed class CalendarMark {
  const new();

  CalendarDate get first;
  CalendarDate get last;

  /// Where the mark stands in a list that starts at [today]: a running
  /// span at the top.
  CalendarDate shownOn(CalendarDate today) =>
      first.isBefore(today) ? today : first;
}

final class HolidayMark extends CalendarMark {
  const new(this.day, this.holiday);

  final CalendarDate day;
  final NrwHoliday holiday;

  @override
  CalendarDate get first => day;

  @override
  CalendarDate get last => day;

  @override
  bool operator ==(Object other) =>
      other is HolidayMark && other.day == day && other.holiday == holiday;

  @override
  int get hashCode => Object.hash(day, holiday);
}

final class SchoolBreakMark extends CalendarMark {
  const new(this.kind, this.first, this.last);

  final SchoolBreak kind;

  @override
  final CalendarDate first;

  @override
  final CalendarDate last;

  @override
  bool operator ==(Object other) =>
      other is SchoolBreakMark &&
      other.kind == kind &&
      other.first == first &&
      other.last == last;

  @override
  int get hashCode => Object.hash(kind, first, last);
}

/// The school holidays in `assets/seed/ferien.json`; unknown kinds and
/// malformed spans are left out.
List<SchoolBreakMark> parseSchoolBreaks(Object? json) {
  if (json is! Map<String, Object?>) return const [];
  final list = json['breaks'];
  if (list is! List<Object?>) return const [];
  return [
    for (final b in list.whereType<Map<String, Object?>>())
      if ((
            SchoolBreak.values.asNameMap()[b['kind']],
            CalendarDate.tryParse(b['first']),
            CalendarDate.tryParse(b['last']),
          )
          case (final kind?, final first?, final last?)
          when !last.isBefore(first))
        SchoolBreakMark(kind, first, last),
  ];
}

/// Holidays and school holidays from [today] up to and including [until],
/// earliest first. Pure.
List<CalendarMark> marksBetween(
  CalendarDate today,
  CalendarDate until,
  List<SchoolBreakMark> breaks,
) {
  final marks = <CalendarMark>[
    for (var year = today.year; year <= until.year; year++)
      for (final MapEntry(key: day, value: holiday) in nrwHolidayDates(
        year,
      ).entries)
        if (!day.isBefore(today) && !until.isBefore(day))
          HolidayMark(day, holiday),
    for (final b in breaks)
      if (!b.last.isBefore(today) && !until.isBefore(b.first)) b,
  ];
  return marks..sort((a, b) => a.shownOn(today).compareTo(b.shownOn(today)));
}

/// The school holidays from the seed; empty when it cannot be read.
final schoolBreaksProvider = FutureProvider<List<SchoolBreakMark>>((ref) async {
  final bundle = ref.watch(assetBundleProvider);
  return switch (await loadSeedJson(bundle, 'assets/seed/ferien.json')) {
    Ok(:final value) => parseSchoolBreaks(value),
    Err() => const [],
  };
});
