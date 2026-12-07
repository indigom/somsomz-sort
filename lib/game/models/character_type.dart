/// Distinct character kinds that can appear in a capsule.
/// Cap at 8 types for the whole game.
enum CharacterType {
  aqua,
  coral,
  lime,
  violet,
  amber,
  sky,
  rose,
  mint;

  static const int maxTypes = 8;

  /// Stable id used by art mapping / persistence.
  String get assetKey => name;
}
