import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import 'repdb.dart';

/// What an exercise shows when the art pack has nothing for it.
///
/// Never an empty box: the muscle map is drawn in the pack's own style when
/// the overlay art is available, and a plain icon plate covers the rest.
class ExerciseArtFallback extends StatelessWidget {
  const ExerciseArtFallback({
    super.key,
    required this.exercise,
    this.height = 230,
    this.compact = false,
  });

  final Exercise exercise;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canDrawMap = RepDb.layers[exercise.primaryMuscle] != null;
    if (canDrawMap && !compact) {
      return Padding(
        padding: const EdgeInsets.all(Insets.m),
        child: RepDbMuscleMap(
          primary: exercise.primaryMuscle,
          secondary: exercise.secondaryMuscles,
          height: height,
        ),
      );
    }
    return Center(
      child: Container(
        width: compact ? 40 : 84,
        height: compact ? 40 : 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          border: Border.all(color: scheme.outlineVariant),
        ),
        // Neutral movement glyph: the exercise may be bodyweight, so a
        // dumbbell would be the wrong claim.
        child: Icon(
          LucideIcons.personStanding,
          size: compact ? 18 : 34,
          color: scheme.primary,
        ),
      ),
    );
  }
}
