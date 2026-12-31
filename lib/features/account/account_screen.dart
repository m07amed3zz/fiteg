import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/google_auth.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/db/dao/profile_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/ui.dart';
import '../settings/notifications_screen.dart';
import 'credits_screen.dart';
import 'profile_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../common/motion.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final profile = ref.watch(profileProvider).asData?.value ?? const Profile();
    final targets = ref.watch(targetsProvider).asData?.value ?? Targets.fallback;
    final controller = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, 32),
          children: [
            const MicroLabel('FitEG'),
            const SizedBox(height: 4),
            Text(l.tabAccount, style: text.displaySmall),
            const SizedBox(height: 10),
            Text(l.accountSubtitle, style: text.bodySmall),
            const SizedBox(height: Insets.l),
            GestureDetector(
              onTap: () => showProfileSheet(context, ref, profile),
              child: AppCard(
                gradient: Brand.amberGradient,
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: Brand.ink.withValues(alpha: 0.10), shape: BoxShape.circle),
                      child: const Icon(Icons.person_rounded, color: Brand.ink, size: 28),
                    ),
                    const SizedBox(width: Insets.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  settings.displayName.isEmpty ? l.profile : settings.displayName,
                                  style: text.titleMedium?.copyWith(color: Brand.ink),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.edit_rounded, color: Brand.inkSoft, size: 15),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            [
                              if (profile.weightKg != null) '${numText(profile.weightKg!, decimals: 1)} كجم',
                              if (profile.heightCm != null) '${numText(profile.heightCm!)} سم',
                              'هدف ${numText(targets.kcal)} سعرة',
                            ].join(' · '),
                            style: text.labelSmall?.copyWith(color: Brand.inkSoft, letterSpacing: 0),
                          ),
                        ],
                      ),
                    ),
                    // forward points left in Arabic, so the glyph is not mirrored
                    const Directionality(
                      textDirection: TextDirection.ltr,
                      child: Icon(Icons.chevron_left_rounded, color: Brand.inkSoft, size: 20),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Insets.m),
            const _GoogleAccountCard(),
            const SizedBox(height: Insets.xl),
            SectionHeader(title: l.settings),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.language_rounded,
                    title: l.language,
                    trailing: _ValueColumn(
                      child: _LanguageToggle(
                        locale: settings.locale,
                        label: settings.locale == 'ar' ? l.english : l.arabic,
                        onTap: () => controller.setLocale(settings.locale == 'ar' ? 'en' : 'ar'),
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  _row(
                    context,
                    icon: Icons.brightness_6_rounded,
                    title: l.theme,
                    trailing: _ValueColumn(
                      child: DropdownButton<String>(
                      isExpanded: true,
                      value: settings.themeMode,
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(Radii.field),
                      onChanged: (v) => v == null ? null : controller.setThemeMode(v),
                      items: [
                        DropdownMenuItem(value: 'system', child: Text(l.themeSystem)),
                        DropdownMenuItem(value: 'light', child: Text(l.themeLight)),
                        DropdownMenuItem(value: 'dark', child: Text(l.themeDark)),
                      ],
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  // Its own page: the alert switches and the sleep window.
                  _row(
                    context,
                    icon: Icons.notifications_none_rounded,
                    title: settings.locale == 'ar' ? 'الإشعارات' : 'Notifications',
                    subtitle: settings.locale == 'ar'
                        ? 'التنبيهات ونافذة النوم'
                        : 'Alerts and the sleep window',
                    trailing: const Icon(Icons.chevron_left, size: 20),
                    onTap: () => Navigator.of(context).push(sharedAxisRoute(const NotificationsScreen())),
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  _row(
                    context,
                    icon: Icons.straighten_rounded,
                    title: l.units,
                    trailing: _ValueColumn(
                      child: DropdownButton<String>(
                      isExpanded: true,
                      value: settings.units,
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(Radii.field),
                      onChanged: (v) => v == null ? null : controller.setUnits(v),
                      items: [
                        DropdownMenuItem(value: 'metric', child: Text(l.unitsMetric)),
                        DropdownMenuItem(value: 'imperial', child: Text(l.unitsImperial)),
                      ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.xl),
            SectionHeader(title: l.about),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.info_rounded,
                    title: settings.locale == 'ar' ? 'إصدار التطبيق' : 'App version',
                    subtitle: 'FitEG 1.0.0',
                    latinSubtitle: true,
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  _row(
                    context,
                    icon: Icons.brush_rounded,
                    title: settings.locale == 'ar' ? 'حقوق الرسومات' : 'Art credits',
                    subtitle: 'MIT, CC BY 4.0, CC0 1.0, CC BY-SA 4.0',
                    latinSubtitle: true,
                    onTap: () => Navigator.of(context).push(sharedAxisRoute(const CreditsScreen())),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, {required IconData icon, required String title, String? subtitle, Widget? trailing, VoidCallback? onTap, bool latinSubtitle = false}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
      child: Row(
        children: [
          IconBadge(icon: icon, size: 38),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (subtitle != null)
                  // A line made of Latin runs is its own LTR paragraph; inside
                  // an RTL paragraph the runs would come out in reverse order.
                  latinSubtitle
                      ? Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                        )
                      : Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
      ),
    );
  }
}

/// Every row's value sits in the same column, so language, theme and units
/// line up instead of drifting with their own widths.
class _ValueColumn extends StatelessWidget {
  const _ValueColumn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 132,
        child: Align(alignment: AlignmentDirectional.centerStart, child: child),
      );
}

/// Language control: a two-state segmented pill, so it reads as a control
/// instead of a mystery mark. The old version drew a Rive mark that rendered
/// as a red dash on device.
class _LanguageToggle extends StatelessWidget {
  const _LanguageToggle({required this.locale, required this.label, required this.onTap});
  final String locale;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arabic = locale == 'ar';
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.pill),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Seg(label: 'عربي', selected: arabic),
            _Seg(label: 'EN', selected: !arabic),
          ],
        ),
      ),
    );
  }
}

class _Seg extends StatelessWidget {
  const _Seg({required this.label, required this.selected});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AnimatedContainer(
      duration: MediaQuery.maybeOf(context)?.disableAnimations ?? false ? Duration.zero : Motion.fast,
      curve: Motion.curve,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? scheme.primary.withValues(alpha: 0.20) : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text(
        label,
        style: text.labelMedium?.copyWith(
          letterSpacing: 0,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Google sign-in through Android Credential Manager: the system sheet lists
/// the accounts on the device, with no browser round trip.
class _GoogleAccountCard extends ConsumerStatefulWidget {
  const _GoogleAccountCard();

  @override
  ConsumerState<_GoogleAccountCard> createState() => _GoogleAccountCardState();
}

class _GoogleAccountCardState extends ConsumerState<_GoogleAccountCard> {
  bool _busy = false;
  GoogleAccount? _account;

  Future<void> _signIn() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final account = await GoogleAuth.signIn();
      if (!mounted) return;
      setState(() => _account = account);
      // Signing in is only useful if the days get backed up, so do both here.
      await ref.read(syncControllerProvider.notifier).startWithToken(account.idToken);
      if (!mounted) return;
      final sync = ref.read(syncControllerProvider);
      messenger.showSnackBar(SnackBar(
        content: Text(sync.message ?? 'تم تسجيل الدخول: ${account.email}'),
      ));
    } on GoogleAuthUnavailable catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(e.reason == 'client_id_missing'
            ? 'تسجيل الدخول بجوجل جاهز، وينقصه معرّف عميل (client ID) من Google Cloud.'
            : 'تسجيل الدخول بجوجل متاح على أندرويد فقط.'),
      ));
    } on GoogleAuthFailure catch (e) {
      if (e.code != 'canceled') {
        messenger.showSnackBar(SnackBar(content: Text('تعذّر تسجيل الدخول بحساب جوجل (${e.code}).')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج؟'),
        content: const Text('سجلك على الجهاز هيفضل زي ما هو. اللي هيقف هو النسخ الاحتياطي للسحابة لحد ما تسجّل الدخول تاني.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(syncControllerProvider.notifier).signOut();
    await ref.read(settingsDaoProvider).save('signed_in', '0');
    ref.invalidate(signedInProvider);
    if (!mounted) return;
    setState(() => _account = null);
  }

  /// One plain sentence about the backup, no icons or codes to decode.
  String _syncLine(SyncStatus sync) {
    if (sync.busy) return 'بيتم النسخ الاحتياطي دلوقتي…';
    final at = sync.lastSync;
    if (at == null) return 'مفيش نسخة احتياطية لسه.';
    final d = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'آخر نسخة: ${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}'
        ' — ${sync.days} يوم محفوظ';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final signed = _account != null;
    final sync = ref.watch(syncControllerProvider);
    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          IconBadge(icon: LucideIcons.mail, color: scheme.primary),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(signed ? _account!.displayName.ifEmpty(_account!.email) : 'حساب جوجل',
                    style: text.titleSmall),
                const SizedBox(height: 2),
                Text(
                  signed
                      ? 'الدخول مفعّل على هذا الجهاز'
                      : 'سجّل الدخول بحساب جوجل الموجود على جهازك، ليُحفظ سجلك في حسابك ويُستعاد على أي جهاز آخر.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                if (signed) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _syncLine(sync),
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
            ],
          ),
          const SizedBox(height: Insets.m),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _busy
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : signed
                    ? Row(children: <Widget>[
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: sync.busy
                              ? null
                              : () => ref.read(syncControllerProvider.notifier).syncNow(),
                          child: const Text('مزامنة الآن'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: sync.busy
                              ? null
                              : () => ref.read(syncControllerProvider.notifier).restoreNow(),
                          child: const Text('استعادة'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _signOut,
                          child: const Text('خروج'),
                        ),
                      ])
                    : PressScale(child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _signIn,
                        child: const Text('دخول'),
                      )),
          ),
        ],
      ),
    );
  }
}


extension _IfEmpty on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
