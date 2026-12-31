// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there;
// what belongs to one app is its FeedbackSetup.
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'feedback_device.dart';

import 'feedback_setup.dart';

enum FeedbackKind { bug, wish, question }

enum FeedbackStatus {
  open,
  reopened,
  planned,
  progress,
  done,
  declined,
  duplicate,
  closed;

  bool get ended => const [done, declined, duplicate, closed].contains(this);
}

/// A picture or video as the server hands it out.
class FeedbackAttachment {
  FeedbackAttachment(Map<String, dynamic> j) : type = j['type'] as String, url = Uri.parse(j['url'] as String);
  final String type;
  final Uri url;
  bool get isVideo => type.startsWith('video');
  bool get isDiagnosis => type == FeedbackFile.diagnosis;
}

/// A message, or a new state or version ([kind] is set then).
class FeedbackEntry {
  FeedbackEntry(Map<String, dynamic> j)
    : id = j['id'] as String,
      team = j['team'] as bool,
      text = j['text'] as String? ?? '',
      kind = j['kind'] as String?,
      detail = j['detail'] as String?,
      created = DateTime.parse(j['created'] as String),
      files = _files(j['files']);
  final String id;
  final bool team;
  final String text;
  final String? kind;
  final String? detail;
  final DateTime created;
  final List<FeedbackAttachment> files;
}

List<FeedbackAttachment> _files(Object? list) => [
  for (final f in list as List? ?? const []) FeedbackAttachment(f as Map<String, dynamic>),
];

class FeedbackReport {
  FeedbackReport(Map<String, dynamic> j)
    : id = j['id'] as String,
      kind = FeedbackKind.values.asNameMap()[j['kind']] ?? FeedbackKind.bug,
      text = j['text'] as String,
      // A state only a newer version knows shows as open.
      status = FeedbackStatus.values.asNameMap()[j['status']] ?? FeedbackStatus.open,
      created = DateTime.parse(j['created'] as String),
      files = _files(j['files']),
      history = [
        for (final list in [j['messages'], j['events']])
          for (final e in list as List? ?? const []) FeedbackEntry(e as Map<String, dynamic>),
      ]..sort((a, b) => a.created.compareTo(b.created));

  final String id;
  final FeedbackKind kind;
  final String text;
  final FeedbackStatus status;
  final DateTime created;
  final List<FeedbackAttachment> files;
  final List<FeedbackEntry> history;

  /// Counts what came from the team.
  int get news => history.where((e) => e.team).length;
  DateTime get changed => history.isEmpty ? created : history.last.created;

  /// The last version that has it, the one in the store first. After reopening only what came later counts.
  FeedbackEntry? get shipped {
    final since = history.sublist(history.lastIndexWhere((e) => e.kind == 'reopened') + 1);
    return since.where((e) => e.kind == 'store').lastOrNull ?? since.where((e) => e.kind == 'testflight').lastOrNull;
  }

  /// The version as the state, for an open report as well: it is done only with the store. Once work went on after
  /// that version, the state counts again.
  FeedbackEntry? get current {
    final s = shipped;
    if (s == null || status.ended && status != FeedbackStatus.done) return null;
    final states = FeedbackStatus.values.asNameMap();
    final since = history.sublist(history.indexOf(s) + 1);
    return status == FeedbackStatus.done || !since.any((e) => states.containsKey(e.kind)) ? s : null;
  }
}

/// A picture or video ready to go: small, and without the place it was taken.
class FeedbackFile {
  FeedbackFile(this.bytes, this.type);
  final Uint8List bytes;
  static const diagnosis = 'application/json';
  static const maxDiagnosis = 5 * 1024 * 1024;
  final String type;
  bool get isVideo => type.startsWith('video');
  bool get isDiagnosis => type == FeedbackFile.diagnosis;
  bool get isPicture => !isVideo && !isDiagnosis;

  static const maxBytes = 50 * 1024 * 1024;

  /// Pictures are drawn again, videos lose their metadata. Throws [FormatException] for anything else.
  static Future<FeedbackFile> prepare(Uint8List data) async {
    final brand = data.length > 12 && ascii.decode(data.sublist(4, 8), allowInvalid: true) == 'ftyp'
        ? ascii.decode(data.sublist(8, 12), allowInvalid: true)
        : null;
    if (brand != null && !const ['heic', 'heix', 'hevc', 'mif1', 'msf1', 'avif'].contains(brand)) {
      return FeedbackFile(stripVideo(data), brand == 'qt  ' ? 'video/quicktime' : 'video/mp4');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(data);
    final ui.Codec codec;
    try {
      // Not ImageDescriptor: in a browser it does not know the size.
      codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          final scale = min(1.0, 1800 / max(width, height));
          return ui.TargetImageSize(width: max(1, (width * scale).round()), height: max(1, (height * scale).round()));
        },
      );
    } on Object {
      throw const FormatException('no picture');
    }
    final image = (await codec.getNextFrame()).image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    codec.dispose();
    return FeedbackFile(png!.buffer.asUint8List(), 'image/png');
  }

  /// The same picture with black boxes, given as shares of its size. Nothing is left below them.
  Future<FeedbackFile> redact(List<ui.Rect> boxes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final w = image.width.toDouble(), h = image.height.toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)..drawImage(image, ui.Offset.zero, ui.Paint());
    for (final b in boxes) {
      canvas.drawRect(
        ui.Rect.fromLTRB(b.left * w, b.top * h, b.right * w, b.bottom * h),
        ui.Paint()..color = const ui.Color(0xFF000000),
      );
    }
    final out = await recorder.endRecording().toImage(image.width, image.height);
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    return FeedbackFile(png!.buffer.asUint8List(), 'image/png');
  }
}

/// Blanks what a video says about itself: place, camera, date. Sizes stay, so nothing has to move.
Uint8List stripVideo(Uint8List data) {
  final out = Uint8List.fromList(data);
  final view = ByteData.sublistView(out);

  Iterable<(int start, int body, int end, String type)> boxes(int from, int to) sync* {
    for (var at = from; at + 8 <= to;) {
      var size = view.getUint32(at), body = at + 8;
      if (size == 1 && at + 16 <= to) {
        // No getUint64: it does not exist on the web.
        size = view.getUint32(at + 8) * 0x100000000 + view.getUint32(at + 12);
        body = at + 16;
      }
      if (size == 0) size = to - at;
      if (size < body - at || at + size > to) throw const FormatException('broken video');
      yield (at, body, at + size, latin1.decode(out.sublist(at + 4, at + 8)));
      at += size;
    }
  }

  void blank(int start, int body, int end) {
    out.setRange(start + 4, start + 8, ascii.encode('free'));
    out.fillRange(body, end, 0);
  }

  bool isMetaTrack(int body, int end) => boxes(body, end)
      .where((b) => b.$4 == 'mdia')
      .expand((m) => boxes(m.$2, m.$3))
      .any((b) => b.$4 == 'hdlr' && b.$3 - b.$2 >= 12 && latin1.decode(out.sublist(b.$2 + 8, b.$2 + 12)) == 'meta');

  const about = ['udta', 'meta', 'uuid'];
  var movie = false;
  for (final (start, body, end, type) in boxes(0, out.length).toList()) {
    if (about.contains(type)) blank(start, body, end);
    if (type != 'moov') continue;
    movie = true;
    for (final (s, b, e, t) in boxes(body, end).toList()) {
      if (about.contains(t) || (t == 'trak' && isMetaTrack(b, e))) {
        blank(s, b, e);
      } else if (t == 'trak') {
        for (final (s, b, e, t) in boxes(b, e).toList()) {
          if (about.contains(t)) blank(s, b, e);
        }
      }
    }
  }
  if (!movie) throw const FormatException('no video');
  return out;
}

class FeedbackException implements Exception {
  FeedbackException([this.status = 0]);
  final int status;

  /// Trying the very same again cannot help.
  bool get isFinal => status >= 400 && status < 500 && status != 408 && status != 429;
}

/// What the module keeps on the device. On Linux and Windows both interfaces of shared_preferences write one file, each
/// from its own copy, and undo what the other one saved: there it takes the one the rest of the app uses.
class FeedbackStore {
  static bool get _shared =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.linux || defaultTargetPlatform == TargetPlatform.windows);
  late final _own = SharedPreferencesAsync();

  Future<String?> getString(String key) async =>
      _shared ? (await SharedPreferences.getInstance()).getString(key) : await _own.getString(key);

  Future<void> setString(String key, String value) async {
    if (_shared) {
      await (await SharedPreferences.getInstance()).setString(key, value);
    } else {
      await _own.setString(key, value);
    }
  }
}

/// The reports of this installation. A random key opens them, no account and no address.
class FeedbackReports extends ChangeNotifier {
  FeedbackReports({http.Client? client}) : _http = client ?? http.Client();
  static FeedbackReports instance = FeedbackReports();

  static const maxFiles = 5;
  static const _server = String.fromEnvironment(
    'FEEDBACK_SERVER',
    defaultValue: 'https://erruhlqtrnuxgguvbein.supabase.co/functions/v1/feedback',
  );
  final http.Client _http;
  final _store = FeedbackStore();

  /// Pictures come from the photo library: not on a television or a watch, and in a browser only where the app says so.
  static bool get supported => feedbackSetup.supported && (!kIsWeb || feedbackSetup.web);

  List<FeedbackReport> reports = [];
  Map<String, int> _seen = {};
  bool _read = false;
  DateTime? _asked;
  ({String what, String path, List<(Uri, FeedbackFile)> uploads})? _unfinished;

  bool isNew(FeedbackReport r) => r.news > (_seen[r.id] ?? 0);
  bool get hasNews => reports.any(isNew);

  Future<void> markSeen(FeedbackReport r) async {
    if (!isNew(r)) return;
    _seen[r.id] = r.news;
    notifyListeners();
    await _store.setString('feedbackSeen', jsonEncode(_seen));
  }

  /// For an app that stays open: asks again, but not all the time.
  Future<void> look() async {
    if (_asked case final last? when DateTime.now().difference(last).inMinutes.abs() < 5) return;
    await refresh();
  }

  /// Whoever never sent anything never asks the server.
  Future<bool> refresh() async {
    _asked = DateTime.now();
    try {
      if (!supported || await _key(create: false) == null) return false;
      if (!_read) {
        final seen = await _store.getString('feedbackSeen');
        if (seen != null) _seen = (jsonDecode(seen) as Map<String, dynamic>).cast<String, int>();
        _read = true;
      }
      final a = await _call('GET', 'reports?app=${feedbackSetup.app}');
      reports = [for (final r in a['reports'] as List) FeedbackReport(r as Map<String, dynamic>)];
      notifyListeners();
      return true;
    } on Object {
      return false;
    }
  }

  /// The id of the new report.
  Future<String> send(FeedbackKind kind, String text, List<FeedbackFile> files) async {
    final body = {'app': feedbackSetup.app, 'kind': kind.name, 'text': text, 'meta': meta};
    final path = await _deliver('reports', body, files);
    await refresh();
    return path.substring('reports/'.length);
  }

  Future<void> reply(FeedbackReport r, String text, List<FeedbackFile> files) async {
    await _deliver('reports/${r.id}/messages', {'text': text}, files);
    await refresh();
  }

  Future<void> setOpen(FeedbackReport r, bool open) async {
    await _call('POST', 'reports/${r.id}/state', {'open': open});
    await refresh();
  }

  /// Erases the report with everything about it, here and on the server.
  Future<void> erase(FeedbackReport r) async {
    await _call('DELETE', 'reports/${r.id}');
    reports = [...reports.where((x) => x.id != r.id)];
    _seen.remove(r.id);
    notifyListeners();
    await _store.setString('feedbackSeen', jsonEncode(_seen));
  }

  /// If an upload breaks off, trying again with the same content goes on there instead of reporting twice.
  Future<String> _deliver(String collection, Map<String, Object?> body, List<FeedbackFile> files) async {
    final what = '$collection ${body['kind']} ${body['text']} ${files.map(identityHashCode).join(' ')}';
    if (_unfinished?.what != what) {
      final a = await _call('POST', collection, {
        ...body,
        'files': [
          for (final f in files) {'type': f.type, 'size': f.bytes.length},
        ],
      });
      final urls = (a['uploads'] as List).cast<String>();
      _unfinished = (
        what: what,
        path: '$collection/${a['id']}',
        uploads: [for (var i = 0; i < files.length; i++) (Uri.parse(urls[i]), files[i])],
      );
    }
    final job = _unfinished!;
    try {
      while (job.uploads.isNotEmpty) {
        final (url, file) = job.uploads.first;
        final r = await _http
            .put(url, headers: {'content-type': file.type}, body: file.bytes)
            .timeout(const Duration(minutes: 5));
        if (r.statusCode != 200 && !_isThere(r)) throw FeedbackException(r.statusCode);
        job.uploads.removeAt(0);
      }
      if (files.isNotEmpty) await _call('POST', '${job.path}/ready', const {});
    } on FeedbackException catch (e) {
      // Its addresses are no longer good: the next try starts afresh, and what arrived by half goes.
      if (e.isFinal) {
        _unfinished = null;
        await _call('DELETE', job.path).then((_) {}, onError: (_) {});
      }
      rethrow;
    }
    _unfinished = null;
    return job.path;
  }

  /// The file arrived before, only the answer got lost. The storage says so as 409, or as 400 with 409 inside.
  static bool _isThere(http.Response r) =>
      r.statusCode == 409 || (r.statusCode == 400 && RegExp(r'"statusCode":\s*"?409').hasMatch(r.body));

  /// What goes along; the form says the same.
  static Map<String, String> get meta => {
    'version': feedbackSetup.version,
    'device': feedbackSetup.device?.call() ?? FeedbackDevice.model,
    'system': FeedbackDevice.system,
    'language': feedbackSetup.german() ? 'de' : 'en',
  };

  Future<Map<String, dynamic>> _call(String method, String path, [Map<String, Object?>? body]) async {
    final r = http.Request(method, Uri.parse('$_server/$path'))
      ..headers['x-feedback-key'] = (await _key(create: true))!;
    if (body != null) {
      r.headers['content-type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    final a = await http.Response.fromStream(await _http.send(r).timeout(const Duration(seconds: 30)));
    if (a.statusCode < 200 || a.statusCode > 299) throw FeedbackException(a.statusCode);
    return jsonDecode(utf8.decode(a.bodyBytes)) as Map<String, dynamic>;
  }

  /// Opens nothing but the reports of this installation; the server keeps only its hash.
  Future<String?> _key({required bool create}) async {
    var key = await _store.getString('feedbackKey');
    if (key == null && create) {
      final random = Random.secure();
      key = [for (var i = 0; i < 32; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
      await _store.setString('feedbackKey', key);
    }
    return key;
  }

  /// Is [version] newer than the one running here?
  static bool isMissing(String version) {
    List<int> parts(String v) => [
      for (final p in v.split(RegExp('[ (+-]')).first.split('.')) int.tryParse(p) ?? 0,
      ...[0, 0, 0],
    ];
    final need = parts(version), have = parts(feedbackSetup.version);
    for (var i = 0; i < 3; i++) {
      if (need[i] != have[i]) return need[i] > have[i];
    }
    int? build(String v) => int.tryParse(RegExp(r'\((\d+)\)').firstMatch(v)?[1] ?? '');
    final wanted = build(version), own = build(feedbackSetup.version);
    return wanted != null && own != null && wanted > own;
  }
}
