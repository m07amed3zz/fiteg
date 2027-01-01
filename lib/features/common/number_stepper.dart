import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/ar_num.dart';
import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';

/// A number the app asks for, changed with − and + and never with a keyboard.
///
/// He asked for this on every page: «الكتابه الارقام في البرنامج كلها تبقي +/-».
/// One widget for all of them keeps the step, the limits and the look in one
/// place, so a new number field cannot quietly bring the keyboard back.
///
/// Holding a button keeps stepping (about nine steps a second) until the finger
/// lifts, which is how a long way from 60 kg to 82 kg stays quick.
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.unit = '',
    this.step = 1,
    this.min = 0,
    this.max = 999,
    this.decimals = 0,
    this.enabled = true,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String unit;
  final double step;
  final double min;
  final double max;
  final int decimals;
  final bool enabled;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _bump(int direction) {
    if (!widget.enabled) return;
    final raw = widget.value + direction * widget.step;
    final clamped = raw.clamp(widget.min, widget.max).toDouble();
    // Round to the step's own precision so 82.0 + 0.5 never lands on 82.500001.
    final rounded = double.parse(clamped.toStringAsFixed(widget.decimals));
    if (rounded != widget.value) widget.onChanged(rounded);
  }

  void _hold(int direction) {
    _bump(direction);
    _repeat?.cancel();
    _repeat = Timer.periodic(const Duration(milliseconds: 110), (_) => _bump(direction));
  }

  void _release() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final atMin = widget.value <= widget.min;
    final atMax = widget.value >= widget.max;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Row(
        children: [
          _StepButton(
            icon: LucideIcons.minus,
            label: 'أنقص ${widget.label}',
            enabled: widget.enabled && !atMin,
            onStart: () => _hold(-1),
            onEnd: _release,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.unit.isEmpty
                      ? numText(widget.value, decimals: widget.decimals)
                      : '${numText(widget.value, decimals: widget.decimals)} ${widget.unit}',
                  style: text.headlineSmall?.copyWith(fontSize: 22),
                ),
              ],
            ),
          ),
          _StepButton(
            icon: LucideIcons.plus,
            label: 'زوّد ${widget.label}',
            enabled: widget.enabled && !atMax,
            onStart: () => _hold(1),
            onEnd: _release,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, required this.enabled, required this.onStart, required this.onEnd});
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => onStart() : null,
        onTapUp: enabled ? (_) => onEnd() : null,
        onTapCancel: enabled ? onEnd : null,
        onLongPressEnd: enabled ? (_) => onEnd() : null,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: MotionFlag.freeze ? Duration.zero : const Duration(milliseconds: 140),
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: enabled ? Brand.amberGradient : null,
            color: enabled ? null : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(Radii.field),
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? Brand.ink : scheme.onSurfaceVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}
