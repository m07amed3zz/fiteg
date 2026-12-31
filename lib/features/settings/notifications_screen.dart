import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/ui.dart';

/// Notification settings: which reminders the app is allowed to send, and the
/// sleep window in which it must stay quiet.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    final prefs = ref.watch(notifPrefsProvider);
    final controller = ref.read(notifPrefsProvider.notifier);
    final value = prefs.asData?.value ?? const NotifPrefs();

    String clock(int minutes) {
      final h = (minutes ~/ 60) % 24;
      final m = minutes % 60;
      final two = (int n) => n.toString().padLeft(2, '0');
      return arabic ? arDigits('${two(h)}:${two(m)}') : '${two(h)}:${two(m)}';
    }

    Future<void> pick({required bool from}) async {
      final current = from ? value.quietFrom : value.quietTo;
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        ),
      );
      if (picked == null) return;
      final minutes = picked.hour * 60 + picked.minute;
      if (from) {
        await controller.setQuietFrom(minutes);
      } else {
        await controller.setQuietTo(minutes);
      }
    }

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(arabic ? 'الإشعارات' : 'Notifications')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: [
            SectionHeader(title: arabic ? 'التنبيهات' : 'Alerts'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Column(
                children: [
                  _SwitchRow(
                    icon: Icons.timer_outlined,
                    title: arabic ? 'تنبيه انتهاء الراحة' : 'Rest-over alert',
                    subtitle: arabic ? 'يشتغل حتى لو الشاشة مقفولة' : 'Fires even with the screen locked',
                    value: value.rest,
                    onChanged: controller.setRest,
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  _SwitchRow(
                    icon: Icons.water_drop_outlined,
                    title: arabic ? 'تذكير المية آخر اليوم' : 'End-of-day water nudge',
                    subtitle: arabic ? 'تنبيه واحد لو المية أقل من ٦٠٪' : 'One nudge if water is under 60%',
                    value: value.water,
                    onChanged: controller.setWater,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.xl),
            SectionHeader(title: arabic ? 'نافذة النوم' : 'Sleep window'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Column(
                children: [
                  _SwitchRow(
                    icon: Icons.bedtime_outlined,
                    title: arabic ? 'اسكت في وقت النوم' : 'Stay quiet while I sleep',
                    subtitle: arabic
                        ? 'مفيش تنبيهات جوه النافذة دي'
                        : 'No alerts inside this window',
                    value: value.quiet,
                    onChanged: controller.setQuiet,
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  Opacity(
                    opacity: value.quiet ? 1 : 0.45,
                    child: Column(
                      children: [
                        _TimeRow(
                          icon: Icons.dark_mode_outlined,
                          title: arabic ? 'من' : 'From',
                          value: clock(value.quietFrom),
                          onTap: value.quiet ? () => pick(from: true) : null,
                        ),
                        Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                        _TimeRow(
                          icon: Icons.light_mode_outlined,
                          title: arabic ? 'إلى' : 'To',
                          value: clock(value.quietTo),
                          onTap: value.quiet ? () => pick(from: false) : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.m),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      arabic
                          ? 'النافذة بتلف على اليوم: لو «من» بعد «إلى» يبقى التنبيه مسموح في النص بس.'
                          : 'The window wraps midnight: when From is later than To, alerts only fire in between.',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
      child: Row(
        children: [
          Icon(icon, size: 22, color: scheme.primary),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall?.copyWith(color: scheme.onSurface)),
                const SizedBox(height: 2),
                Text(subtitle, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.icon, required this.title, required this.value, this.onTap});

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
        child: Row(
          children: [
            Icon(icon, size: 22, color: scheme.onSurfaceVariant),
            const SizedBox(width: Insets.m),
            Expanded(child: Text(title, style: text.titleSmall?.copyWith(color: scheme.onSurface))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(Radii.chip),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(value, style: text.titleSmall?.copyWith(color: scheme.primary)),
            ),
          ],
        ),
      ),
    );
  }
}
