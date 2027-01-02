import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import 'food_sheet.dart';
import 'photo_food_screen.dart';

/// Adds one food row to [slot], by the camera or by hand, and logs it.
///
/// Both ways in end at the same logged row: the camera proposes dishes from the
/// app's own food table and the manual sheet searches the same table, so a meal
/// counted one way is the same meal counted the other. When the camera cannot
/// read the photo the manual sheet opens instead, so the button never dead-ends.
///
/// Returns true when a row was written.
Future<bool> addFoodToSlot(
  BuildContext context,
  WidgetRef ref, {
  required String slot,
  required bool camera,
}) async {
  if (camera) {
    final picked = await Navigator.of(context).push<(String, double)>(
      MaterialPageRoute(
        builder: (routeContext) => PhotoFoodScreen(
          onPickManually: () => Navigator.of(routeContext).pop(null),
          mealSlot: slot,
          mealLabel: kMealSlots[slot]?.$1 ?? slot,
        ),
      ),
    );
    if (picked != null) {
      await ref.read(nutritionDaoProvider).logFood(foodId: picked.$1, grams: picked.$2, mealSlot: slot);
      ref.invalidate(todayNutritionProvider);
      return true;
    }
    if (!context.mounted) return false;
    // The camera path was backed out of or failed: land on manual search
    // rather than leaving the user with nothing.
  }
  if (!context.mounted) return false;
  final picked = await showModalBottomSheet<(String, double)>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => FoodSheet(slot: slot),
  );
  if (picked == null) return false;
  await ref.read(nutritionDaoProvider).logFood(foodId: picked.$1, grams: picked.$2, mealSlot: slot);
  ref.invalidate(todayNutritionProvider);
  return true;
}
