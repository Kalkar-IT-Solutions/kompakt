import 'package:intl/intl.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';

/// Number and time formats of the app, in the user's locale. Pure; the
/// views call these instead of formatting inline.
final class Formats {
  new(String locale)
    : _oneDecimal = NumberFormat('0.0', locale),
      _whole = NumberFormat('0', locale),
      _time = DateFormat.Hm(locale),
      _dayTime = locale.startsWith('de')
          ? DateFormat('E d.M., HH:mm', locale)
          : (DateFormat.MMMEd(locale)..add_Hm()),
      _weekday = DateFormat.MMMMEEEEd(locale),
      _shortDate = locale.startsWith('de')
          ? DateFormat('E dd.MM.', locale)
          : DateFormat.MMMEd(locale),
      _date = DateFormat.yMMMMd(locale),
      _monthYear = DateFormat.yMMMM(locale);

  final NumberFormat _oneDecimal;
  final NumberFormat _whole;
  final DateFormat _time;
  final DateFormat _dayTime;
  final DateFormat _weekday;
  final DateFormat _shortDate;
  final DateFormat _date;
  final DateFormat _monthYear;

  /// `10,9 °C`
  String celsius(double value) => '${_oneDecimal.format(value)} °C';

  /// `9°`, for forecasts; a tenth of a degree would promise too much.
  String degrees(double value) {
    final whole = _whole.format(value);
    return '${whole == '-0' ? '0' : whole}°';
  }

  /// `15 km/h`
  String kmh(double value) => '${_whole.format(value)} km/h';

  /// `0,1 mm`
  String mm(double value) => '${_oneDecimal.format(value)} mm';

  /// `83 %`
  String percent(double value) => '${_whole.format(value)} %';

  /// `90 cm`
  String cm(double value) => '${_whole.format(value)} cm';

  /// `837,4`
  String km(double value) => _oneDecimal.format(value);

  /// `18:45`, in local time.
  String time(DateTime instant) => _time.format(instant.toLocal());

  /// `18:45` today, otherwise `Mo. 26.10., 18:45`, in local time.
  String timeRelativeTo(DateTime instant, DateTime now) {
    final local = instant.toLocal();
    final today = now.toLocal();
    final sameDay =
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
    return sameDay ? _time.format(local) : _dayTime.format(local);
  }

  /// `Di. 03.11.`
  String shortDate(CalendarDate date) => _shortDate.format(date.atLocal());

  /// `3. November 2026`
  String date(CalendarDate date) => _date.format(date.atLocal());

  /// `November 2026`
  String monthYear(CalendarDate date) => _monthYear.format(date.atLocal());

  /// `Montag, 26. Oktober`
  String weekday(DateTime instant) => _weekday.format(instant.toLocal());
}

final Map<String, Formats> _byLocale = {};

/// The formats for [locale], built once per locale.
Formats formatsFor(String locale) =>
    _byLocale.putIfAbsent(locale, () => Formats(locale));
