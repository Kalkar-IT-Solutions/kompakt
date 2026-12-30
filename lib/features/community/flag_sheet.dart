import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Asks what is wrong with the entry [name] of another user.
Future<void> showFlagSheet(
  BuildContext context,
  String reportId,
  String name,
) => showAppSheet(
  context,
  builder: (_) => FlagSheet(reportId: reportId, name: name),
);

/// Reports an entry of another user as inappropriate and hides it on this
/// device, or only hides it. Hiding needs no network.
class FlagSheet extends ConsumerStatefulWidget {
  const new({required this.reportId, required this.name, super.key});

  final String reportId;
  final String name;

  @override
  ConsumerState<FlagSheet> createState() => _FlagSheetState();
}

class _FlagSheetState extends ConsumerState<FlagSheet> {
  FlagReason _reason = FlagReason.offensive;
  bool _sending = false;

  /// Why sending failed; here, since a snack bar would sit behind the sheet.
  String? _error;

  Future<void> _finish({required bool flags}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final colors = HorizontTheme.of(context).colors;
    final navigator = Navigator.of(context);
    final hidden = ref.read(hiddenReportsProvider.notifier);
    if (flags) {
      setState(() {
        _sending = true;
        _error = null;
      });
      final result = await ref
          .read(communityRepositoryProvider)
          .flag(widget.reportId, _reason);
      // Closed meanwhile: a sent flag still hides the entry.
      if (!mounted && result is Err) return;
      if (mounted) setState(() => _sending = false);
      if (result case Err(:final failure)) {
        setState(
          () => _error = switch (failure) {
            StatusFailure(statusCode: 429) => l10n.reportLimit,
            _ => l10n.reportFailed(failureText(failure, l10n)),
          },
        );
        return;
      }
    }
    if (mounted) navigator.pop();
    messenger.showSnackBar(
      horizontMessageSnackBar(
        colors,
        flags ? l10n.flagThanks : l10n.flagHidden,
        status: HorizontStatus.positive,
      ),
    );
    await hidden.hide(widget.reportId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          HzSpace.s16,
          0,
          HzSpace.s16,
          HzSpace.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.flagQuestion, style: text.titleLarge),
            const SizedBox(height: HzSpace.s4),
            Text(widget.name, style: text.bodyLarge),
            const SizedBox(height: HzSpace.s8),
            Text(l10n.flagInfo, style: text.bodyMedium),
            const SizedBox(height: HzSpace.s12),
            RadioGroup<FlagReason>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v ?? _reason),
              child: Column(
                children: [
                  for (final r in FlagReason.values)
                    RadioListTile<FlagReason>(
                      value: r,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.flagReason(r.name)),
                    ),
                ],
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _sending ? null : () => _finish(flags: false),
                child: Text(l10n.flagHideOnly),
              ),
            ),
            if (_error case final String error)
              Semantics(
                liveRegion: true,
                child: HorizontStatusLine(HorizontStatus.warning, error),
              ),
            const SizedBox(height: HzSpace.s8),
            HorizontSheetActions(
              onSave: () => _finish(flags: true),
              saving: _sending,
              saveLabel: l10n.flagSend,
              cancelLabel: l10n.reportCancel,
            ),
          ],
        ),
      ),
    );
  }
}
