import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../common/motion.dart';

/// The value picked in the set dialog: weight in kilograms and repetitions.
typedef SetEntry = ({double weightKg, int reps});

/// Asks for one set without a keyboard: two scroll wheels, one for the weight
/// (2.5 kg steps) and one for the reps, each with a − and a + beside it for a
/// quick nudge. Returns null when the sheet is dismissed.
Future<SetEntry?> showSetEntryDialog(
  BuildContext context, {
  required double weightKg,
  required int reps,
  required bool editing,
}) {
  return showDialog<SetEntry>(
    context: context,
    builder: (_) => _SetEntryDialog(weightKg: weightKg, reps: reps, editing: editing),
  );
}

class _SetEntryDialog extends StatefulWidget {
  const _SetEntryDialog({required this.weightKg, required this.reps, required this.editing});

  final double weightKg;
  final int reps;
  final bool editing;

  @override
  State<_SetEntryDialog> createState() => _SetEntryDialogState();
}

class _SetEntryDialogState extends State<_SetEntryDialog> {
  static const double step = 2.5;
  static const int maxWeightSteps = 120; // 0 .. 300 kg
  static const int minReps = 1;
  static const int maxReps = 30;

  late double _weight = _snap(widget.weightKg);
  late int _reps = widget.reps.clamp(minReps, maxReps);

  double _snap(double kg) {
    final steps = (kg / step).round().clamp(0, maxWeightSteps);
    return steps * step;
  }

  int get _weightIndex => (_weight / step).round().clamp(0, maxWeightSteps);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.editing ? 'تعديل المجموعة' : 'مجموعة جديدة'),
      content: Row(
        children: [
          Expanded(
            child: _Wheel(
              label: 'الوزن (كجم)',
              items: maxWeightSteps + 1,
              index: _weightIndex,
              labelFor: (i) => (i * step).toStringAsFixed(1),
              onChanged: (i) => setState(() => _weight = i * step),
            ),
          ),
          const SizedBox(width: Insets.m),
          Expanded(
            child: _Wheel(
              label: 'التكرارات',
              items: maxReps - minReps + 1,
              index: _reps - minReps,
              labelFor: (i) => '${i + minReps}',
              onChanged: (i) => setState(() => _reps = i + minReps),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('إلغاء', style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
        ),
        PressScale(
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop<SetEntry>((weightKg: _weight, reps: _reps)),
            child: const Text('حفظ'),
          ),
        ),
      ],
    );
  }
}

/// One labelled wheel with a − and a + beside it. The number in the middle
/// slot is the selection; the buttons move it one step at a time.
class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.label,
    required this.items,
    required this.index,
    required this.labelFor,
    required this.onChanged,
  });

  final String label;
  final int items;
  final int index;
  final String Function(int index) labelFor;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  static const double _itemExtent = 40;
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.index.clamp(0, widget.items - 1));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _nudge(int delta) {
    final target = (widget.index + delta).clamp(0, widget.items - 1);
    if (target == widget.index) return;
    _controller.animateToItem(target, duration: Motion.fast, curve: Motion.curve);
    widget.onChanged(target);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.label, style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: Insets.s),
        SizedBox(
          height: _itemExtent * 3,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The selection band: the number inside it is what gets saved.
              Container(
                height: _itemExtent,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(Radii.chip),
                  border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
                ),
              ),
              ListWheelScrollView.useDelegate(
                controller: _controller,
                itemExtent: _itemExtent,
                diameterRatio: 1.6,
                perspective: 0.004,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: widget.onChanged,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: widget.items,
                  builder: (context, i) => Center(
                    child: Text(
                      widget.labelFor(i),
                      style: text.titleMedium?.copyWith(
                        color: i == widget.index ? scheme.primary : scheme.onSurfaceVariant,
                        fontWeight: i == widget.index ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Insets.s),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _NudgeButton(icon: Icons.remove_rounded, onTap: widget.index > 0 ? () => _nudge(-1) : null),
            const SizedBox(width: Insets.m),
            _NudgeButton(
              icon: Icons.add_rounded,
              onTap: widget.index < widget.items - 1 ? () => _nudge(1) : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _NudgeButton extends StatelessWidget {
  const _NudgeButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.pill),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: enabled ? 0.75 : 0.3),
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Icon(icon, size: 20, color: enabled ? scheme.onSurface : scheme.onSurfaceVariant.withValues(alpha: 0.4)),
      ),
    );
  }
}
