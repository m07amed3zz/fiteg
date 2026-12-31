import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart' as wheel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/ui.dart';
import '../common/motion.dart';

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
  late final TextEditingController _weight = TextEditingController(text: _num(widget.profile.weightKg));
  late final TextEditingController _height = TextEditingController(text: _num(widget.profile.heightCm));
  late DateTime? _birthDate = widget.profile.birthDate;
  late int _activity = widget.profile.activityLevel;

  late String _goal = widget.profile.goal;
  bool _saving = false;

  static String _num(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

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
      weightKg: double.tryParse(_weight.text.trim()),
      heightCm: double.tryParse(_height.text.trim()),
      birthDate: _birthDate,
      activityLevel: _activity,
      goal: _goal,
    );
    await ref.read(profileControllerProvider).save(profile);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final targets = computeTargets(widget.profile.copyWith(
      weightKg: double.tryParse(_weight.text.trim()) ?? widget.profile.weightKg,
      heightCm: double.tryParse(_height.text.trim()) ?? widget.profile.heightCm,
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
              Row(
                children: [
                  Expanded(child: _Field(label: 'الوزن (كجم)', controller: _weight, keyboard: TextInputType.number, onChanged: (_) => setState(() {}))),
                  const SizedBox(width: Insets.m),
                  Expanded(child: _Field(label: 'الطول (سم)', controller: _height, keyboard: TextInputType.number, onChanged: (_) => setState(() {}))),
                ],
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

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.controller, this.keyboard, this.onChanged});
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      onChanged: onChanged,
      decoration: InputDecoration(labelText: label),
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
