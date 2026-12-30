// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'feedback.dart';
import 'feedback_setup.dart';
import 'feedback_style.dart';
import 'feedback_view.dart';

/// Puts the diagnosis together and shows word for word what is in it before it is attached.
class FeedbackDiagnosis extends StatefulWidget {
  const FeedbackDiagnosis({super.key});

  /// The content of each part by its id; null where there is nothing right now.
  static Future<Map<String, Object?>> collect(Iterable<FeedbackPart> parts) async {
    final found = <String, Object?>{};
    for (final p in parts) {
      try {
        // One part that hangs must not hold up the rest.
        found[p.id] = await p.content().timeout(const Duration(seconds: 8));
      } on Object catch (e) {
        found[p.id] = 'failed: ${e.runtimeType}';
      }
    }
    return found;
  }

  static String write(Map<String, Object?> found) =>
      const JsonEncoder.withIndent(' ')
          .convert({'app': FeedbackReports.meta, for (final MapEntry(:key, :value) in found.entries) key: ?value});

  @override
  State<FeedbackDiagnosis> createState() => _FeedbackDiagnosisState();
}

class _FeedbackDiagnosisState extends State<FeedbackDiagnosis> {
  final _parts = feedbackSetup.parts();
  late final _chosen = {
    for (final p in _parts)
      if (p.isOn) p.id,
  };

  /// What the parts gave that were on before.
  final _found = <String, Object?>{};
  String? _text, _problem;
  final _asked = <String>{};

  @override
  void initState() {
    super.initState();
    _collect();
  }

  /// Every part shows what it holds as soon as it has it; attaching waits for all that are on.
  void _collect() {
    _problem = null;
    _write();
    for (final p in _parts) {
      if (_chosen.contains(p.id) && _asked.add(p.id)) unawaited(_load(p));
    }
  }

  Future<void> _load(FeedbackPart p) async {
    final found = await FeedbackDiagnosis.collect([p]);
    if (!mounted) return;
    setState(() {
      _found.addAll(found);
      _write();
    });
  }

  void _write() => _text = _chosen.every(_found.containsKey)
      ? FeedbackDiagnosis.write({
          for (final p in _parts)
            if (_chosen.contains(p.id)) p.id: _found[p.id],
        })
      : null;

  void _attach() {
    final bytes = utf8.encode(_text!);
    if (bytes.length > FeedbackFile.maxDiagnosis) {
      setState(
        () => _problem = feedbackText(
          'Das Paket ist zu groß. Lass bitte einen Teil weg.',
          'The package is too large. Please leave out a part.',
          'Das Paket ist zu groß. Lassen Sie bitte einen Teil weg.',
        ),
      );
      return;
    }
    Navigator.of(context).pop(FeedbackFile(bytes, FeedbackFile.diagnosis));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), text = _text;
    return FeedbackScaffold(
      title: feedbackText('Diagnose', 'Diagnostics'),
      // The list is often longer than the screen: the button stays in reach.
      bottom: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (_problem case final p?) Text(p, style: TextStyle(color: theme.colorScheme.error)),
            FilledButton(
              onPressed: text == null || _chosen.isEmpty ? null : _attach,
              child: Text(feedbackText('Anhängen', 'Attach')),
            ),
          ],
        ),
      ),
      children: [
        Text(
          feedbackText(
            'Das hilft uns, einen Fehler nachzustellen. Du bestimmst, was mitgeht.',
            'This helps us reproduce a problem. You decide what goes along.',
            'Das hilft uns, einen Fehler nachzustellen. Sie bestimmen, was mitgeht.',
          ),
        ),
        ..._group(feedbackText('Hilft fast immer', 'Nearly always helps'), _parts.where((p) => p.isOn)),
        ..._group(
          feedbackText('Nur wenn es zur Meldung passt', 'Only if it fits your report'),
          _parts.where((p) => !p.isOn),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(feedbackText('Inhalt ansehen', 'View contents')),
          children: [
            // Very long texts slow the page down; what is attached is always complete.
            SelectableText(
              text == null || text.length <= 20000 ? text ?? '' : '${text.substring(0, 20000)} …',
              style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace', fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _group(String title, Iterable<FeedbackPart> parts) {
    final style = feedbackSetup.style(context);
    return [
      if (parts.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        ),
      for (final p in parts) ...[
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(p.icon, color: style.text),
          title: Text(p.title),
          subtitle: Text.rich(
            TextSpan(
              children: [
                if (p.personal)
                  TextSpan(
                    text: '${feedbackText('Persönlich', 'Personal')} · ',
                    style: TextStyle(color: style.text, fontWeight: FontWeight.w600),
                  ),
                TextSpan(text: p.detail),
              ],
            ),
            // An app may use its body style for something else, Busclear for telegrams.
            style: Theme.of(context).textTheme.bodySmall,
          ),
          value: _chosen.contains(p.id),
          onChanged: (on) => setState(() {
            on ? _chosen.add(p.id) : _chosen.remove(p.id);
            _collect();
          }),
        ),
        if (_chosen.contains(p.id) && _found.containsKey(p.id)) _preview(p, _found[p.id]),
      ],
    ];
  }

  /// Made from the very data that is attached, so it cannot show anything else.
  Widget _preview(FeedbackPart p, Object? content) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final soft = small?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    FeedbackPreview? preview;
    try {
      if (content != null) preview = p.preview?.call(content);
    } on Object {
      // A part that failed has nothing to show here.
    }
    if (content != null && preview == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          if (preview == null)
            Text(
              feedbackText('Gerade ist hier nichts, das mitgehen könnte.', 'There is nothing here to send right now.'),
              style: soft,
            ),
          for (final MapEntry(:key, :value) in (preview?.facts ?? const <String, Object?>{}).entries)
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(child: Text(key, style: soft)),
                  Flexible(
                    child: Text(
                      switch (value) {
                        true => feedbackText('ja', 'yes'),
                        false => feedbackText('nein', 'no'),
                        _ => '${value ?? '–'}',
                      },
                      style: small,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          for (final line in preview?.list ?? const <String>[])
            Text(line, style: small, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
