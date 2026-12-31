import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'core/nav/route_observer.dart';
import 'features/common/motion.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/app_shell.dart';
import 'l10n/app_localizations.dart';
import 'core/format/ar_num.dart';

class FitEgApp extends ConsumerWidget {
  const FitEgApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    numTextArabic = settings.locale == 'ar';
    return MaterialApp(
      title: 'FitEG',
      debugShowCheckedModeBanner: false,
      locale: Locale(settings.locale),
      supportedLocales: L.supportedLocales,
      localizationsDelegates: L.localizationsDelegates,
      navigatorObservers: [appRouteObserver],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: switch (settings.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      builder: (context, child) {
        // Forui widgets read their theme from here. The palette is switched with
        // the app theme so a converted screen never falls back to forui's default.
        final forui = switch (settings.themeMode) {
          'light' => FTheme.neutral.light.touch,
          'dark' => FTheme.neutral.dark.touch,
          _ => MediaQuery.platformBrightnessOf(context) == Brightness.dark
              ? FTheme.neutral.dark.touch
              : FTheme.neutral.light.touch,
        };
        reduceMotionForRoute = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        return FTheme(data: forui, child: child ?? const SizedBox.shrink());
      },
      home: const AppShell(),
    );
  }
}
