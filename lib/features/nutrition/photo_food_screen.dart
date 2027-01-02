import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/nutrition_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/ui.dart';
import 'food_emoji.dart';
import 'photo_food_config.dart';

/// Photo → candidate dishes from our own library → the caller's confirm screen.
///
/// The model only proposes dishes and a portion; the macros always come from
/// the matched row in the food table. Every failure ends with a way out into
/// manual search, so the user is never stuck.
class PhotoFoodScreen extends ConsumerStatefulWidget {
  const PhotoFoodScreen({
    super.key,
    required this.onPickManually,
    required this.mealSlot,
    required this.mealLabel,
  });
  final VoidCallback onPickManually;

  /// The meal this photo is being logged into: breakfast, lunch, dinner or
  /// snack. A result added here lands in that meal, not in a generic place.
  final String mealSlot;
  final String mealLabel;

  @override
  ConsumerState<PhotoFoodScreen> createState() => _PhotoFoodScreenState();
}

class _Candidate {
  _Candidate({required this.food, required this.portion, required this.confidence});
  final Food food;
  final double portion;
  final double confidence;
}

class _PhotoFoodScreenState extends ConsumerState<PhotoFoodScreen> {
  bool _busy = false;
  String? _error;
  List<_Candidate> _candidates = const [];
  Uint8List? _photo;

  /// Adds one result to the meal being logged, at the portion the row already
  /// shows. It never blocks on a dialog: the portion is a sensible default and
  /// the entry can be edited afterwards like any other.
  Future<void> _add(_Candidate c, bool arabic) async {
    await ref.read(nutritionDaoProvider).logFood(
          foodId: c.food.id,
          grams: c.portion,
          mealSlot: widget.mealSlot,
        );
    ref.invalidate(todayNutritionProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(arabic
          ? 'اتضاف في ${widget.mealLabel}: ${c.food.nameAr} ${c.portion.round()} جم'
          : 'Added to ${widget.mealLabel}: ${c.food.nameEn} ${c.portion.round()} g'),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _shoot(ImageSource source) async {
    setState(() {
      _error = null;
      _candidates = const [];
    });
    final picker = ImagePicker();
    final shot = await picker.pickImage(source: source, maxWidth: 1280, imageQuality: 80);
    if (shot == null) return;
    final bytes = await shot.readAsBytes();
    setState(() {
      _photo = bytes;
      _busy = true;
    });
    if (!PhotoFoodConfig.isConfigured) {
      setState(() {
        _busy = false;
        _error = 'خاصية الكاميرا لسه مش متظبطة. استخدم البحث اليدوي.';
      });
      return;
    }
    try {
      final res = await http
          .post(
            Uri.parse(PhotoFoodConfig.workerUrl),
            headers: const {'content-type': 'application/json'},
            body: json.encode({'image': base64Encode(bytes), 'mimeType': 'image/jpeg'}),
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode == 429) {
        setState(() => _error = 'الحد المجاني اليومي خلص. جرّب بكرة أو ابحث يدوي.');
        return;
      }
      if (res.statusCode != 200) {
        setState(() => _error = 'مش قادر أقرا الصورة دلوقتي. جرّب تاني أو ابحث يدوي.');
        return;
      }
      final body = json.decode(res.body) as Map<String, dynamic>;
      final dishes = (body['dishes'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final dao = ref.read(nutritionDaoProvider);
      final found = <_Candidate>[];
      for (final d in dishes) {
        final name = (d['name_ar'] as String?)?.trim().isNotEmpty == true ? d['name_ar'] as String : (d['name_en'] as String? ?? '');
        if (name.isEmpty) continue;
        final hits = await dao.searchFoods(name, limit: 1);
        if (hits.isEmpty) continue;
        found.add(_Candidate(
          food: hits.first,
          portion: ((d['portion_g'] as num?)?.toDouble() ?? 100).clamp(10, 2000),
          confidence: ((d['confidence'] as num?)?.toDouble() ?? 0).clamp(0, 1),
        ));
      }
      setState(() {
        _candidates = found;
        if (found.isEmpty) _error = 'معرفتش أطابق الأكل ده مع مكتبتنا. ابحث يدوي.';
      });
    } on Exception {
      setState(() => _error = 'مفيش اتصال. البحث اليدوي شغال أوفلاين.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(arabic ? 'عدّ بالكاميرا' : 'Count with the camera')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: [
            if (_photo != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.card),
                child: Image.memory(_photo!, height: 220, fit: BoxFit.cover),
              )
            else
              AppCard(
                child: Column(children: [
                  Icon(LucideIcons.camera, size: 44, color: scheme.primary),
                  const SizedBox(height: Insets.m),
                  Text(
                    arabic
                        ? 'صوّر الطبق. هنقترح ٣ أطباق من مكتبتنا، وانت تختار وتظبط الوزن. السعرات دايمًا من جدولنا.'
                        : 'Photograph the plate. We suggest three dishes from our library; you pick and set the weight. Calories always come from our table.',
                    style: text.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ]),
              ),
            const SizedBox(height: Insets.l),
            FilledButton.icon(
              onPressed: _busy ? null : () => _shoot(ImageSource.camera),
              icon: Icon(_busy ? LucideIcons.loader : LucideIcons.camera, size: 20),
              label: Text(_busy ? (arabic ? 'بقرا الصورة…' : 'Reading the photo…') : (arabic ? 'التقط صورة' : 'Take a photo')),
            ),
            const SizedBox(height: Insets.s),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _shoot(ImageSource.gallery),
              icon: const Icon(LucideIcons.image, size: 18),
              label: Text(arabic ? 'اختار من المعرض' : 'Pick from gallery'),
            ),
            if (_error != null) ...[
              const SizedBox(height: Insets.m),
              Container(
                padding: const EdgeInsets.all(Insets.m),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(Radii.card),
                  border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
                ),
                child: Text(_error!, style: text.bodySmall?.copyWith(color: scheme.onSurface)),
              ),
              const SizedBox(height: Insets.s),
              OutlinedButton.icon(
                onPressed: widget.onPickManually,
                icon: const Icon(LucideIcons.search, size: 18),
                label: Text(arabic ? 'ابحث يدوي' : 'Search manually'),
              ),
            ],
            if (_candidates.isNotEmpty) ...[
              const SizedBox(height: Insets.l),
              SectionHeader(title: arabic ? 'أقرب حاجة في مكتبتنا' : 'Closest in our library'),
              const SizedBox(height: Insets.s),
              for (final c in _candidates)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.s),
                  child: AppCard(
                    onTap: () => Navigator.of(context).pop((c.food.id, c.portion)),
                    padding: const EdgeInsets.all(Insets.m),
                    child: Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: categoryTint(c.food.category ?? '').withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(Radii.chip),
                        ),
                        child: Text(
                          foodEmoji(nameAr: c.food.nameAr, nameEn: c.food.nameEn, category: c.food.category ?? ''),
                          style: const TextStyle(fontSize: 22, height: 1, fontFamily: 'FitEGEmoji'),
                        ),
                      ),
                      const SizedBox(width: Insets.m),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.food.name(arabic), style: text.titleSmall),
                          Text(
                            '${c.portion.round()} ${arabic ? 'جم' : 'g'} · ${c.food.kcal.toStringAsFixed(0)} kcal/100g',
                            style: text.bodySmall,
                          ),
                        ]),
                      ),
                      // Add it here, at the portion the row shows, into the
                      // meal this photo was opened for.
                      Semantics(
                        button: true,
                        label: arabic ? 'أضف في ${widget.mealLabel}' : 'Add to ${widget.mealLabel}',
                        child: InkWell(
                          onTap: () => _add(c, arabic),
                          borderRadius: BorderRadius.circular(Radii.chip),
                          child: Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(Radii.chip),
                            ),
                            child: Icon(LucideIcons.plus, size: 20, color: scheme.primary),
                          ),
                        ),
                      ),
                      const SizedBox(width: Insets.s),
                      Icon(LucideIcons.chevronLeft, size: 18, color: scheme.onSurfaceVariant),
                    ]),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
