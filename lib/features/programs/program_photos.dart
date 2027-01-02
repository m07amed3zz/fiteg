/// The photos a program card carries, per language.
///
/// The user's cards already carry the program's name, its muscles and its day
/// count inside the picture, so a card shows the artwork and adds no title of
/// its own. Every program has an Arabic card and an English one: the Arabic
/// shows first and the arrows flip to the English and back.
///
/// The files live in `assets/covers/photos/`, named `<slug>_<lang>.jpg`. Two
/// things were done to them before they were packed: the hollow square the card
/// template used for its separators became a dot in every Arabic card, and the
/// strip that repeated the program name under the picture was cut away so the
/// name appears once, leaving the day count under the divider.
class ProgramPhotos {
  const ProgramPhotos({required this.ar, required this.en});

  final List<String> ar;
  final List<String> en;

  /// The card's slides in order: Arabic first, then English.
  List<String> get slides => [...ar, ...en];
}

/// The shape of a photo card: the artwork after the duplicated name strip was
/// cut away (1024 wide, about 1173 tall).
const double kProgramCardAspect = 1024 / 1173;

/// The one card picture for the language the app is in: the Arabic artwork in
/// Arabic and the English artwork in English, never both. A card no longer
/// carries its own language arrows; the language is the app's.
String? programCardPhoto(String programId, bool arabic) {
  final photos = kProgramPhotos[programId];
  if (photos == null) return null;
  final list = arabic ? photos.ar : photos.en;
  return list.isEmpty ? null : list.first;
}

const Map<String, ProgramPhotos> kProgramPhotos = <String, ProgramPhotos>{
  'prog_home_fb': ProgramPhotos(
    ar: ['assets/covers/photos/homefb_ar.jpg'],
    en: ['assets/covers/photos/homefb_en.jpg'],
  ),
  'prog_home_ul': ProgramPhotos(
    ar: ['assets/covers/photos/homeul_ar.jpg'],
    en: ['assets/covers/photos/homeul_en.jpg'],
  ),
  'prog_band': ProgramPhotos(
    ar: ['assets/covers/photos/band_ar.jpg'],
    en: ['assets/covers/photos/band_en.jpg'],
  ),
  'prog_ppl': ProgramPhotos(
    ar: ['assets/covers/photos/ppl_ar.jpg'],
    en: ['assets/covers/photos/ppl_en.jpg'],
  ),
  'prog_ul': ProgramPhotos(
    ar: ['assets/covers/photos/ul_ar.jpg'],
    en: ['assets/covers/photos/ul_en.jpg'],
  ),
  'prog_arnold': ProgramPhotos(
    ar: ['assets/covers/photos/arnold_ar.jpg'],
    en: ['assets/covers/photos/arnold_en.jpg'],
  ),
  'prog_fullbody': ProgramPhotos(
    ar: ['assets/covers/photos/fullbody_ar.jpg'],
    en: ['assets/covers/photos/fullbody_en.jpg'],
  ),
  'prog_bro': ProgramPhotos(
    ar: ['assets/covers/photos/bro_ar.jpg'],
    en: ['assets/covers/photos/bro_en.jpg'],
  ),
  'prog_phul': ProgramPhotos(
    ar: ['assets/covers/photos/phul_ar.jpg'],
    en: ['assets/covers/photos/phul_en.jpg'],
  ),
  'prog_phat': ProgramPhotos(
    ar: ['assets/covers/photos/phat_ar.jpg'],
    en: ['assets/covers/photos/phat_en.jpg'],
  ),
  'prog_wendler': ProgramPhotos(
    ar: ['assets/covers/photos/wendler_ar.jpg'],
    en: ['assets/covers/photos/wendler_en.jpg'],
  ),
  'prog_sl5x5': ProgramPhotos(
    ar: ['assets/covers/photos/sl5x5_ar.jpg'],
    en: ['assets/covers/photos/sl5x5_en.jpg'],
  ),
  'prog_ss': ProgramPhotos(
    ar: ['assets/covers/photos/ss_ar.jpg'],
    en: ['assets/covers/photos/ss_en.jpg'],
  ),
  'prog_gvt': ProgramPhotos(
    ar: ['assets/covers/photos/gvt_ar.jpg'],
    en: ['assets/covers/photos/gvt_en.jpg'],
  ),
  'prog_texas': ProgramPhotos(
    ar: ['assets/covers/photos/texas_ar.jpg'],
    en: ['assets/covers/photos/texas_en.jpg'],
  ),
};

/// The slides for [programId], or an empty list when it has no photos yet.
List<String> programPhotos(String programId) =>
    kProgramPhotos[programId]?.slides ?? const <String>[];

/// The library's programs in the order the cards are drawn.
const List<String> kLibraryProgramIds = <String>[
  'prog_ppl',
  'prog_ul',
  'prog_arnold',
  'prog_fullbody',
  'prog_bro',
  'prog_phul',
  'prog_phat',
  'prog_wendler',
  'prog_sl5x5',
  'prog_ss',
  'prog_gvt',
  'prog_texas',
  'prog_home_fb',
  'prog_home_ul',
  'prog_band',
];
