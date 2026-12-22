import 'package:flutter/widgets.dart';

import 'models.dart';

/// Describes the colors of the board and of its highlights.
@immutable
class ShogiboardColorScheme {
  /// Creates a new [ShogiboardColorScheme] with the provided values.
  const ShogiboardColorScheme({
    required this.board,
    required this.grid,
    this.boardImage,
    this.flippedBoardImage,
    this.lightSquares,
    this.lightZoneSquares,
    this.coordinates,
    this.gridWidth = 1.0,
    this.dashedGrid = false,
    this.starPoints = true,
    this.lastMove = const HighlightDetails(solidColor: Color(0x699bc700)),
    this.selected = const HighlightDetails(solidColor: Color(0x8014551e)),
    this.validMoves = const Color(0x8014551e),
    this.validPremoves = const Color(0x80141e55),
  });

  /// Color of the board, visible if there is no [boardImage].
  final Color board;

  /// Color of the grid lines and of the coordinates.
  final Color grid;

  /// Optional image that covers the board, drawn below the grid.
  final AssetImage? boardImage;

  /// Optional image that replaces [boardImage] when the board is oriented for gote.
  final AssetImage? flippedBoardImage;

  /// Color of every other square, for checkered boards. The remaining squares have the [board] color.
  final Color? lightSquares;

  /// Color of the light squares in the promotion zones of the 9x9 board.
  ///
  /// Defaults to [lightSquares].
  final Color? lightZoneSquares;

  /// Color of the coordinates drawn inside of the board. Defaults to [grid].
  final Color? coordinates;

  /// Width of the grid lines. No grid is drawn if it is 0.
  final double gridWidth;

  /// Whether the grid lines are dashed.
  final bool dashedGrid;

  /// Whether to draw the star points (hoshi), at the corners of the promotion zones.
  final bool starPoints;

  /// Color of highlighted last move
  final HighlightDetails lastMove;

  /// Color of highlighted selected square
  final HighlightDetails selected;

  /// Color of squares occupied with valid moves dots
  final Color validMoves;

  /// Color of squares occupied with valid premoves dots
  final Color validPremoves;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;

    return other is ShogiboardColorScheme &&
        other.board == board &&
        other.grid == grid &&
        other.boardImage == boardImage &&
        other.flippedBoardImage == flippedBoardImage &&
        other.lightSquares == lightSquares &&
        other.lightZoneSquares == lightZoneSquares &&
        other.coordinates == coordinates &&
        other.gridWidth == gridWidth &&
        other.dashedGrid == dashedGrid &&
        other.starPoints == starPoints &&
        other.lastMove == lastMove &&
        other.selected == selected &&
        other.validMoves == validMoves &&
        other.validPremoves == validPremoves;
  }

  @override
  int get hashCode => Object.hash(
    board,
    grid,
    boardImage,
    flippedBoardImage,
    lightSquares,
    lightZoneSquares,
    coordinates,
    gridWidth,
    dashedGrid,
    starPoints,
    lastMove,
    selected,
    validMoves,
    validPremoves,
  );

  /// Creates a copy of this [ShogiboardColorScheme] with the given fields replaced by the new values.
  ShogiboardColorScheme copyWith({
    Color? board,
    Color? grid,
    AssetImage? boardImage,
    AssetImage? flippedBoardImage,
    Color? lightSquares,
    Color? lightZoneSquares,
    Color? coordinates,
    double? gridWidth,
    bool? dashedGrid,
    bool? starPoints,
    HighlightDetails? lastMove,
    HighlightDetails? selected,
    Color? validMoves,
    Color? validPremoves,
  }) {
    return ShogiboardColorScheme(
      board: board ?? this.board,
      grid: grid ?? this.grid,
      boardImage: boardImage ?? this.boardImage,
      flippedBoardImage: flippedBoardImage ?? this.flippedBoardImage,
      lightSquares: lightSquares ?? this.lightSquares,
      lightZoneSquares: lightZoneSquares ?? this.lightZoneSquares,
      coordinates: coordinates ?? this.coordinates,
      gridWidth: gridWidth ?? this.gridWidth,
      dashedGrid: dashedGrid ?? this.dashedGrid,
      starPoints: starPoints ?? this.starPoints,
      lastMove: lastMove ?? this.lastMove,
      selected: selected ?? this.selected,
      validMoves: validMoves ?? this.validMoves,
      validPremoves: validPremoves ?? this.validPremoves,
    );
  }

  /// Plain orange board.
  static const orange = ShogiboardColorScheme(board: Color(0xfff4bf57), grid: Color(0xff000000));

  /// Plain light wood color.
  static const natural = ShogiboardColorScheme(board: Color(0xffffd890), grid: Color(0xff000000));

  /// Wooden board, the default on lishogi.
  static const wood = ShogiboardColorScheme(
    board: Color(0xffe0b060),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/wood.webp', package: 'shogiground'),
  );

  /// Alternative wooden board.
  static const wood1 = ShogiboardColorScheme(
    board: Color(0xffe0b060),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/wood1.webp', package: 'shogiground'),
  );

  /// Kaya wood.
  static const kaya1 = ShogiboardColorScheme(
    board: Color(0xffe0b060),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/kaya1.webp', package: 'shogiground'),
  );

  /// Alternative kaya wood.
  static const kaya2 = ShogiboardColorScheme(
    board: Color(0xffe0b060),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/kaya2.webp', package: 'shogiground'),
  );

  /// Oak wood.
  static const oak = ShogiboardColorScheme(
    board: Color(0xffd0a060),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/oak.webp', package: 'shogiground'),
  );

  /// Blue checkered board.
  static const blue = ShogiboardColorScheme(
    board: Color(0xff617a8e),
    grid: Color(0xff000000),
    lightSquares: Color(0xff99aec2),
    lightZoneSquares: Color(0xff91a4b6),
    coordinates: Color(0xffeeeeee),
    gridWidth: 0.0,
  );

  /// Gray checkered board.
  static const gray = ShogiboardColorScheme(
    board: Color(0xff878787),
    grid: Color(0xff000000),
    lightSquares: Color(0xffd1d1d1),
    lightZoneSquares: Color(0xffc0c0c0),
    coordinates: Color(0xffeeeeee),
    gridWidth: 0.0,
  );

  /// Painting.
  static const painting1 = ShogiboardColorScheme(
    board: Color(0xffd8c8a0),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/painting1.webp', package: 'shogiground'),
  );

  /// Another painting.
  static const painting2 = ShogiboardColorScheme(
    board: Color(0xffd8c8a0),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/painting2.webp', package: 'shogiground'),
  );

  /// The golden pavilion, Kinkaku-ji.
  static const kinkaku = ShogiboardColorScheme(
    board: Color(0xffd8c8a0),
    grid: Color(0xff000000),
    boardImage: AssetImage('assets/boards/kinkaku.webp', package: 'shogiground'),
  );

  /// Dark space.
  static const space = ShogiboardColorScheme(
    board: Color(0xff202030),
    grid: Color(0xffeeeeee),
    boardImage: AssetImage('assets/boards/space.webp', package: 'shogiground'),
  );

  /// Sky and forest, for any board size.
  static const dobutsu = ShogiboardColorScheme(
    board: Color(0xffc8e0a0),
    grid: Color(0xffbb645c),
    boardImage: AssetImage('assets/boards/dobutsu.webp', package: 'shogiground'),
    flippedBoardImage: AssetImage('assets/boards/dobutsu_flip.webp', package: 'shogiground'),
    coordinates: Color(0xffc36e5f),
    gridWidth: 2.0,
    dashedGrid: true,
    starPoints: false,
  );

  /// Sky and forest, made for the 3x4 board of dobutsu shogi.
  static const dobutsuVariant = ShogiboardColorScheme(
    board: Color(0xffc8e0a0),
    grid: Color(0xffbb645c),
    boardImage: AssetImage('assets/boards/v-dobutsu.webp', package: 'shogiground'),
    flippedBoardImage: AssetImage('assets/boards/v-dobutsu-flip.webp', package: 'shogiground'),
    coordinates: Color(0xffc36e5f),
    gridWidth: 2.0,
    dashedGrid: true,
    starPoints: false,
  );
}

/// The board themes available on lishogi.
enum ShogiboardTheme {
  orange('Orange', ShogiboardColorScheme.orange),
  natural('Natural', ShogiboardColorScheme.natural),
  wood('Wood', ShogiboardColorScheme.wood),
  wood1('Wood alternative', ShogiboardColorScheme.wood1),
  kaya1('Kaya wood', ShogiboardColorScheme.kaya1),
  kaya2('Kaya wood 2', ShogiboardColorScheme.kaya2),
  oak('Oak', ShogiboardColorScheme.oak),
  blue('Blue', ShogiboardColorScheme.blue),
  gray('Gray', ShogiboardColorScheme.gray),
  painting1('Painting 1', ShogiboardColorScheme.painting1),
  painting2('Painting 2', ShogiboardColorScheme.painting2),
  kinkaku('Kinkaku-ji', ShogiboardColorScheme.kinkaku),
  space('Space', ShogiboardColorScheme.space),
  dobutsu('Dobutsu', ShogiboardColorScheme.dobutsu),
  dobutsuVariant('Dobutsu 3x4', ShogiboardColorScheme.dobutsuVariant);

  const ShogiboardTheme(this.label, this.colorScheme);

  /// Human readable name of the theme.
  final String label;

  /// The colors and images of the theme.
  final ShogiboardColorScheme colorScheme;
}
