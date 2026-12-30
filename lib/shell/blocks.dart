import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// The building blocks of every page: a titled section, a card of rows,
/// and parts that open on a tap. Pages show the one line people come for;
/// everything else waits behind a tap.
class PageSection extends StatelessWidget {
  const new({required this.children, this.title, super.key});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: HzSpace.s24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [if (title case final String t) SectionTitle(t), ...children],
    ),
  );
}

/// The heading over a card, in the accent.
class SectionTitle extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HzSpace.s8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: HorizontTheme.of(context).colors.accentText),
      ),
    ),
  );
}

/// Rows on one card, a hairline between them. Rows bring their own height
/// and side margin ([RowInset]).
class RowCard extends StatelessWidget {
  const new({required this.rows, super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const Divider(height: HzLine.hairline),
          row,
        ],
      ],
    ),
  );
}

/// A [RowCard] in a sheet, with the sheet's side margin.
class SheetCard extends StatelessWidget {
  const new({required this.rows, super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => RowInset(child: RowCard(rows: rows));
}

/// The sections of a page. They all stay built: a lazy list would forget
/// what was opened as soon as it leaves the screen.
class SliverSections extends StatelessWidget {
  const new({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// A name at the start and its value at the end; the value moves below
/// when both do not fit (large text).
class _Ends extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: HzSpace.s12,
    runSpacing: HzSpace.s2,
    children: children,
  );
}

/// The side margin of a row on a card, for rows that bring none.
class RowInset extends StatelessWidget {
  const new({required this.child, this.vertical = 0, super.key});

  final Widget child;
  final double vertical;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: HzSpace.s16, vertical: vertical),
    child: child,
  );
}

/// The first [count] rows on a card and "n weitere anzeigen" below.
class ShortList extends StatefulWidget {
  const new({required this.rows, this.count = 4, super.key});

  final List<Widget> rows;
  final int count;

  @override
  State<ShortList> createState() => _ShortListState();
}

class _ShortListState extends State<ShortList> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    // One more than the limit shows at once: the button would take as much
    // room as the row.
    final isShort = !_isOpen && rows.length > widget.count + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RowCard(rows: isShort ? rows.take(widget.count).toList() : rows),
        if (isShort)
          MoreButton(
            count: rows.length - widget.count,
            onPressed: () => setState(() => _isOpen = true),
          ),
      ],
    );
  }
}

class MoreButton extends StatelessWidget {
  const new({required this.count, required this.onPressed, super.key});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: onPressed,
      iconAlignment: IconAlignment.end,
      icon: const Icon(HorizontSymbols.expandMore, size: HzIconSize.row),
      label: Text(AppLocalizations.of(context).showMore(count)),
    ),
  );
}

/// Rows below it start open: a pin's sheet shows one place, there is
/// nothing to choose from first.
class OpenFolds extends InheritedWidget {
  const new({required this.isOpen, required super.child, super.key});

  final bool isOpen;

  @override
  bool updateShouldNotify(OpenFolds old) => isOpen != old.isOpen;
}

/// What opens and closes: the head is one touch target, its state is read
/// out, the body is built only while open.
class _Folding extends StatefulWidget {
  const new({
    required this.head,
    required this.body,
    this.isOpenAtFirst = false,
    this.trailing,
    super.key,
  });

  final Widget head;
  final WidgetBuilder body;
  final bool isOpenAtFirst;

  /// Beside the head, with a touch target of its own (a star).
  final Widget? trailing;

  @override
  State<_Folding> createState() => _FoldingState();
}

class _FoldingState extends State<_Folding> {
  late bool _isOpen =
      widget.isOpenAtFirst ||
      (context.getInheritedWidgetOfExactType<OpenFolds>()?.isOpen ?? false);

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : HzMotion.base;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                expanded: _isOpen,
                child: InkWell(
                  onTap: () => setState(() => _isOpen = !_isOpen),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: RowInset(
                      vertical: HzSpace.s12,
                      child: Row(
                        children: [
                          Expanded(child: widget.head),
                          const SizedBox(width: HzSpace.s8),
                          ExcludeSemantics(
                            child: AnimatedRotation(
                              turns: _isOpen ? 0.5 : 0,
                              duration: duration,
                              child: Icon(
                                HorizontSymbols.expandMore,
                                size: HzIconSize.row,
                                color: c.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ?widget.trailing,
          ],
        ),
        AnimatedSize(
          duration: duration,
          curve: HzMotion.standard,
          alignment: AlignmentDirectional.topStart,
          child: _isOpen
              ? widget.body(context)
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// A part of a page behind its title and one short value ("Einzelheiten ·
/// Wind 26 km/h"). [rows] stand on the card with hairlines, each with the
/// card's margin.
class Fold extends StatelessWidget {
  const new({
    required this.title,
    required this.rows,
    this.brief,
    this.isOpenAtFirst = false,
    super.key,
  });

  final String title;
  final String? brief;
  final List<Widget> rows;
  final bool isOpenAtFirst;

  @override
  Widget build(BuildContext context) {
    final theme = HorizontTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s8),
      child: AppCard(
        child: _Folding(
          isOpenAtFirst: isOpenAtFirst,
          head: _Ends(
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              if (brief case final String b)
                Text(
                  b,
                  style: horizontTextStyle(
                    HzType.callout,
                    theme.colors.textMuted,
                  ),
                ),
            ],
          ),
          body: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in rows) ...[
                const Divider(height: HzLine.hairline),
                RowInset(child: row),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A row that says name, kind and state; the rest opens below it.
class FoldRow extends StatelessWidget {
  const new({
    required this.title,
    required this.details,
    this.lines = const [],
    this.trailing,
    super.key,
  });

  final String title;

  /// Short lines under the title, always in sight.
  final List<Widget> lines;
  final List<Widget> details;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => _Folding(
    // Open belongs to the entry, not to its place: when a row above goes,
    // the next one must not take over its state.
    key: ValueKey(title),
    trailing: trailing,
    head: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        for (final line in lines) ...[const SizedBox(height: HzSpace.s2), line],
      ],
    ),
    body: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(
        HzSpace.s16,
        0,
        HzSpace.s16,
        HzSpace.s8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: details,
      ),
    ),
  );
}

/// A row that leads somewhere, with the sign of the area on a tinted tile.
class NavRow extends StatelessWidget {
  const new({
    required this.label,
    required this.onTap,
    this.symbol,
    this.value,
    super.key,
  });

  final String label;
  final IconData? symbol;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = HorizontTheme.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: RowInset(
            vertical: HzSpace.s8,
            child: Row(
              children: [
                if (symbol case final IconData s) ...[
                  IconTile(s),
                  const SizedBox(width: HzSpace.s12),
                ],
                Expanded(
                  child: _Ends(
                    children: [
                      Text(label, style: Theme.of(context).textTheme.bodyLarge),
                      if (value case final String v)
                        Text(
                          v,
                          style: horizontTextStyle(
                            HzType.callout,
                            theme.colors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: HzSpace.s8),
                ExcludeSemantics(
                  child: Icon(
                    HorizontSymbols.chevronRight,
                    size: HzIconSize.row,
                    color: theme.colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row on a card that does something here (share, save). [onTap] gets the
/// row's place on the screen: an iPad's share sheet points at it.
class ActionRow extends StatelessWidget {
  const new({
    required this.label,
    required this.symbol,
    required this.onTap,
    this.detail,
    super.key,
  });

  final String label;
  final String? detail;
  final IconData symbol;
  final void Function(Rect? origin) onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: () {
        final box = context.findRenderObject() as RenderBox?;
        onTap(box == null ? null : box.localToGlobal(Offset.zero) & box.size);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: HzSize.row),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodyLarge),
                    if (detail case final String d) MetaText(d),
                  ],
                ),
              ),
              const SizedBox(width: HzSpace.s8),
              ExcludeSemantics(
                child: Icon(
                  symbol,
                  size: HzIconSize.row,
                  color: HorizontTheme.of(context).colors.accentText,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The sign of an area on the accent's tint.
class IconTile extends StatelessWidget {
  const new(this.symbol, {super.key});

  final IconData symbol;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    return ExcludeSemantics(
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.accentTint,
          borderRadius: const BorderRadius.all(Radius.circular(HzSoft.control)),
        ),
        child: Icon(symbol, size: 20, color: c.accentText),
      ),
    );
  }
}

/// A quiet line: a place, a source, a time.
class MetaText extends StatelessWidget {
  const new(this.text, {this.padding = EdgeInsets.zero, super.key});

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(
      text,
      style: horizontTextStyle(
        HzType.callout,
        HorizontTheme.of(context).colors.textMuted,
      ),
    ),
  );
}

/// Where the data of a page come from, at its end.
class SourceNote extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      MetaText(text, padding: const EdgeInsets.only(top: HzSpace.s16));
}
