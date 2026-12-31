import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import 'ui.dart';

/// Honest status for a section built in a later phase: no sample data.
class PhaseStatusScreen extends StatelessWidget {
  const PhaseStatusScreen({super.key, required this.title, required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, 0),
              child: Text(title, style: Theme.of(context).textTheme.headlineMedium),
            ),
            Expanded(
              child: EmptyState(
                icon: icon,
                title: l.phaseInProgress,
                body: l.phaseInProgressBody,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
