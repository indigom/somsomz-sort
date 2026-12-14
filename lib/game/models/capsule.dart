import '../level_config.dart';
import 'character_type.dart';

/// A tube that holds up to [capacity] characters (bottom → top).
class Capsule {
  /// Default for tests / placeholders when no level is in scope.
  static const int defaultCapacity = 4;

  /// Characters from bottom (index 0) to top (last).
  final List<CharacterType> characters;

  /// True once this capsule was completed and loaded onto the rocket.
  final bool loaded;

  /// Max characters this tube can hold (level-dependent).
  final int capacity;

  const Capsule({
    this.characters = const [],
    this.loaded = false,
    this.capacity = defaultCapacity,
  });

  /// Empty helper tube for [level]'s capacity band.
  factory Capsule.emptyForLevel(int level) =>
      Capsule(capacity: capsuleCapacityForLevel(level));

  /// Solved full tube of [type] for [level]'s capacity band.
  factory Capsule.filledForLevel(int level, CharacterType type) {
    final cap = capsuleCapacityForLevel(level);
    return Capsule(
      capacity: cap,
      characters: List.filled(cap, type),
    );
  }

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

  /// Top run of [capacity] − 1 identical chars (nearly sealed).
  bool get hasNearlyCompleteTop {
    if (isComplete || characters.length < capacity - 1 || capacity < 2) {
      return false;
    }
    final need = capacity - 1;
    if (topRunLength < need) return false;
    return true;
  }

  Capsule copyWith({
    List<CharacterType>? characters,
    bool? loaded,
    int? capacity,
  }) {
    return Capsule(
      characters: characters ?? List<CharacterType>.from(this.characters),
      loaded: loaded ?? this.loaded,
      capacity: capacity ?? this.capacity,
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
          capacity == other.capacity &&
          _listEquals(characters, other.characters);

  @override
  int get hashCode =>
      Object.hash(loaded, capacity, Object.hashAll(characters));

  static bool _listEquals(List<CharacterType> a, List<CharacterType> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'Capsule(cap=$capacity, loaded=$loaded, chars=${characters.map((c) => c.name).join(',')})';
}
