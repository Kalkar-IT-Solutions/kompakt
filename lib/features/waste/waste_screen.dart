import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/calendar_file.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/sharer.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/partners/partner_slot_view.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/features/waste/reminder_switch.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/features/waste/waste_reminders.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// Waste: the next pickups first; street and district, the reminder and
/// the source behind them.
class WasteScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final calendar = ref.watch(wasteCalendarProvider);
    final settings = ref.watch(wasteSettingsProvider);
    return DestinationPage(
      kennung: l10n.place,
      title: l10n.navWaste,
      slivers: [
        SliverToBoxAdapter(
          child: switch ((calendar, settings.value)) {
            (AsyncData(value: final c), final WasteSettings s) => _WasteBody(
              calendar: c,
              settings: s,
            ),
            (AsyncError(error: final FetchFailure f), _) => PageSection(
              children: [
                HorizontStatusLine(
                  HorizontStatus.critical,
                  l10n.wasteUnavailable(failureText(f, l10n)),
                ),
              ],
            ),
            _ => PageSection(
              children: [
                HorizontStatusLine(HorizontStatus.neutral, l10n.loading),
              ],
            ),
          },
        ),
        const SliverToBoxAdapter(child: PartnerSlotView(PartnerSlot.waste)),
      ],
    );
  }
}

class _WasteBody extends ConsumerWidget {
  const new({required this.calendar, required this.settings});

  final WasteCalendar calendar;
  final WasteSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final district = calendar.district(settings.districtId);
    final setup = _Setup(calendar: calendar, settings: settings);
    if (district == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageSection(
            children: [
              Text(
                l10n.wasteNoDistrict,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: HzSpace.s16),
            child: AppCard(
              child: Padding(
                padding: const EdgeInsets.all(HzSpace.s16),
                child: setup,
              ),
            ),
          ),
        ],
      );
    }
    final pickups = ref.watch(upcomingPickupsProvider).value;
    final today = CalendarDate.of(ref.watch(clockProvider).now());
    final url = calendar.calendarUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageSection(
          title: l10n.wasteUpcoming,
          children: [
            if (pickups == null)
              HorizontStatusLine(HorizontStatus.neutral, l10n.loading)
            else if (pickups.isEmpty) ...[
              HorizontStatusLine(
                HorizontStatus.info,
                l10n.wasteNoneLeft(district.nameIn(l10n.localeName)),
              ),
              MetaText(l10n.wasteCalendarEnds(f.date(calendar.validTo))),
            ] else
              ShortList(
                // The choice of another district starts a new, short list.
                key: ValueKey(district.id),
                rows: [
                  for (final p in pickups) _PickupRow(pickup: p, today: today),
                ],
              ),
          ],
        ),
        const SizedBox(height: HzSpace.s16),
        const RowCard(rows: [RowInset(child: ReminderSwitch())]),
        Fold(
          // Folds up again once a district is chosen.
          key: ValueKey('setup ${district.id}'),
          title: l10n.wasteSetup,
          brief: district.nameIn(l10n.localeName),
          rows: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: HzSpace.s16),
              child: setup,
            ),
          ],
        ),
        Fold(
          title: l10n.wasteCalendarTitle,
          brief: l10n.wasteCalendarUntil(f.date(calendar.validTo)),
          rows: [
            if (pickups != null && pickups.isNotEmpty)
              ActionRow(
                label: l10n.wasteCalendarFile,
                detail: l10n.wasteCalendarFileDetail,
                symbol: HorizontSymbols.calendarToday,
                onTap: (origin) => _share(ref, l10n, pickups, origin),
              ),
            if (url != null)
              LinkRow(
                link: InfoLink(title: l10n.wasteCalendarPdf, url: url),
              ),
            MetaText(
              l10n.wasteCalendarEnds(f.date(calendar.validTo)),
              padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
            ),
          ],
        ),
      ],
    );
  }

  /// All dates of the district for the user's own calendar, reminding at
  /// the same hour as the app.
  Future<void> _share(
    WidgetRef ref,
    AppLocalizations l10n,
    List<WastePickup> pickups,
    Rect? origin,
  ) => ref
      .read(sharerProvider)
      .calendar(
        'abfall-kalkar.ics',
        calendarFile([
          for (final p in pickups)
            (
              title: p.types.map((t) => t.nameIn(l10n.localeName)).join(', '),
              day: p.date,
              lastDay: null,
              start: null,
              end: null,
              place: null,
              url: null,
              alarmMinutes: (24 - wasteReminderHour) * 60,
            ),
        ], stamp: ref.read(clockProvider).now()),
        origin: origin,
      );
}

/// Street or district, and the rhythms few people have.
class _Setup extends ConsumerWidget {
  const new({required this.calendar, required this.settings});

  final WasteCalendar calendar;
  final WasteSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(wasteSettingsProvider.notifier);
    final district = calendar.district(settings.districtId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StreetSearch(calendar: calendar),
        const SizedBox(height: HzSpace.s16),
        HorizontField(
          label: l10n.wasteDistrict,
          child: HorizontFieldDropdown<String?>(
            value: district?.id,
            items: [
              if (district == null) (null, l10n.wasteDistrictChoose),
              for (final d in calendar.districts)
                (d.id, d.nameIn(l10n.localeName)),
            ],
            onChanged: (id) async {
              if (id != null) await notifier.selectDistrict(id);
            },
          ),
        ),
        if (district != null && calendar.hasOptionalTypes) ...[
          const SizedBox(height: HzSpace.s8),
          SwitchRow(
            title: l10n.wasteOptional,
            detail: l10n.wasteOptionalDetail,
            value: settings.isOptionalShown,
            onChanged: (on) => notifier.showOptional(isShown: on),
          ),
        ],
      ],
    );
  }
}

/// Finds the district by street: type a few letters, tap the street.
class _StreetSearch extends ConsumerStatefulWidget {
  const new({required this.calendar});

  final WasteCalendar calendar;

  @override
  ConsumerState<_StreetSearch> createState() => _StreetSearchState();
}

class _StreetSearchState extends ConsumerState<_StreetSearch> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Chooses the district of a street; its Ortsteil too, when none is
  /// chosen yet, so one street sets up the whole app.
  Future<void> _choose(String districtId, String? ortsteil) async {
    _controller.clear();
    setState(() => _query = '');
    FocusScope.of(context).unfocus();
    final ortsteile = ref.read(selectedOrtsteilProvider.notifier);
    final hasOrtsteil = ref.read(selectedOrtsteilProvider).value != null;
    await ref.read(wasteSettingsProvider.notifier).selectDistrict(districtId);
    if (ortsteil != null && !hasOrtsteil) await ortsteile.choose(ortsteil);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final matches = widget.calendar.findStreets(_query);
    final streets = ref.watch(streetsProvider).value ?? const {};
    final info = ref.watch(localInfoProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HorizontField(
          label: l10n.wasteStreet,
          help: l10n.wasteStreetHelp,
          child: TextField(
            controller: _controller,
            style: theme.field,
            textInputAction: TextInputAction.search,
            autofillHints: const [AutofillHints.streetAddressLine1],
            decoration: InputDecoration(hintText: l10n.wasteStreetHint),
            onChanged: (q) => setState(() => _query = q),
          ),
        ),
        for (final m in matches)
          Semantics(
            button: true,
            child: InkWell(
              onTap: () =>
                  _choose(m.district.id, ortsteilOfStreet(streets, m.street)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: HzSize.row),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: HzSpace.s8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          m.street,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: HzSpace.s8),
                      Text(
                        [
                          ?info
                              ?.ortsteil(ortsteilOfStreet(streets, m.street))
                              ?.name,
                          m.district.nameIn(l10n.localeName),
                        ].join(horizontMetaSeparator),
                        style: horizontTextStyle(
                          HzType.callout,
                          theme.colors.accentText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_query.trim().length >= 2 && matches.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: HzSpace.s8),
            child: HorizontStatusLine(
              HorizontStatus.neutral,
              l10n.wasteStreetNone,
            ),
          ),
      ],
    );
  }
}

/// What is picked up, and when: the day and how far away it is.
class _PickupRow extends StatelessWidget {
  const new({required this.pickup, required this.today});

  final WastePickup pickup;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final formats = formatsFor(Localizations.localeOf(context).toString());
    final days = pickup.date.daysSince(today);
    return MergeSemantics(
      child: RowInset(
        vertical: HzSpace.s12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pickup.types.map((t) => t.nameIn(l10n.localeName)).join(', '),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: HzSpace.s2),
            Text.rich(
              TextSpan(
                text: formats.shortDate(pickup.date),
                children: [
                  TextSpan(
                    text: '$horizontMetaSeparator${l10n.daysUntil(days)}',
                    style: days <= 1
                        ? TextStyle(
                            color: HorizontTheme.of(context).colors.accentText,
                          )
                        : null,
                  ),
                ],
              ),
              style: horizontTextStyle(
                HzType.callout,
                HorizontTheme.of(context).colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
