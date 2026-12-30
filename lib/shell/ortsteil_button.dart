import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_sheet.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// Which part of Kalkar the app is about: the whole town or one Ortsteil.
/// A quiet button with the current choice; the list opens as a sheet.
class OrtsteilButton extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(currentOrtsteilProvider);
    final name = current?.name ?? l10n.ortsteilAll;
    return Semantics(
      button: true,
      label: '${l10n.ortsteilTitle}: $name',
      excludeSemantics: true,
      child: OutlinedButton(
        onPressed: () => showOrtsteilSheet(context),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(HorizontSymbols.locationOn, size: HzIconSize.inline),
            const SizedBox(width: HzSpace.s4),
            Flexible(child: Text(name)),
            const Icon(HorizontSymbols.expandMore, size: HzIconSize.inline),
          ],
        ),
      ),
    );
  }
}

Future<void> showOrtsteilSheet(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _OrtsteilSheet());

class _OrtsteilSheet extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = HorizontTheme.of(context).colors;
    final info = ref.watch(localInfoProvider).value;
    final selected = ref.watch(selectedOrtsteilProvider).value;
    Widget option(String? id, String label) => ListTile(
      title: Text(label),
      selected: id == selected,
      trailing: id == selected
          ? Icon(HorizontSymbols.check, color: c.accentText)
          : null,
      onTap: () async {
        final navigator = Navigator.of(context);
        await ref.read(selectedOrtsteilProvider.notifier).choose(id);
        navigator.pop();
      },
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: HzSpace.s24),
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                HzSpace.s16,
                0,
                HzSpace.s16,
                HzSpace.s8,
              ),
              child: Kennung(l10n.ortsteilTitle),
            ),
            SheetCard(
              rows: [
                option(null, l10n.ortsteilAll),
                for (final o in info?.ortsteile ?? const <Ortsteil>[])
                  option(o.id, o.name),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
