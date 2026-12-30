import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/appearance.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/features/info/about.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/waste/reminder_switch.dart';
import 'package:kalkar_kompakt/feedback/feedback_entry.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:kalkar_kompakt/shell/ortsteil_button.dart';
import 'package:material_ui/material_ui.dart';

/// Ortsteil, reminder, language, appearance and feedback, then who made the
/// app.
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return DestinationPage(
      kennung: l10n.appTitle,
      title: l10n.settingsTitle,
      slivers: [
        SliverToBoxAdapter(
          child: PageSection(
            children: [
              RowCard(
                rows: [
                  NavRow(
                    label: l10n.ortsteilTitle,
                    value:
                        ref.watch(currentOrtsteilProvider)?.name ??
                        l10n.ortsteilAll,
                    onTap: () => showOrtsteilSheet(context),
                  ),
                  const RowInset(child: ReminderSwitch()),
                ],
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: PageSection(
            title: l10n.languageTitle,
            children: [
              ChoiceBar<AppLanguage>(
                value: ref.watch(languageProvider).value ?? AppLanguage.system,
                options: [
                  (AppLanguage.system, l10n.likeDevice),
                  (AppLanguage.de, 'Deutsch'),
                  (AppLanguage.en, 'English'),
                ],
                onChoose: ref.read(languageProvider.notifier).choose,
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: PageSection(
            title: l10n.appearanceTitle,
            children: [
              ChoiceBar<ThemeMode>(
                value: ref.watch(appearanceProvider).value ?? ThemeMode.system,
                options: [
                  (ThemeMode.system, l10n.likeDevice),
                  (ThemeMode.light, l10n.appearanceLight),
                  (ThemeMode.dark, l10n.appearanceDark),
                ],
                onChoose: ref.read(appearanceProvider.notifier).choose,
              ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: FeedbackSection()),
        const SliverToBoxAdapter(child: AboutSection()),
      ],
    );
  }
}

/// One of a few, side by side: the platform's segmented control. With
/// large text the options stand below each other.
class ChoiceBar<T extends Object> extends StatelessWidget {
  const new({
    required this.value,
    required this.options,
    required this.onChoose,
    super.key,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChoose;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    if (MediaQuery.textScalerOf(context).scale(1) > 1.35) {
      return RowCard(
        rows: [
          for (final (v, label) in options)
            ListTile(
              title: Text(label),
              selected: v == value,
              trailing: v == value
                  ? Icon(HorizontSymbols.check, color: c.accentText)
                  : null,
              onTap: () => onChoose(v),
            ),
        ],
      );
    }
    final style = Theme.of(context).textTheme.bodyMedium;
    if (Theme.of(context).platform == TargetPlatform.iOS && !kIsWeb) {
      return CupertinoSlidingSegmentedControl<T>(
        groupValue: value,
        backgroundColor: c.sunken,
        thumbColor: c.surface,
        onValueChanged: (v) {
          if (v != null) onChoose(v);
        },
        children: {
          for (final (v, label) in options)
            v: Padding(
              padding: const EdgeInsets.symmetric(vertical: HzSpace.s8),
              child: Text(label, style: style?.copyWith(color: c.text)),
            ),
        },
      );
    }
    return SegmentedButton<T>(
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, HzSize.touch),
        textStyle: style,
        selectedBackgroundColor: c.accentTint,
        selectedForegroundColor: c.accentText,
        side: BorderSide(color: c.line),
      ),
      segments: [
        for (final (v, label) in options)
          ButtonSegment(value: v, label: Text(label)),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChoose(s.first),
    );
  }
}
