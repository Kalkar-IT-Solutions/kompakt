import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/features/waste/waste_reminders.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The reminder the evening before each pickup. Without a district it
/// cannot be used and says why; on the web it says where it works.
class ReminderSwitch extends ConsumerWidget {
  const new({super.key});

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final colors = HorizontTheme.of(context).colors;
    final denied = AppLocalizations.of(context).wasteReminderDenied;
    final outcome = await ref
        .read(wasteSettingsProvider.notifier)
        .setReminder(isOn: on);
    if (outcome == ReminderSwitchOutcome.denied) {
      messenger.showSnackBar(
        horizontMessageSnackBar(colors, denied, status: HorizontStatus.warning),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(notificationGatewayProvider).isSupported) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
        child: HorizontStatusLine(HorizontStatus.info, l10n.wasteReminderWeb),
      );
    }
    final settings = ref.watch(wasteSettingsProvider).value;
    final hasDistrict = settings?.districtId != null;
    return SwitchRow(
      title: l10n.wasteReminder,
      detail: hasDistrict
          ? l10n.wasteReminderDetail(
              '${wasteReminderHour.toString().padLeft(2, '0')}:00',
            )
          : l10n.wasteReminderNeedsDistrict,
      value: settings?.isReminderOn ?? false,
      onChanged: hasDistrict ? (on) => _toggle(context, ref, on) : null,
    );
  }
}

/// A switch with its title and a sentence in running text, not in the
/// meta voice of list tiles.
class SwitchRow extends StatelessWidget {
  const new({
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String title;
  final String detail;
  final bool value;

  /// Null while the switch cannot be used.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = HorizontTheme.of(context).colors.textMuted;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: HzSpace.s8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: HzSpace.s2),
                  Text(
                    detail,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: HzSpace.s16),
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
