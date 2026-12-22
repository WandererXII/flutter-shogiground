import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

const _package = 'shogiground';
const _path = 'assets/piece_sets';

/// The images used by default, for standard shogi and the variants with the same pieces.
///
/// For the other variants take the first of [pieceSetsFor].
const PieceAssets kDefaultPieceAssets = PieceAssets.directory(
  '$_path/standard/ryoko_1kanji',
  rule: Rule.shogi,
  package: _package,
);

/// Identifies one image of a [PieceAssets.map].
typedef PieceImageKey = ({Side side, Role role, bool facingUp});

/// The images of a set of pieces.
///
/// Pieces are not rotated when drawn: there is one image for a piece facing up, and another for
/// a piece facing down. Images should have the aspect ratio of a square (11:12), as they are
/// stretched to fill it.
///
/// Apps can provide their own images with [PieceAssets.directory], [PieceAssets.map], or a
/// subclass. A subclass should implement value equality.
@immutable
abstract class PieceAssets {
  const PieceAssets();

  /// Images of an asset directory that follows the naming of the bundled piece sets.
  ///
  /// Files are named `up_<role>` and `down_<role>`, where `<role>` is the [Role] name. The king
  /// of sente is `tama` instead of `king`.
  ///
  /// If [bidirectional] is true, the pieces of each side have different images: `sente_up_<role>`,
  /// `sente_down_<role>`, `gote_up_<role>` and `gote_down_<role>`, and there is no `tama`.
  ///
  /// The directory must have images for [allRoles] of the [rule].
  const factory PieceAssets.directory(
    String directory, {
    required Rule rule,
    bool bidirectional,
    String extension,
    String? package,
  }) = _DirectoryPieceAssets;

  /// Images given one by one.
  ///
  /// There must be an image for each side, role and facing that can appear on the board.
  const factory PieceAssets.map(Map<PieceImageKey, AssetImage> images) = _MapPieceAssets;

  /// The image of [piece] when it faces up, that is towards the top of the screen, or down.
  AssetImage assetFor(Piece piece, {required bool facingUp});

  /// All the distinct images, for instance to precache them.
  Iterable<AssetImage> get values;
}

class _DirectoryPieceAssets extends PieceAssets {
  const _DirectoryPieceAssets(
    this.directory, {
    required this.rule,
    this.bidirectional = false,
    this.extension = 'webp',
    this.package,
  });

  final String directory;
  final Rule rule;
  final bool bidirectional;
  final String extension;
  final String? package;

  /// Images already created, so that painting does not allocate.
  static final _cache = Expando<List<AssetImage?>>();

  @override
  AssetImage assetFor(Piece piece, {required bool facingUp}) {
    final images = _cache[this] ??= List.filled(Role.values.length * 4, null);
    final index = piece.role.index * 4 + piece.side.index * 2 + (facingUp ? 1 : 0);
    return images[index] ??= AssetImage(
      '$directory/${_fileName(piece, facingUp)}.$extension',
      package: package,
    );
  }

  String _fileName(Piece piece, bool facingUp) {
    final facing = facingUp ? 'up' : 'down';
    if (bidirectional) return '${piece.side.name}_${facing}_${piece.role.name}';
    final isTama = piece.role == Role.king && piece.side == Side.sente;
    return '${facing}_${isTama ? 'tama' : piece.role.name}';
  }

  @override
  Iterable<AssetImage> get values => {
    for (final role in allRoles(rule))
      for (final side in Side.values)
        for (final facingUp in const [true, false])
          assetFor(Piece(side: side, role: role), facingUp: facingUp),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _DirectoryPieceAssets &&
          other.directory == directory &&
          other.rule == rule &&
          other.bidirectional == bidirectional &&
          other.extension == extension &&
          other.package == package;

  @override
  int get hashCode => Object.hash(directory, rule, bidirectional, extension, package);
}

class _MapPieceAssets extends PieceAssets {
  const _MapPieceAssets(this.images);

  final Map<PieceImageKey, AssetImage> images;

  @override
  AssetImage assetFor(Piece piece, {required bool facingUp}) {
    final image = images[(side: piece.side, role: piece.role, facingUp: facingUp)];
    if (image == null) {
      throw ArgumentError('No image for $piece facing ${facingUp ? 'up' : 'down'}');
    }
    return image;
  }

  @override
  Iterable<AssetImage> get values => images.values.toSet();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _MapPieceAssets && mapEquals(other.images, images);

  @override
  int get hashCode => Object.hashAllUnordered([
    for (final MapEntry(:key, :value) in images.entries) Object.hash(key, value),
  ]);
}

/// A bundled piece set.
///
/// Implemented by an enum per variant, as the sets do not exist for all of them:
/// [StandardPieceSet], [ChushogiPieceSet], [KyotoshogiPieceSet] and [DobutsuPieceSet].
/// The same set has the same [key] in all variants.
abstract interface class PieceSet {
  /// The identifier of the set on lishogi.
  String get key;

  /// The name to display.
  String get label;

  /// The images of the set.
  PieceAssets get assets;
}

/// The piece sets that can be used for [rule], the default one first.
List<PieceSet> pieceSetsFor(Rule rule) => switch (rule) {
  Rule.shogi || Rule.minishogi || Rule.annanshogi || Rule.checkshogi => StandardPieceSet.values,
  Rule.chushogi => ChushogiPieceSet.values,
  Rule.kyotoshogi => KyotoshogiPieceSet.values,
  Rule.dobutsu => DobutsuPieceSet.values,
};

/// Piece sets for standard shogi and its variants minishogi, annanshogi and checkshogi.
enum StandardPieceSet implements PieceSet {
  ryoko1Kanji(
    'ryoko_1kanji',
    'Ryoko 1-Kanji',
    PieceAssets.directory('$_path/standard/ryoko_1kanji', rule: Rule.shogi, package: _package),
  ),
  kanjiLight(
    'kanji_light',
    'Kanji Light',
    PieceAssets.directory('$_path/standard/kanji_light', rule: Rule.shogi, package: _package),
  ),
  kanjiBrown(
    'kanji_brown',
    'Kanji Brown',
    PieceAssets.directory('$_path/standard/kanji_brown', rule: Rule.shogi, package: _package),
  ),
  orangain(
    'orangain',
    'orangain',
    PieceAssets.directory('$_path/standard/orangain', rule: Rule.shogi, package: _package),
  ),
  kanjiRedWood(
    'kanji_red_wood',
    'Kanji Red Wood',
    PieceAssets.directory('$_path/standard/kanji_red_wood', rule: Rule.shogi, package: _package),
  ),
  portella(
    'portella',
    'Portella',
    PieceAssets.directory('$_path/standard/portella', rule: Rule.shogi, package: _package),
  ),
  portella2Kanji(
    'portella_2kanji',
    'Portella 2-Kanji',
    PieceAssets.directory('$_path/standard/portella_2kanji', rule: Rule.shogi, package: _package),
  ),
  kanji3d(
    '1kanji_3d',
    'Kanji 3D',
    PieceAssets.directory('$_path/standard/1kanji_3d', rule: Rule.shogi, package: _package),
  ),
  twoKanji3d(
    '2kanji_3d',
    '2-Kanji 3D',
    PieceAssets.directory('$_path/standard/2kanji_3d', rule: Rule.shogi, package: _package),
  ),
  dewitt1Kanji(
    'dewitt_1kanji',
    'DeWitt 1-kanji',
    PieceAssets.directory('$_path/standard/dewitt_1kanji', rule: Rule.shogi, package: _package),
  ),
  dewitt2Kanji(
    'dewitt_2kanji',
    'DeWitt 2-kanji',
    PieceAssets.directory('$_path/standard/dewitt_2kanji', rule: Rule.shogi, package: _package),
  ),
  dewittCzech(
    'dewitt_czech',
    'DeWitt Czech',
    PieceAssets.directory('$_path/standard/dewitt_czech', rule: Rule.shogi, package: _package),
  ),
  hitomoji(
    'hitomoji',
    'Hitomoji',
    PieceAssets.directory('$_path/standard/hitomoji', rule: Rule.shogi, package: _package),
  ),
  shogiCz(
    'shogi_cz',
    'Shogi.cz',
    PieceAssets.directory('$_path/standard/shogi_cz', rule: Rule.shogi, package: _package),
  ),
  shogiFcz(
    'shogi_fcz',
    'Czech',
    PieceAssets.directory('$_path/standard/shogi_fcz', rule: Rule.shogi, package: _package),
  ),
  engravedCz(
    'engraved_cz',
    'Engraved Shogi.cz',
    PieceAssets.directory('$_path/standard/engraved_cz', rule: Rule.shogi, package: _package),
  ),
  engravedCzBnw(
    'engraved_cz_bnw',
    'Engraved Shogi.cz - black and white',
    PieceAssets.directory(
      '$_path/standard/engraved_cz_bnw',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  kanjiGuideShadowed(
    'kanji_guide_shadowed',
    'Kanji Guide Shadowed',
    PieceAssets.directory(
      '$_path/standard/kanji_guide_shadowed',
      rule: Rule.shogi,
      package: _package,
    ),
  ),
  valdivia(
    'valdivia',
    'Valdivia',
    PieceAssets.directory('$_path/standard/valdivia', rule: Rule.shogi, package: _package),
  ),
  valdOpt(
    'vald_opt',
    'Valdivia 2',
    PieceAssets.directory('$_path/standard/vald_opt', rule: Rule.shogi, package: _package),
  ),
  shogiBnw(
    'shogi_bnw',
    'Shogi - black and white',
    PieceAssets.directory(
      '$_path/standard/shogi_bnw',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  glass(
    'glass',
    'Glass',
    PieceAssets.directory('$_path/standard/glass', rule: Rule.shogi, package: _package),
  ),
  simpleKanji(
    'simple_kanji',
    'Simple Kanji',
    PieceAssets.directory('$_path/standard/simple_kanji', rule: Rule.shogi, package: _package),
  ),
  pixel(
    'pixel',
    'Pixel 8bit',
    PieceAssets.directory('$_path/standard/pixel', rule: Rule.shogi, package: _package),
  ),
  better8Bit(
    'better_8_bit',
    '8bit Pixel Alt',
    PieceAssets.directory('$_path/standard/better_8_bit', rule: Rule.shogi, package: _package),
  ),
  intlColored2d(
    'intl_colored_2d',
    'International Colored 2D',
    PieceAssets.directory('$_path/standard/intl_colored_2d', rule: Rule.shogi, package: _package),
  ),
  intlColored3d(
    'intl_colored_3d',
    'International Colored 3D',
    PieceAssets.directory('$_path/standard/intl_colored_3d', rule: Rule.shogi, package: _package),
  ),
  intlShadowed(
    'intl_shadowed',
    'International Shadowed',
    PieceAssets.directory('$_path/standard/intl_shadowed', rule: Rule.shogi, package: _package),
  ),
  intlMonochrome2d(
    'intl_monochrome_2d',
    'International Monochrome 2D',
    PieceAssets.directory(
      '$_path/standard/intl_monochrome_2d',
      rule: Rule.shogi,
      package: _package,
    ),
  ),
  intlWooden3d(
    'intl_wooden_3d',
    'International Wooden 3D',
    PieceAssets.directory('$_path/standard/intl_wooden_3d', rule: Rule.shogi, package: _package),
  ),
  intlBnw(
    'intl_bnw',
    'International - black and white',
    PieceAssets.directory(
      '$_path/standard/intl_bnw',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  intlPortella(
    'intl_portella',
    'International Portella',
    PieceAssets.directory('$_path/standard/intl_portella', rule: Rule.shogi, package: _package),
  ),
  international(
    'international',
    'International Variant',
    PieceAssets.directory('$_path/standard/international', rule: Rule.shogi, package: _package),
  ),
  alfaerie(
    'alfaerie',
    'Alfaerie',
    PieceAssets.directory(
      '$_path/standard/alfaerie',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  greenwade(
    'greenwade',
    'Greenwade',
    PieceAssets.directory(
      '$_path/standard/greenwade',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  firi(
    'firi',
    'Firi',
    PieceAssets.directory(
      '$_path/standard/firi',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  joyful(
    'joyful',
    'Joyful',
    PieceAssets.directory(
      '$_path/standard/joyful',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  characters(
    'characters',
    'Characters',
    PieceAssets.directory(
      '$_path/standard/characters',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  dobutsu(
    'dobutsu',
    'Dobutsu',
    PieceAssets.directory('$_path/standard/dobutsu', rule: Rule.shogi, package: _package),
  ),
  logyGames(
    'logy_games',
    'Logy Games',
    PieceAssets.directory('$_path/standard/logy_games', rule: Rule.shogi, package: _package),
  ),
  mnemonic(
    'mnemonic',
    'Mnemonic',
    PieceAssets.directory(
      '$_path/standard/mnemonic',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  western(
    'western',
    'Western',
    PieceAssets.directory('$_path/standard/western', rule: Rule.shogi, package: _package),
  ),
  modernica(
    'modernica',
    'Modernica',
    PieceAssets.directory(
      '$_path/standard/modernica',
      rule: Rule.shogi,
      package: _package,
      bidirectional: true,
    ),
  );

  const StandardPieceSet(this.key, this.label, this.assets);

  @override
  final String key;

  @override
  final String label;

  @override
  final PieceAssets assets;
}

/// Piece sets for chushogi.
enum ChushogiPieceSet implements PieceSet {
  ryoko1Kanji(
    'ryoko_1kanji',
    'Ryoko 1-Kanji',
    PieceAssets.directory('$_path/chushogi/ryoko_1kanji', rule: Rule.chushogi, package: _package),
  ),
  eigetsuGyoryu(
    'eigetsu_gyoryu',
    'Eigetsu Gyoryu',
    PieceAssets.directory('$_path/chushogi/eigetsu_gyoryu', rule: Rule.chushogi, package: _package),
  ),
  intl(
    'intl',
    'International',
    PieceAssets.directory('$_path/chushogi/intl', rule: Rule.chushogi, package: _package),
  ),
  fcz(
    'fcz',
    'Czech',
    PieceAssets.directory('$_path/chushogi/fcz', rule: Rule.chushogi, package: _package),
  ),
  dewitt1Kanji(
    'dewitt_1kanji',
    'DeWitt 1-kanji',
    PieceAssets.directory('$_path/chushogi/dewitt_1kanji', rule: Rule.chushogi, package: _package),
  ),
  dewitt2Kanji(
    'dewitt_2kanji',
    'DeWitt 2-kanji',
    PieceAssets.directory('$_path/chushogi/dewitt_2kanji', rule: Rule.chushogi, package: _package),
  ),
  dewittCzech(
    'dewitt_czech',
    'DeWitt Czech',
    PieceAssets.directory('$_path/chushogi/dewitt_czech', rule: Rule.chushogi, package: _package),
  ),
  better8Bit(
    'better_8_bit',
    '8bit Pixel Alt',
    PieceAssets.directory('$_path/chushogi/better_8_bit', rule: Rule.chushogi, package: _package),
  ),
  intlBnw(
    'intl_bnw',
    'International - black and white',
    PieceAssets.directory(
      '$_path/chushogi/intl_bnw',
      rule: Rule.chushogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  alfaerie(
    'alfaerie',
    'Alfaerie',
    PieceAssets.directory(
      '$_path/chushogi/alfaerie',
      rule: Rule.chushogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  greenwade(
    'greenwade',
    'Greenwade',
    PieceAssets.directory(
      '$_path/chushogi/greenwade',
      rule: Rule.chushogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  firi(
    'firi',
    'Firi',
    PieceAssets.directory(
      '$_path/chushogi/firi',
      rule: Rule.chushogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  mnemonic(
    'mnemonic',
    'Mnemonic',
    PieceAssets.directory(
      '$_path/chushogi/mnemonic',
      rule: Rule.chushogi,
      package: _package,
      bidirectional: true,
    ),
  );

  const ChushogiPieceSet(this.key, this.label, this.assets);

  @override
  final String key;

  @override
  final String label;

  @override
  final PieceAssets assets;
}

/// Piece sets for kyotoshogi.
enum KyotoshogiPieceSet implements PieceSet {
  ryoko1Kanji(
    'ryoko_1kanji',
    'Ryoko 1-Kanji',
    PieceAssets.directory(
      '$_path/kyotoshogi/ryoko_1kanji',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  orangain(
    'orangain',
    'orangain',
    PieceAssets.directory('$_path/kyotoshogi/orangain', rule: Rule.kyotoshogi, package: _package),
  ),
  kanji(
    'kanji',
    'Kanji with promotions',
    PieceAssets.directory('$_path/kyotoshogi/kanji', rule: Rule.kyotoshogi, package: _package),
  ),
  dewitt1Kanji(
    'dewitt_1kanji',
    'DeWitt 1-kanji',
    PieceAssets.directory(
      '$_path/kyotoshogi/dewitt_1kanji',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  dewitt2Kanji(
    'dewitt_2kanji',
    'DeWitt 2-kanji',
    PieceAssets.directory(
      '$_path/kyotoshogi/dewitt_2kanji',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  dewittCzech(
    'dewitt_czech',
    'DeWitt Czech',
    PieceAssets.directory(
      '$_path/kyotoshogi/dewitt_czech',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  simpleKanji(
    'simple_kanji',
    'Simple Kanji',
    PieceAssets.directory(
      '$_path/kyotoshogi/simple_kanji',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  better8Bit(
    'better_8_bit',
    '8bit Pixel Alt',
    PieceAssets.directory(
      '$_path/kyotoshogi/better_8_bit',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  intl(
    'intl',
    'International with promotions',
    PieceAssets.directory('$_path/kyotoshogi/intl', rule: Rule.kyotoshogi, package: _package),
  ),
  alfaerie(
    'alfaerie',
    'Alfaerie',
    PieceAssets.directory(
      '$_path/kyotoshogi/alfaerie',
      rule: Rule.kyotoshogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  greenwade(
    'greenwade',
    'Greenwade',
    PieceAssets.directory(
      '$_path/kyotoshogi/greenwade',
      rule: Rule.kyotoshogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  international(
    'international',
    'International Variant',
    PieceAssets.directory(
      '$_path/kyotoshogi/international',
      rule: Rule.kyotoshogi,
      package: _package,
    ),
  ),
  dobutsu(
    'dobutsu',
    'Dobutsu',
    PieceAssets.directory('$_path/kyotoshogi/dobutsu', rule: Rule.kyotoshogi, package: _package),
  ),
  joyful(
    'joyful',
    'Joyful',
    PieceAssets.directory(
      '$_path/kyotoshogi/joyful',
      rule: Rule.kyotoshogi,
      package: _package,
      bidirectional: true,
    ),
  ),
  logyGames(
    'logy_games',
    'Logy Games',
    PieceAssets.directory('$_path/kyotoshogi/logy_games', rule: Rule.kyotoshogi, package: _package),
  ),
  mnemonic(
    'mnemonic',
    'Mnemonic',
    PieceAssets.directory(
      '$_path/kyotoshogi/mnemonic',
      rule: Rule.kyotoshogi,
      package: _package,
      bidirectional: true,
    ),
  );

  const KyotoshogiPieceSet(this.key, this.label, this.assets);

  @override
  final String key;

  @override
  final String label;

  @override
  final PieceAssets assets;
}

/// Piece sets for dobutsu shogi.
enum DobutsuPieceSet implements PieceSet {
  dobutsu(
    'dobutsu',
    'Dobutsu',
    PieceAssets.directory('$_path/dobutsu/dobutsu', rule: Rule.dobutsu, package: _package),
  );

  const DobutsuPieceSet(this.key, this.label, this.assets);

  @override
  final String key;

  @override
  final String label;

  @override
  final PieceAssets assets;
}
