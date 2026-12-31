/// Number and plural formatting for the two locales.
///
/// One digit system for the whole app: Latin digits in both languages, in
/// prose and in values alike, so a number never changes shape between a label
/// and a stat. Weights and calories then read the same as the numbers on the
/// gym equipment and beside the English exercise names. The plural rules are
/// still Arabic's own, which is what changes the word, not the numeral.
library;

/// Some formatters (the Arabic date, for one) hand back Arabic-Indic digits.
/// Everything shown in this app uses Latin digits, so they are mapped back.
String latinDigits(String input) {
  const map = {'٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4', '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9', '٫': '.'};
  final out = StringBuffer();
  for (final ch in input.split('')) {
    out.write(map[ch] ?? ch);
  }
  return out.toString();
}

/// Arabic-Indic digits for a string that already holds figures.
const List<String> _arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String arDigits(String value) {
  final buffer = StringBuffer();
  for (final ch in value.split('')) {
    final i = '0123456789'.indexOf(ch);
    buffer.write(i < 0 ? ch : _arDigits[i]);
  }
  return buffer.toString();
}

/// Which digit system the UI is showing right now. Set once from the app
/// locale; every number in the app reads it through [numText], so a screen can
/// never mix ٤ with 4.
bool numTextArabic = false;

/// A display number. One formatter for every screen, so the digit system can
/// never drift between a label and the value next to it.
String numText(num value, {int decimals = 0}) {
  final s = value.toStringAsFixed(decimals);
  return numTextArabic ? arDigits(s) : s;
}

/// Arabic counted nouns. 1 → one, 2 → the dual, 3–10 → the plural, 11+ → the
/// singular accusative. English uses the plain singular/plural pair.
String counted(
  int n, {
  required bool arabic,
  required String one,
  required String two,
  required String few,
  required String many,
  required String englishOne,
  required String englishFew,
}) {
  final digits = numText(n);
  if (!arabic) return '$digits ${n == 1 ? englishOne : englishFew}';
  if (n == 1) return '$digits $one';
  if (n == 2) return '$digits $two';
  if (n >= 3 && n <= 10) return '$digits $few';
  return '$digits $many';
}

/// «٧ تمارين» / «7 exercises»
String exerciseCount(int n, {required bool arabic}) => counted(
      n,
      arabic: arabic,
      one: 'تمرين',
      two: 'تمرينان',
      few: 'تمارين',
      many: 'تمرينًا',
      englishOne: 'exercise',
      englishFew: 'exercises',
    );

/// «٥ مجموعات» / «5 sets»
String setCount(int n, {required bool arabic}) => counted(
      n,
      arabic: arabic,
      one: 'مجموعة',
      two: 'مجموعتان',
      few: 'مجموعات',
      many: 'مجموعة',
      englishOne: 'set',
      englishFew: 'sets',
    );

// One character counts as a run too: a lone Latin letter or digit inside an
// Arabic sentence was left to bidi and could jump position.
final _latinRun = RegExp(r'[A-Za-z0-9](?:[A-Za-z0-9 ._/+&\-]*[A-Za-z0-9])?');

/// Wraps every Latin run inside an Arabic string in an LTR isolate, and glues
/// it together with word joiners, so bidi cannot reorder it and a line break
/// cannot split it mid-token («flatreps/exercise-» / «animations»).
String ltrify(String text) {
  if (!text.contains(RegExp('[A-Za-z]'))) return text;
  return text.replaceAllMapped(_latinRun, (m) {
    final glued = m.group(0)!.replaceAll('/', '/\u2060').replaceAll('-', '\u2060-\u2060');
    return '\u2066$glued\u2069';
  });
}
