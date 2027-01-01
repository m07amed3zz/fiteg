import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/google_auth.dart';
import '../../core/motion_flag.dart';
import '../../core/providers.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';

/// The first thing after the welcome screens: one button, one reason.
///
/// Signing in is what backs the days up, so it comes before the tabs instead of
/// hiding inside the account screen. A phone that already signed in never sees
/// this again, and a failed attempt says so in plain Arabic and offers the
/// button again.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _busy = false;
  String? _error;

  /// The screen speaks whichever language is set right now, so the toggle above
  /// it changes this page before anything is signed in.
  bool get _arabic => ref.read(settingsProvider).locale == 'ar';

  /// Marks this phone as set up without an account, so the shell opens the
  /// tabs and never asks again.
  Future<void> _useOffline() async {
    setState(() => _busy = true);
    await ref.read(settingsDaoProvider).save('signed_in', '1');
    await ref.read(settingsDaoProvider).save('offline_mode', '1');
    ref.invalidate(signedInProvider);
    if (!mounted) return;
    widget.onSignedIn();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await GoogleAuth.signIn();
      await ref.read(syncControllerProvider.notifier).startWithToken(account.idToken);
      await ref.read(settingsDaoProvider).save('signed_in', '1');
      ref.invalidate(signedInProvider);
      if (mounted) widget.onSignedIn();
    } on GoogleAuthUnavailable catch (e) {
      if (!mounted) return;
      setState(() => _error = e.reason == 'client_id_missing'
          ? (_arabic ? 'تسجيل الدخول بجوجل مش متظبط على الجهاز ده.' : 'Google sign-in is not set up on this device.')
          : (_arabic ? 'تسجيل الدخول بجوجل متاح على أندرويد بس.' : 'Google sign-in works on Android only.'));
    } on GoogleAuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code == 'canceled'
          ? (_arabic ? 'الدخول اتلغى. جرّب تاني وقت ما تحب.' : 'Sign-in cancelled. Try again whenever you like.')
          : (_arabic ? 'تعذّر تسجيل الدخول. جرّب تاني.' : 'Could not sign in. Try again.'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = _arabic ? 'مفيش اتصال بالإنترنت. جرّب تاني.' : 'No internet connection. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isArabic = ref.watch(settingsProvider).locale == 'ar';

    return AppBackground(
      scene: true,
      child: Scaffold(
        // In light mode the photo would leave dark text on a dark picture, so
        // the screen sits on the theme's own surface instead. Dark mode keeps
        // the photo, which the text already reads against.
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.transparent
            : scheme.surface.withValues(alpha: 0.92),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Insets.page),
            child: Column(
              children: [
                const _StartControls(),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                Reveal(
                  child: Container(
                    width: 92,
                    height: 92,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: Brand.amberGradient,
                      borderRadius: BorderRadius.circular(Radii.card),
                      boxShadow: Shadows.glow(Theme.of(context).brightness),
                    ),
                    child: const Icon(LucideIcons.dumbbell, size: 42, color: Brand.ink),
                  ),
                ),
                const SizedBox(height: Insets.l),
                Reveal(
                  delay: 40,
                  child: Text('FitEG', style: text.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: Insets.s),
                Reveal(
                  delay: 60,
                  child: Text(
                    isArabic
                        ? 'سجّل دخولك عشان أيامك تتحفظ وترجع لأي يوم فات من أي جهاز.'
                        : 'Sign in so your days are saved and you can come back to any past day from any device.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: Insets.xxl),
                if (_error != null) ...[
                  Reveal(
                    child: Container(
                      padding: const EdgeInsets.all(Insets.m),
                      decoration: BoxDecoration(
                        color: scheme.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(Radii.card),
                        border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
                      ),
                      child: Text(_error!, style: text.bodySmall?.copyWith(color: scheme.onSurface)),
                    ),
                  ),
                  const SizedBox(height: Insets.m),
                ],
                Reveal(
                  delay: 80,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _signIn,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(LucideIcons.mail, size: 20),
                      label: Text(_error == null
                          ? (isArabic ? 'الدخول بجوجل' : 'Sign in with Google')
                          : (isArabic ? 'حاول تاني' : 'Try again')),
                    ),
                  ),
                ),
                const SizedBox(height: Insets.m),
                // The app works with no account at all: the days stay on the
                // phone and the backup simply stays off until he signs in.
                Reveal(
                  delay: 140,
                  child: TextButton(
                    onPressed: _busy ? null : _useOffline,
                    child: Text(
                      isArabic ? 'استخدام من غير حساب' : 'Use without an account',
                      style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
                const SizedBox(height: Insets.xs),
                Text(
                  isArabic
                      ? 'الشغل هيتحفظ على الجهاز، والنسخ الاحتياطي للسحابة هيقف لحد ما تسجّل الدخول.'
                      : 'Your work stays on this phone, and cloud backup waits until you sign in.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The two switches he asked for before signing in: the language of the whole
/// app, and the theme (light, dark, or whatever the phone is on).
///
/// Both write to the same settings the rest of the app reads, so the choice
/// made here is already in force after signing in, and the screen in front of
/// him changes the moment he taps.
class _StartControls extends ConsumerWidget {
  const _StartControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return Row(
      children: [
        _Segment(
          options: const [('ar', 'العربية'), ('en', 'English')],
          selected: settings.locale,
          onPick: controller.setLocale,
        ),
        const Spacer(),
        _IconSwitch(
          options: const [
            ('light', LucideIcons.sun, 'فاتح'),
            ('dark', LucideIcons.moon, 'غامق'),
            ('system', LucideIcons.smartphone, 'افتراضي'),
          ],
          selected: settings.themeMode,
          onPick: controller.setThemeMode,
        ),
      ],
    );
  }
}

/// Two words side by side, the chosen one on the amber pill.
class _Segment extends StatelessWidget {
  const _Segment({required this.options, required this.selected, required this.onPick});
  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (code, label) in options)
            GestureDetector(
              onTap: () => onPick(code),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: MotionFlag.freeze ? Duration.zero : const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: code == selected ? Brand.amberGradient : null,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Text(
                  label,
                  style: text.labelMedium?.copyWith(
                    letterSpacing: 0,
                    color: code == selected ? Brand.ink : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Three small round buttons: sun, moon, and "whatever the phone does".
class _IconSwitch extends StatelessWidget {
  const _IconSwitch({required this.options, required this.selected, required this.onPick});
  final List<(String, IconData, String)> options;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (mode, icon, label) in options)
            Semantics(
              button: true,
              selected: mode == selected,
              label: label,
              child: GestureDetector(
                onTap: () => onPick(mode),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: MotionFlag.freeze ? Duration.zero : const Duration(milliseconds: 180),
                  width: 34,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: mode == selected ? Brand.amberGradient : null,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: mode == selected ? Brand.ink : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
