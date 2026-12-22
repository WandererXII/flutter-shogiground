import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

import 'piece_set.dart';

/// The side that can interact with the board.
enum PlayerSide {
  /// No side can interact with the board.
  none,

  /// Both sides can interact with the board.
  ///
  /// This is used for games where both players can move the pieces as in over-the-board games.
  both,

  /// Only sente can interact with the board.
  sente,

  /// Only gote can interact with the board.
  gote,
}

/// Game data for an interactive shogiboard.
@immutable
class GameData {
  /// Creates a new [GameData] with the provided values.
  const GameData({
    this.rule = Rule.shogi,
    required this.sfen,
    required this.playerSide,
    required this.sideToMove,
    required this.validMoves,
    this.validDrops = const {},
    this.lastMove,
    this.checks = const {},
  });

  /// The shogi variant, which decides the board dimensions and the pieces.
  final Rule rule;

  /// The position as an SFEN string.
  ///
  /// It can be a full SFEN or its board part alone.
  final String sfen;

  /// The last move or drop played, used to highlight the corresponding squares.
  final MoveOrDrop? lastMove;

  /// Side that is allowed to move.
  final PlayerSide playerSide;

  /// Side which is to move.
  final Side sideToMove;

  /// Squares of the royal pieces in check, to be highlighted.
  ///
  /// There can be several of them in chushogi.
  final Set<Square> checks;

  /// Set of moves allowed to be played by current side to move.
  ///
  /// If a square is one of its own destinations, the move is played by tapping the selected piece
  /// again. This is meant for the second step of a lion in chushogi.
  final ValidMoves validMoves;

  /// Set of drops allowed to be played by current side to move.
  ///
  /// In kyotoshogi, where a piece can be dropped on either side, the destinations of one of its two
  /// roles are enough and apply to both. If both roles are given each has its own destinations.
  final ValidDrops validDrops;
}

/// Representation of the piece positions on a board.
typedef Pieces = Map<Square, Piece>;

/// Sets of each valid destinations for an origin square.
typedef ValidMoves = Map<Square, Set<Square>>;

/// Sets of each valid destinations for a role in hand.
typedef ValidDrops = Map<Role, Set<Square>>;

/// Square highlight color or image on the shogiboard.
@immutable
class HighlightDetails {
  const HighlightDetails({this.solidColor, this.image})
    : assert(
        solidColor != null || image != null,
        'You must provide either `solidColor` or `image`.',
      );

  final Color? solidColor;
  final AssetImage? image;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is HighlightDetails &&
            other.runtimeType == runtimeType &&
            other.solidColor == solidColor &&
            other.image == image;
  }

  @override
  int get hashCode => Object.hash(solidColor, image);
}

/// A move annotation represented by a symbol and a color.
@immutable
class Annotation {
  const Annotation({required this.symbol, required this.color, this.duration});

  /// Annotation symbol. Two letters max.
  final String symbol;

  /// Annotation background color.
  final Color color;

  /// Optional duration to create a transient annotation.
  final Duration? duration;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Annotation &&
            other.runtimeType == runtimeType &&
            other.symbol == symbol &&
            other.color == color &&
            other.duration == duration;
  }

  @override
  int get hashCode => Object.hash(symbol, color, duration);
}

/// Base class for shapes that can be drawn on the board.
sealed class Shape {
  /// Scale factor for the shape. Must be greater than 0.0 and at most 1.0.
  double get scale => 1.0;

  /// Decides what shape to draw based on the current shape and the new destination.
  Shape newDest(Square newDest);

  /// Returns a new shape with the same properties but a different scale.
  Shape withScale(double scale);
}

/// A circle shape that can be drawn on the board.
@immutable
class Circle implements Shape {
  /// Creates a new [Circle] with the provided values.
  ///
  /// The [scale] must be greater than 0.0 and at most 1.0.
  const Circle({required this.color, required this.orig, this.scale = 1.0})
    : assert(scale > 0.0 && scale <= 1.0);

  final Color color;
  final Square orig;

  /// Stroke width of the circle will be scaled by this factor.
  ///
  /// If 1.0, the width will be 1/16th of the square size.
  @override
  final double scale;

  @override
  Shape newDest(Square newDest) {
    return newDest == orig ? this : Arrow(color: color, orig: orig, dest: newDest, scale: scale);
  }

  @override
  Shape withScale(double newScale) {
    return Circle(color: color, orig: orig, scale: newScale);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Circle &&
            other.runtimeType == runtimeType &&
            other.orig == orig &&
            other.color == color &&
            other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(color, orig, scale);

  /// Creates a copy of this [Circle] with the given fields replaced by the new values.
  Circle copyWith({Color? color, Square? orig, double? scale}) {
    return Circle(color: color ?? this.color, orig: orig ?? this.orig, scale: scale ?? this.scale);
  }
}

/// An arrow shape that can be drawn on the board.
@immutable
class Arrow implements Shape {
  final Color color;
  final Square orig;
  final Square dest;

  /// Width of the arrow and size of its tip will be scaled by this factor.
  ///
  /// If 1.0, the width will be 1/4th of the square size.
  @override
  final double scale;

  /// Creates a new [Arrow] with the provided values.
  ///
  /// The [orig] and [dest] must be different squares.
  /// The [scale] must be greater than 0.0 and at most 1.0.
  const Arrow({required this.color, required this.orig, required this.dest, this.scale = 1.0})
    : assert(orig != dest && scale > 0.0 && scale <= 1.0);

  @override
  Shape newDest(Square newDest) {
    return newDest == orig
        ? Circle(color: color, orig: orig, scale: scale)
        : Arrow(color: color, orig: orig, dest: newDest, scale: scale);
  }

  @override
  Shape withScale(double newScale) {
    return Arrow(color: color, orig: orig, dest: dest, scale: newScale);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Arrow &&
            other.runtimeType == runtimeType &&
            other.orig == orig &&
            other.dest == dest &&
            other.color == color &&
            other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(color, orig, dest, scale);

  /// Creates a copy of this [Arrow] with the given fields replaced by the new values.
  Arrow copyWith({Color? color, Square? orig, Square? dest, double? scale}) {
    return Arrow(
      color: color ?? this.color,
      orig: orig ?? this.orig,
      dest: dest ?? this.dest,
      scale: scale ?? this.scale,
    );
  }
}

/// A piece shape that can be drawn on the board.
@immutable
class PieceShape implements Shape {
  final Color? color;
  final Piece piece;
  final Square orig;
  final PieceAssets pieceAssets;
  final double opacity;
  @override
  final double scale;

  /// Creates a new [PieceShape] with the provided values.
  ///
  /// The [scale] must be greater than 0.0 and at most 1.0.
  /// The default [opacity] is 0.5 and the default [scale] is 0.9.
  const PieceShape({
    this.color,
    required this.piece,
    required this.orig,
    required this.pieceAssets,
    this.opacity = 0.5,
    this.scale = 0.9,
  }) : assert(scale > 0.0 && scale <= 1.0);

  @override
  Shape newDest(Square newDest) {
    return this;
  }

  @override
  Shape withScale(double newScale) {
    return PieceShape(
      color: color,
      piece: piece,
      orig: orig,
      pieceAssets: pieceAssets,
      opacity: opacity,
      scale: newScale,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PieceShape &&
            other.runtimeType == runtimeType &&
            other.color == color &&
            other.piece == piece &&
            other.orig == orig &&
            other.pieceAssets == pieceAssets &&
            other.opacity == opacity &&
            other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(color, opacity, piece, pieceAssets, orig, scale);

  /// Creates a copy of this [PieceShape] with the given fields replaced by the new values.
  PieceShape copyWith({
    Color? color,
    Piece? piece,
    Square? orig,
    PieceAssets? pieceAssets,
    double? opacity,
    double? scale,
  }) {
    return PieceShape(
      color: color ?? this.color,
      piece: piece ?? this.piece,
      orig: orig ?? this.orig,
      pieceAssets: pieceAssets ?? this.pieceAssets,
      opacity: opacity ?? this.opacity,
      scale: scale ?? this.scale,
    );
  }
}

/// An arbitrary widget drawn on a square of the board.
///
/// Use it to decorate a square with something the built-in shapes cannot express, such as an icon
/// or a badge.
@immutable
class CustomShape implements Shape {
  /// Creates a new [CustomShape] with the provided values.
  ///
  /// The [scale] must be greater than 0.0 and at most 1.0.
  const CustomShape({required this.orig, required this.child, this.scale = 1.0})
    : assert(scale > 0.0 && scale <= 1.0);

  /// The square on which the widget is drawn.
  final Square orig;

  /// The widget to draw, centered on [orig].
  final Widget child;

  /// The widget is laid out in a box of `scale` times the square size.
  @override
  final double scale;

  @override
  Shape newDest(Square newDest) {
    return this;
  }

  @override
  Shape withScale(double newScale) {
    return CustomShape(orig: orig, child: child, scale: newScale);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CustomShape &&
            other.runtimeType == runtimeType &&
            other.orig == orig &&
            other.child == child &&
            other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(orig, child, scale);

  /// Creates a copy of this [CustomShape] with the given fields replaced by the new values.
  CustomShape copyWith({Square? orig, Widget? child, double? scale}) {
    return CustomShape(
      orig: orig ?? this.orig,
      child: child ?? this.child,
      scale: scale ?? this.scale,
    );
  }
}
