import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/shell/app_sheet.dart';
import 'package:kalkar_kompakt/theme/app_theme.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Brightness brightness = Brightness.light,
    bool highContrast = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: appTheme(brightness),
      themeAnimationStyle: AnimationStyle.noAnimation,
      home: MediaQuery(
        data: MediaQueryData(highContrast: highContrast),
        child: Scaffold(body: child),
      ),
    ),
  );

  Material paper(WidgetTester tester) => tester.widget<Material>(
    find.ancestor(of: find.text('x'), matching: find.byType(Material)).first,
  );

  testWidgets('a card has no edge by day, one at night and with more '
      'contrast', (tester) async {
    Future<BorderSide> side(Brightness brightness, {bool more = false}) async {
      await show(
        tester,
        const AppCard(child: Text('x')),
        brightness: brightness,
        highContrast: more,
      );
      return (paper(tester).shape! as RoundedRectangleBorder).side;
    }

    expect(await side(Brightness.light), BorderSide.none);
    expect((await side(Brightness.dark)).style, BorderStyle.solid);
    expect((await side(Brightness.light, more: true)).style, BorderStyle.solid);
  });

  testWidgets('the shadow lies outside what the card clips', (tester) async {
    await show(tester, const AppCard(child: Text('x')));
    expect(paper(tester).clipBehavior, Clip.antiAlias);
    expect(paper(tester).shape, isNot(isA<LiftedBorder>()));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is ShapeDecoration &&
            (w.decoration as ShapeDecoration).shape is LiftedBorder,
      ),
      findsOneWidget,
    );
  });

  testWidgets('a sheet closes with the round button', (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              showAppSheet(context, builder: (_) => const Text('inside')),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('inside'), findsOneWidget);
    expect(
      tester.getSize(find.byType(RoundCloseButton)).shortestSide,
      greaterThanOrEqualTo(44),
    );
    await tester.tap(find.byType(RoundCloseButton));
    await tester.pumpAndSettle();
    expect(find.text('inside'), findsNothing);
  });
}
