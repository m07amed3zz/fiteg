/// The photos each program card flips through, in order.
///
/// A program's cover artwork carries its name; these are the real photos that
/// sit behind it on the library card. A program with no entry keeps its cover
/// artwork, and a program with one photo shows it without arrows.
///
/// Adding a photo is one line here plus the file under `assets/covers/photos/`.
const Map<String, List<String>> kProgramPhotos = <String, List<String>>{
  // Wendler: the user's Arabic card. His English one is in the bundle too
  // (assets/covers/photos/wendler_en.jpg) and stays unused until he says which
  // he wants.
  'prog_wendler': ['assets/covers/photos/wendler_ar.jpg'],
  'prog_fullbody': ['assets/covers/photos/fullbody_ar.jpg'],
  'prog_phul': ['assets/covers/photos/phul_ar.jpg'],
  'prog_ppl': ['assets/covers/photos/ppl_en.jpg'],
  'prog_ul': ['assets/covers/photos/ul_en.jpg'],
};

/// The photos for [programId], or an empty list when it has none yet.
List<String> programPhotos(String programId) => kProgramPhotos[programId] ?? const <String>[];
