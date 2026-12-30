import 'package:flutter/foundation.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/opening_hours.dart';

/// A term and its value (`TELEFON` / `02824 13-0`), optionally a link.
@immutable
class Fact {
  const new({
    required this.term,
    required this.value,
    this.termEn,
    this.valueEn,
    this.link,
  });

  final String term;
  final String value;

  /// English, when the seed has it; addresses and names have none.
  final String? termEn;
  final String? valueEn;

  String termIn(String languageCode) => _pick(languageCode, term, termEn);

  String valueIn(String languageCode) => _pick(languageCode, value, valueEn);

  /// `tel:`, `mailto:` or `https:`.
  final Uri? link;

  @override
  bool operator ==(Object other) =>
      other is Fact &&
      other.term == term &&
      other.value == value &&
      other.termEn == termEn &&
      other.valueEn == valueEn &&
      other.link == link;

  @override
  int get hashCode => Object.hash(term, value, termEn, valueEn, link);
}

/// A place or service with its facts: Rathaus, Touristik-Info, a ferry.
@immutable
class InfoSection {
  const new({
    required this.title,
    required this.facts,
    this.titleEn,
    this.hours,
    this.isPinned = false,
  });

  final String title;
  final String? titleEn;

  String titleIn(String languageCode) => _pick(languageCode, title, titleEn);

  final List<Fact> facts;

  /// When the place is open, for the "open now" line; null for places
  /// whose hours depend on more than the calendar (the ferries).
  final OpeningHours? hours;

  /// Whether it stands at the top of the page, above the Ortsteil: the
  /// emergency numbers.
  final bool isPinned;

  @override
  bool operator ==(Object other) =>
      other is InfoSection &&
      other.title == title &&
      other.titleEn == titleEn &&
      listEquals(other.facts, facts) &&
      other.hours == hours &&
      other.isPinned == isPinned;

  @override
  int get hashCode =>
      Object.hash(title, titleEn, Object.hashAll(facts), hours, isPinned);
}

/// A titled link: an issue of the gazette or a page of the town.
@immutable
class InfoLink {
  const new({required this.title, required this.url, this.titleEn, this.date});

  final String title;
  final String? titleEn;

  String titleIn(String languageCode) => _pick(languageCode, title, titleEn);

  final Uri url;
  final CalendarDate? date;

  @override
  bool operator ==(Object other) =>
      other is InfoLink &&
      other.title == title &&
      other.titleEn == titleEn &&
      other.url == url &&
      other.date == date;

  @override
  int get hashCode => Object.hash(title, titleEn, url, date);
}

/// What the info page knows, as of [asOf].
@immutable
class TownInfo {
  const new({
    required this.asOf,
    required this.sections,
    required this.gazette,
    required this.links,
    this.gazettePage,
  });

  final CalendarDate asOf;
  final List<InfoSection> sections;

  /// Issues of the Amtsblatt, newest first.
  final List<InfoLink> gazette;

  /// The page that lists all issues.
  final Uri? gazettePage;
  final List<InfoLink> links;
}

/// [de], or [en] when it exists and English is asked for.
String _pick(String languageCode, String de, String? en) =>
    languageCode == 'en' && en != null ? en : de;
