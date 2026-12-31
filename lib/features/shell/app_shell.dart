import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_screen.dart';
import '../account/account_screen.dart';
import '../auth/sign_in_screen.dart';
import '../common/app_background.dart';
import '../exercises/exercise_list_screen.dart';
import '../home/home_screen.dart';
import '../nutrition/nutrition_screen.dart';
import '../progress/progress_screen.dart';
import 'app_nav_bar.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  static const _tabs = <Widget>[
    HomeScreen(),
    ExerciseListScreen(),
    NutritionScreen(),
    ProgressScreen(),
    AccountScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final onboarding = ref.watch(onboardingProvider);
    // First launch: the questionnaire comes before the tabs, once.
    if (onboarding.asData?.value.completed == false) {
      return OnboardingScreen(onDone: () => ref.invalidate(onboardingProvider));
    }
    // Then the account: signing in is what backs the days up, so it comes
    // before the tabs. A phone that already signed in opens straight here.
    final signedIn = ref.watch(signedInProvider);
    if (signedIn.asData?.value == false) {
      return SignInScreen(onSignedIn: () => ref.invalidate(signedInProvider));
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
scene: true,
child: AnimatedTabView(index: _index, children: _tabs)),
      bottomNavigationBar: AppNavBar(
        index: _index,
        onSelect: (i) {
          if (i == _index) return;
          setState(() => _index = i);
        },
        items: [
          AppNavItem(icon: LucideIcons.house, label: l.tabHome),
          AppNavItem(icon: LucideIcons.dumbbell, label: l.tabExercises),
          AppNavItem(icon: LucideIcons.utensils, label: l.tabNutrition),
          AppNavItem(icon: LucideIcons.lineChart, label: l.tabProgress),
          AppNavItem(icon: LucideIcons.user, label: l.tabAccount),
        ],
      ),
    );
  }
}
