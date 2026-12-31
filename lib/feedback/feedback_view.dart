// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'feedback.dart';
import 'feedback_diagnosis.dart';
import 'feedback_redact.dart';
import 'feedback_screenshot.dart';
import 'feedback_setup.dart';

/// [sie] is the German text of an app that says "Sie" to people.
String feedbackText(String de, String en, [String? sie]) =>
    !feedbackSetup.german() ? en : (feedbackSetup.formal ? sie : null) ?? de;
String _t(String de, String en, [String? sie]) => feedbackText(de, en, sie);

/// Opens the feedback: the form, or the own reports if there are any. With a [picture] it is always the form.
Future<void> showFeedback(BuildContext context, {FeedbackFile? picture}) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => FeedbackPage(picture: picture)));

/// The rows for the settings of an app: the feedback, with a dot when there is an answer, and below it whether to
/// offer it after a screenshot.
class FeedbackTile extends StatefulWidget {
  const FeedbackTile({super.key, this.icon = Icons.forum_outlined});
  final IconData icon;

  @override
  State<FeedbackTile> createState() => _FeedbackTileState();
}

class _FeedbackTileState extends State<FeedbackTile> {
  @override
  void initState() {
    super.initState();
    unawaited(FeedbackReports.instance.refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([FeedbackReports.instance, FeedbackScreenshot.changes]),
    builder: (context, _) {
      final news = FeedbackReports.instance.hasNews;
      final row = ListTile(
        leading: Icon(widget.icon),
        title: Text(_t('Feedback geben', 'Send feedback')),
        subtitle: Text(
          news
              ? _t(
                  'Es gibt Neues zu deiner Meldung',
                  'There is news about your report',
                  'Es gibt Neues zu Ihrer Meldung',
                )
              : _t('Fehler melden, Wunsch äußern, etwas fragen', 'Report a bug, make a wish, ask something'),
        ),
        trailing: news ? Icon(Icons.circle, size: 10, color: feedbackSetup.style(context).highlight) : null,
        onTap: () async {
          if (feedbackSetup.gate case final gate? when !await gate(context)) return;
          if (context.mounted) await showFeedback(context);
        },
      );
      if (!FeedbackScreenshot.supported.value) return row;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row,
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.screenshot_outlined),
            title: Text(FeedbackScreenshot.label),
            value: FeedbackScreenshot.on.value,
            onChanged: FeedbackScreenshot.set,
          ),
        ],
      );
    },
  );
}

/// Page in the middle of wide screens, buttons in the colour of the app.
class FeedbackScaffold extends StatelessWidget {
  const FeedbackScaffold({super.key, required this.title, required this.children, this.bottom, this.controller});
  final String title;
  final List<Widget> children;
  final Widget? bottom;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), style = feedbackSetup.style(context);
    Widget narrow(Widget child) => Center(
      heightFactor: 1,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child),
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: style.text, onPrimary: style.onFill),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: style.fill,
            foregroundColor: style.onFill,
            disabledBackgroundColor: style.fill.withValues(alpha: .4),
            disabledForegroundColor: style.onFill.withValues(alpha: .7),
            minimumSize: const Size(44, 48),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(foregroundColor: style.text, minimumSize: const Size(44, 44)),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(title: Text(title, style: style.heading), centerTitle: true),
        body: SafeArea(
          bottom: bottom == null,
          child: SingleChildScrollView(
            controller: controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: narrow(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 16), c],
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: bottom == null
            ? null
            : Material(
                color: theme.colorScheme.surfaceContainer,
                child: SafeArea(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                    child: narrow(bottom!),
                  ),
                ),
              ),
      ),
    );
  }
}

const _team = 'Kalkar IT Solutions';

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key, this.picture});
  final FeedbackFile? picture;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _text = TextEditingController();
  final _files = _Files();
  final _store = FeedbackStore();
  var _kind = FeedbackKind.bug;
  var _writing = false, _sending = false, _sent = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    FeedbackScreenshot.open++;
    if (widget.picture case final picture?) {
      _files.files = [picture];
      _writing = true;
    }
    unawaited(FeedbackReports.instance.refresh());
    unawaited(_draft());
    _text.addListener(() {
      if (_sent && _text.text.isNotEmpty) _sent = false;
      setState(() {});
      unawaited(_store.setString('feedbackDraft', _text.text));
    });
  }

  Future<void> _draft() async {
    final draft = await _store.getString('feedbackDraft');
    if (mounted && draft != null && draft.isNotEmpty && _text.text.isEmpty) _text.text = draft;
  }

  @override
  void dispose() {
    FeedbackScreenshot.open--;
    _text.dispose();
    _files.dispose();
    super.dispose();
  }

  void _open(String id) =>
      unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FeedbackThread(id: id))));

  Future<void> _send() async {
    // Not the scope: that one remembers the field and brings the keyboard back on the next page.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _sending = true;
      _problem = null;
    });
    try {
      final id = await FeedbackReports.instance.send(_kind, _text.text.trim(), _files.files);
      if (!mounted) return;
      _files.clear();
      _text.clear();
      // The conversation shows by itself that it arrived.
      final there = FeedbackReports.instance.reports.any((r) => r.id == id);
      setState(() {
        _sent = !there;
        _writing = false;
      });
      if (there) _open(id);
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _problem = _offline(e)
              ? _t(
                  'Keine Verbindung. Hat dieses Gerät Internet? Dein Text bleibt hier.',
                  'No connection. Is this device online? Your text stays here.',
                  'Keine Verbindung. Hat dieses Gerät Internet? Ihr Text bleibt hier.',
                )
              : _t(
                  'Das hat nicht geklappt. Dein Text bleibt hier, versuch es gleich noch einmal.',
                  'That did not work. Your text stays here, please try again in a moment.',
                  'Das hat nicht geklappt. Ihr Text bleibt hier, versuchen Sie es gleich noch einmal.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([FeedbackReports.instance, _files]),
    builder: (context, _) {
      final reports = [...FeedbackReports.instance.reports]..sort((a, b) => b.changed.compareTo(a.changed));
      final form = _writing || reports.isEmpty;
      final style = feedbackSetup.style(context);
      return PopScope(
        canPop: !_sending,
        child: FeedbackScaffold(
          title: form ? 'Feedback' : _t('Meine Meldungen', 'My reports'),
          children: [
            if (_sent)
              Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: style.text),
                  const SizedBox(width: 8),
                  Text(_t('Angekommen, danke!', 'Received, thank you!')),
                ],
              ),
            if (form) ..._form(context, reports.isNotEmpty) else ..._list(context, reports),
          ],
        ),
      );
    },
  );

  List<Widget> _form(BuildContext context, bool others) {
    final small = Theme.of(context).textTheme.bodySmall;
    final m = FeedbackReports.meta;
    return [
      _Card(
        children: [
          SegmentedButton<FeedbackKind>(
            showSelectedIcon: false,
            segments: [for (final k in FeedbackKind.values) ButtonSegment(value: k, label: Text(k.title))],
            selected: {_kind},
            onSelectionChanged: _sending ? null : (s) => setState(() => _kind = s.first),
          ),
          TextField(
            controller: _text,
            minLines: 5,
            maxLines: 14,
            maxLength: 5000,
            enabled: !_sending,
            textCapitalization: TextCapitalization.sentences,
            buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
            decoration: InputDecoration(hintText: _kind.prompt, hintMaxLines: 3, border: const OutlineInputBorder()),
          ),
          _Strip(files: _files, locked: _sending),
          if (_files.files.isNotEmpty && _text.text.trim().isEmpty)
            Text(
              _t('Schreib bitte kurz etwas dazu.', 'Please add a few words.', 'Schreiben Sie bitte kurz etwas dazu.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _sending || _files.full || _files.preparing ? null : _files.pick,
                icon: _files.preparing
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_photo_alternate_outlined),
                label: Text(_t('Bild oder Video', 'Picture or video')),
              ),
              if (_files.offersDiagnosis)
                OutlinedButton.icon(
                  onPressed: _sending || _files.full || _files.preparing ? null : () => _files.diagnose(context),
                  icon: const Icon(Icons.monitor_heart_outlined),
                  label: Text(_t('Diagnose', 'Diagnostics')),
                ),
            ],
          ),
          if (_problem ?? _files.problem case final p?) _Problem(p),
          FilledButton(
            onPressed: _sending || _files.preparing || _text.text.trim().isEmpty ? null : _send,
            child: _sending
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_t('Senden', 'Send')),
          ),
        ],
      ),
      Text(
        '${_t('Mit dabei', 'Included')}: ${m['version']}, ${m['device']}, ${m['system']}. ${feedbackSetup.kept()} '
        '${_t('Schreib bitte keine Namen, Adressen oder Telefonnummern hinein.', 'Please leave out names, addresses and phone numbers.', 'Schreiben Sie bitte keine Namen, Adressen oder Telefonnummern hinein.')}',
        style: small,
      ),
      if (others)
        OutlinedButton.icon(
          onPressed: _sending ? null : () => setState(() => _writing = false),
          icon: const Icon(Icons.list_rounded),
          label: Text(_t('Meine Meldungen', 'My reports')),
        ),
    ];
  }

  List<Widget> _list(BuildContext context, List<FeedbackReport> reports) => [
    FilledButton.icon(
      onPressed: () => setState(() {
        _writing = true;
        _sent = false;
      }),
      icon: const Icon(Icons.edit_outlined),
      label: Text(_t('Neue Meldung', 'New report')),
    ),
    _Card(
      children: [
        for (final (i, r) in reports.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _Row(report: r, onTap: () => _open(r.id)),
        ],
      ],
    ),
  ];
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(feedbackSetup.style(context).corner + 2),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: children),
    ),
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error)),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.report, required this.onTap});
  final FeedbackReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = feedbackSetup.style(context), text = Theme.of(context).textTheme;
    final fresh = FeedbackReports.instance.isNew(report), state = report.state;
    final last = report.history.where((e) => e.kind == null && e.text.isNotEmpty).lastOrNull;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            // The dot says it is new, the colour says the state.
            Badge(
              isLabelVisible: fresh,
              smallSize: 10,
              backgroundColor: style.highlight,
              child: _Node(state.icon, state.tone),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    report.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge?.copyWith(fontWeight: fresh ? FontWeight.w600 : null),
                  ),
                  if (last != null)
                    Text(
                      last.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyLarge?.copyWith(fontSize: text.bodyMedium?.fontSize),
                    ),
                  Text(
                    '${state.title} · ${_when(context, report.changed)}',
                    style: text.bodySmall?.copyWith(color: state.tone.on(Theme.of(context).brightness) ?? style.text),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20),
          ],
        ),
      ),
    );
  }
}

/// The server was never reached; otherwise it answered with an error.
bool _offline(Object e) => e is http.ClientException || e is TimeoutException;

String _when(BuildContext context, DateTime d) {
  final l = MaterialLocalizations.of(context), t = d.toLocal();
  final time = l.formatTimeOfDay(
    TimeOfDay.fromDateTime(t),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${l.formatShortMonthDay(t)}, $time';
}

// ------------------------------------------------------------ conversation

/// One report with everything written and done about it, and what is still ahead.
class FeedbackThread extends StatefulWidget {
  const FeedbackThread({super.key, required this.id});
  final String id;

  @override
  State<FeedbackThread> createState() => _FeedbackThreadState();
}

class _FeedbackThreadState extends State<FeedbackThread> {
  final _text = TextEditingController();
  final _files = _Files();
  Timer? _poll;
  var _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    FeedbackReports.instance.addListener(_seen);
    _text.addListener(() => setState(() {}));
    // While the conversation is open, answers arrive by themselves.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(FeedbackReports.instance.refresh()));
    WidgetsBinding.instance.addPostFrameCallback((_) => _seen());
  }

  @override
  void dispose() {
    _poll?.cancel();
    FeedbackReports.instance.removeListener(_seen);
    _text.dispose();
    _files.dispose();
    super.dispose();
  }

  FeedbackReport? get _report => FeedbackReports.instance.reports.where((r) => r.id == widget.id).firstOrNull;

  void _seen() {
    if (_report case final r? when mounted) unawaited(FeedbackReports.instance.markSeen(r));
  }

  Future<void> _work(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await job();
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _problem = _offline(e)
              ? _t('Keine Verbindung. Hat dieses Gerät Internet?', 'No connection. Is this device online?')
              : _t(
                  'Das hat nicht geklappt. Versuch es gleich noch einmal.',
                  'That did not work. Please try again in a moment.',
                  'Das hat nicht geklappt. Versuchen Sie es gleich noch einmal.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reply(FeedbackReport r) => _work(() async {
    await FeedbackReports.instance.reply(r, _text.text.trim(), _files.files);
    if (!mounted) return;
    _text.clear();
    _files.clear();
  });

  Future<void> _erase(FeedbackReport r) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Meldung löschen?', 'Delete report?')),
        content: Text(
          _t(
            'Alle Nachrichten und Bilder gehen mit. Das lässt sich nicht zurücknehmen.',
            'All messages and pictures go with it. This cannot be undone.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_t('Abbrechen', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(_t('Löschen', 'Delete'))),
        ],
      ),
    );
    if (sure != true) return;
    await _work(() async {
      await FeedbackReports.instance.erase(r);
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([FeedbackReports.instance, _files]),
    builder: (context, _) {
      final r = _report;
      if (r == null) {
        return const FeedbackScaffold(
          title: 'Feedback',
          children: [Center(child: CircularProgressIndicator())],
        );
      }
      return FeedbackScaffold(
        title: r.kind.title,
        bottom: _composer(r),
        children: [
          _path(r),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _work(() => FeedbackReports.instance.setOpen(r, r.status.ended)),
            icon: Icon(r.status.ended ? Icons.undo_rounded : Icons.check_circle_outline_rounded),
            label: Text(r.status.ended ? _t('Wieder öffnen', 'Open again') : _t('Meldung schließen', 'Close report')),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(44, 44),
            ),
            onPressed: _busy ? null : () => _erase(r),
            child: Text(_t('Meldung löschen', 'Delete report')),
          ),
        ],
      );
    },
  );

  Widget _path(FeedbackReport r) {
    final style = feedbackSetup.style(context), ahead = r.ahead;
    final steps = [
      _Step(
        icon: style.start,
        title: _t('Gemeldet', 'Reported'),
        time: r.created,
        child: _Said(text: r.text, files: r.files, team: false),
      ),
      for (final e in r.history)
        if (e.kind == null)
          _Step(
            icon: e.team ? Icons.chat_bubble_rounded : Icons.person_rounded,
            title: e.team ? _team : _t('Du', 'You', 'Sie'),
            time: e.created,
            child: _Said(text: e.text, files: e.files, team: e.team),
          )
        else
          _Step(
            icon: r.kind.event(e).icon,
            tone: r.kind.event(e).tone,
            title: r.kind.event(e).title,
            time: e.created,
            // A browser shows the app of a server, and that one counts its versions in another way than the stores.
            child: !kIsWeb && e == r.current ? _version(e) : null,
          ),
      for (final s in ahead) _Step(icon: s.icon, tone: _Tone.ahead, title: s.title),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, s) in steps.indexed)
          _Station(step: s, next: i == steps.length - 1 ? null : steps[i + 1].tone != _Tone.ahead),
      ],
    );
  }

  /// Does this device have the version already? If not, here is the way.
  Widget _version(FeedbackEntry e) {
    final store = e.kind == 'store', missing = FeedbackReports.isMissing(e.detail ?? '');
    final url = store ? feedbackSetup.store : feedbackSetup.beta;
    final label = store
        ? _t('Aktualisieren', 'Update')
        : _apple
        ? (missing
              ? _t('In TestFlight ausprobieren', 'Try it in TestFlight')
              : _t('TestFlight öffnen', 'Open TestFlight'))
        : (missing
              ? _t('Testversion ausprobieren', 'Try the test version')
              : _t('Testversion öffnen', 'Open test version'));
    void open() => unawaited(launchUrl(url!, mode: LaunchMode.externalApplication));
    const icon = Icon(Icons.north_east_rounded, size: 18);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          missing
              ? _t(
                  'Du hast noch Version ${feedbackSetup.version}. Mit dem Update ist es dabei.',
                  'You still have version ${feedbackSetup.version}. The update has it.',
                  'Sie haben noch Version ${feedbackSetup.version}. Mit dem Update ist es dabei.',
                )
              : _t(
                  'Deine Version ${feedbackSetup.version} enthält das schon.',
                  'Your version ${feedbackSetup.version} already has it.',
                  'Ihre Version ${feedbackSetup.version} enthält das schon.',
                ),
        ),
        if (url != null && missing)
          FilledButton.icon(onPressed: open, icon: icon, label: Text(label))
        else if (url != null && !store)
          OutlinedButton.icon(onPressed: open, icon: icon, label: Text(label)),
      ],
    );
  }

  Widget _composer(FeedbackReport r) {
    final ready = !_busy && !_files.preparing && _text.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (_problem ?? _files.problem case final p?) _Problem(p),
          _Strip(files: _files, locked: _busy),
          if (_files.files.isNotEmpty && _text.text.trim().isEmpty)
            Text(
              _t('Schreib bitte kurz etwas dazu.', 'Please add a few words.', 'Schreiben Sie bitte kurz etwas dazu.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              IconButton(
                tooltip: _t('Bild oder Video', 'Picture or video'),
                onPressed: _busy || _files.full || _files.preparing ? null : _files.pick,
                icon: _files.preparing
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_rounded),
              ),
              if (_files.offersDiagnosis)
                IconButton(
                  tooltip: _t('Diagnose', 'Diagnostics'),
                  onPressed: _busy || _files.full || _files.preparing ? null : () => _files.diagnose(context),
                  icon: const Icon(Icons.monitor_heart_outlined),
                ),
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 5000,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.sentences,
                  buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                  decoration: InputDecoration(
                    hintText: _t('Nachricht', 'Message'),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                  ),
                ),
              ),
              IconButton.filled(
                tooltip: _t('Senden', 'Send'),
                onPressed: ready ? () => _reply(r) : null,
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Said extends StatelessWidget {
  const _Said({required this.text, required this.files, required this.team});
  final String text;
  final List<FeedbackAttachment> files;
  final bool team;

  @override
  Widget build(BuildContext context) {
    final style = feedbackSetup.style(context), scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (text.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: team ? style.text.withValues(alpha: .13) : scheme.onSurface.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(style.corner),
            ),
            child: SelectableText(text),
          ),
        if (files.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 8, children: [for (final f in files) _thumb(context, f, min(style.corner, 14))]),
      ],
    );
  }

  Widget _thumb(BuildContext context, FeedbackAttachment f, double corner) => Semantics(
    button: true,
    label: f.isVideo
        ? _t('Video ansehen', 'View video')
        : f.isDiagnosis
        ? _t('Diagnose ansehen', 'View diagnostics')
        : _t('Bild ansehen', 'View picture'),
    child: Material(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(corner),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => f.isVideo || f.isDiagnosis
            ? unawaited(launchUrl(f.url, mode: LaunchMode.externalApplication))
            : unawaited(
                showDialog<void>(
                  context: context,
                  builder: (context) => Dialog.fullscreen(
                    backgroundColor: Colors.black,
                    child: Stack(
                      children: [
                        Positioned.fill(child: InteractiveViewer(maxScale: 6, child: Image.network('${f.url}'))),
                        SafeArea(
                          child: IconButton(
                            tooltip: _t('Schließen', 'Close'),
                            color: Colors.white,
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        child: SizedBox(
          width: 90,
          height: 130,
          child: f.isVideo
              ? const Icon(Icons.play_circle_fill_rounded, size: 36)
              : f.isDiagnosis
              ? const Icon(Icons.monitor_heart_outlined, size: 36)
              : Image.network(
                  '${f.url}',
                  fit: BoxFit.cover,
                  cacheHeight: 390,
                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                ),
        ),
      ),
    ),
  );
}

/// One colour for each state, the same in every app; only [reached] has the colour of the app. [ahead] is still to come.
/// The light colour is the ground below a white icon and text on light, the dark one is text on dark.
enum _Tone {
  reached(null, null),
  planned(Color(0xFF7B4FC9), Color(0xFFB79BF0)),
  working(Color(0xFFB35900), Color(0xFFF2A65A)),
  beta(Color(0xFF1F6FD6), Color(0xFF7DB4F7)),
  done(Color(0xFF23803F), Color(0xFF6CCB86)),
  again(Color(0xFFC2334D), Color(0xFFF28B9C)),
  quiet(Color(0xFF6B6B70), Color(0xFFA1A1A8)),
  ahead(null, null);

  const _Tone(this.light, this.dark);
  final Color? light;
  final Color? dark;
  Color? on(Brightness b) => b == Brightness.dark ? dark : light;
}

class _Step {
  const _Step({required this.icon, required this.title, this.tone = _Tone.reached, this.time, this.child});
  final IconData icon;
  final String title;
  final _Tone tone;
  final DateTime? time;
  final Widget? child;
}

class _Node extends StatelessWidget {
  const _Node(this.icon, this.tone);
  final IconData icon;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final style = feedbackSetup.style(context), faint = Theme.of(context).colorScheme.onSurface.withValues(alpha: .45);
    final fill = switch (tone) {
      _Tone.ahead => null,
      _ => tone.light ?? style.fill,
    };
    return ExcludeSemantics(
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          border: fill == null ? Border.all(color: faint, width: 2) : null,
        ),
        child: Icon(icon, size: 16, color: fill == null ? faint : (tone.light == null ? style.onFill : Colors.white)),
      ),
    );
  }
}

/// A step with its heading, time and content. The line leads to the next one.
class _Station extends StatelessWidget {
  const _Station({required this.step, this.next});
  final _Step step;

  /// Is there a next step, and is it reached?
  final bool? next;

  @override
  Widget build(BuildContext context) {
    final style = feedbackSetup.style(context), theme = Theme.of(context);
    final faint = theme.colorScheme.onSurface.withValues(alpha: .6);
    return CustomPaint(
      painter: next == null
          ? null
          : _Line(next! ? style.text : theme.colorScheme.onSurface.withValues(alpha: .3), style.line, style.dash),
      child: Padding(
        padding: EdgeInsets.only(bottom: next == null ? 0 : 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            _Node(step.icon, step.tone),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            step.title,
                            style: theme.textTheme.titleSmall?.copyWith(color: step.tone == _Tone.ahead ? faint : null),
                          ),
                        ),
                        if (step.time case final t?)
                          Text(_when(context, t), style: theme.textTheme.bodySmall?.copyWith(color: faint)),
                      ],
                    ),
                  ),
                  if (step.child case final c?) Padding(padding: const EdgeInsets.only(top: 6), child: c),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends CustomPainter {
  const _Line(this.color, this.width, this.dash);
  final Color color;
  final double width;
  final (double, double)? dash;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final end = size.height - 5;
    final (on, off) = dash ?? (size.height, 0.0);
    for (var y = 38.0; y < end; y += max(on + off, 1)) {
      canvas.drawLine(Offset(16, y), Offset(16, min(y + on, end)), paint);
    }
  }

  @override
  bool shouldRepaint(_Line old) => old.color != color || old.width != width || old.dash != dash;
}

// ------------------------------------------------------------- attachments

class _Files extends ChangeNotifier {
  List<FeedbackFile> files = [];
  bool preparing = false;
  String? problem;
  bool _gone = false;

  bool get full => files.length >= FeedbackReports.maxFiles;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  Future<void> pick() async {
    if (preparing || full) return;
    problem = null;
    preparing = true;
    _tell();
    try {
      final left = FeedbackReports.maxFiles - files.length;
      final picker = ImagePicker();
      // Without the full metadata iOS does not ask for access to the whole library.
      final picked = left > 1
          ? await picker.pickMultipleMedia(limit: left, requestFullMetadata: false)
          : [?await picker.pickMedia(requestFullMetadata: false)];
      for (final f in picked.take(left)) {
        if (await f.length() > FeedbackFile.maxBytes) {
          problem = _t(
            'Das Video ist zu groß. Kürze es bitte auf ein bis zwei Minuten.',
            'The video is too large. Please cut it to a minute or two.',
          );
          continue;
        }
        files = [...files, await FeedbackFile.prepare(await f.readAsBytes())];
        _tell();
      }
    } on Object {
      problem = _t('Diese Datei lässt sich nicht lesen.', 'This file cannot be read.');
    } finally {
      preparing = false;
      _tell();
    }
  }

  bool get offersDiagnosis => !files.any((f) => f.isDiagnosis) && feedbackSetup.parts().isNotEmpty;

  Future<void> diagnose(BuildContext context) async {
    final file = await Navigator.of(context)
        .push(MaterialPageRoute<FeedbackFile>(fullscreenDialog: true, builder: (_) => const FeedbackDiagnosis()));
    if (file == null) return;
    files = [...files, file];
    _tell();
  }

  void replace(FeedbackFile old, FeedbackFile file) {
    files = [for (final f in files) f == old ? file : f];
    _tell();
  }

  void remove(FeedbackFile file) {
    files = [...files.where((f) => f != file)];
    _tell();
  }

  void clear() {
    files = [];
    _tell();
  }
}

class _Strip extends StatelessWidget {
  const _Strip({required this.files, required this.locked});
  final _Files files;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    if (files.files.isEmpty) return const SizedBox.shrink();
    final style = feedbackSetup.style(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (files.files.any((f) => f.isPicture))
          Text(
            feedbackSetup.hint?.call() ??
                _t(
                  'Zeigt ein Bild Privates, etwa Namen? Tippe es an und schwärze die Stelle.',
                  'Does a picture show something private, such as names? Tap it and black it out.',
                  'Zeigt ein Bild Privates, etwa Namen? Tippen Sie es an und schwärzen Sie die Stelle.',
                ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 10,
            children: [
              for (final f in files.files)
                SizedBox(
                  width: 84,
                  height: 104,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          button: f.isPicture,
                          label: f.isVideo
                              ? 'Video'
                              : f.isDiagnosis
                              ? _t('Diagnose', 'Diagnostics')
                              : _t('Bild schwärzen', 'Black out picture'),
                          child: Material(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(min(style.corner, 12)),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: locked || !f.isPicture ? null : () => unawaited(_redact(context, f)),
                              child: f.isVideo
                                  ? const Icon(Icons.play_circle_fill_rounded, size: 32)
                                  : f.isDiagnosis
                                  ? const Icon(Icons.monitor_heart_outlined, size: 32)
                                  : Image.memory(f.bytes, fit: BoxFit.cover, cacheHeight: 312),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: _t('Anhang entfernen', 'Remove attachment'),
                          onPressed: locked ? null : () => files.remove(f),
                          icon: const Icon(Icons.cancel_rounded, color: Colors.white, shadows: [Shadow(blurRadius: 4)]),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _redact(BuildContext context, FeedbackFile f) async {
    final done = await Navigator.of(context)
        .push(MaterialPageRoute<FeedbackFile>(fullscreenDialog: true, builder: (_) => FeedbackRedact(file: f)));
    if (done != null) files.replace(f, done);
  }
}

// ------------------------------------------------------------------- words

typedef _State = ({String title, IconData icon, _Tone tone});

/// Not in a browser: what it shows is not from a store.
bool get _apple =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);

extension FeedbackKindText on FeedbackKind {
  String get title => switch (this) {
    FeedbackKind.bug => _t('Fehler', 'Bug'),
    FeedbackKind.wish => _t('Wunsch', 'Wish'),
    FeedbackKind.question => _t('Frage', 'Question'),
  };

  String get prompt => switch (this) {
    FeedbackKind.bug => _t(
      'Was ist passiert, und was hast du davor getan?',
      'What happened, and what did you do before?',
      'Was ist passiert, und was haben Sie davor getan?',
    ),
    FeedbackKind.wish => _t(
      'Was fehlt dir, und wobei würde es helfen?',
      'What are you missing, and how would it help?',
      'Was fehlt Ihnen, und wobei würde es helfen?',
    ),
    FeedbackKind.question => _t('Was möchtest du wissen?', 'What would you like to know?', 'Was möchten Sie wissen?'),
  };

  String get _done => switch (this) {
    FeedbackKind.bug => _t('Behoben', 'Fixed'),
    FeedbackKind.wish => _t('Umgesetzt', 'Done'),
    FeedbackKind.question => _t('Beantwortet', 'Answered'),
  };
}

extension on FeedbackKind {
  _State status(FeedbackStatus s) => switch (s) {
    FeedbackStatus.open => (title: _t('Gemeldet', 'Reported'), icon: Icons.send_rounded, tone: _Tone.reached),
    FeedbackStatus.reopened => (title: _t('Wiedereröffnet', 'Reopened'), icon: Icons.undo_rounded, tone: _Tone.again),
    FeedbackStatus.planned => (title: _t('Geplant', 'Planned'), icon: Icons.event_rounded, tone: _Tone.planned),
    FeedbackStatus.progress => (
      title: _t('In Bearbeitung', 'In progress'),
      icon: Icons.construction_rounded,
      tone: _Tone.working,
    ),
    FeedbackStatus.done => (title: _done, icon: Icons.check_rounded, tone: _Tone.done),
    FeedbackStatus.declined => (
      title: _t('Nicht geplant', 'Not planned'),
      icon: Icons.remove_rounded,
      tone: _Tone.quiet,
    ),
    FeedbackStatus.duplicate => (
      title: _t('Schon gemeldet', 'Already reported'),
      icon: Icons.copy_rounded,
      tone: _Tone.quiet,
    ),
    FeedbackStatus.closed => (title: _t('Geschlossen', 'Closed'), icon: Icons.close_rounded, tone: _Tone.quiet),
  };

  _State event(FeedbackEntry e) => switch (e.kind) {
    'testflight' => (
      title:
          '${_apple ? _t('In TestFlight', 'In TestFlight') : _t('Als Testversion', 'As a test version')} ${e.detail ?? ''}',
      icon: Icons.flight_takeoff_rounded,
      tone: _Tone.beta,
    ),
    'store' => (title: '$_store ${e.detail ?? ''}', icon: Icons.redeem_rounded, tone: _Tone.done),
    _ => status(FeedbackStatus.values.asNameMap()[e.kind] ?? FeedbackStatus.open),
  };
}

String get _store => _apple ? _t('Im App Store', 'In the App Store') : _t('Veröffentlicht', 'Released');

extension on FeedbackReport {
  _State get state => current == null ? kind.status(status) : kind.event(current!);

  List<_State> get ahead {
    final done = status == FeedbackStatus.done;
    if (status.ended && !done) return const [];
    return [
      if (!done && current == null && status != FeedbackStatus.progress) kind.status(FeedbackStatus.progress),
      if (!done && current == null) kind.status(FeedbackStatus.done),
      if (kind != FeedbackKind.question && current?.kind != 'store')
        (title: _store, icon: Icons.redeem_rounded, tone: _Tone.ahead),
    ];
  }
}
