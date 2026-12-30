import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

final Uri _site = Uri.https('kalkar-it.de', '/kompakt/');
final Uri _imprint = Uri.https('kalkar-it.de', '/kompakt/impressum/');
final Uri _privacy = Uri.https('kalkar-it.de', '/kompakt/datenschutz/');
final Uri _privacyEn = Uri.https('kalkar-it.de', '/kompakt/privacy/');
final Uri rulesUrl = Uri.https('kalkar-it.de', '/kompakt/nutzungsregeln/');

/// Who made the app, that it is not the town's, where its data come from
/// and how old the facts are.
class AboutSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final asOf = ref.watch(townInfoProvider).value?.asOf;
    final body = Theme.of(context).textTheme.bodyMedium;
    Widget text(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(t, style: body),
    );
    return PageSection(
      title: l10n.infoAbout,
      children: [
        // In sight at once, not behind a tap: whose app this is not.
        Text(l10n.infoNotOfficial, style: body),
        Padding(
          padding: const EdgeInsets.only(top: HzSpace.s12),
          child: RowCard(
            rows: [
              NavRow(
                label: l10n.sourcesTitle,
                symbol: HorizontSymbols.hub,
                onTap: () => openArea(context, AppRoutes.sources),
              ),
              NavRow(
                label: l10n.supportTitle,
                symbol: HorizontSymbols.volunteerActivism,
                onTap: () => openArea(context, AppRoutes.support),
              ),
            ],
          ),
        ),
        Fold(
          title: l10n.privacyTitle,
          brief: l10n.privacyBrief,
          rows: [text(l10n.infoAttribution), text(l10n.infoPrivacy)],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: RowCard(
            rows: [
              NavRow(
                label: l10n.projectOf,
                onTap: () => openLink(context, ref, _site),
              ),
              NavRow(
                label: l10n.imprintTitle,
                onTap: () => openLink(context, ref, _imprint),
              ),
              NavRow(
                label: l10n.privacyPolicyTitle,
                onTap: () => openLink(
                  context,
                  ref,
                  Localizations.localeOf(context).languageCode == 'de'
                      ? _privacy
                      : _privacyEn,
                ),
              ),
              NavRow(
                label: l10n.rulesTitle,
                onTap: () => openLink(context, ref, rulesUrl),
              ),
              NavRow(
                label: l10n.licencesTitle,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appTitle,
                ),
              ),
            ],
          ),
        ),
        if (asOf != null) SourceNote(l10n.infoAsOf(f.date(asOf))),
      ],
    );
  }
}
