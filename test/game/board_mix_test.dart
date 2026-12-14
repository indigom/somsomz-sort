import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/board_mix.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';

void main() {
  test('rejects long monochrome runs and low diversity', () {
    final weak = evaluateBoardMix(const [
      Capsule(
        characters: [
          CharacterType.aqua,
          CharacterType.aqua,
          CharacterType.aqua,
          CharacterType.coral,
        ],
      ),
      Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.coral,
        ],
      ),
      Capsule(),
    ]);
    expect(weak.maxRunLength, greaterThanOrEqualTo(3));
    expect(weak.isWellMixed(), isFalse);
  });

  test('accepts short runs with mixed tubes', () {
    final mixed = evaluateBoardMix(const [
      Capsule(
        characters: [
          CharacterType.aqua,
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.lime,
        ],
      ),
      Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.lime,
          CharacterType.coral,
        ],
      ),
      Capsule(characters: [CharacterType.lime, CharacterType.aqua]),
      Capsule(),
    ]);
    expect(mixed.maxRunLength, lessThanOrEqualTo(2));
    expect(mixed.avgDistinctTypes, greaterThan(1.5));
    expect(mixed.isWellMixed(capacity: 4), isTrue);
  });
}
