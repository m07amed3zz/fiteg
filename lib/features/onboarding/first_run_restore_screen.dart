import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/sync/sync_dao.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';

/// The step between signing in and the questions.
///
/// When the account already carries his profile, the app does not ask him to
/// type it again and does not quietly overwrite this phone either: it shows
/// what the account holds and offers the three things he can do with it —
/// restore it, edit it, or skip it and carry on.
class FirstRunRestoreScreen extends ConsumerWidget {
  const FirstRunRestoreScreen({super.key});

  Future<void> _take(WidgetRef ref, {required bool edit}) async {
    final dao = SyncDao(ref.read(appDatabaseProvider));
    final doc = await dao.pendingProfile();
    if (doc != null) await dao.applyProfileDocs([doc]);
    await dao.clearPendingProfile();
    _refresh(ref);
    if (edit) {
      // The questions open on the restored answers, so «تعديل» is an edit of
      // what is there, not a blank form.
      final restored = await ref.read(onboardingProvider.future);
      ref.read(onboardingEditSeedProvider.notifier).seed(restored);
      ref.read(firstRunStepProvider.notifier).edit();
    }
  }

  Future<void> _skip(WidgetRef ref) async {
    final dao = SyncDao(ref.read(appDatabaseProvider));
    await dao.clearPendingProfile();
    // Skipping is a real answer: the questions stop coming back until he asks
    // for them from «حسابي».
    await ref.read(settingsDaoProvider).save('onboarding_skipped', '1');
    _refresh(ref);
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(pendingProfileProvider);
    ref.invalidate(onboardingSkippedProvider);
    ref.invalidate(onboardingProvider);
    ref.invalidate(profileProvider);
    ref.invalidate(targetsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final pending = ref.watch(pendingProfileProvider).asData?.value;
    final data = (pending?['data'] as Map?) ?? const {};
    final answers = (data['onboarding'] as Map?) ?? const {};
    final height = (data['height_cm'] as num?)?.toDouble() ?? (answers['heightCm'] as num?)?.toDouble();
    final weight = (data['weight_kg'] as num?)?.toDouble() ?? (answers['weightKg'] as num?)?.toDouble();
    final age = (data['birth_date'] as String?) == null
        ? (answers['age'] as num?)?.toInt()
        : _ageFrom(data['birth_date'] as String);

    return AppBackground(
      scene: true,
      child: Scaffold(
        // Same rule as the sign-in screen: a light theme gets a light surface,
        // so the words stay readable over the photo.
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.transparent
            : scheme.surface.withValues(alpha: 0.92),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Insets.page),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Reveal(
                  child: Container(
                    width: 84,
                    height: 84,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: Brand.amberGradient,
                      borderRadius: BorderRadius.circular(Radii.card),
                      boxShadow: Shadows.glow(Theme.of(context).brightness),
                    ),
                    child: const Icon(LucideIcons.cloudDownload, size: 38, color: Brand.ink),
                  ),
                ),
                const SizedBox(height: Insets.l),
                Reveal(
                  delay: 40,
                  child: Text(
                    'بياناتك موجودة على حسابك',
                    textAlign: TextAlign.center,
                    style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: Insets.s),
                Reveal(
                  delay: 60,
                  child: Text(
                    'لقينا الطول والوزن والعمر محفوظين من قبل. تحب نرجّعهم على الجهاز ده؟',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: Insets.l),
                Reveal(
                  delay: 80,
                  child: AppCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (height != null) _Fact(label: 'الطول', value: '${numText(height)} سم'),
                        if (weight != null) ...[
                          const SizedBox(width: Insets.l),
                          _Fact(label: 'الوزن', value: '${numText(weight, decimals: 1)} كجم'),
                        ],
                        if (age != null) ...[
                          const SizedBox(width: Insets.l),
                          _Fact(label: 'العمر', value: '${numText(age)} سنة'),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Insets.xl),
                Reveal(
                  delay: 100,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _take(ref, edit: false),
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                      icon: const Icon(LucideIcons.rotateCcw, size: 20),
                      label: const Text('استرداد معلوماتي'),
                    ),
                  ),
                ),
                const SizedBox(height: Insets.m),
                Reveal(
                  delay: 120,
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _take(ref, edit: true),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                      icon: const Icon(LucideIcons.pencil, size: 18),
                      label: const Text('تعديل البيانات'),
                    ),
                  ),
                ),
                const SizedBox(height: Insets.s),
                Reveal(
                  delay: 140,
                  child: TextButton(
                    onPressed: () => _skip(ref),
                    child: Text(
                      'تخطي',
                      style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static int? _ageFrom(String birth) {
    final date = DateTime.tryParse(birth);
    if (date == null) return null;
    final now = DateTime.now();
    var years = now.year - date.year;
    if (now.month < date.month || (now.month == date.month && now.day < date.day)) years--;
    return years;
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(label, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0)),
        const SizedBox(height: 2),
        Text(value, style: text.titleMedium),
      ],
    );
  }
}
