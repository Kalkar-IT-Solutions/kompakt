import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart'
    show openLink;
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/info/about.dart' show rulesUrl;
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/local/vereine_screen.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_sheet.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// The club categories the backend takes (community.ts).
const vereinCategories = [
  'Sport',
  'Schützen',
  'Karneval',
  'Musik/Chor',
  'Musik/Tambourcorps',
  'Bruderschaft (kirchlich)',
  'Gilde (kirchlich)',
  'Landfrauen',
  'Feuerwehr',
  'Politik',
  'Sonstiges',
];

/// "Missing an event?" with the button that opens the form; ends a list.
class ReportInvite extends StatelessWidget {
  const new({required this.kind, super.key});

  final ReportKind kind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (question, action) = switch (kind) {
      ReportKind.event => (l10n.reportEventMissing, l10n.reportEventAction),
      ReportKind.roadwork => (l10n.reportRoadMissing, l10n.reportRoadAction),
      ReportKind.verein => (l10n.reportVereinMissing, l10n.reportVereinAction),
      ReportKind.hofladen => (l10n.reportFarmMissing, l10n.reportFarmAction),
      // Corrections start at the entry (CorrectionButton), not here.
      ReportKind.correction => ('', l10n.correctionAction),
    };
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s16),
      child: AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HzSpace.s16,
            vertical: HzSpace.s8,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: HzSpace.s8,
            children: [
              Text(question, style: Theme.of(context).textTheme.bodyLarge),
              TextButton.icon(
                onPressed: () => showReportSheet(context, kind),
                icon: const Icon(HorizontSymbols.add, size: HzIconSize.inline),
                label: Text(action),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showReportSheet(BuildContext context, ReportKind kind) =>
    showAppSheet(context, builder: (_) => ReportSheet(kind: kind));

/// The form for one kind of report. Checks what the backend checks, so a
/// refusal is rare; says thanks and closes after sending.
class ReportSheet extends ConsumerStatefulWidget {
  const new({required this.kind, super.key});

  final ReportKind kind;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

/// Phone numbers, e-mail addresses and links are refused in free text.
final _contact = RegExp(
  r'@|https?:|www\.|\d[\d /-]{5,}\d',
  caseSensitive: false,
);

class _ReportSheetState extends ConsumerState<ReportSheet> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  final _place = TextEditingController();
  final _link = TextEditingController();
  final _note = TextEditingController();
  final _address = TextEditingController();
  CalendarDate? _date;
  TimeOfDay? _time;
  String? _ortsteil;
  String? _category;
  FarmShopKind _farmKind = FarmShopKind.hofladen;
  bool _closed = true;
  bool _sending = false;
  bool _missingDate = false;

  @override
  void initState() {
    super.initState();
    _ortsteil = ref.read(selectedOrtsteilProvider).value;
  }

  @override
  void dispose() {
    _text.dispose();
    _place.dispose();
    _link.dispose();
    _note.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _required(String? v, int max, AppLocalizations l10n) {
    final t = v?.trim() ?? '';
    if (t.length < 3) return l10n.fieldRequired;
    return _optional(t, max, l10n);
  }

  String? _optional(String? v, int max, AppLocalizations l10n) {
    final t = v?.trim() ?? '';
    if (t.length > max) return null;
    return _contact.hasMatch(t) ? l10n.fieldNoContact : null;
  }

  /// Opening hours and addresses have digits; only mail and links are
  /// refused there.
  String? _noLinks(String? v, AppLocalizations l10n) {
    final t = v?.trim() ?? '';
    return RegExp(r'@|https?:|www\.', caseSensitive: false).hasMatch(t)
        ? l10n.fieldNoContact
        : null;
  }

  String? _https(String? v, AppLocalizations l10n) {
    final t = v?.trim() ?? '';
    return t.isEmpty || t.startsWith('https://') ? null : l10n.fieldHttps;
  }

  Map<String, Object?> _payload() {
    String? t(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final time = _time;
    return switch (widget.kind) {
      ReportKind.event => {
        'title': t(_text),
        'date': _date?.toString(),
        if (time != null)
          'time':
              '${time.hour.toString().padLeft(2, '0')}:'
              '${time.minute.toString().padLeft(2, '0')}',
        'place': ?t(_place),
        'ortsteil': ?_ortsteil,
        'url': ?t(_link),
      },
      ReportKind.roadwork => {
        'place': t(_text),
        'closed': _closed,
        'until': ?_date?.toString(),
        'note': ?t(_note),
        'ortsteil': ?_ortsteil,
      },
      ReportKind.verein => {
        'name': t(_text),
        'category': _category,
        'ortsteil': ?_ortsteil,
        'url': ?t(_link),
      },
      ReportKind.hofladen => {
        'name': t(_text),
        'kind': _farmKind.name,
        'products': [
          for (final p in _place.text.split(','))
            if (p.trim().isNotEmpty) p.trim(),
        ],
        'hoursText': ?t(_note),
        'address': ?t(_address),
        'ortsteil': ?_ortsteil,
        'url': ?t(_link),
      },
      ReportKind.correction => const {},
    };
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    if (!(_form.currentState?.validate() ?? false)) return;
    if (widget.kind == ReportKind.event && _date == null) {
      setState(() => _missingDate = true);
      return;
    }
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final colors = HorizontTheme.of(context).colors;
    final navigator = Navigator.of(context);
    final result = await ref
        .read(communityRepositoryProvider)
        .submit(widget.kind, _payload());
    if (!mounted) return;
    setState(() => _sending = false);
    final (text, status) = switch (result) {
      Ok() => (l10n.reportThanks, HorizontStatus.positive),
      Err(failure: StatusFailure(statusCode: 429)) => (
        l10n.reportLimit,
        HorizontStatus.warning,
      ),
      Err(failure: StatusFailure(statusCode: 400)) => (
        l10n.reportRefused,
        HorizontStatus.critical,
      ),
      Err(:final failure) => (
        l10n.reportFailed(failureText(failure, l10n)),
        HorizontStatus.critical,
      ),
    };
    if (result is Ok) navigator.pop();
    messenger.showSnackBar(
      horizontMessageSnackBar(colors, text, status: status),
    );
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider).now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date?.atLocal() ?? now,
      firstDate: now,
      lastDate: now.add(
        Duration(days: widget.kind == ReportKind.event ? 365 : 730),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = CalendarDate.of(picked);
        _missingDate = false;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 18, minute: 0),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final ortsteile =
        ref.watch(localInfoProvider).value?.ortsteile ?? const <Ortsteil>[];
    final title = switch (widget.kind) {
      ReportKind.event => l10n.reportEventAction,
      ReportKind.roadwork => l10n.reportRoadAction,
      ReportKind.verein => l10n.reportVereinAction,
      ReportKind.hofladen => l10n.reportFarmAction,
      ReportKind.correction => l10n.correctionAction,
    };
    const gap = SizedBox(height: HzSpace.s12);
    final date = _date;
    final time = _time;
    final dateButton = OutlinedButton(
      onPressed: _pickDate,
      child: Text(
        date == null
            ? (widget.kind == ReportKind.event
                  ? l10n.fieldDate
                  : l10n.fieldUntil)
            : f.shortDate(date),
      ),
    );
    final fieldStyle = Theme.of(context).textTheme.bodyLarge;
    final ortsteilField = DropdownButtonFormField<String?>(
      initialValue: _ortsteil,
      style: fieldStyle,
      decoration: InputDecoration(labelText: l10n.fieldOrtsteil),
      items: [
        DropdownMenuItem(child: Text(l10n.ortsteilAll)),
        for (final o in ortsteile)
          DropdownMenuItem(value: o.id, child: Text(o.name)),
      ],
      onChanged: (v) => setState(() => _ortsteil = v),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            HzSpace.s16,
            0,
            HzSpace.s16,
            HzSpace.s16,
          ),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: HzSpace.s8),
                Text(
                  l10n.reportRules,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => openLink(context, ref, rulesUrl),
                    child: Text(l10n.rulesTitle),
                  ),
                ),
                gap,
                ...switch (widget.kind) {
                  ReportKind.event => [
                    TextFormField(
                      controller: _text,
                      maxLength: 80,
                      decoration: InputDecoration(labelText: l10n.fieldTitle),
                      validator: (v) => _required(v, 80, l10n),
                    ),
                    Wrap(
                      spacing: HzSpace.s8,
                      runSpacing: HzSpace.s8,
                      children: [
                        dateButton,
                        OutlinedButton(
                          onPressed: _pickTime,
                          child: Text(
                            time == null
                                ? l10n.fieldTime
                                : time.format(context),
                          ),
                        ),
                      ],
                    ),
                    if (_missingDate)
                      Padding(
                        padding: const EdgeInsets.only(top: HzSpace.s4),
                        child: Text(
                          '${l10n.fieldDate}: ${l10n.fieldRequired}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    gap,
                    TextFormField(
                      controller: _place,
                      maxLength: 80,
                      decoration: InputDecoration(labelText: l10n.fieldPlace),
                      validator: (v) => _optional(v, 80, l10n),
                    ),
                    ortsteilField,
                    gap,
                    TextFormField(
                      controller: _link,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(labelText: l10n.fieldLink),
                      validator: (v) => _https(v, l10n),
                    ),
                  ],
                  ReportKind.roadwork => [
                    TextFormField(
                      controller: _text,
                      maxLength: 80,
                      decoration: InputDecoration(labelText: l10n.fieldStreet),
                      validator: (v) => _required(v, 80, l10n),
                    ),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: true,
                          label: Text(l10n.roadClosed),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text(l10n.roadWorks),
                        ),
                      ],
                      selected: {_closed},
                      onSelectionChanged: (s) =>
                          setState(() => _closed = s.first),
                    ),
                    gap,
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: dateButton,
                    ),
                    gap,
                    TextFormField(
                      controller: _note,
                      maxLength: 140,
                      decoration: InputDecoration(labelText: l10n.fieldNote),
                      validator: (v) => _optional(v, 140, l10n),
                    ),
                    ortsteilField,
                  ],
                  ReportKind.verein => [
                    TextFormField(
                      controller: _text,
                      maxLength: 100,
                      decoration: InputDecoration(labelText: l10n.fieldName),
                      validator: (v) => _required(v, 100, l10n),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      style: fieldStyle,
                      decoration: InputDecoration(
                        labelText: l10n.fieldCategory,
                      ),
                      items: [
                        for (final c in vereinCategories)
                          DropdownMenuItem(
                            value: c,
                            child: Text(
                              l10n.vereinCategory(vereinCategoryKey(c)),
                            ),
                          ),
                      ],
                      validator: (v) => v == null ? l10n.fieldRequired : null,
                      onChanged: (v) => setState(() => _category = v),
                    ),
                    gap,
                    ortsteilField,
                    gap,
                    TextFormField(
                      controller: _link,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(labelText: l10n.fieldWebsite),
                      validator: (v) => _https(v, l10n),
                    ),
                  ],
                  ReportKind.hofladen => [
                    TextFormField(
                      controller: _text,
                      maxLength: 80,
                      decoration: InputDecoration(
                        labelText: l10n.fieldFarmName,
                      ),
                      validator: (v) => _required(v, 80, l10n),
                    ),
                    DropdownButtonFormField<FarmShopKind>(
                      initialValue: _farmKind,
                      style: fieldStyle,
                      decoration: InputDecoration(
                        labelText: l10n.fieldCategory,
                      ),
                      items: [
                        for (final k in FarmShopKind.values.where(
                          (k) => k.isFarm,
                        ))
                          DropdownMenuItem(
                            value: k,
                            child: Text(l10n.farmKind(k.name)),
                          ),
                      ],
                      onChanged: (v) => setState(
                        () => _farmKind = v ?? FarmShopKind.hofladen,
                      ),
                    ),
                    gap,
                    TextFormField(
                      controller: _place,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: l10n.fieldProducts,
                      ),
                      validator: (v) => _required(v, 120, l10n),
                    ),
                    TextFormField(
                      controller: _note,
                      maxLength: 100,
                      decoration: InputDecoration(labelText: l10n.fieldHours),
                      validator: (v) => _noLinks(v, l10n),
                    ),
                    TextFormField(
                      controller: _address,
                      maxLength: 100,
                      decoration: InputDecoration(labelText: l10n.fieldAddress),
                      validator: (v) => _noLinks(v, l10n),
                    ),
                    ortsteilField,
                    gap,
                    TextFormField(
                      controller: _link,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(labelText: l10n.fieldWebsite),
                      validator: (v) => _https(v, l10n),
                    ),
                  ],
                  ReportKind.correction => const [],
                },
                const SizedBox(height: HzSpace.s16),
                HorizontSheetActions(
                  onSave: _send,
                  saving: _sending,
                  saveLabel: l10n.reportSend,
                  cancelLabel: l10n.reportCancel,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
