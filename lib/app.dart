import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/appearance.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/features/support/tip_store.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/reminder_sync.dart';
import 'package:kalkar_kompakt/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class KalkarKompaktApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Listens to the store from the start, see [TipJarNotifier].
    ref.listen(tipJarProvider, (_, _) {});
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: ref.watch(appearanceProvider).value ?? ThemeMode.system,
      themeAnimationStyle: AnimationStyle.noAnimation,
      locale: ref.watch(appLocaleProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(appRouterProvider),
      builder: (context, child) =>
          ReminderSync(child: child ?? const SizedBox.shrink()),
    );
  }
}
