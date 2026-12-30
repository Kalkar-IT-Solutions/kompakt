import 'package:kalkar_kompakt/core/calendar_date.dart';

/// One entry of a calendar file. Without `start` it lasts whole days, from
/// `day` to `lastDay` (that day alone when null).
typedef CalendarFileEntry = ({
  String title,
  CalendarDate day,
  CalendarDate? lastDay,
  DateTime? start,
  DateTime? end,
  String? place,
  Uri? url,

  /// Minutes before the start (or midnight) at which it reminds; null for
  /// no reminder.
  int? alarmMinutes,
});

/// An iCalendar file (RFC 5545) for [entries]. [stamp] is when it was made.
/// Times are the wall clock of Kalkar; "floating" times keep them as they
/// are on every device. Pure.
String calendarFile(
  List<CalendarFileEntry> entries, {
  required DateTime stamp,
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  String date(CalendarDate d) => '${d.year}${two(d.month)}${two(d.day)}';
  String time(DateTime t) =>
      '${t.year}${two(t.month)}${two(t.day)}T${two(t.hour)}${two(t.minute)}00';
  // The same entry keeps its UID in a later file, so importing again
  // updates it. Only twins within one file get a number.
  final seen = <String, int>{};
  String uid(CalendarFileEntry e) {
    final id = '${date(e.day)}-${_hash(e.title)}';
    final n = seen.update(id, (n) => n + 1, ifAbsent: () => 0);
    return '$id${n == 0 ? '' : '-$n'}@kalkar-it.de';
  }

  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Kalkar IT Solutions//Kalkar Kompakt//DE',
    'CALSCALE:GREGORIAN',
    for (final e in entries) ...[
      'BEGIN:VEVENT',
      'UID:${uid(e)}',
      'DTSTAMP:${time(stamp.toUtc())}Z',
      if (e.start case final DateTime start) ...[
        'DTSTART:${time(start)}',
        'DTEND:${time(e.end ?? start.add(const Duration(hours: 1)))}',
      ] else ...[
        'DTSTART;VALUE=DATE:${date(e.day)}',
        'DTEND;VALUE=DATE:${date((e.lastDay ?? e.day).addDays(1))}',
        'TRANSP:TRANSPARENT',
      ],
      'SUMMARY:${_escape(e.title)}',
      if (e.place case final String place) 'LOCATION:${_escape(place)}',
      if (e.url case final Uri url) 'URL:$url',
      if (e.alarmMinutes case final int minutes) ...[
        'BEGIN:VALARM',
        'ACTION:DISPLAY',
        'DESCRIPTION:${_escape(e.title)}',
        'TRIGGER:-PT${minutes}M',
        'END:VALARM',
      ],
      'END:VEVENT',
    ],
    'END:VCALENDAR',
  ];
  return '${lines.map(_fold).join('\r\n')}\r\n';
}

String _escape(String text) => text
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll('\n', r'\n');

/// Lines over 75 bytes go on in the next one after a space. Counted in
/// characters with room for umlauts, so none is cut in two.
String _fold(String line) {
  const limit = 60;
  final runes = line.runes.toList();
  if (runes.length <= limit) return line;
  return [
    for (var i = 0; i < runes.length; i += limit)
      String.fromCharCodes(runes.skip(i).take(limit)),
  ].join('\r\n ');
}

String _hash(String text) {
  var h = 7;
  for (final unit in text.codeUnits) {
    h = (h * 31 + unit) & 0x3fffffff;
  }
  return h.toRadixString(36);
}
