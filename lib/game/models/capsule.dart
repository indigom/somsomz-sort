import 'character_type.dart';

/// A tube that holds up to [capacity] characters (bottom → top).
class Capsule {
  static const int capacity = 4;

  /// Characters from bottom (index 0) to top (last).
  final List<CharacterType> characters;

  /// True once this capsule was completed and loaded onto the rocket.
  final bool loaded;

  const Capsule({
    this.characters = const [],
    this.loaded = false,
  });

  bool get isEmpty => characters.isEmpty;
  bool get isFull => characters.length >= capacity;
  CharacterType? get top => isEmpty ? null : characters.last;

  bool get isComplete =>
      !loaded &&
      characters.length == capacity &&
      characters.every((c) => c == characters.first);

  Capsule copyWith({
    List<CharacterType>? characters,
    bool? loaded,
  }) {
    return Capsule(
      characters: characters ?? List<CharacterType>.from(this.characters),
      loaded: loaded ?? this.loaded,
    );
  }

  Capsule withTopRemoved() {
    if (isEmpty) return this;
    return copyWith(characters: characters.sublist(0, characters.length - 1));
  }

  Capsule withTopAdded(CharacterType type) {
    return copyWith(characters: [...characters, type]);
  }

  Capsule markLoaded() => copyWith(characters: const [], loaded: true);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Capsule &&
          loaded == other.loaded &&
          _listEquals(characters, other.characters);

  @override
  int get hashCode => Object.hash(loaded, Object.hashAll(characters));

  static bool _listEquals(List<CharacterType> a, List<CharacterType> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'Capsule(loaded=$loaded, chars=${characters.map((c) => c.name).join(',')})';
}
