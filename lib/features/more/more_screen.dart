import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// "Mehr": the areas without a tab of their own.
class MoreScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DestinationPage(
      kennung: l10n.place,
      title: l10n.navMore,
      slivers: [
        SliverToBoxAdapter(
          child: PageSection(
            children: [
              RowCard(
                rows: [
                  for (final area in AppArea.withoutTab)
                    NavRow(
                      label: area.label(l10n),
                      symbol: area.symbol,
                      onTap: () => openArea(context, area.route),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
