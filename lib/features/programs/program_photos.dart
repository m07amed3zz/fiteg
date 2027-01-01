/// The photos a program card carries, per language.
///
/// The user's cards already carry the program's name, its muscles and its day
/// count inside the picture, so a card shows the artwork and adds no title of
/// its own. A program that has both an Arabic card and an English one shows
/// the Arabic one first and flips to the English one with the arrow, whatever
/// language the app is in; a single photo shows without arrows.
///
/// The files live in `assets/covers/photos/`, named `<slug>_<lang>.jpg`.
class ProgramPhotos {
  const ProgramPhotos({this.ar = const <String>[], this.en = const <String>[]});

  final List<String> ar;
  final List<String> en;

  /// The card's slides in order: Arabic first, then English.
  List<String> get slides => [...ar, ...en];
}

const Map<String, ProgramPhotos> kProgramPhotos = <String, ProgramPhotos>{
  'prog_wendler': ProgramPhotos(
    ar: ['assets/covers/photos/wendler_ar.jpg'],
    en: ['assets/covers/photos/wendler_en.jpg'],
  ),
  'prog_fullbody': ProgramPhotos(
    ar: ['assets/covers/photos/fullbody_ar.jpg'],
    en: ['assets/covers/photos/fullbody_en.jpg'],
  ),
  'prog_phul': ProgramPhotos(
    ar: ['assets/covers/photos/phul_ar.jpg'],
  ),
  'prog_ppl': ProgramPhotos(
    en: ['assets/covers/photos/ppl_en.jpg'],
  ),
  'prog_ul': ProgramPhotos(
    ar: ['assets/covers/photos/ul_ar.jpg'],
    en: ['assets/covers/photos/ul_en.jpg'],
  ),
  'prog_arnold': ProgramPhotos(
    ar: ['assets/covers/photos/arnold_ar.jpg'],
  ),
  'prog_bro': ProgramPhotos(
    ar: ['assets/covers/photos/bro_ar.jpg'],
    en: ['assets/covers/photos/bro_en.jpg'],
  ),
  'prog_phat': ProgramPhotos(
    ar: ['assets/covers/photos/phat_ar.jpg'],
    en: ['assets/covers/photos/phat_en.jpg'],
  ),
  'prog_sl5x5': ProgramPhotos(
    ar: ['assets/covers/photos/sl5x5_ar.jpg'],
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
