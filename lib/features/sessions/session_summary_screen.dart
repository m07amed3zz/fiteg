import 'package:confetti/confetti.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/session_dao.dart';
import '../../core/theme/tokens.dart';
import '../common/motion.dart';
import '../common/ui.dart';

/// Shown right after a workout ends: totals, comparison with the previous
/// session of the same name, and any records broken.
class SessionSummaryScreen extends StatefulWidget {
  const SessionSummaryScreen({super.key, required this.summary});
  final SessionSummary summary;

  @override
  State<SessionSummaryScreen> createState() => _SessionSummaryScreenState();
}

class _SessionSummaryScreenState extends State<SessionSummaryScreen> {
  late final ConfettiController _confetti = ConfettiController(duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.summary.records.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !reduceMotion(context)) _confetti.play();
      });
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final change = s.volumeChange;
    final minutes = s.session.duration.inMinutes;

    return Scaffold(
      appBar: AppBar(title: const Text('ملخص الجلسة')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, 32),
            children: [
              Reveal(
                child: AppCard(
                  glow: true,
                  gradient: Brand.heroGradient,
                  padding: const EdgeInsets.all(Insets.xl),
                  child: Column(
                    children: [
                      MicroLabel('حجم التدريب', color: Brand.amber),
                      const SizedBox(height: 8),
                      Text(s.session.volume.toStringAsFixed(0), style: text.displayLarge?.copyWith(fontSize: 56, color: Brand.cream)),
                      const SizedBox(height: 2),
                      Text('كجم إجمالي', style: text.bodySmall?.copyWith(color: Brand.cream.withValues(alpha: 0.75))),
                      if (change != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(change >= 0 ? LucideIcons.trendingUp : LucideIcons.trendingDown,
                                size: 16, color: change >= 0 ? Brand.sage : scheme.error),
                            const SizedBox(width: 6),
                            Text(
                              '${change >= 0 ? '+' : ''}${(change * 100).toStringAsFixed(0)}% عن الجلسة السابقة',
                              style: text.labelMedium?.copyWith(color: change >= 0 ? Brand.sage : scheme.error),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Insets.m),
              Row(
                children: [
                  Expanded(child: AppCard(padding: const EdgeInsets.all(Insets.l), child: StatTile(value: '${s.session.totalSets}', unit: '', label: 'مجموعات', color: Brand.amber))),
                  const SizedBox(width: Insets.m),
                  Expanded(child: AppCard(padding: const EdgeInsets.all(Insets.l), child: StatTile(value: '$minutes', unit: 'د', label: 'المدة', color: Brand.sage))),
                  const SizedBox(width: Insets.m),
                  Expanded(child: AppCard(padding: const EdgeInsets.all(Insets.l), child: StatTile(value: '${s.session.totalReps}', unit: '', label: 'تكرار', color: Brand.amberDeep))),
                ],
              ),
              if (s.records.isNotEmpty) ...[
                const SizedBox(height: Insets.xl),
                SectionHeader(title: 'أرقام قياسية جديدة'),
                for (final r in s.records)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Insets.s),
                    child: AppCard(
                      padding: const EdgeInsets.all(Insets.l),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.trophy, color: Brand.amber),
                          const SizedBox(width: 12),
                          Expanded(child: Text(r.exerciseName, style: text.titleSmall)),
                          Text('${r.value.toStringAsFixed(1)} كجم', style: text.labelMedium?.copyWith(color: Brand.amber)),
                        ],
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: Insets.xl),
              SectionHeader(title: 'التمارين'),
              for (final ex in s.session.exercises)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.s),
                  child: AppCard(
                    padding: const EdgeInsets.all(Insets.l),
                    child: Row(
                      children: [
                        Expanded(child: Text(ex.nameAr, style: text.titleSmall)),
                        Text('${ex.workingSets} × ${ex.sets.isEmpty ? 0 : (ex.sets.first.reps ?? 0)}',
                            style: text.labelMedium?.copyWith(color: scheme.outline)),
                        const SizedBox(width: 12),
                        Text('${ex.volume.toStringAsFixed(0)} كجم', style: text.labelSmall),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: Insets.xl),
              PressScale(child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('تمام'),
              )),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 18,
              maxBlastForce: 18,
              minBlastForce: 8,
              emissionFrequency: 0.05,
              gravity: 0.2,
              colors: const [Brand.amber, Brand.sage, Colors.white],
            ),
          ),
        ],
      ),
    );
  }
}
