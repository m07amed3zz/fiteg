import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/first_run_restore_screen.dart';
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
    // The account comes first: signing in is what brings the answers and the
    // days back on a new phone, so the questions wait until we know whether
    // this account already answered them. A phone that already signed in opens
    // straight to the questions or the tabs.
    final signedIn = ref.watch(signedInProvider);
    if (signedIn.asData?.value == false) {
      return SignInScreen(onSignedIn: () => ref.invalidate(signedInProvider));
    }
    // «تعديل البيانات» on the restore screen: the questions open with his saved
    // answers already in the fields, whatever the stored state says.
    if (ref.watch(firstRunStepProvider) == FirstRunStep.editProfile) {
      return OnboardingScreen(
        initial: ref.watch(onboardingEditSeedProvider),
        onDone: () {
          ref.read(firstRunStepProvider.notifier).done();
          ref.read(onboardingEditSeedProvider.notifier).seed(null);
          ref.invalidate(onboardingProvider);
        },
      );
    }
    // The account answered before: offer to bring the answers back instead of
    // asking for them again.
    final pending = ref.watch(pendingProfileProvider);
    if (pending.isLoading) {
      return const AppBackground(
        scene: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (pending.asData?.value != null) return const FirstRunRestoreScreen();
    // Then the questionnaire, once: skipped when the account already carries
    // the answers, which is the whole point of asking after signing in.
    final skipped = ref.watch(onboardingSkippedProvider).asData?.value ?? false;
    final onboarding = ref.watch(onboardingProvider);
    if (!skipped && onboarding.asData?.value.completed == false) {
      return OnboardingScreen(onDone: () => ref.invalidate(onboardingProvider));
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
