import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/ui.dart';

/// Attribution for every third-party drawing in the app.
///
/// Latin values sit inside an explicit LTR run: without it the bidi algorithm
/// reorders a URL around the Arabic text and breaks it mid-path.
class CreditsScreen extends ConsumerWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arabic = ref.watch(settingsProvider).locale == 'ar';

    return AppBackground(child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(arabic ? 'حقوق الرسومات' : 'Art credits')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
        children: [
          _Credit(
            title: arabic ? 'رسومات التمارين' : 'Exercise illustrations',
            body: arabic
                ? 'رسومات التمارين في التطبيق من مكتبة Workout Guide من عمل Bryl Lim، ومبنية على رسومات Everkinetic الأصلية. كلتاهما مرخّصة بترخيص Creative Commons Attribution-ShareAlike 4.0.'
                : 'The exercise illustrations come from the Workout Guide library by Bryl Lim, which builds on the original Everkinetic artwork. Both are licensed under Creative Commons Attribution-ShareAlike 4.0.',
            rows: [
              (arabic ? 'المصدر' : 'Source', 'bryllim.com / workout-guide'),
              (arabic ? 'المصدر الأصلي' : 'Original', 'everkinetic / data'),
              (arabic ? 'الترخيص' : 'Licence', 'CC BY-SA 4.0'),
            ],
          ),
          _Credit(
            title: arabic ? 'خريطة العضلات' : 'Muscle map',
            body: arabic
                ? 'مسارات العضلات في خريطة الجسم مأخوذة من حزمة react-body-highlighter الإصدار 2.0.5، وهي بدورها مبنية على مسارات react-native-body-highlighter. الرخصة MIT، ويُحفظ إشعار حقوق النشر كما ورد في المصدر. استُخدمت بيانات المسارات فقط، والرسم من تنفيذنا.'
                : 'The muscle outlines in the body map come from react-body-highlighter 2.0.5, which in turn builds on react-native-body-highlighter. MIT licensed; the copyright notice is kept as published. Only the path data is used; we draw the shapes ourselves.',
            rows: [
              (arabic ? 'المصدر' : 'Source', 'react-body-highlighter 2.0.5'),
              (arabic ? 'الترخيص' : 'Licence', 'MIT'),
              // MIT requires this line to travel with every copy.
              (arabic ? 'حقوق النشر' : 'Copyright', 'Copyright (c) 2020 GV79'),
            ],
          ),
          _Credit(
            title: arabic ? 'حركات متجهية (Lottie)' : 'Vector animations (Lottie)',
            body: arabic
                ? 'التمارين التي لا يتوفر لها فيديو ثلاثي الأبعاد تستخدم حركة متجهية من مجموعة flatreps/exercise-animations، مرخّصة بترخيص Creative Commons Attribution 4.0، ومستخدمة كما هي.'
                : 'Exercises without a 3D video use a vector animation from the flatreps/exercise-animations set, licensed Creative Commons Attribution 4.0, used unchanged.',
            rows: [
              (arabic ? 'المصدر' : 'Source', 'flatreps / exercise-animations'),
              (arabic ? 'الترخيص' : 'Licence', 'CC BY 4.0'),
            ],
          ),
          _Credit(
            title: arabic ? 'حركات ثلاثية الأبعاد' : '3D animations',
            body: arabic
                ? 'الحركات ثلاثية الأبعاد من مشروع free-exercise-3d، ملك عام بالكامل بموجب CC0 1.0، أي دون شروط أو نسبة. تُضمَّن نسخة 540p كما هي.'
                : 'The 3D animations come from the free-exercise-3d project, released into the public domain under CC0 1.0, with no conditions and no attribution required. The 540p cut is bundled unchanged.',
            rows: [
              (arabic ? 'المصدر' : 'Source', 'free-exercise-3d'),
              (arabic ? 'الترخيص' : 'Licence', 'CC0 1.0'),
            ],
          ),
          _Credit(
            title: arabic ? 'المحرك ثلاثي الأبعاد اللحظي' : 'Live 3D exercise player',
            body: arabic
                ? 'التمارين التي لها مقطع ثلاثي الأبعاد تُرسم لحظياً داخل التطبيق بحزمة exercise_player_3d الإصدار 0.4.0، وبيانات الحركة من مجموعة exercise_player_3d_data. بعض مجسمات الأجهزة مأخوذة من مشروع gym3d، ويُحفظ ملف ترخيصه gym3d-LICENSE.txt مع ملفات الأجهزة. الثلاثة مرخّصة بترخيص MIT، وهذا نصه:\n\nرخصة MIT. يُمنح الإذن مجاناً لأي شخص يحصل على نسخة من هذا البرنامج وملفات التوثيق المرافقة له بالتعامل مع البرنامج دون قيود، بما في ذلك حقوق الاستخدام والنسخ والتعديل والدمج والنشر والتوزيع والترخيص من الباطن و/أو البيع، وبشرط إرفاق إشعار حقوق النشر أعلاه وإشعار الإذن هذا في جميع النسخ أو الأجزاء الجوهرية من البرنامج. البرنامج يُقدَّم كما هو دون أي ضمان، صريحاً كان أو ضمنياً.'
                : 'Exercises with a 3D clip are drawn live in the app by exercise_player_3d 0.4.0, with motion data from the exercise_player_3d_data set. Some equipment meshes come from the gym3d project, whose licence file gym3d-LICENSE.txt travels with the mesh files. All three are MIT licensed:\n\nMIT License. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the Software), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: the above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED AS IS, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.',
            rows: [
              (arabic ? 'الحزمة' : 'Package', 'exercise_player_3d 0.4.0'),
              (arabic ? 'البيانات' : 'Dataset', 'exercise_player_3d_data'),
              (arabic ? 'الترخيص' : 'Licence', 'MIT'),
              // MIT requires these lines to travel with every copy.
              (arabic ? 'حقوق النشر' : 'Copyright',
                  'Copyright (c) 2026 exercise_player_3d contributors'),
              (arabic ? 'حقوق النشر' : 'Copyright', 'Copyright (c) 2026 Mustafa Cihat Ayka\u015f'),
              (arabic ? 'حقوق النشر' : 'Copyright', 'Copyright (c) 2026 devteamdrew (gym3d)'),
            ],
          ),
          _Credit(
            title: arabic ? 'التغييرات' : 'Changes',
            body: arabic
                ? 'يُستخدم الإطار الأول من كل تمرين دون تغيير في الشكل، ويُعاد تلوينه ليطابق الوضعين الفاتح والداكن. الرسومات نفسها تبقى تحت CC BY-SA 4.0، وباقي التطبيق غير خاضع لهذا الترخيص.'
                : 'The first frame of each exercise is used with its shape unchanged and re-coloured to match the light and dark themes. The drawings stay under CC BY-SA 4.0; the rest of the app is not.',
            rows: const [],
          ),
          _Credit(
            title: arabic ? 'مقاطع التمارين' : 'Exercise clips',
            body: arabic
                ? 'مقاطع التمارين ثلاثية الأبعاد من مجموعة RepDB المجانية، مرخّصة بترخيص Creative Commons Attribution-NonCommercial 4.0 (CC BY-NC 4.0)، ومستخدمة كما هي. التطبيق مجاني وغير تجاري.'
                : 'The 3D exercise clips come from the free RepDB pack, licensed Creative Commons Attribution-NonCommercial 4.0 (CC BY-NC 4.0), used unchanged. The app is free and non-commercial.',
            rows: [
              (arabic ? 'المصدر' : 'Source', 'RepDB free pack'),
              (arabic ? 'الترخيص' : 'Licence', 'CC BY-NC 4.0'),
            ],
          ),
          _Credit(
            title: arabic ? 'بيانات أخرى' : 'Other data',
            body: arabic
                ? 'قيم الأطعمة من قواعد بيانات عامة مثل USDA، مع تسجيل المصدر لكل صنف. الأطباق المصرية الموسومة «تقديري» قيمها محسوبة وليست منشورة.'
                : 'Food values come from public databases such as USDA, with the source recorded per item. Egyptian dishes marked “estimated” carry calculated, not published, values.',
            rows: const [],
          ),
        ],
      ),
    ));
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.title, required this.body, required this.rows});
  final String title;
  final String body;

  /// (label, value) pairs. Values are Latin, so they are drawn in an LTR run.
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.m),
      child: AppCard(
        padding: const EdgeInsets.all(Insets.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.titleMedium),
            const SizedBox(height: Insets.s),
            Text(ltrify(body), style: text.bodyMedium),
            if (rows.isNotEmpty) ...[
              const SizedBox(height: Insets.m),
              Divider(height: 1, color: scheme.outlineVariant),
              for (final (label, value) in rows)
                Padding(
                  padding: const EdgeInsets.only(top: Insets.m),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text(label, style: text.labelSmall?.copyWith(letterSpacing: 0, color: scheme.onSurfaceVariant)),
                      ),
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            ltrify(value),
                            textAlign: TextAlign.left,
                            style: text.bodySmall?.copyWith(color: scheme.primary, letterSpacing: 0),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
