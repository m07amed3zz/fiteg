import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart' as wheel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/ui.dart';
import '../common/motion.dart';
import '../common/number_stepper.dart';

/// Edit the few facts the calorie targets are computed from.
Future<void> showProfileSheet(BuildContext context, WidgetRef ref, Profile profile) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ProfileSheet(profile: profile),
  );
}

class _ProfileSheet extends ConsumerStatefulWidget {
  const _ProfileSheet({required this.profile});
  final Profile profile;

  @override
  ConsumerState<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<_ProfileSheet> {
  /// Stepper values, not typed text: the numbers here are − and + only.
  late double _weight = widget.profile.weightKg ?? 82;
  late double _height = widget.profile.heightCm ?? 178;
  late DateTime? _birthDate = widget.profile.birthDate;
  late int _activity = widget.profile.activityLevel;

  late String _goal = widget.profile.goal;
  bool _saving = false;

  /// The injuries he picked in the first-run questions. They are shown here so
  /// he can see them and take one off without going through the questions
  /// again; the warnings follow whatever this holds.
  Set<String>? _injuries;

  static const _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  Future<void> _pickBirth() async {
    final now = DateTime.now();
    final picked = await wheel.DatePicker.showDatePicker(
      context,
      showTitleActions: true,
      minTime: DateTime(1935, 1, 1),
      maxTime: DateTime(now.year - 10, 12, 31),
      currentTime: _birthDate ?? DateTime(1995, 1, 1),
      locale: wheel.LocaleType.ar,
      // The picker's own surface follows the theme, or it stays a dark box in
      // light mode with dark text on it.
      theme: wheel.DatePickerTheme(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        itemStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 19),
        doneStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 16, fontWeight: FontWeight.w600),
        cancelStyle: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16),
      ),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final profile = widget.profile.copyWith(
      weightKg: _weight,
      heightCm: _height,
      birthDate: _birthDate,
      activityLevel: _activity,
      goal: _goal,
    );
    await ref.read(profileControllerProvider).save(profile);
    await ref.read(onboardingInjuriesWriterProvider)(_injuries ?? const <String>{});
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    _injuries ??= {...?ref.watch(onboardingProvider).asData?.value.injuries};
    final targets = computeTargets(widget.profile.copyWith(
      weightKg: _weight,
      heightCm: _height,
      birthDate: _birthDate ?? widget.profile.birthDate,
      activityLevel: _activity,
      goal: _goal,
    ));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(color: scheme.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.card))),
        padding: const EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, Insets.xl),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: Insets.l),
              Text('بياناتك', style: text.titleLarge),
              const SizedBox(height: 4),
              Text('منها بنحسب سعراتك واحتياجك اليومي.', style: text.bodySmall),
              const SizedBox(height: Insets.l),
              NumberStepper(
                label: 'الوزن',
                unit: 'كجم',
                value: _weight,
                step: 0.5,
                min: 30,
                max: 250,
                decimals: 1,
                onChanged: (v) => setState(() => _weight = v),
              ),
              const SizedBox(height: Insets.m),
              NumberStepper(
                label: 'الطول',
                unit: 'سم',
                value: _height,
                step: 1,
                min: 120,
                max: 230,
                onChanged: (v) => setState(() => _height = v),
              ),
              const SizedBox(height: Insets.m),
              _DateField(value: _birthDate, onTap: _pickBirth),
              const SizedBox(height: Insets.l),
              MicroLabel('النشاط'),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const {1: 'قاعد', 2: 'خفيف', 3: 'متوسط', 4: 'نشيط', 5: 'كتير'}.entries) ...[
                      _PickChip(label: entry.value, selected: _activity == entry.key, onTap: () => setState(() => _activity = entry.key)),
                      if (entry.key != 5) const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('الهدف'),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final entry in const {'cut': 'تنشيف', 'maintain': 'ثبات', 'bulk': 'تضخيم'}.entries) ...[
                    _PickChip(label: entry.value, selected: _goal == entry.key, onTap: () => setState(() => _goal = entry.key)),
                    if (entry.key != 'bulk') const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('إصابة أو ألم'),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final entry in const {'back': 'أسفل الظهر', 'shoulder': 'الكتف', 'knee': 'الركبة'}.entries) ...[
                    _PickChip(
                      label: entry.value,
                      selected: (_injuries ?? const <String>{}).contains(entry.key),
                      onTap: () => setState(() {
                        final next = {...(_injuries ?? const <String>{})};
                        if (!next.remove(entry.key)) next.add(entry.key);
                        _injuries = next;
                      }),
                    ),
                    if (entry.key != 'knee') const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'التحذير بيظهر على أي تمرين بيتعارض مع الإصابة، ولما تشيلها التحذير بيروح معاها.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: Insets.l),
              AppCard(
                padding: const EdgeInsets.all(Insets.l),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Stat(label: 'سعرات', value: targets.kcal.toStringAsFixed(0)),
                    _Stat(label: 'بروتين', value: '${targets.proteinG.toStringAsFixed(0)} جم'),
                    _Stat(label: 'كارب', value: '${targets.carbsG.toStringAsFixed(0)} جم'),
                    _Stat(label: 'دهون', value: '${targets.fatG.toStringAsFixed(0)} جم'),
                  ],
                ),
              ),
              const SizedBox(height: Insets.l),
              SizedBox(
                width: double.infinity,
                child: PressScale(child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('احفظ'),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: text.titleSmall),
        Text(label, style: text.labelSmall),
      ],
    );
  }
}

class _PickChip extends StatelessWidget {
  const _PickChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MediaQuery.maybeOf(context)?.disableAnimations ?? false ? Duration.zero : Motion.fast,
        curve: Motion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? scheme.primary.withValues(alpha: 0.16) : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: selected ? scheme.primary.withValues(alpha: 0.75) : scheme.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: text.labelLarge?.copyWith(color: selected ? scheme.primary : scheme.onSurface)),
            if (selected) ...[
              const SizedBox(width: 5),
              Icon(LucideIcons.check, size: 14, color: scheme.primary),
            ],
          ],
        ),
      ),
    );
  }
}

/// A read-only field that opens the picker: no keyboard, no guessing the format.
class _DateField extends StatelessWidget {
  const _DateField({required this.value, required this.onTap});
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final label = value == null
        ? 'اختر تاريخ الميلاد'
        : '${value!.day} ${_ProfileSheetState._months[value!.month - 1]} ${value!.year}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.field),
      child: InputDecorator(
        decoration: const InputDecoration(labelText: 'تاريخ الميلاد'),
        child: Row(
          children: [
            Icon(LucideIcons.calendarDays, size: 18, color: value == null ? scheme.onSurfaceVariant : scheme.primary),
            const SizedBox(width: Insets.s),
            Expanded(
              child: Text(
                label,
                style: value == null
                    ? text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)
                    : text.titleSmall,
              ),
            ),
            Icon(LucideIcons.chevronDown, size: 16, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
