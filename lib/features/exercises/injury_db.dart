import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One injury and the two lists the app shows for it: movements that fit it and
/// movements to avoid. Both are slug lists into the seeded exercises.
class Injury {
  const Injury({required this.slug, required this.ar, required this.en, required this.suitable, required this.avoid});

  final String slug;
  final String ar;
  final String en;
  final List<String> suitable;
  final List<String> avoid;

  String name(bool arabic) => arabic ? ar : en;
}

class InjuryDb {
  const InjuryDb({required this.injuries, required this.disclaimerAr, required this.disclaimerEn});

  final List<Injury> injuries;
  final String disclaimerAr;
  final String disclaimerEn;

  String disclaimer(bool arabic) => arabic ? disclaimerAr : disclaimerEn;

  Injury? bySlug(String slug) {
    for (final i in injuries) {
      if (i.slug == slug) return i;
    }
    return null;
  }
}

final injuryDbProvider = FutureProvider<InjuryDb>((ref) async {
  final raw = await rootBundle.loadString('assets/seed/injuries.json');
  final map = json.decode(raw) as Map<String, dynamic>;
  final list = (map['injuries'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map((m) => Injury(
            slug: m['slug'] as String,
            ar: m['ar'] as String,
            en: m['en'] as String,
            suitable: (m['suitable'] as List? ?? const []).cast<String>(),
            avoid: (m['avoid'] as List? ?? const []).cast<String>(),
          ))
      .toList();
  return InjuryDb(
    injuries: list,
    disclaimerAr: map['disclaimer_ar'] as String? ?? '',
    disclaimerEn: map['disclaimer_en'] as String? ?? '',
  );
});
