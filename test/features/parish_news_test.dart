import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/parish_news.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  test('reads the backend answer', () {
    final news = parseParishNews({
      'news': [
        {
          'title': 'Sonntagsmesse in St. Lambertus bereits um 9.30 Uhr',
          'date': '2026-10-22',
          'url': 'https://www.katholisch-kalkar.de/x',
        },
        {'title': 'Ohne Datum', 'url': 'https://www.katholisch-kalkar.de/y'},
      ],
      'bulletin': {
        'url': 'https://www.katholisch-kalkar.de/gemakt_22.10.2026.pdf',
        'date': '2026-10-22',
      },
    })!;
    expect(news.news, hasLength(1));
    expect(news.news.single.date, const CalendarDate(2026, 10, 22));
    expect(news.bulletin?.url.path, '/gemakt_22.10.2026.pdf');
  });

  testWidgets('info shows the bulletin and the newest items', (tester) async {
    await pumpApp(
      tester,
      size: const Size(375, 3000),
      route: AppRoutes.info,
      overrides: testOverrides(
        ortsteil: 'appeldorn',
        parishNews: Ok(
          ParishNews(
            news: [
              InfoLink(
                title: 'Sonntagsmesse in St. Lambertus bereits um 9.30 Uhr',
                url: Uri.parse('https://www.katholisch-kalkar.de/x'),
                date: const CalendarDate(2026, 10, 22),
              ),
            ],
            bulletin: InfoLink(
              title: 'Gemeinde aktuell',
              url: Uri.parse('https://www.katholisch-kalkar.de/g.pdf'),
              date: const CalendarDate(2026, 10, 22),
            ),
          ),
        ),
      ),
    );
    await unfold(tester, 'Vor Ort');
    expect(find.text('Aus den Pfarreien'), findsOneWidget);
    expect(find.text('Gemeinde aktuell vom 22. Oktober 2026 (PDF)'), findsOne);
    expect(
      find.text('Sonntagsmesse in St. Lambertus bereits um 9.30 Uhr'),
      findsOneWidget,
    );
  });

  testWidgets('without an answer the section stays away', (tester) async {
    await pumpApp(tester, size: const Size(375, 3000), route: AppRoutes.info);
    await unfold(tester, 'Vor Ort');
    expect(find.text('Aus den Pfarreien'), findsNothing);
  });
}
