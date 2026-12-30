import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';

/// Road works or a closure in or near Kalkar.
@immutable
class RoadWork {
  const new({
    required this.road,
    required this.title,
    required this.distanceKm,
    this.direction,
    this.isClosure = false,
    this.isPlanned = false,
    this.start,
    this.end,
    this.details,
    this.url,
    this.reportId,
    this.ortsteile = const [],
    this.line = const [],
  });

  /// `A3`, `K12` or `Kalkar` for a town road.
  final String road;
  final String title;
  final String? direction;
  final bool isClosure;

  /// Announced, not begun.
  final bool isPlanned;
  final CalendarDate? start;
  final CalendarDate? end;

  /// Length, speed and width limits or the detour, as the source says.
  final String? details;
  final int distanceKm;
  final Uri? url;

  /// The id of the report it came from; null when a source has it.
  final String? reportId;

  /// Reported by users and confirmed by others.
  bool get isReported => reportId != null;

  /// The Ortsteile it is in; empty for works outside Kalkar.
  final List<String> ortsteile;

  /// The stretch it covers, when the source gives one (Straßen.NRW).
  final List<({double lat, double lon})> line;

  /// Whether it is in Kalkar itself, not on a motorway around.
  bool get isInTown => ortsteile.isNotEmpty || distanceKm == 0;

  @override
  bool operator ==(Object other) =>
      other is RoadWork &&
      other.road == road &&
      other.title == title &&
      other.direction == direction &&
      other.isClosure == isClosure &&
      other.isPlanned == isPlanned &&
      other.start == start &&
      other.end == end &&
      other.details == details &&
      other.distanceKm == distanceKm &&
      other.url == url &&
      other.reportId == reportId &&
      listEquals(other.ortsteile, ortsteile) &&
      listEquals(other.line, line);

  @override
  int get hashCode => Object.hash(
    road,
    title,
    direction,
    isClosure,
    isPlanned,
    start,
    end,
    details,
    distanceKm,
    url,
    reportId,
    Object.hashAll(ortsteile),
    Object.hashAll(line),
  );
}

/// The works nearest first, and the Kreis's news about roads in Kalkar.
@immutable
class RoadReport {
  const new({required this.works, required this.news});

  final List<RoadWork> works;
  final List<InfoLink> news;

  @override
  bool operator ==(Object other) =>
      other is RoadReport &&
      listEquals(other.works, works) &&
      listEquals(other.news, news);

  @override
  int get hashCode => Object.hash(Object.hashAll(works), Object.hashAll(news));
}

CalendarDate? _day(Object? v) => v is String && v.length >= 10
    ? CalendarDate.tryParse(v.substring(0, 10))
    : null;

/// Reads the backend's `/roads.json`; null when it is not one.
RoadReport? parseRoadReport(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final works = json['works'];
  if (works is! List<Object?>) return null;
  final news = json['news'];
  String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
  return RoadReport(
    works: List.unmodifiable([
      for (final w in works.whereType<Map<String, Object?>>())
        if ((w['road'], w['title'], w['distanceKm']) case (
          final String road,
          final String title,
          final num km,
        ))
          RoadWork(
            road: road,
            title: title,
            distanceKm: km.round(),
            direction: text(w['direction']),
            isClosure: w['kind'] == 'closure' || w['blocked'] == true,
            isPlanned: w['planned'] == true,
            start: _day(w['start']),
            end: _day(w['end']),
            details: text(w['details']),
            url: switch (text(w['url'])) {
              final String u => Uri.tryParse(u),
              null => null,
            },
            ortsteile: switch (w['ortsteile']) {
              final List<Object?> ids => List.unmodifiable(
                ids.whereType<String>(),
              ),
              _ => const [],
            },
            line: List.unmodifiable([
              if (w['line'] case final List<Object?> points)
                for (final p in points)
                  if (p case [final num lat, final num lon])
                    (lat: lat.toDouble(), lon: lon.toDouble()),
            ]),
          ),
    ]),
    news: List.unmodifiable([
      if (news is List<Object?>)
        for (final n in news.whereType<Map<String, Object?>>())
          if ((n['title'], text(n['url'])) case (
            final String title,
            final String url,
          ))
            InfoLink(title: title, url: Uri.parse(url), date: _day(n['date'])),
    ]),
  );
}

abstract interface class RoadsRepository {
  Future<Result<RoadReport, FetchFailure>> current();
}

/// Autobahn GmbH, the Kreis's news and the closures kept in the backend.
final class ApiRoadsRepository implements RoadsRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<RoadReport, FetchFailure>> current() async =>
      switch (await fetchJson(_client, kalkarApi('/roads.json'))) {
        Ok(:final value) => switch (parseRoadReport(value)) {
          final RoadReport report => Ok(report),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

final roadsRepositoryProvider = Provider<RoadsRepository>(
  (ref) => ApiRoadsRepository(ref.watch(httpClientProvider)),
);

class RoadsNotifier extends ReadingNotifier<RoadReport> {
  @override
  Future<Result<RoadReport, FetchFailure>> fetch() =>
      ref.read(roadsRepositoryProvider).current();
}

final roadsProvider = AsyncNotifierProvider<RoadsNotifier, Reading<RoadReport>>(
  RoadsNotifier.new,
);
