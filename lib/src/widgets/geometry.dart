import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

/// Width to height ratio of the squares, for all variants.
const double kSquareAspectRatio = 11 / 12;

// The field with the same name hides this function inside of the class.
const _dimensionsOf = dimensions;

/// Describes where the squares are on a board of a given width.
///
/// This is the only place that converts between [Square]s and offsets.
///
/// The board is seen from the side of [orientation]. From sente's point of view the first file is
/// on the right and the first rank is at the top.
@immutable
class ShogiboardGeometry {
  /// Creates a geometry for a board with the given [dimensions].
  const ShogiboardGeometry({
    required this.width,
    required this.dimensions,
    required this.orientation,
    this.squareAspectRatio = kSquareAspectRatio,
  }) : assert(squareAspectRatio > 0);

  /// Creates a geometry for a board with the dimensions of the [rule].
  ShogiboardGeometry.fromRule(
    Rule rule, {
    required double width,
    required Side orientation,
    double squareAspectRatio = kSquareAspectRatio,
  }) : this(
         width: width,
         dimensions: _dimensionsOf(rule),
         orientation: orientation,
         squareAspectRatio: squareAspectRatio,
       );

  /// Visual width of the board.
  final double width;

  /// Number of files and ranks of the board.
  final Dimensions dimensions;

  /// Side by which the board is oriented.
  final Side orientation;

  /// Width of a square divided by its height.
  final double squareAspectRatio;

  /// Number of files of the board.
  int get files => dimensions.files;

  /// Number of ranks of the board.
  int get ranks => dimensions.ranks;

  /// Width of a single square.
  double get squareWidth => width / files;

  /// Height of a single square.
  double get squareHeight => squareWidth / squareAspectRatio;

  /// Size of a single square.
  Size get squareSize => Size(squareWidth, squareHeight);

  /// Visual height of the board.
  double get height => squareHeight * ranks;

  /// Visual size of the board.
  Size get size => Size(width, height);

  /// All the squares of the board, from left to right then top to bottom for sente.
  Iterable<Square> get squares sync* {
    for (int rank = 0; rank < ranks; rank++) {
      for (int file = files - 1; file >= 0; file--) {
        yield Square.fromCoords(File(file), Rank(rank));
      }
    }
  }

  /// The file displayed in the given [column], counted from the left.
  File fileOfColumn(int column) => File(orientation == Side.sente ? files - 1 - column : column);

  /// The rank displayed in the given [row], counted from the top.
  Rank rankOfRow(int row) => Rank(orientation == Side.sente ? row : ranks - 1 - row);

  /// The column of the [square], counted from the left.
  int columnOf(Square square) =>
      orientation == Side.sente ? files - 1 - square.file : square.file.value;

  /// The row of the [square], counted from the top.
  int rowOf(Square square) =>
      orientation == Side.sente ? square.rank.value : ranks - 1 - square.rank;

  /// Converts a square to the offset of its top left corner.
  Offset squareOffset(Square square) =>
      Offset(columnOf(square) * squareWidth, rowOf(square) * squareHeight);

  /// Returns the area covered by a square.
  Rect squareRect(Square square) => squareOffset(square) & squareSize;

  /// Converts a board offset to a square.
  ///
  /// Returns `null` if the offset is outside the board.
  Square? offsetSquare(Offset offset) {
    final column = (offset.dx / squareWidth).floor();
    final row = (offset.dy / squareHeight).floor();
    if (column < 0 || column >= files || row < 0 || row >= ranks) return null;
    return Square.fromCoords(fileOfColumn(column), rankOfRow(row));
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ShogiboardGeometry &&
            other.runtimeType == runtimeType &&
            other.width == width &&
            other.files == files &&
            other.ranks == ranks &&
            other.orientation == orientation &&
            other.squareAspectRatio == squareAspectRatio;
  }

  @override
  int get hashCode => Object.hash(width, files, ranks, orientation, squareAspectRatio);
}
