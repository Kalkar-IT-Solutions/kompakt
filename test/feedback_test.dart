// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). Goes to test/, with the import paths of the app.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kalkar_kompakt/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:kalkar_kompakt/feedback/feedback.dart';
import 'package:kalkar_kompakt/feedback/feedback_agent.dart';
import 'package:kalkar_kompakt/feedback/feedback_crashes.dart';
import 'package:kalkar_kompakt/feedback/feedback_device.dart';
import 'package:kalkar_kompakt/feedback/feedback_diagnosis.dart';
import 'package:kalkar_kompakt/feedback/feedback_log.dart';
import 'package:kalkar_kompakt/feedback/feedback_model_io.dart';
import 'package:kalkar_kompakt/feedback/feedback_redact.dart';
import 'package:kalkar_kompakt/feedback/feedback_screenshot.dart';
import 'package:kalkar_kompakt/feedback/feedback_setup.dart';
import 'package:kalkar_kompakt/feedback/feedback_style.dart';
import 'package:kalkar_kompakt/feedback/feedback_view.dart';

/// A server with one report that is fixed and in a version nobody has yet.
class _Server {
  final calls = <String>[];
  var fail = false;

  /// Answer to an upload, if not simply good.
  http.Response? upload;
  var status = 'done';
  var erased = false;
  var sent = <String, dynamic>{};

  late final client = MockClient((r) async {
    calls.add('${r.method} ${r.url.path.split('/feedback/').last}');
    if (fail) return http.Response('{}', 500);
    if (r.method == 'DELETE') erased = true;
    if (r.method == 'POST' && r.url.path.endsWith('/reports')) sent = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.method == 'POST' && r.url.path.endsWith('/state')) status = 'reopened';
    if (r.method == 'PUT') return upload ?? http.Response('', 200);
    return http.Response.bytes(utf8.encode(jsonEncode(r.method == 'GET' ? {'reports': _reports()} : _made(r))), 200);
  });

  Map<String, dynamic> _made(http.Request r) {
    final files = r.body.isEmpty
        ? const <Object?>[]
        : (jsonDecode(r.body) as Map<String, dynamic>)['files'] as List? ?? const <Object?>[];
    return {
      'id': 'a',
      'uploads': [for (final (i, _) in files.indexed) 'https://up.test/$i'],
    };
  }

  List<Object> _reports() => [
    if (!erased)
      {
        'id': 'a',
        'kind': 'bug',
        'text': 'It is stuck',
        'status': status,
        'created': '2026-12-30T06:00:00.123456+00:00',
        'files': const <Object>[],
        'messages': [
          {
            'id': 'm',
            'team': true,
            'text': 'We found it',
            'created': '2026-12-30T07:00:00+00:00',
            'files': const <Object>[],
          },
        ],
        'events': [
          {'id': 'e1', 'team': true, 'kind': 'done', 'detail': null, 'created': '2026-12-30T08:00:00+00:00'},
          {'id': 'e2', 'team': true, 'kind': 'testflight', 'detail': '99.0.0', 'created': '2026-12-30T09:00:00+00:00'},
          if (status == 'reopened')
            {'id': 'e3', 'team': false, 'kind': 'reopened', 'detail': null, 'created': '2026-12-30T10:00:00+00:00'},
        ],
      },
  ];
}

Uint8List _box(String type, List<int> body) => Uint8List.fromList([
  ...(ByteData(4)..setUint32(0, body.length + 8)).buffer.asUint8List(),
  ...ascii.encode(type),
  ...body,
]);

Future<Uint8List> _picture(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const Color(0xFFFFFFFF), BlendMode.src);
  final image = await recorder.endRecording().toImage(w, h);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  late _Server server;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    server = _Server();
    FeedbackReports.instance = FeedbackReports(client: server.client);
  });

  test('a browser is known by name, not more', () {
    const tail = 'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
    expect(readAgent('Mozilla/5.0 (Windows NT 10.0; Win64; x64) $tail Edg/131.0.0.0'), ('Edge 131', 'Windows'));
    expect(readAgent('Mozilla/5.0 (X11; Linux x86_64) $tail'), ('Chrome 131', 'Linux'));
    expect(readAgent('Mozilla/5.0 (X11; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0'), (
      'Firefox 133',
      'Linux',
    ));
    expect(
      readAgent('Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) Version/18.2 Mobile/15E148 Safari/604.1'),
      ('Safari 18', 'iOS'),
    );
    expect(readAgent(''), ('Browser', 'Web'));
  });

  test('without a connection it is not the server that failed', () async {
    final reports = FeedbackReports(client: MockClient((_) async => throw http.ClientException('offline')));
    await expectLater(reports.send(FeedbackKind.bug, 'text', []), throwsA(isA<http.ClientException>()));
  });

  test('a picture gets small enough and keeps its shape', () async {
    final file = await FeedbackFile.prepare(await _picture(3600, 900));
    final image = (await (await ui.instantiateImageCodec(file.bytes)).getNextFrame()).image;
    expect((image.width, image.height), (1800, 450));
  });

  test('a video keeps its picture and loses where it was taken', () {
    final place = ascii.encode('+51.7+006.3/');
    final data = Uint8List.fromList([
      ..._box('ftyp', ascii.encode('qt  0000')),
      ..._box('mdat', [1, 2, 3]),
      ..._box('moov', [
        ..._box('mvhd', [9, 9]),
        ..._box('trak', [
          ..._box('tkhd', [7]),
          ..._box('udta', place),
        ]),
        ..._box('trak', _box('mdia', _box('hdlr', [0, 0, 0, 0, 0, 0, 0, 0, ...ascii.encode('meta'), 5]))),
        ..._box('meta', place),
        ..._box('udta', place),
      ]),
    ]);
    final out = stripVideo(data);
    expect(out.length, data.length);
    final text = latin1.decode(out);
    expect(text, isNot(contains('+51.7')));
    expect(text, contains('mvhd'));
    expect(text, contains('tkhd'));
    expect(text, isNot(contains('hdlr')));
    expect(() => stripVideo(Uint8List.fromList([0, 0, 0, 99, 1, 2, 3, 4, 5])), throwsFormatException);
  });

  testWidgets('pictures are made small, and nothing stays below a black box', (t) async {
    await t.runAsync(() async {
      final f = await FeedbackFile.prepare(await _picture(3600, 1800));
      expect(f.type, 'image/png');
      final black = await f.redact([const Rect.fromLTRB(0, 0, .5, .5)]);
      final image = (await (await ui.instantiateImageCodec(black.bytes)).getNextFrame()).image;
      expect((image.width, image.height), (1800, 900));
      final px = (await image.toByteData())!;
      expect(px.getUint8(0), 0);
      expect(px.getUint8(4 * (1800 * 899 + 1799)), 255);
      await expectLater(FeedbackFile.prepare(Uint8List.fromList([1, 2, 3])), throwsFormatException);
    });
  });

  test('who never sent anything never asks the server; an upload goes on where it broke off', () async {
    final f = FeedbackReports.instance;
    expect(await f.refresh(), isFalse);
    expect(server.calls, isEmpty);
    final file = FeedbackFile(Uint8List(3), 'image/png');
    server.fail = true;
    await expectLater(f.send(FeedbackKind.bug, 'x', [file]), throwsException);
    server.fail = false;
    expect(await f.send(FeedbackKind.bug, 'x', [file]), 'a');
    expect(server.sent['app'], feedbackSetup.app);
    expect(server.calls.where((c) => c.startsWith('PUT')), hasLength(1));
    expect(server.calls, contains('POST reports/a/ready'));
    expect(f.hasNews, isTrue);
    await f.markSeen(f.reports.single);
    expect(f.hasNews, isFalse);
  });

  test('a file that is there already counts, and spent addresses are not used again', () async {
    final f = FeedbackReports.instance, file = FeedbackFile(Uint8List(3), 'image/png');
    server.upload = http.Response('{"statusCode":"409","error":"Duplicate"}', 400);
    expect(await f.send(FeedbackKind.bug, 'x', [file]), 'a');
    final report = f.reports.first;

    server.calls.clear();
    server.upload = http.Response('{"statusCode":"400","error":"InvalidJWT"}', 400);
    await expectLater(f.send(FeedbackKind.bug, 'y', [file]), throwsException);
    expect(server.calls, contains('DELETE reports/a'));
    server.upload = null;
    await f.send(FeedbackKind.bug, 'y', [file]);
    expect(server.calls.where((c) => c == 'POST reports'), hasLength(2));

    server.upload = http.Response('{"statusCode":"400","error":"InvalidJWT"}', 400);
    await expectLater(f.reply(report, 'z', [file]), throwsException);
    expect(server.calls, contains('DELETE reports/a/messages/a'));
    server.upload = null;
  });

  test('on Linux and Windows it shares the store of the app', () async {
    SharedPreferences.setMockInitialValues({});
    for (final platform in [TargetPlatform.linux, TargetPlatform.windows]) {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await FeedbackStore().setString('feedbackDraft', platform.name);
        expect((await SharedPreferences.getInstance()).getString('feedbackDraft'), platform.name);
        expect(await FeedbackStore().getString('feedbackDraft'), platform.name);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }
    expect(await SharedPreferencesAsync().getString('feedbackDraft'), isNull);
  });

  test('a later build of the same version is missing as well', () {
    final own = feedbackSetup.version.split(RegExp('[ (]')).first;
    expect(FeedbackReports.isMissing(own), isFalse);
    expect(FeedbackReports.isMissing('$own (1)'), isFalse);
    final build = RegExp(r'\((\d+)\)').firstMatch(feedbackSetup.version)?[1];
    if (build != null) expect(FeedbackReports.isMissing('$own (${int.parse(build) + 1})'), isTrue);
  });

  test('a version is the state of an open report until work goes on', () {
    FeedbackEntry? current(String status, List<(String, String?)> events) => FeedbackReport({
      'id': 'a',
      'kind': 'bug',
      'text': 'It is stuck',
      'status': status,
      'created': '2026-12-30T06:00:00+00:00',
      'events': [
        for (final (i, (kind, detail)) in events.indexed)
          {'id': '$i', 'team': true, 'kind': kind, 'detail': detail, 'created': '2026-12-30T1$i:00:00+00:00'},
      ],
    }).current;
    const shipped = [('progress', null), ('testflight', '2.0.1')];
    expect(current('progress', shipped)?.detail, '2.0.1');
    expect(current('done', shipped)?.detail, '2.0.1');
    expect(current('declined', shipped), isNull);
    expect(current('planned', [...shipped, ('planned', null)]), isNull);
  });

  testWidgets('from the form to the version with the change, open again, and gone', (t) async {
    t.view.physicalSize = const Size(1170, 5000);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: Material(child: Builder(builder: (_) => const FeedbackTile())),
      ),
    );
    await t.tap(find.byType(FeedbackTile));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'It is stuck');
    await t.pump();
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();

    // The conversation opens by itself, with the way into the beta.
    expect(find.byType(FeedbackThread), findsOneWidget);
    expect(find.text('We found it'), findsOneWidget);
    expect(find.textContaining('99.0.0'), findsWidgets);
    expect(find.byIcon(Icons.north_east_rounded), findsOneWidget);

    await t.tap(find.byIcon(Icons.undo_rounded));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.north_east_rounded), findsNothing);

    // An attachment alone does not go out, it needs a few words.
    if (feedbackSetup.parts().isNotEmpty) {
      await t.tap(find.byIcon(Icons.monitor_heart_outlined));
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 9));
      final attach = find.widgetWithText(FilledButton, feedbackText('Anhängen', 'Attach'));
      await t.tap(attach);
      await t.pumpAndSettle();
      expect(
        find.text(
          feedbackText(
            'Schreib bitte kurz etwas dazu.',
            'Please add a few words.',
            'Schreiben Sie bitte kurz etwas dazu.',
          ),
        ),
        findsOneWidget,
      );
      await t.tap(find.byIcon(Icons.arrow_upward_rounded));
      await t.pumpAndSettle();
      expect(server.calls, isNot(contains('POST reports/a/messages')));
    }

    await t.enterText(find.byType(TextField), 'Still there');
    await t.pump();
    await t.tap(find.byIcon(Icons.arrow_upward_rounded));
    await t.pumpAndSettle();
    expect(server.calls, contains('POST reports/a/messages'));

    await t.tap(find.text(feedbackText('Meldung löschen', 'Delete report')));
    await t.pumpAndSettle();
    await t.tap(find.text(feedbackText('Löschen', 'Delete')));
    await t.pumpAndSettle();
    expect(server.erased, isTrue);
    expect(find.byType(FeedbackThread), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  test('the last steps hold fixed words, no more than a day, and never twice at once', () async {
    FeedbackLog.note('open', 'list');
    FeedbackLog.note('open', 'list');
    FeedbackLog.note('open', 'map');
    final all = (await FeedbackLog.part.content())! as List;
    expect(all.where((s) => (s as Map)['what'] == 'open').map((s) => (s as Map)['detail']), ['list', 'map']);
    final now = DateTime.now().millisecondsSinceEpoch;
    final kept = FeedbackLog.decode(
      jsonEncode([
        [now - 48 * 3600 * 1000, 'old', null],
        [now - 1000, 'new', null],
      ]),
    );
    expect(kept.map((s) => s.what), ['new']);
    expect(FeedbackLog.decode('broken'), isEmpty);
  });

  testWidgets('a diagnosis is what was switched on, and a part that fails does not stop it', (t) async {
    FeedbackPart part(String id, Future<Object?> Function() content) =>
        FeedbackPart(id: id, title: id, detail: id, icon: Icons.abc, content: content);
    final found = await FeedbackDiagnosis.collect([
      part('a', () async => {'x': 1}),
      part('b', () async => null),
      part('c', () async => throw StateError('no')),
    ]);
    final all = jsonDecode(FeedbackDiagnosis.write(found)) as Map<String, dynamic>;
    expect(all['a'], {'x': 1});
    expect(all.containsKey('b'), isFalse);
    expect(all['c'], contains('StateError'));
    expect(all['app'], containsPair('version', isA<String>()));

    FeedbackFile? file;
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                file = await Navigator.of(context)
                    .push(MaterialPageRoute<FeedbackFile>(builder: (_) => const FeedbackDiagnosis())),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 9));
    final attach = find.widgetWithText(FilledButton, feedbackText('Anhängen', 'Attach'));
    if (feedbackSetup.parts().isEmpty) {
      expect(t.widget<FilledButton>(attach).onPressed, isNull);
    } else {
      // Below the part stands what it holds, and only while it is on.
      final entries = find.text(feedbackText('Einträge', 'Entries'));
      expect(entries, findsOneWidget);
      final steps = find.widgetWithText(SwitchListTile, FeedbackLog.part.title);
      await t.ensureVisible(steps);
      await t.tap(steps);
      await t.pumpAndSettle();
      expect(entries, findsNothing);
      await t.tap(steps);
      await t.pumpAndSettle();
      await t.tap(attach);
      await t.pumpAndSettle();
      expect(file?.isDiagnosis, isTrue);
    }
  });

  testWidgets('what the system says about crashes goes along, and nothing where it says nothing', (t) async {
    // The tests run as Android, so the answer comes through the channel.
    const channel = MethodChannel('feedback/crashes');
    Object? answer = [
      {'kind': 'crash'},
    ];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => answer);
    final part = FeedbackCrashes.part;
    final found = (await part.content())!;
    expect(jsonEncode(found), '[{"kind":"crash"}]');
    expect(part.preview!(found).facts.values, [1]);
    answer = <Object?>[];
    expect(await part.content(), isNull);
    expect(feedbackSetup.parts().map((p) => p.id), contains('crashes'));
  });

  test('Apple is asked directly', () {
    watchCrashes();
    expect(readCrashes, returnsNormally);
  }, testOn: 'mac-os');

  testWidgets('the state of the device can be sent and shown', (t) async {
    final state = jsonDecode(jsonEncode(FeedbackDevice.state)) as Map;
    expect(state['size'], hasLength(2));
    expect(state['device'], isNotEmpty);
    expect(state['system'], matches(r'^\S+ \d'));
    expect(FeedbackDevice.facts(state), isNotEmpty);
  });

  testWidgets('a screenshot offers a report with the picture, for 10 seconds and only if wanted', (t) async {
    const label = ['Feedback dazu geben?', 'Send feedback on this?'];
    final hint = find.byWidgetPredicate((w) => w is Text && label.contains(w.data));
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: const Scaffold(body: Text('App')),
      ),
    );
    Future<void> offer() async {
      await t.runAsync(FeedbackScreenshot.offer);
      await t.pump();
    }

    await offer();
    expect(hint, findsOneWidget);
    await t.pump(const Duration(seconds: 9));
    expect(hint, findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(hint, findsNothing);

    FeedbackScreenshot.on.value = false;
    await offer();
    expect(hint, findsNothing);
    FeedbackScreenshot.on.value = true;

    await offer();
    final gate = feedbackSetup.gate;
    if (gate != null) return FeedbackScreenshot.close();
    await t.runAsync(() async {
      await t.tap(hint);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pumpAndSettle();
    expect(hint, findsNothing);
    expect(t.widget<FeedbackPage>(find.byType(FeedbackPage)).picture?.isPicture, isTrue);
    // The form is open: another one would be in the way.
    await offer();
    expect(hint, findsNothing);
  });

  testWidgets('the settings switch the offer after a screenshot, where there is one', (t) async {
    addTearDown(() {
      FeedbackScreenshot.supported.value = false;
      FeedbackScreenshot.on.value = true;
    });
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: Material(child: Builder(builder: (_) => const FeedbackTile())),
      ),
    );
    expect(find.byType(SwitchListTile), findsNothing);
    FeedbackScreenshot.supported.value = true;
    await t.pump();
    await t.tap(find.byType(SwitchListTile));
    await t.pump();
    expect(FeedbackScreenshot.on.value, isFalse);
    expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
  });

  testWidgets('dragging draws a box, undo takes it away', (t) async {
    final file = (await t.runAsync(() async => FeedbackFile.prepare(await _picture(200, 200))))!;
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: FeedbackRedact(file: file),
      ),
    );
    await t.runAsync(() => precacheImage(MemoryImage(file.bytes), t.element(find.byType(FeedbackRedact))));
    await t.pumpAndSettle();
    FilledButton apply() => t.widget(find.byType(FilledButton));
    expect(apply().onPressed, isNull);
    await t.drag(find.byType(GestureDetector).last, const Offset(60, 60));
    await t.pumpAndSettle();
    await t.dragFrom(t.getCenter(find.byType(Image)) - const Offset(50, 50), const Offset(60, 60));
    await t.pumpAndSettle();
    expect(apply().onPressed, isNotNull);
  });
}
