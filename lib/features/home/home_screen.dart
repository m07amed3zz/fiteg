import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/providers.dart';
import '../account/profile_sheet.dart';
import 'today_view.dart';

/// The home tab: the day.
///
/// The layout itself lives in [TodayView], so the screen that the shell shows
/// and the screen the samples were drawn from are the same widget - there is no
/// second copy to drift from the one he approved.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: TodayView(
          // The provisional note under the cards opens the same profile sheet
          // the account tab uses, so the fix for a default number is one tap.
          onOpenProfile: () {
            final profile = ref.read(profileProvider).asData?.value ?? const Profile();
            showProfileSheet(context, ref, profile);
          },
        ),
      ),
    );
  }
}
