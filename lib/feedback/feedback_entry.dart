import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/waste/reminder_switch.dart';
import 'package:kalkar_kompakt/feedback/feedback.dart';
import 'package:kalkar_kompakt/feedback/feedback_log.dart';
import 'package:kalkar_kompakt/feedback/feedback_screenshot.dart';
import 'package:kalkar_kompakt/feedback/feedback_setup.dart';
import 'package:kalkar_kompakt/feedback/feedback_view.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// Call once in `main()`: notes the last steps (fixed words, no content) and
/// asks for news about own reports.
Future<void> startFeedback(ProviderContainer scope) async {
  if (!FeedbackReports.supported) return;
  feedbackScope = scope;
  await FeedbackLog.start();
  final router = scope.read(appRouterProvider);
  router.routerDelegate.addListener(() {
    final path = router.routerDelegate.currentConfiguration.uri.path;
    noteStep(
      'page',
      AppArea.at(path)?.name ?? (path == AppRoutes.more ? 'more' : 'other'),
    );
  });
  unawaited(FeedbackReports.instance.refresh());
}

/// Notes a step for the diagnosis: fixed words, plus a state or a number at
/// most, never what somebody typed or chose for themselves.
void noteStep(String what, [Object? detail]) {
  if (FeedbackReports.supported) FeedbackLog.note(what, detail);
}

/// The section of the settings that opens the feedback, with word of news.
class FeedbackSection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    if (!FeedbackReports.supported) return const SizedBox.shrink();
    // The texts below ask the setup, not the context: without this they stay
    // in the old language when it is switched on the same page.
    Localizations.localeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        FeedbackReports.instance,
        FeedbackScreenshot.changes,
      ]),
      builder: (context, _) => PageSection(
        title: 'Feedback',
        children: [
          Text(
            feedbackText(
              'Etwas stimmt nicht, fehlt oder ist unklar? Schreiben Sie es '
                  'uns, gern mit Bild. Die Antwort lesen Sie hier.',
              'Is something wrong, missing or unclear? Tell us, with a picture '
                  'if you like. You read the answer here.',
            ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: HzSpace.s12),
          RowCard(
            rows: [
              NavRow(
                label: feedbackText('Feedback geben', 'Send feedback'),
                value: FeedbackReports.instance.hasNews
                    ? feedbackText('Neue Antwort', 'New answer')
                    : null,
                // Over the tabs: they must not lead away from a text.
                onTap: () => showFeedback(
                  Navigator.of(context, rootNavigator: true).context,
                ),
              ),
              if (FeedbackScreenshot.supported.value)
                RowInset(
                  child: SwitchRow(
                    title: feedbackText(
                      'Nach einem Bildschirmfoto anbieten',
                      'Offer after a screenshot',
                    ),
                    detail: feedbackText(
                      'Erscheint kurz oben und öffnet das Formular mit dem '
                          'Bild.',
                      'Shows briefly at the top and opens the form with the '
                          'picture.',
                    ),
                    value: FeedbackScreenshot.on.value,
                    onChanged: FeedbackScreenshot.set,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
