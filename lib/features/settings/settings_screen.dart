import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../account/credits_screen.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'notifications_screen.dart';
import 'permissions_screen.dart';

/// Everything that is a preference rather than an account: language, theme,
/// units, alerts, and the version and credits. The account screen keeps the
/// account, the backup and signing out.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l.settings)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: [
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
            // Every permission the app needs, with the system page for each.
            _row(
              context,
              icon: Icons.verified_user_outlined,
              title: settings.locale == 'ar' ? 'أذونات التطبيق' : 'App permissions',
              subtitle: settings.locale == 'ar'
                  ? 'الإشعارات، المنبهات، البطارية، البدء التلقائي'
                  : 'Notifications, alarms, battery, autostart',
              trailing: const Icon(Icons.chevron_left, size: 20),
              onTap: () => Navigator.of(context).push(sharedAxisRoute(const PermissionsScreen())),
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
