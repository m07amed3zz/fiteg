import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/google_auth.dart';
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
          ? 'تسجيل الدخول بجوجل مش متظبط على الجهاز ده.'
          : 'تسجيل الدخول بجوجل متاح على أندرويد بس.');
    } on GoogleAuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code == 'canceled'
          ? 'الدخول اتلغى. جرّب تاني وقت ما تحب.'
          : 'تعذّر تسجيل الدخول. جرّب تاني.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'مفيش اتصال بالإنترنت. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Insets.page),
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
                    'سجّل دخولك عشان أيامك تتحفظ وترجع لأي يوم فات من أي جهاز.',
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
                      label: Text(_error == null ? 'الدخول بجوجل' : 'حاول تاني'),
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
                      'استخدام من غير حساب',
                      style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
                const SizedBox(height: Insets.xs),
                Text(
                  'الشغل هيتحفظ على الجهاز، والنسخ الاحتياطي للسحابة هيقف لحد ما تسجّل الدخول.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
