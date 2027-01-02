// Every program ships with two cards: the Arabic one and the English one.
//
// A program is not a card with a language added later: the pair is what the
// library shows, and the pair is what has to be there before the program ships.
// The card is a drawn picture (1024x1173) carrying the name, the muscle line
// with a hyphen between the muscles, and the day count, so a card that is
// missing or half drawn cannot pass for one that is finished.
import 'dart:io';

import 'package:fiteg/features/programs/program_photos.dart';
import 'package:flutter_test/flutter_test.dart';

/// The smallest a real card can be; a placeholder or a broken export is smaller.
const int _minBytes = 40000;

void main() {
  test('every library program has an Arabic card and an English one', () {
    expect(kLibraryProgramIds, isNotEmpty);
    for (final id in kLibraryProgramIds) {
      final photos = kProgramPhotos[id];
      expect(photos, isNotNull, reason: '$id has no card at all');
      expect(photos!.ar, isNotEmpty, reason: '$id has no Arabic card');
      expect(photos.en, isNotEmpty, reason: '$id has no English card');
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('every card file is there and is a real picture', () {
    final seen = <String>{};
    for (final photos in kProgramPhotos.values) {
      for (final path in [...photos.ar, ...photos.en]) {
        if (!seen.add(path)) continue;
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: '$path is declared but not in the bundle');
        expect(file.lengthSync(), greaterThan(_minBytes), reason: '$path is too small to be a card');
      }
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('no program carries more than one card per language', () {
    // One picture per language: the language is the app's, not a slider on the card.
    for (final entry in kProgramPhotos.entries) {
      expect(entry.value.ar.length, 1, reason: '${entry.key} has ${entry.value.ar.length} Arabic cards');
      expect(entry.value.en.length, 1, reason: '${entry.key} has ${entry.value.en.length} English cards');
    }
  }, timeout: const Timeout(Duration(seconds: 30)));
}
