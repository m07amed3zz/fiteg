import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart' as wheel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/plan/injury_catalog.dart';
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
    builder: (_) => ProfileSheet(profile: profile),
  );
}

/// The sheet's own body, public so a screenshot can show it without opening a
/// modal route: a modal's entrance never reports idle in the test harness.
class ProfileSheet extends ConsumerStatefulWidget {
  const ProfileSheet({super.key, required this.profile});
  final Profile profile;

  @override
  ConsumerState<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<ProfileSheet> {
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

  /// The rest of the answers the plan is chosen from. Shown here so every
  /// question he answered is visible on this page and can be changed without
  /// walking through the first-run screens again.
  int? _days;
  int? _level;
  String? _equipment;
  int? _minutes;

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
    await ref.read(onboardingPatchWriterProvider)({
      'goal': _goal,
      'injuries': (_injuries ?? const <String>{}).toList()..sort(),
      if (_days != null) 'daysPerWeek': _days,
      if (_level != null) 'experience': _level,
      if (_equipment != null) 'equipment': _equipment,
      if (_minutes != null) 'sessionMinutes': _minutes,
    });
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final answers = ref.watch(onboardingProvider).asData?.value;
    _injuries ??= {...?answers?.injuries};
    _days ??= answers?.daysPerWeek;
    _level ??= answers?.experience;
    _equipment ??= answers?.equipment;
    _minutes ??= answers?.sessionMinutes;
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
              // A wrap, not a row: three chips on a 320pt-wide sheet overflowed
              // the page by 13 pixels.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {'cut': 'تنشيف', 'maintain': 'ثبات', 'bulk': 'تضخيم'}.entries)
                    _PickChip(label: entry.value, selected: _goal == entry.key, onTap: () => setState(() => _goal = entry.key)),
                ],
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('أيام التمرين في الأسبوع'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {2: 'يومان', 3: '٣ أيام', 4: '٤ أيام', 5: '٥ أيام', 6: '٦ أيام'}.entries)
                    _PickChip(label: entry.value, selected: _days == entry.key, onTap: () => setState(() => _days = entry.key)),
                ],
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('المستوى'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {1: 'مبتدئ', 2: 'متوسط', 3: 'متقدم'}.entries)
                    _PickChip(label: entry.value, selected: _level == entry.key, onTap: () => setState(() => _level = entry.key)),
                ],
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('الأجهزة المتاحة'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {'gym': 'جيم كامل', 'barbell': 'بار ودمبل', 'home': 'بيت (دمبل ومطاط)', 'minimal': 'بسيط (وزن الجسم)'}.entries)
                    _PickChip(label: entry.value, selected: _equipment == entry.key, onTap: () => setState(() => _equipment = entry.key)),
                ],
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('مدة الجلسة'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {45: '٤٥ دقيقة', 60: 'ساعة', 75: '٧٥ دقيقة'}.entries)
                    _PickChip(label: entry.value, selected: _minutes == entry.key, onTap: () => setState(() => _minutes = entry.key)),
                ],
              ),
              const SizedBox(height: Insets.l),
              MicroLabel('إصابة أو ألم'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (code, label, _) in kInjuryQuestion)
                    _PickChip(
                      label: label,
                      selected: (_injuries ?? const <String>{}).any((c) => c == code || kLegacyInjuryCodes[c] == code),
                      onTap: () => setState(() {
                        final next = {...(_injuries ?? const <String>{})};
                        final hit = next.firstWhere((c) => c == code || kLegacyInjuryCodes[c] == code, orElse: () => '');
                        if (hit.isEmpty) {
                          next.add(code);
                        } else {
                          next.remove(hit);
                        }
                        _injuries = next;
                      }),
                    ),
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
            // Flexible, so a long label (an injury name) wraps inside the chip
            // instead of pushing it past the sheet's edge.
            Flexible(
              child: Text(label, style: text.labelLarge?.copyWith(color: selected ? scheme.primary : scheme.onSurface)),
            ),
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
