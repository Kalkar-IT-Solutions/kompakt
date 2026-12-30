import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// A section of Today for one source: its head, then loading, the failure
/// with a retry, or the entries; a failed refresh keeps the entries and
/// says since when they are old.
class TodaySection<T> extends StatelessWidget {
  const new({
    required this.title,
    required this.reading,
    required this.unavailable,
    required this.children,
    required this.onRetry,
    super.key,
  });

  final String? title;
  final AsyncValue<Reading<T>> reading;

  /// The sentence when the source has never answered.
  final String Function(String reason) unavailable;
  final List<Widget> Function(T value) children;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final value = reading.value;
    return PageSection(
      title: title,
      children: [
        ...switch ((value, reading.error)) {
          (final Reading<T> v, _) => [
            if (v.refreshFailure case final FetchFailure failure)
              Padding(
                padding: const EdgeInsets.only(bottom: HzSpace.s8),
                child: HorizontStatusLine(
                  HorizontStatus.warning,
                  '${l10n.notUpdated(failureText(failure, l10n))}'
                  '$horizontMetaSeparator'
                  '${l10n.asOf(f.time(v.fetchedAt))}',
                ),
              ),
            ...children(v.value),
          ],
          (null, final FetchFailure failure) => [
            _Unavailable(
              text: unavailable(failureText(failure, l10n)),
              onRetry: onRetry,
            ),
          ],
          _ => [
            Semantics(
              liveRegion: true,
              child: HorizontStatusLine(HorizontStatus.neutral, l10n.loading),
            ),
          ],
        },
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const new({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HorizontStatusLine(HorizontStatus.critical, text),
        const SizedBox(height: HzSpace.s4),
        TextButton(onPressed: onRetry, child: Text(l10n.retry)),
      ],
    );
  }
}
