import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/ar_num.dart';
import '../../core/notifications.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'permissions_screen.dart';

/// Notification settings: which reminders the app is allowed to send, when the
/// water nudge goes out, and the sleep window in which it must stay quiet.
///
/// Every time on this screen is 12-hour with صباحاً / مساءً, nothing is typed:
/// both cards use the same two columns of hour buttons with the hour printed
/// beside each one, the water card takes several hours a day, and the sleep
/// card takes the hours he slept and turns them into the window.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _waterOpen = false;

  /// The hours a window covers, so the grid can show them ticked. The window
  /// wraps past midnight, and an empty window covers nothing.
  static Set<int> _windowHours(int from, int to) {
    final hours = <int>{};
    if (from == to) return hours;
    for (var h = 0; h < 24; h++) {
      final m = h * 60;
      final inside = from < to ? (m >= from && m < to) : (m >= from || m < to);
      if (inside) hours.add(h);
    }
    return hours;
  }

  /// Ticking an hour he slept widens the window to take it in; unticking one
  /// already inside pulls the nearer end past it. What gets stored is still the
  /// one window the rest of the app reads, so the card keeps its function.
  void _toggleSleepHour(NotifPrefsNotifier controller, NotifPrefs value, int hour) {
    final from = value.quietFrom;
    final to = value.quietTo;
    final start = hour * 60;
    final end = ((hour + 1) % 24) * 60;
    if (from == to) {
      controller.setQuietFrom(start);
      controller.setQuietTo(end);
      return;
    }
    if (_windowHours(from, to).contains(hour)) {
      final fromSide = (start - from) % 1440;
      final toSide = (to - start) % 1440;
      if (fromSide <= toSide) {
        controller.setQuietFrom(end);
      } else {
        controller.setQuietTo(start);
      }
      return;
    }
    // Outside the window: take the shorter way round to reach the hour.
    final backToStart = (from - end) % 1440;
    final forwardToEnd = (end - to) % 1440;
    if (backToStart <= forwardToEnd) {
      controller.setQuietFrom(start);
    } else {
      controller.setQuietTo(end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    final prefs = ref.watch(notifPrefsProvider);
    final controller = ref.read(notifPrefsProvider.notifier);
    final value = prefs.asData?.value ?? const NotifPrefs();

    String clock(int minutes) {
      final hour24 = (minutes ~/ 60) % 24;
      final minute = minutes % 60;
      final pm = hour24 >= 12;
      var hour12 = hour24 % 12;
      if (hour12 == 0) hour12 = 12;
      final body = '$hour12:${minute.toString().padLeft(2, '0')}';
      final time = arabic ? arDigits(body) : body;
      return '$time ${pm ? (arabic ? 'مساءً' : 'PM') : (arabic ? 'صباحاً' : 'AM')}';
    }

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(arabic ? 'الإشعارات' : 'Notifications')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: [
            SectionHeader(title: arabic ? 'حالة الإشعارات على الموبايل' : 'Notification status'),
            const _HealthCard(),
            const SizedBox(height: Insets.l),
            SectionHeader(title: arabic ? 'التنبيهات' : 'Alerts'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Column(
                children: [
                  _SwitchRow(
                    icon: Icons.timer_outlined,
                    title: arabic ? 'تنبيه انتهاء الراحة' : 'Rest-over alert',
                    subtitle: arabic ? 'يشتغل حتى لو الشاشة مقفولة، وجوّه الجلسة' : 'Fires even with the screen locked, inside a session',
                    value: value.rest,
                    onChanged: controller.setRest,
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  _SwitchRow(
                    icon: Icons.water_drop_outlined,
                    title: arabic ? 'تذكير المية آخر اليوم' : 'End-of-day water nudge',
                    subtitle: arabic
                        ? 'إشعارات الساعة ${value.waterTimes.map(clock).join('، ')}${value.waterTimes.any(value.quietAt) ? '، فيهم وقت جوّه نافذة النوم' : ''}'
                        : 'Notifications at ${value.waterTimes.map(clock).join('، ')}${value.waterTimes.any(value.quietAt) ? ', one lands inside the sleep window' : ''}',
                    value: value.water,
                    onChanged: (on) {
                      setState(() => _waterOpen = on);
                      controller.setWater(on);
                    },
                    onTap: value.water ? () => setState(() => _waterOpen = !_waterOpen) : null,
                    trailingChevron: value.water ? _waterOpen : null,
                  ),
                  if (value.water && _waterOpen) ...[
                    Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                    _HourGrid(
                      arabic: arabic,
                      title: arabic ? 'مواعيد التذكير' : 'Reminder hours',
                      hint: arabic
                          ? 'دوس على كل ساعة عايزه فيها · مفيش كتابة ولا كيبورد'
                          : 'Tap every hour you want · no typing',
                      hours: value.waterTimes.map((m) => (m ~/ 60) % 24).toSet(),
                      onTap: (hour) => controller.toggleWaterHour(hour * 60),
                    ),
                  ],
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
                    subtitle: arabic ? 'مفيش تنبيهات جوّه النافذة دي' : 'No alerts inside this window',
                    value: value.quiet,
                    onChanged: controller.setQuiet,
                  ),
                  Divider(height: 1, indent: 64, color: scheme.outlineVariant),
                  Opacity(
                    opacity: value.quiet ? 1 : 0.45,
                    child: _HourGrid(
                      arabic: arabic,
                      title: arabic ? 'ساعات النوم' : 'Hours slept',
                      hint: arabic
                          ? 'دوس على الساعات اللي نمتها · النافذة من أول ساعة لآخر ساعة'
                          : 'Tap the hours you slept · the window runs from the first to the last',
                      hours: _windowHours(value.quietFrom, value.quietTo),
                      onTap: (hour) => _toggleSleepHour(controller, value, hour),
                      footnote: arabic
                          ? 'النافذة: من ${clock(value.quietFrom)} إلى ${clock(value.quietTo)}'
                          : 'Window: ${clock(value.quietFrom)} → ${clock(value.quietTo)}',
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

/// One grid for both cards: صباحاً on the right, مساءً on the left, twelve hours
/// under each, and any number of them ticked. The hour is printed beside the
/// button and the button itself only carries the choice.
class _HourGrid extends StatelessWidget {
  const _HourGrid({
    required this.arabic,
    required this.title,
    required this.hint,
    required this.hours,
    required this.onTap,
    this.footnote,
  });

  final bool arabic;
  final String title;
  final String hint;

  /// The ticked hours, as hours since midnight.
  final Set<int> hours;
  final ValueChanged<int> onTap;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget column({required bool pm}) {
      final label = pm ? (arabic ? 'مساءً' : 'PM') : (arabic ? 'صباحاً' : 'AM');
      return Expanded(
        child: Column(
          children: [
            Text(label, style: text.labelMedium?.copyWith(color: scheme.primary, letterSpacing: 0)),
            const SizedBox(height: Insets.s),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (var h = 1; h <= 12; h++)
                  _HourCell(
                    hour: h,
                    selected: hours.contains((h % 12) + (pm ? 12 : 0)),
                    arabic: arabic,
                    onTap: () => onTap((h % 12) + (pm ? 12 : 0)),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.l, Insets.m, Insets.l, Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall),
          const SizedBox(height: 2),
          Text(hint, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: Insets.m),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // First child in a right-to-left row sits on the right, so صباحاً
              // leads and مساءً follows it on the left.
              column(pm: false),
              const SizedBox(width: Insets.m),
              column(pm: true),
            ],
          ),
          if (footnote != null) ...[
            const SizedBox(height: Insets.m),
            Text(
              footnote!,
              style: text.bodySmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

/// One hour: the number sits outside, the button under it is empty and only
/// carries the choice.
class _HourCell extends StatelessWidget {
  const _HourCell({required this.hour, required this.selected, required this.arabic, required this.onTap});
  final int hour;
  final bool selected;
  final bool arabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: arabic ? 'الساعة ${arDigits('$hour')}' : '$hour',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              arabic ? arDigits('$hour') : '$hour',
              style: text.titleSmall?.copyWith(
                letterSpacing: 0,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected ? scheme.primary : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? scheme.primary : Colors.transparent,
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outline,
                  width: selected ? 2 : 1.4,
                ),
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
    this.onTap,
    this.trailingChevron,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onTap;

  /// null hides the chevron, false points down (closed), true points up (open).
  final bool? trailingChevron;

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
            if (trailingChevron != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Icon(
                  trailingChevron! ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}


/// What the system says, in his words, with the steps only he can do.
class _HealthCard extends ConsumerWidget {
  const _HealthCard();

  static String _yes(bool value, String arabic) => value ? arabic : 'مقفول';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool arabic = ref.watch(settingsProvider).locale == 'ar';
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AsyncValue<NotificationHealth> health = ref.watch(notificationHealthProvider);
    final NotificationHealth? h = health.asData?.value;
    final bool ok = h?.healthy ?? false;
    final Color tone = ok ? const Color(0xFF39B26B) : const Color(0xFFFFB020);

    Widget line(String label, String value, {bool good = true}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant))),
              Text(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: good ? scheme.onSurface : const Color(0xFFFFB020),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded, color: tone, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ok
                      ? 'الإشعارات شغالة على الموبايل ده'
                      : (h == null ? 'بنتأكد من إعدادات الإشعارات…' : 'الإشعارات مش هتوصل كده'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                onPressed: () => ref.invalidate(notificationHealthProvider),
                icon: const Icon(Icons.refresh_rounded, size: 20),
                tooltip: 'تحديث',
              ),
            ],
          ),
          if (h != null) ...<Widget>[
            const SizedBox(height: 6),
            line('صلاحية الإشعارات', _yes(h.notificationsAllowed, 'مسموحة'), good: h.notificationsAllowed),
            line('المنبهات الدقيقة', _yes(h.exactAllowed, 'مسموحة'), good: h.exactAllowed),
            line('أهمية قناة المية', h.channelImportance, good: h.channelImportance == 'max' || h.channelImportance == 'high'),
            line('تذكيرات مسجلة عند النظام', '${h.scheduled}', good: h.scheduled > 0),
            line('المنطقة الزمنية', h.timezone, good: h.timezone.contains('/')),
            const SizedBox(height: Insets.s),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(sharedAxisRoute(const PermissionsScreen())),
                icon: const Icon(Icons.verified_user_outlined, size: 18),
                label: const Text('أذونات التطبيق'),
              ),
            ),
            if (!h.exactAllowed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'ناقص «المنبهات والتذكيرات». من إعدادات الموبايل: التطبيقات > إدارة التطبيقات > FitEG > أذونات أخرى > المنبهات والتذكيرات، وفعّلها.',
                  style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFFFB020)),
                ),
              ),
            if (!h.notificationsAllowed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'ناقص إذن الإشعارات. من إعدادات الموبايل: التطبيقات > إدارة التطبيقات > FitEG > الإشعارات، وفعّل «الإشعارات» و«إشعارات عائمة» و«إظهار على شاشة القفل».',
                  style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFFFB020)),
                ),
              ),
            if (h.scheduled == 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'مفيش تذكيرات مسجلة عند النظام دلوقتي. دوس «إعادة الجدولة» تحت، ولو فضلت صفر يبقى الموبايل بيمنع التطبيق من الجدولة.',
                  style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFFFB020)),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonal(
                onPressed: () async {
                  final NotifPrefs prefs = ref.read(notifPrefsProvider).asData?.value ?? const NotifPrefs();
                  await ref.read(notifPrefsProvider.notifier).reschedule();
                  ref.invalidate(notificationHealthProvider);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(prefs.water
                        ? 'أعدنا جدولة ${prefs.waterTimes.length} تذكير مية.'
                        : 'تذكير المية مقفول، فعّله الأول.'),
                  ));
                },
                child: const Text('إعادة الجدولة الآن'),
              ),
            ),
          ],
          const SizedBox(height: Insets.s),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 6),
            title: Text('خطوات لازم تعملها بنفسك على HyperOS', style: theme.textTheme.titleSmall),
            children: <Widget>[
              for (final String step in <String>[
                '١. الإعدادات > التطبيقات > إدارة التطبيقات > FitEG > الإشعارات: فعّل الإشعارات، وإشعارات عائمة، وإظهار على شاشة القفل.',
                '٢. نفس المسار > FitEG > «بدء تلقائي»: فعّله.',
                '٣. نفس المسار > FitEG > «توفير البطارية»: اختار «بدون قيود».',
                '٤. الإعدادات > البطارية > توفير طاقة التطبيقات > FitEG > «بدون قيود».',
                '٥. الإعدادات > التطبيقات > إدارة التطبيقات > FitEG > أذونات أخرى > «المنبهات والتذكيرات»: فعّلها.',
                '٦. اقفل التطبيق من قائمة التطبيقات المفتوحة وافتحه تاني، وبعدين دوس «إعادة الجدولة الآن».',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(step, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.5)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
