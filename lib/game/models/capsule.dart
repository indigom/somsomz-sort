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

  /// How many empty slots remain (0…[capacity]).
  int get freeSlots => (capacity - characters.length).clamp(0, capacity);

  /// Length of the contiguous same-type run at the top (0 if empty).
  int get topRunLength {
    if (isEmpty) return 0;
    final type = characters.last;
    var n = 0;
    for (var i = characters.length - 1; i >= 0; i--) {
      if (characters[i] != type) break;
      n++;
    }
    return n;
  }

  /// True when index [i] belongs to the top same-type run.
  bool isInTopRun(int i) {
    if (i < 0 || i >= characters.length) return false;
    final run = topRunLength;
    return i >= characters.length - run;
  }

  /// True when [i] and [i+1] (toward the top) are the same type (sticky pair).
  bool sticksToAbove(int i) {
    if (i < 0 || i + 1 >= characters.length) return false;
    return characters[i] == characters[i + 1];
  }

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

  /// Remove [count] characters from the top (clamped to stack size).
  Capsule withTopRunRemoved(int count) {
    if (isEmpty || count <= 0) return this;
    final n = count.clamp(1, characters.length);
    return copyWith(
      characters: characters.sublist(0, characters.length - n),
    );
  }

  Capsule withTopAdded(CharacterType type) {
    return copyWith(characters: [...characters, type]);
  }

  /// Append [count] copies of [type] (caller must respect capacity).
  Capsule withTopRunAdded(CharacterType type, int count) {
    if (count <= 0) return this;
    return copyWith(
      characters: [...characters, ...List.filled(count, type)],
    );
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
