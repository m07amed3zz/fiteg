import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/db/dao/settings_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/plan/onboarding.dart';
import '../../core/providers.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';

const String kOnboardingKey = 'onboarding';

/// First-launch questionnaire: one question per screen, a progress bar, and
/// answers that actually build the plan.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.onDone, this.initial});
  final VoidCallback onDone;

  /// Answers to open on, when he chose to edit what the account already had.
  final OnboardingAnswers? initial;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;
  OnboardingAnswers _answers = const OnboardingAnswers();

  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _age = TextEditingController();

  bool get _bodyReady =>
      (double.tryParse(_height.text.trim()) ?? 0) >= 120 &&
      (double.tryParse(_weight.text.trim()) ?? 0) >= 30 &&
      (int.tryParse(_age.text.trim()) ?? 0) >= 12;

  static const _total = 7;

  @override
  void initState() {
    super.initState();
    // Arriving here from «تعديل البيانات» (or with a half-finished sheet) the
    // fields open on what is already known, so nothing is typed twice.
    final stored = widget.initial ?? ref.read(onboardingProvider).asData?.value;
    if (stored == null) return;
    _answers = stored;
    if (stored.heightCm != null) _height.text = _plain(stored.heightCm!);
    if (stored.weightKg != null) _weight.text = _plain(stored.weightKg!);
    if (stored.age != null) _age.text = '${stored.age}';
  }

  /// Plain digits for an input field: Arabic-Indic digits would not parse back.
  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);

  @override
  void dispose() {
    _controller.dispose();
    _height.dispose();
    _weight.dispose();
    _age.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _total - 1) {
      _finish();
      return;
    }
    setState(() => _page++);
    // Jump when motion is reduced, animate otherwise.
    if (reduceMotion(context)) {
      _controller.jumpToPage(_page);
    } else {
      _controller.animateToPage(_page, duration: Motion.base, curve: Motion.curve);
    }
  }

  void _back() {
    if (_page == 0) return;
    setState(() => _page--);
    if (reduceMotion(context)) {
      _controller.jumpToPage(_page);
    } else {
      _controller.animateToPage(_page, duration: Motion.base, curve: Motion.curve);
    }
  }

  Future<void> _finish() async {
    final done = _answers.copyWith(
      completed: true,
      heightCm: double.tryParse(_height.text.trim()),
      weightKg: double.tryParse(_weight.text.trim()),
      age: int.tryParse(_age.text.trim()),
    );
    await SettingsDao(ref.read(appDatabaseProvider)).save(kOnboardingKey, json.encode(done.toJson()));

    // The numbers the calorie targets are built from land in the profile, so
    // «حسابي» shows the real values from the first run on.
    final age = done.age;
    final profile = ref.read(profileProvider).asData?.value ?? const Profile();
    await ref.read(profileControllerProvider).save(profile.copyWith(
          heightCm: done.heightCm,
          weightKg: done.weightKg,
          birthDate: age == null ? null : DateTime(DateTime.now().year - age, DateTime.now().month, DateTime.now().day),
          goal: switch (done.goal) { Goal.cut => 'cut', Goal.maintain => 'maintain', _ => 'bulk' },
          activityLevel: done.daysPerWeek <= 2 ? 2 : (done.daysPerWeek >= 5 ? 4 : 3),
        ));
    // The answers belong to the account, not only to this phone. When the
    // account is signed in already, they go up now instead of waiting for the
    // next backup, so a reinstall gets them back from Google.
    if (ref.read(syncControllerProvider).signedIn) {
      unawaited(ref.read(syncControllerProvider.notifier).syncNow());
    }
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, 0),
                child: Row(
                  children: [
                    if (_page > 0)
                      IconButton(
                        onPressed: _back,
                        icon: Icon(LucideIcons.arrowRight, size: 20, color: scheme.onSurfaceVariant),
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(Radii.pill),
                        child: LinearProgressIndicator(
                          value: (_page + 1) / _total,
                          minHeight: 6,
                          backgroundColor: scheme.outlineVariant,
                          valueColor: AlwaysStoppedAnimation(scheme.primary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${numText(_page + 1)}/${numText(_total)}',
                      style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _Question(
                      title: 'ما هدفك؟',
                      subtitle: 'نبني عليه السعرات وحجم التمرين.',
                      options: const [
                        (Goal.cut, 'تنشيف', 'خسارة دهون مع الحفاظ على العضلات'),
                        (Goal.maintain, 'ثبات', 'الحفاظ على الوزن والقوة'),
                        (Goal.bulk, 'تضخيم', 'زيادة العضلات تدريجيًا'),
                      ],
                      selected: _answers.goal,
                      onPick: (v) => setState(() => _answers = _answers.copyWith(goal: v as Goal)),
                      onNext: _next,
                    ),
                    _Question(
                      title: 'كم يومًا تستطيع التمرين في الأسبوع؟',
                      subtitle: 'اختر الواقعي، لا المثالي.',
                      options: const [
                        (2, 'يومان', 'جسم كله في كل جلسة'),
                        (3, '٣ أيام', 'دفع / سحب / أرجل'),
                        (4, '٤ أيام', 'دفع / سحب / أرجل / علوي'),
                        (5, '٥ أيام', 'خمسة أيام كاملة'),
                      ],
                      selected: _answers.daysPerWeek,
                      onPick: (v) => setState(() => _answers = _answers.copyWith(daysPerWeek: v as int)),
                      onNext: _next,
                    ),
                    _Question(
                      title: 'ما مستواك في التمرين؟',
                      subtitle: 'يحدد عدد المجموعات والتمارين.',
                      options: const [
                        (1, 'مبتدئ', 'أقل من سنة تمرين منتظم'),
                        (2, 'متوسط', 'من سنة إلى ثلاث'),
                        (3, 'متقدم', 'أكثر من ثلاث سنوات'),
                      ],
                      selected: _answers.experience,
                      onPick: (v) => setState(() => _answers = _answers.copyWith(experience: v as int)),
                      onNext: _next,
                    ),
                    _Question(
                      title: 'ما الأجهزة المتاحة لك؟',
                      subtitle: 'نختار تمارين تناسب ما عندك.',
                      options: const [
                        ('gym', 'جيم كامل', 'أجهزة وبارات ودمبل'),
                        ('home', 'بيت', 'دمبل ومطاط فقط'),
                        ('minimal', 'بسيط', 'وزن الجسم والمطاط'),
                      ],
                      selected: _answers.equipment,
                      onPick: (v) => setState(() => _answers = _answers.copyWith(equipment: v as String)),
                      onNext: _next,
                    ),
                    _MultiQuestion(
                      title: 'هل عندك إصابة أو ألم؟',
                      subtitle: 'تقدر تعلّم أكثر من واحدة، ونتجنب تمارينها كلها.',
                      options: const [
                        ('back', 'أسفل الظهر', 'نتجنب الانحناء المحوري'),
                        ('shoulder', 'الكتف', 'نتجنب الضغط فوق الرأس والغطس'),
                        ('knee', 'الركبة', 'نتجنب القفز والطعنات والمد الكامل'),
                      ],
                      noneLabel: 'لا يوجد',
                      noneHint: 'أتمرن بلا مشاكل',
                      selected: _answers.injuries,
                      onToggle: (code) => setState(() {
                        final next = {..._answers.injuries};
                        if (!next.remove(code)) next.add(code);
                        _answers = _answers.copyWith(injuries: next);
                      }),
                      onNext: _next,
                    ),
                    _Question(
                      title: 'كم مدة الجلسة المناسبة؟',
                      subtitle: 'نضبط عدد التمارين على وقتك.',
                      options: const [
                        (45, '٤٥ دقيقة', '٤ إلى ٥ تمارين'),
                        (60, 'ساعة', '٦ إلى ٧ تمارين'),
                        (75, '٧٥ دقيقة', '٨ تمارين وأكثر'),
                      ],
                      selected: _answers.sessionMinutes,
                      onPick: (v) => setState(() => _answers = _answers.copyWith(sessionMinutes: v as int)),
                      onNext: _next,
                    ),
                    _BodyQuestion(
                      height: _height,
                      weight: _weight,
                      age: _age,
                      onChanged: () => setState(() {}),
                      canContinue: _bodyReady,
                      onNext: _next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.onPick,
    required this.onNext,
  });

  final String title;
  final String subtitle;
  final List<(Object?, String, String)> options;
  final Object? selected;
  final ValueChanged<Object?> onPick;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, Insets.xl, Insets.page, 16),
            children: [
              Text(title, style: text.displaySmall?.copyWith(fontSize: 27)),
              const SizedBox(height: 6),
              Text(subtitle, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: Insets.xl),
              for (final (value, label, hint) in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.m),
                  child: _OptionCard(
                    label: label,
                    hint: hint,
                    selected: selected == value,
                    onTap: () => onPick(value),
                  ),
                ),
            ],
          ),
        ),
        // The action stays pinned to the bottom edge on every screen size.
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, Insets.m),
          child: SizedBox(
            width: double.infinity,
            child: PressScale(child: FilledButton(
              onPressed: onNext,
              child: const Text('التالي'),
            )),
          ),
        ),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.label, required this.hint, required this.selected, required this.onTap});
  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary.withValues(alpha: 0.14) : scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(Radii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.card),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.l),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(
              color: selected ? scheme.primary.withValues(alpha: 0.6) : scheme.outlineVariant,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.titleMedium?.copyWith(color: scheme.onSurface)),
                    const SizedBox(height: 2),
                    Text(hint, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (selected) Icon(LucideIcons.check, size: 20, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// A question that takes more than one answer, with an explicit "none".
class _MultiQuestion extends StatelessWidget {
  const _MultiQuestion({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.noneLabel,
    required this.noneHint,
    required this.selected,
    required this.onToggle,
    required this.onNext,
  });

  final String title;
  final String subtitle;
  final List<(String, String, String)> options;
  final String noneLabel;
  final String noneHint;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, Insets.xl, Insets.page, 16),
            children: [
              Text(title, style: text.displaySmall?.copyWith(fontSize: 27)),
              const SizedBox(height: 6),
              Text(subtitle, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: Insets.xl),
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.m),
                child: _OptionCard(
                  label: noneLabel,
                  hint: noneHint,
                  selected: selected.isEmpty,
                  onTap: () {
                    for (final code in selected.toList()) {
                      onToggle(code);
                    }
                  },
                ),
              ),
              for (final (code, label, hint) in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.m),
                  child: _OptionCard(
                    label: label,
                    hint: hint,
                    selected: selected.contains(code),
                    onTap: () => onToggle(code),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, Insets.m),
          child: SizedBox(
            width: double.infinity,
            child: PressScale(child: FilledButton(onPressed: onNext, child: const Text('التالي'))),
          ),
        ),
      ],
    );
  }
}

/// Height, weight and age: the three numbers the calorie and macro targets are
/// computed from. Kept on its own screen so the numbers are typed, not picked.
class _BodyQuestion extends StatelessWidget {
  const _BodyQuestion({
    required this.height,
    required this.weight,
    required this.age,
    required this.onChanged,
    required this.canContinue,
    required this.onNext,
  });

  final TextEditingController height;
  final TextEditingController weight;
  final TextEditingController age;
  final VoidCallback onChanged;
  final bool canContinue;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, Insets.xl, Insets.page, 16),
            children: [
              Text('بياناتك', style: text.displaySmall?.copyWith(fontSize: 27)),
              const SizedBox(height: 6),
              Text('منها بنحسب سعراتك والماكروز، وتفضل محفوظة في حسابي.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: Insets.xl),
              _NumField(label: 'الطول', unit: 'سم', hint: '178', controller: height, onChanged: onChanged),
              const SizedBox(height: Insets.m),
              _NumField(label: 'الوزن', unit: 'كجم', hint: '82', controller: weight, onChanged: onChanged),
              const SizedBox(height: Insets.m),
              _NumField(label: 'العمر', unit: 'سنة', hint: '34', controller: age, onChanged: onChanged),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, Insets.m),
          child: SizedBox(
            width: double.infinity,
            child: PressScale(child: FilledButton(
              onPressed: canContinue ? onNext : null,
              child: const Text('ابنِ خطتي'),
            )),
          ),
        ),
      ],
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({required this.label, required this.unit, required this.hint, required this.controller, required this.onChanged});
  final String label;
  final String unit;
  final String hint;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: text.headlineSmall?.copyWith(fontSize: 24),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: unit,
        suffixStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
    );
  }
}
