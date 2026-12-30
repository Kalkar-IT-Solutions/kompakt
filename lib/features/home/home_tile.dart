import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/window_size.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// One tile of the start page: the area's sign and name, the one value
/// people look for and one line more. The whole tile opens the area.
class HomeTile extends StatelessWidget {
  const new({
    required this.area,
    this.value,
    this.text,
    this.note,
    this.status,
    super.key,
  });

  final AppArea area;

  /// A short value in large type (`8,8 °C`, `in 5 Tagen`).
  final String? value;

  /// What the tile says in words, below the value or in its place.
  final String? text;
  final String? note;

  /// A state with its sign ("5 jetzt geöffnet").
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = Theme.of(context).textTheme;
    final c = HorizontTheme.of(context).colors;
    final isLoading =
        value == null && text == null && note == null && status == null;
    return Semantics(
      button: true,
      child: AppCard(
        child: InkWell(
          onTap: () => openArea(context, area.route),
          child: Padding(
            padding: const EdgeInsets.all(HzSpace.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconTile(area.symbol),
                    const SizedBox(width: HzSpace.s8),
                    Expanded(
                      child: Text(area.label(l10n), style: texts.titleSmall),
                    ),
                  ],
                ),
                const SizedBox(height: HzSpace.s12),
                if (isLoading) MetaText(l10n.loading),
                if (value case final String v)
                  Text(v, style: horizontTextStyle(HzType.title1, c.text)),
                if (text case final String t)
                  Text(
                    t,
                    maxLines: value == null ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: value == null ? texts.bodyLarge : texts.bodyMedium,
                  ),
                if (note case final String n) ...[
                  const SizedBox(height: HzSpace.s2),
                  MetaText(n),
                ],
                if (status case final Widget s) ...[
                  const SizedBox(height: HzSpace.s4),
                  s,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The tiles in rows of equal height: two beside each other on a phone,
/// three from 840. With large text a phone shows one per row.
class HomeTileGrid extends StatelessWidget {
  const new({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    const gap = HzSpace.s12;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLargeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;
        final columns = switch (WindowSize.forWidth(constraints.maxWidth)) {
          WindowSize.compact => isLargeText ? 1 : 2,
          WindowSize.medium => 2,
          _ => isLargeText ? 2 : 3,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tiles.length; i += columns) ...[
              if (i > 0) const SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: gap),
                      Expanded(
                        child: j < tiles.length
                            ? tiles[j]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
