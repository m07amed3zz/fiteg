import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/ui.dart';

/// Notification settings: which reminders the app is allowed to send, when the
/// water nudge goes out, and the sleep window in which it must stay quiet.
///
/// Every time on this screen is 12-hour with صباحاً / مساءً, nothing is typed:
/// the water time is picked from two columns of empty buttons with the hour
/// printed beside each one, and the sleep window is dragged on a 24-hour bar.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _waterOpen = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
                        ? 'إشعار الساعة ${clock(value.waterTime)}${value.quietAt(value.waterTime) ? ' · جوّه نافذة النوم' : ''}'
                        : 'A notification at ${clock(value.waterTime)}${value.quietAt(value.waterTime) ? ' · inside the sleep window' : ''}',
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
                    _WaterTimePicker(
                      arabic: arabic,
                      minutes: value.waterTime,
                      onPick: controller.setWaterTime,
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
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.l, Insets.m, Insets.l, Insets.m),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(arabic ? 'من' : 'From', style: text.titleSmall),
                              _TimePill(text: clock(value.quietFrom)),
                            ],
                          ),
                          const SizedBox(height: Insets.m),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(arabic ? 'إلى' : 'To', style: text.titleSmall),
                              _TimePill(text: clock(value.quietTo)),
                            ],
                          ),
                          const SizedBox(height: Insets.l),
                          _DayWindowBar(
                            from: value.quietFrom,
                            to: value.quietTo,
                            enabled: value.quiet,
                            arabic: arabic,
                            onFrom: controller.setQuietFrom,
                            onTo: controller.setQuietTo,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            arabic
                                ? 'اسحب طرفي النافذة · بتلف على اليوم لو «من» بعد «إلى»'
                                : 'Drag either end · the window wraps past midnight',
                            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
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

class _TimePill extends StatelessWidget {
  const _TimePill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
      ),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: scheme.primary)),
    );
  }
}

/// The water time: صباحاً on the right, مساءً on the left, twelve buttons under
/// each with the hour printed outside the button. The button itself is empty;
/// its fill and border say which hour is chosen.
class _WaterTimePicker extends StatelessWidget {
  const _WaterTimePicker({required this.arabic, required this.minutes, required this.onPick});
  final bool arabic;
  final int minutes;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final hour24 = minutes ~/ 60;
    final isPm = hour24 >= 12;
    var hour12 = hour24 % 12;
    if (hour12 == 0) hour12 = 12;

    Widget column({required bool pm}) {
      final title = pm ? (arabic ? 'مساءً' : 'PM') : (arabic ? 'صباحاً' : 'AM');
      return Expanded(
        child: Column(
          children: [
            Text(title, style: text.labelMedium?.copyWith(color: scheme.primary, letterSpacing: 0)),
            const SizedBox(height: Insets.s),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (var h = 1; h <= 12; h++)
                  _HourCell(
                    hour: h,
                    selected: isPm == pm && hour12 == h,
                    arabic: arabic,
                    onTap: () => onPick(((h % 12) + (pm ? 12 : 0)) * 60),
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
          Text(arabic ? 'وقت التذكير' : 'Reminder time', style: text.titleSmall),
          const SizedBox(height: 2),
          Text(
            arabic ? 'اختار الساعة بالضغط، مفيش كتابة ولا كيبورد' : 'Pick the hour by tapping, no typing',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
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

/// The sleep window on a 24-hour bar: two ends he drags, the window between
/// them painted amber, and the wrap past midnight drawn as two pieces.
class _DayWindowBar extends StatefulWidget {
  const _DayWindowBar({
    required this.from,
    required this.to,
    required this.enabled,
    required this.arabic,
    required this.onFrom,
    required this.onTo,
  });

  final int from;
  final int to;
  final bool enabled;
  final bool arabic;
  final ValueChanged<int> onFrom;
  final ValueChanged<int> onTo;

  @override
  State<_DayWindowBar> createState() => _DayWindowBarState();
}

class _DayWindowBarState extends State<_DayWindowBar> {
  bool _draggingFrom = true;

  int _minutesAt(double dx, double width) {
    final ratio = (dx / width).clamp(0.0, 1.0);
    return (ratio * 1440).round();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fromF = widget.from / 1440;
    final toF = widget.to / 1440;
    final wraps = widget.to <= widget.from;

    String label(int minutes) {
      final h24 = (minutes ~/ 60) % 24;
      final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
      final suffix = h24 >= 12 ? (widget.arabic ? 'م' : 'PM') : (widget.arabic ? 'ص' : 'AM');
      final value = widget.arabic ? arDigits('$h12') : '$h12';
      return '$value $suffix';
    }

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) {
                // The end nearer the finger is the one that moves.
                final x = d.localPosition.dx;
                final dFrom = (x - fromF * width).abs();
                final dTo = (x - toF * width).abs();
                _draggingFrom = dFrom <= dTo;
              },
              onHorizontalDragUpdate: widget.enabled
                  ? (d) {
                      final m = _minutesAt(d.localPosition.dx, width);
                      if (_draggingFrom) {
                        widget.onFrom(m);
                      } else {
                        widget.onTo(m);
                      }
                    }
                  : null,
              onTapDown: widget.enabled
                  ? (d) {
                      final m = _minutesAt(d.localPosition.dx, width);
                      final dFrom = (d.localPosition.dx - fromF * width).abs();
                      final dTo = (d.localPosition.dx - toF * width).abs();
                      if (dFrom <= dTo) {
                        widget.onFrom(m);
                      } else {
                        widget.onTo(m);
                      }
                    }
                  : null,
              child: SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 26,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(Radii.pill),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                    ),
                    // The window itself, in one piece or two when it wraps.
                    if (!wraps)
                      Positioned(
                        left: fromF * width,
                        width: (toF - fromF) * width,
                        child: _WindowSpan(color: scheme.primary),
                      )
                    else ...[
                      Positioned(left: 0, width: toF * width, child: _WindowSpan(color: scheme.primary)),
                      Positioned(left: fromF * width, width: (1 - fromF) * width, child: _WindowSpan(color: scheme.primary)),
                    ],
                    Positioned(left: (fromF * width) - 11, child: _Handle(color: scheme.primary, ink: scheme.surface)),
                    Positioned(left: (toF * width) - 11, child: _Handle(color: scheme.primary, ink: scheme.surface)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${widget.arabic ? '١٢' : '12'} ${widget.arabic ? 'ص' : 'AM'}', style: text.labelSmall),
                Text('${widget.arabic ? '١٢' : '12'} ${widget.arabic ? 'م' : 'PM'}', style: text.labelSmall),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label(widget.from), style: text.titleSmall?.copyWith(color: scheme.primary)),
                Text(label(widget.to), style: text.titleSmall?.copyWith(color: scheme.primary)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _WindowSpan extends StatelessWidget {
  const _WindowSpan({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.pill)),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.color, required this.ink});
  final Color color;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(shape: BoxShape.circle, color: ink, border: Border.all(color: color, width: 3)),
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
