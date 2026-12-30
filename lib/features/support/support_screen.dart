import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/support/tip_store.dart';
import 'package:kalkar_kompakt/feedback/feedback.dart';
import 'package:kalkar_kompakt/feedback/feedback_view.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

final Uri _code = Uri.https('github.com', '/Kalkar-IT-Solutions/kompakt');

/// That everything is there for everyone, a voluntary tip where the store
/// offers one, and the ways to help without money. The app never asks for
/// it by itself.
class SupportScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final jar = ref.watch(tipJarProvider).value;
    final donation = ref.watch(donationUrlProvider);
    return DestinationPage(
      kennung: l10n.appTitle,
      title: l10n.supportTitle,
      slivers: [
        SliverSections(
          children: [
            const SizedBox(height: HzSpace.s16),
            RowCard(rows: [_Promise(l10n: l10n)]),
            if (jar != null && jar.offers.isNotEmpty) _Tips(jar: jar),
            PageSection(
              title: l10n.supportHelp,
              children: [
                RowCard(
                  rows: [
                    if (donation != null)
                      NavRow(
                        label: l10n.supportCoffee,
                        symbol: HorizontSymbols.localCafe,
                        onTap: () => openLink(context, ref, donation),
                      ),
                    NavRow(
                      label: l10n.supportReport,
                      symbol: HorizontSymbols.editNote,
                      onTap: () => openArea(context, AppRoutes.report),
                    ),
                    if (FeedbackReports.supported)
                      NavRow(
                        label: l10n.supportFeedback,
                        symbol: HorizontSymbols.feedback,
                        onTap: () => showFeedback(
                          Navigator.of(context, rootNavigator: true).context,
                        ),
                      ),
                    NavRow(
                      label: l10n.supportCode,
                      symbol: HorizontSymbols.dataObject,
                      onTap: () => openLink(context, ref, _code),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Promise extends StatelessWidget {
  const new({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) => RowInset(
    vertical: HzSpace.s16,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconTile(HorizontSymbols.volunteerActivism),
        const SizedBox(width: HzSpace.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.supportHeadline,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: HzSpace.s4),
              Text(
                l10n.supportText,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Tips extends ConsumerWidget {
  const new({required this.jar});

  final TipJar jar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PageSection(
      title: l10n.supportTips,
      children: [
        RowCard(
          rows: [
            for (final offer in jar.offers)
              NavRow(
                label: switch (offer.tip) {
                  Tip.small => l10n.supportSmall,
                  Tip.medium => l10n.supportMedium,
                  Tip.large => l10n.supportLarge,
                },
                symbol: switch (offer.tip) {
                  Tip.small => HorizontSymbols.localCafe,
                  Tip.medium => HorizontSymbols.icecream,
                  Tip.large => HorizontSymbols.restaurant,
                },
                value: offer.price,
                onTap: () =>
                    unawaited(ref.read(tipJarProvider.notifier).buy(offer.tip)),
              ),
          ],
        ),
        Semantics(
          liveRegion: true,
          child: SourceNote(switch (jar.last) {
            TipOutcome.paid => l10n.supportThanks,
            TipOutcome.pending => l10n.supportPending,
            TipOutcome.failed => l10n.supportFailed,
            TipOutcome.cancelled ||
            null => '${l10n.supportOnce} ${l10n.supportStore}',
          }),
        ),
      ],
    );
  }
}
