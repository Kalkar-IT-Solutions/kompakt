import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// A slot at the end of a page: the partner, labelled „Anzeige“, or, when
/// free and wanted there, a quiet invitation for local businesses. Nothing
/// when there is neither, or while the slots are switched off
/// ([partnersEnabledProvider]).
class PartnerSlotView extends ConsumerWidget {
  const new(this.slot, {super.key});

  final PartnerSlot slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(partnersEnabledProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final board = ref.watch(partnerBoardProvider).value;
    final partner = ref.watch(partnerInSlotProvider(slot));
    final contact = board?.contact;
    final vacant = board?.vacancySlots.contains(slot) ?? false;
    final (String title, String text, Uri? url, String action) = switch ((
      partner,
      contact,
    )) {
      (final Partner p, _) => (
        p.name,
        p.textIn(l10n.localeName),
        p.url,
        l10n.partnerVisit,
      ),
      (null, final Uri c) when vacant => (
        l10n.partnerVacancyTitle,
        l10n.partnerVacancyText,
        c,
        l10n.partnerVacancyAction,
      ),
      _ => ('', '', null, ''),
    };
    if (url == null) return const SizedBox.shrink();
    final theme = HorizontTheme.of(context);
    final isVacancy = partner == null;
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s32),
      child: Semantics(
        container: true,
        label: l10n.partnerLabel,
        child: AppCard(
          child: InkWell(
            onTap: () => openLink(context, ref, url),
            child: Padding(
              padding: const EdgeInsets.all(HzSpace.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Kennung(l10n.partnerLabel),
                  const SizedBox(height: HzSpace.s8),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isVacancy ? theme.colors.textMuted : null,
                    ),
                  ),
                  const SizedBox(height: HzSpace.s4),
                  Text(
                    text,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: theme.colors.textMuted),
                  ),
                  const SizedBox(height: HzSpace.s8),
                  Text(
                    action,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: theme.colors.accentText),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
