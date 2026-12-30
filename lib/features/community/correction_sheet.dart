import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/flag_sheet.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_sheet.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _openCorrection(BuildContext context, CorrectionTarget target) =>
    showAppSheet(context, builder: (_) => CorrectionSheet(target: target));

/// The quiet button at an entry without details that opens
/// [CorrectionSheet]; at an entry of another user a menu with
/// [FlagSheet] too.
class CorrectionButton extends StatelessWidget {
  const new({required this.target, this.reportId, super.key});

  final CorrectionTarget target;

  /// The report the entry came from; null when a source has it.
  final String? reportId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final icon = Icon(
      HorizontSymbols.moreVert,
      size: HzIconSize.row,
      color: HorizontTheme.of(context).colors.textMuted,
    );
    return switch (reportId) {
      null => IconButton(
        tooltip: '${l10n.correctionAction}: ${target.name}',
        icon: icon,
        onPressed: () => _openCorrection(context, target),
      ),
      final String id => PopupMenuButton<VoidCallback>(
        tooltip: '${l10n.entryActions}: ${target.name}',
        icon: icon,
        onSelected: (open) => open(),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: () => _openCorrection(context, target),
            child: Text(l10n.correctionAction),
          ),
          PopupMenuItem(
            value: () => showFlagSheet(context, id, target.name),
            child: Text(l10n.flagAction),
          ),
        ],
      ),
    };
  }
}

/// The quiet way to [CorrectionSheet], last among an entry's details; at
/// an entry of another user next to the way to [FlagSheet].
class CorrectionLink extends StatelessWidget {
  const new({required this.target, this.reportId, super.key});

  final CorrectionTarget target;

  /// The report the entry came from; null when a source has it.
  final String? reportId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget link(String label, VoidCallback onPressed) => Semantics(
      label: '$label: ${target.name}',
      button: true,
      excludeSemantics: true,
      child: TextButton(
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: HorizontTheme.of(context).colors.textMuted,
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Wrap(
        spacing: HzSpace.s16,
        children: [
          link(l10n.correctionAction, () => _openCorrection(context, target)),
          if (reportId case final String id)
            link(
              l10n.flagAction,
              () => showFlagSheet(context, id, target.name),
            ),
        ],
      ),
    );
  }
}

/// Under an entry: "Note from users: …" once a correction is confirmed;
/// while one still waits for votes, what was reported and a way for
/// everyone who opens the entry to confirm it or not.
class CorrectionNote extends ConsumerWidget {
  const new({required this.target, super.key});

  final CorrectionTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final confirmed = ref
        .watch(communityProvider)
        .value
        ?.correctionOf(target.type, target.key);
    if (confirmed case Correction(:final id, :final String note)) {
      return Row(
        children: [
          Expanded(
            child: HorizontStatusLine(
              HorizontStatus.info,
              l10n.correctionUserNote(note),
            ),
          ),
          IconButton(
            tooltip: '${l10n.flagAction}: $note',
            icon: Icon(
              HorizontSymbols.moreVert,
              size: HzIconSize.row,
              color: HorizontTheme.of(context).colors.textMuted,
            ),
            onPressed: () => showFlagSheet(context, id, note),
          ),
        ],
      );
    }
    final open = ref.watch(openCorrectionsProvider).value?[target.id];
    if (open == null ||
        ref.watch(votedCorrectionsProvider).contains(open.id) ||
        ref.watch(isReportHiddenProvider(open.id))) {
      return const SizedBox.shrink();
    }
    Future<void> vote({required bool confirms}) async {
      final messenger = ScaffoldMessenger.of(context);
      final colors = HorizontTheme.of(context).colors;
      ref.read(votedCorrectionsProvider.notifier).add(open.id);
      final result = await ref
          .read(communityRepositoryProvider)
          .vote(open.id, confirms: confirms);
      final (text, status) = switch (result) {
        Ok() => (l10n.reviewThanks, HorizontStatus.positive),
        Err(:final failure) => (
          failureText(failure, l10n),
          HorizontStatus.critical,
        ),
      };
      messenger.showSnackBar(
        horizontMessageSnackBar(colors, text, status: status),
      );
    }

    final what = open.isInactive
        ? l10n.correctionGone(target.type.name)
        : l10n.correctionChanged;
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HorizontStatusLine(
            HorizontStatus.warning,
            l10n.correctionOpen([what, ?open.note].join(horizontMetaSeparator)),
          ),
          Wrap(
            spacing: HzSpace.s8,
            children: [
              TextButton(
                onPressed: () => vote(confirms: true),
                child: Text(l10n.reviewYes),
              ),
              TextButton(
                onPressed: () => vote(confirms: false),
                child: Text(l10n.reviewNo),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: HorizontTheme.of(context).colors.textMuted,
                ),
                onPressed: () =>
                    showFlagSheet(context, open.id, open.note ?? target.name),
                child: Text(l10n.flagAction),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Open corrections this device answered in this visit; their question
/// goes away at once (the backend counts each device once anyway).
class VotedCorrections extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String id) => state = {...state, id};
}

final votedCorrectionsProvider =
    NotifierProvider<VotedCorrections, Set<String>>(VotedCorrections.new);

/// Gone (closed, called off, lifted) or wrong, with what is wrong. Sends a
/// report of kind correction that others check like any other.
class CorrectionSheet extends ConsumerStatefulWidget {
  const new({required this.target, super.key});

  final CorrectionTarget target;

  @override
  ConsumerState<CorrectionSheet> createState() => _CorrectionSheetState();
}

class _CorrectionSheetState extends ConsumerState<CorrectionSheet> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  bool _isGone = true;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final colors = HorizontTheme.of(context).colors;
    final navigator = Navigator.of(context);
    final t = widget.target;
    final note = _note.text.trim();
    final result = await ref.read(communityRepositoryProvider).submit(
      ReportKind.correction,
      {
        'target': {'type': t.type.name, 'key': t.key, 'name': t.name},
        'change': _isGone ? 'inactive' : 'changed',
        if (note.isNotEmpty) 'note': note,
      },
    );
    if (!mounted) return;
    setState(() => _sending = false);
    final (text, status) = switch (result) {
      Ok() => (l10n.reportThanks, HorizontStatus.positive),
      Err(failure: StatusFailure(statusCode: 429)) => (
        l10n.reportLimit,
        HorizontStatus.warning,
      ),
      Err(failure: StatusFailure(statusCode: 400)) => (
        l10n.reportRefused,
        HorizontStatus.critical,
      ),
      Err(:final failure) => (
        l10n.reportFailed(failureText(failure, l10n)),
        HorizontStatus.critical,
      ),
    };
    if (result is Ok) navigator.pop();
    messenger.showSnackBar(
      horizontMessageSnackBar(colors, text, status: status),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = widget.target;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            HzSpace.s16,
            0,
            HzSpace.s16,
            HzSpace.s16,
          ),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.correctionAction,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: HzSpace.s4),
                Text(t.name, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: HzSpace.s8),
                Text(
                  l10n.correctionInfo,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: HzSpace.s12),
                RadioGroup<bool>(
                  groupValue: _isGone,
                  onChanged: (v) => setState(() => _isGone = v ?? true),
                  child: Column(
                    children: [
                      RadioListTile<bool>(
                        value: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.correctionGone(t.type.name)),
                      ),
                      RadioListTile<bool>(
                        value: false,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.correctionChanged),
                      ),
                    ],
                  ),
                ),
                TextFormField(
                  controller: _note,
                  maxLength: 140,
                  decoration: InputDecoration(labelText: l10n.correctionNote),
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (!_isGone && text.length < 3) return l10n.fieldRequired;
                    return RegExp(
                          r'@|https?:|www\.',
                          caseSensitive: false,
                        ).hasMatch(text)
                        ? l10n.fieldNoContact
                        : null;
                  },
                ),
                const SizedBox(height: HzSpace.s16),
                HorizontSheetActions(
                  onSave: _send,
                  saving: _sending,
                  saveLabel: l10n.reportSend,
                  cancelLabel: l10n.reportCancel,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
