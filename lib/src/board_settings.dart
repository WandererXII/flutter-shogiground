import 'package:dartshogi/dartshogi.dart' show Side;
import 'package:flutter/widgets.dart';

import 'board_color_scheme.dart';
import 'piece_set.dart';
import 'coordinates.dart';
import 'draw_shape_options.dart';

/// Describes how moves are made on an interactive board.
enum PieceShiftMethod {
  /// First tap the piece to be moved, then tap the target square.
  tapTwoSquares,

  /// Drag-and-drop the piece to the target square.
  drag,

  /// Both tap and drag are enabled.
  either,
}

/// Describes how pieces on the board are oriented.
///
/// In most piece sets the direction a piece points to is the only thing that tells the sides
/// apart, so [facingUser] and [sideToPlay] are only useful with the few sets that draw each side
/// differently.
enum PieceOrientationBehavior {
  /// Pieces are always facing user.
  facingUser,

  /// Opponent's pieces are upside down (the default).
  opponentUpsideDown,

  /// Piece orientation matches side to play, for over the board play where each user grabs the device in turn.
  sideToPlay;

  /// Whether the pieces of the [side] face up, on a board seen from [orientation].
  bool isFacingUp(Side side, {required Side orientation, Side? sideToMove}) => switch (this) {
    facingUser => true,
    opponentUpsideDown => side == orientation,
    sideToPlay => sideToMove != orientation.opposite,
  };
}

/// Describes the kind of drag target highlighted on the board when dragging a piece.
enum DragTargetKind {
  /// A circle twice the size of a board square.
  circle,

  /// A square the size of a board square.
  square,

  /// No target is shown.
  none,
}

/// Describes the border of the board.
@immutable
class BoardBorder {
  /// Creates a new border with the provided values.
  const BoardBorder({required this.color, required this.width});

  /// Color of the border
  final Color color;

  /// Width of the border
  final double width;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is BoardBorder && other.color == color && other.width == width;
  }

  @override
  int get hashCode => Object.hash(color, width);

  BoardBorder copyWith({Color? color, double? width}) {
    return BoardBorder(color: color ?? this.color, width: width ?? this.width);
  }
}

/// Board settings that controls visual aspects and behavior of the board.
///
/// This is meant for fixed settings that don't change during a game. Sensible defaults are
/// provided.
@immutable
class ShogiboardSettings {
  const ShogiboardSettings({
    // theme
    this.colorScheme = ShogiboardColorScheme.natural,
    this.pieceAssets = kDefaultPieceAssets,
    // visual settings
    this.border,
    this.borderRadius = BorderRadius.zero,
    this.boxShadow = const <BoxShadow>[],
    this.brightness = 1.0,
    this.contrast = 1.0,
    this.hue = 0.0,
    this.enableCoordinates = true,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.numeric,
    this.animationDuration = const Duration(milliseconds: 250),
    this.showLastMove = true,
    this.showValidMoves = true,
    this.blindfoldMode = false,
    this.dragFeedbackScale = 2.0,
    this.dragFeedbackOffset = const Offset(0.0, -1.0),
    this.dragTargetKind = DragTargetKind.circle,
    this.pieceOrientationBehavior = PieceOrientationBehavior.opponentUpsideDown,

    // shape drawing
    this.drawShape = const DrawShapeOptions(),

    // behavior settings
    this.enablePremoves = true,
    this.pieceShiftMethod = PieceShiftMethod.either,
    this.moveOnRelease = false,
  });

  /// Theme of the board
  final ShogiboardColorScheme colorScheme;

  /// Piece set
  final PieceAssets pieceAssets;

  /// Optional border of the board
  final BoardBorder? border;

  /// Border radius of the board
  final BorderRadiusGeometry borderRadius;

  /// Box shadow of the board
  final List<BoxShadow> boxShadow;

  /// Brightness adjustment of the board
  ///
  /// A value under 1.0 darkens the board, while a value over 1.0 brightens it.
  /// A value of 0.0 will make it completely black. Default value is 1.0.
  final double brightness;

  /// Contrast adjustment of the board
  ///
  /// A value under 1.0 decreases the contrast, while a value over 1.0 increases it.
  /// A value of 0.0 will make it completely gray. Default value is 1.0.
  final double contrast;

  /// Hue rotation of the board as an angle in degree from 0.0 to 360.0.
  ///
  /// A value of 0.0 leaves the hue unchanged. Default value is 0.0.
  final double hue;

  /// Whether to show board coordinates
  final bool enableCoordinates;

  /// Notation of the file coordinates, displayed along the top edge.
  final CoordinateNotation fileNotation;

  /// Notation of the rank coordinates, displayed along the right edge.
  final CoordinateNotation rankNotation;

  /// Piece animation duration
  final Duration animationDuration;

  /// Whether to show last move highlight
  final bool showLastMove;

  /// Whether to show valid moves
  final bool showValidMoves;

  /// Pieces are hidden in blindfold mode
  final bool blindfoldMode;

  // Scale up factor for the piece currently under drag
  final double dragFeedbackScale;

  // Offset for the piece currently under drag
  final Offset dragFeedbackOffset;

  /// The kind of drag target highlight when dragging a piece
  final DragTargetKind dragTargetKind;

  /// Controls if any pieces are displayed upside down.
  final PieceOrientationBehavior pieceOrientationBehavior;

  /// Whether premoves are enabled.
  final bool enablePremoves;

  /// Controls how moves are made.
  final PieceShiftMethod pieceShiftMethod;

  /// Whether a tap-to-move (selecting a piece, then a destination) is triggered
  /// when the pointer is released rather than when it is pressed.
  ///
  /// By default (`false`) the move is made as soon as the destination square is
  /// touched. When set to `true`, after a piece has been selected, touching a
  /// square only arms the move: the user can slide their finger to change the
  /// destination, and the move is committed on the square where the pointer is
  /// released. A square target follows the finger while choosing, like when
  /// dragging a piece but without the piece, and uses [dragTargetKind].
  ///
  /// This has no effect on drag-and-drop, which always commits on release.
  final bool moveOnRelease;

  /// Options that control the shape drawing gesture (enable/disable and color).
  ///
  /// Drawn shapes are stored in [ShogiboardController] and can be cleared with
  /// [ShogiboardController.clearDrawnShapes].
  final DrawShapeOptions drawShape;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is ShogiboardSettings &&
        other.colorScheme == colorScheme &&
        other.pieceAssets == pieceAssets &&
        other.border == border &&
        other.borderRadius == borderRadius &&
        other.boxShadow == boxShadow &&
        other.brightness == brightness &&
        other.contrast == contrast &&
        other.hue == hue &&
        other.enableCoordinates == enableCoordinates &&
        other.fileNotation == fileNotation &&
        other.rankNotation == rankNotation &&
        other.animationDuration == animationDuration &&
        other.showLastMove == showLastMove &&
        other.showValidMoves == showValidMoves &&
        other.blindfoldMode == blindfoldMode &&
        other.dragFeedbackScale == dragFeedbackScale &&
        other.dragFeedbackOffset == dragFeedbackOffset &&
        other.dragTargetKind == dragTargetKind &&
        other.pieceOrientationBehavior == pieceOrientationBehavior &&
        other.enablePremoves == enablePremoves &&
        other.pieceShiftMethod == pieceShiftMethod &&
        other.moveOnRelease == moveOnRelease &&
        other.drawShape == drawShape;
  }

  @override
  int get hashCode => Object.hashAll([
    colorScheme,
    pieceAssets,
    border,
    borderRadius,
    boxShadow,
    brightness,
    contrast,
    hue,
    enableCoordinates,
    fileNotation,
    rankNotation,
    animationDuration,
    showLastMove,
    showValidMoves,
    blindfoldMode,
    dragFeedbackScale,
    dragFeedbackOffset,
    dragTargetKind,
    pieceOrientationBehavior,
    enablePremoves,
    pieceShiftMethod,
    moveOnRelease,
    drawShape,
  ]);

  ShogiboardSettings copyWith({
    ShogiboardColorScheme? colorScheme,
    double? brightness,
    double? contrast,
    double? hue,
    PieceAssets? pieceAssets,
    BoardBorder? border,
    BorderRadiusGeometry? borderRadius,
    List<BoxShadow>? boxShadow,
    bool? enableCoordinates,
    CoordinateNotation? fileNotation,
    CoordinateNotation? rankNotation,
    Duration? animationDuration,
    bool? showLastMove,
    bool? showValidMoves,
    bool? blindfoldMode,
    double? dragFeedbackScale,
    Offset? dragFeedbackOffset,
    DragTargetKind? dragTargetKind,
    PieceOrientationBehavior? pieceOrientationBehavior,
    bool? enablePremoves,
    PieceShiftMethod? pieceShiftMethod,
    bool? moveOnRelease,
    DrawShapeOptions? drawShape,
  }) {
    return ShogiboardSettings(
      colorScheme: colorScheme ?? this.colorScheme,
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      hue: hue ?? this.hue,
      pieceAssets: pieceAssets ?? this.pieceAssets,
      border: border ?? this.border,
      borderRadius: borderRadius ?? this.borderRadius,
      boxShadow: boxShadow ?? this.boxShadow,
      enableCoordinates: enableCoordinates ?? this.enableCoordinates,
      fileNotation: fileNotation ?? this.fileNotation,
      rankNotation: rankNotation ?? this.rankNotation,
      animationDuration: animationDuration ?? this.animationDuration,
      showLastMove: showLastMove ?? this.showLastMove,
      showValidMoves: showValidMoves ?? this.showValidMoves,
      blindfoldMode: blindfoldMode ?? this.blindfoldMode,
      dragFeedbackScale: dragFeedbackScale ?? this.dragFeedbackScale,
      dragFeedbackOffset: dragFeedbackOffset ?? this.dragFeedbackOffset,
      dragTargetKind: dragTargetKind ?? this.dragTargetKind,
      pieceOrientationBehavior: pieceOrientationBehavior ?? this.pieceOrientationBehavior,
      enablePremoves: enablePremoves ?? this.enablePremoves,
      pieceShiftMethod: pieceShiftMethod ?? this.pieceShiftMethod,
      moveOnRelease: moveOnRelease ?? this.moveOnRelease,
      drawShape: drawShape ?? this.drawShape,
    );
  }
}

/// Visual settings for a [StaticShogiboard].
///
/// This is the non-interactive counterpart of [ShogiboardSettings]: it exposes
/// only the options that are meaningful for a board the user cannot play on
/// (no premoves, drag, promotion, shift method, etc.).
///
/// Use [StaticShogiboardSettings.fromBoardSettings] to derive one from an
/// existing [ShogiboardSettings].
@immutable
class StaticShogiboardSettings {
  const StaticShogiboardSettings({
    this.colorScheme = ShogiboardColorScheme.natural,
    this.pieceAssets = kDefaultPieceAssets,
    this.border,
    this.borderRadius = BorderRadius.zero,
    this.boxShadow = const <BoxShadow>[],
    this.brightness = 1.0,
    this.contrast = 1.0,
    this.hue = 0.0,
    this.enableCoordinates = false,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.numeric,
    this.animationDuration = const Duration(milliseconds: 200),
    this.showLastMove = true,
    this.blindfoldMode = false,
    this.pieceOrientationBehavior = PieceOrientationBehavior.opponentUpsideDown,
  });

  /// Derives static settings from a full [ShogiboardSettings], keeping only the
  /// options relevant to a non-interactive board.
  factory StaticShogiboardSettings.fromBoardSettings(ShogiboardSettings settings) {
    return StaticShogiboardSettings(
      colorScheme: settings.colorScheme,
      pieceAssets: settings.pieceAssets,
      border: settings.border,
      borderRadius: settings.borderRadius,
      boxShadow: settings.boxShadow,
      brightness: settings.brightness,
      contrast: settings.contrast,
      hue: settings.hue,
      enableCoordinates: settings.enableCoordinates,
      fileNotation: settings.fileNotation,
      rankNotation: settings.rankNotation,
      animationDuration: settings.animationDuration,
      showLastMove: settings.showLastMove,
      blindfoldMode: settings.blindfoldMode,
      pieceOrientationBehavior: settings.pieceOrientationBehavior,
    );
  }

  /// Theme of the board
  final ShogiboardColorScheme colorScheme;

  /// Piece set
  final PieceAssets pieceAssets;

  /// Optional border of the board
  final BoardBorder? border;

  /// Border radius of the board
  final BorderRadiusGeometry borderRadius;

  /// Box shadow of the board
  final List<BoxShadow> boxShadow;

  /// Brightness adjustment of the board
  final double brightness;

  /// Contrast adjustment of the board
  final double contrast;

  /// Hue rotation of the board as an angle in degree from 0.0 to 360.0.
  final double hue;

  /// Whether to show board coordinates
  final bool enableCoordinates;

  /// Notation of the file coordinates, displayed along the top edge.
  final CoordinateNotation fileNotation;

  /// Notation of the rank coordinates, displayed along the right edge.
  final CoordinateNotation rankNotation;

  /// Piece animation duration (pieces animate when the position changes)
  final Duration animationDuration;

  /// Whether to show last move highlight
  final bool showLastMove;

  /// Pieces are hidden in blindfold mode
  final bool blindfoldMode;

  /// Controls if any pieces are displayed upside down.
  final PieceOrientationBehavior pieceOrientationBehavior;

  StaticShogiboardSettings copyWith({
    ShogiboardColorScheme? colorScheme,
    PieceAssets? pieceAssets,
    BoardBorder? border,
    BorderRadiusGeometry? borderRadius,
    List<BoxShadow>? boxShadow,
    double? brightness,
    double? contrast,
    double? hue,
    bool? enableCoordinates,
    CoordinateNotation? fileNotation,
    CoordinateNotation? rankNotation,
    Duration? animationDuration,
    bool? showLastMove,
    bool? blindfoldMode,
    PieceOrientationBehavior? pieceOrientationBehavior,
  }) {
    return StaticShogiboardSettings(
      colorScheme: colorScheme ?? this.colorScheme,
      pieceAssets: pieceAssets ?? this.pieceAssets,
      border: border ?? this.border,
      borderRadius: borderRadius ?? this.borderRadius,
      boxShadow: boxShadow ?? this.boxShadow,
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      hue: hue ?? this.hue,
      enableCoordinates: enableCoordinates ?? this.enableCoordinates,
      fileNotation: fileNotation ?? this.fileNotation,
      rankNotation: rankNotation ?? this.rankNotation,
      animationDuration: animationDuration ?? this.animationDuration,
      showLastMove: showLastMove ?? this.showLastMove,
      blindfoldMode: blindfoldMode ?? this.blindfoldMode,
      pieceOrientationBehavior: pieceOrientationBehavior ?? this.pieceOrientationBehavior,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is StaticShogiboardSettings &&
        other.colorScheme == colorScheme &&
        other.pieceAssets == pieceAssets &&
        other.border == border &&
        other.borderRadius == borderRadius &&
        other.boxShadow == boxShadow &&
        other.brightness == brightness &&
        other.contrast == contrast &&
        other.hue == hue &&
        other.enableCoordinates == enableCoordinates &&
        other.fileNotation == fileNotation &&
        other.rankNotation == rankNotation &&
        other.animationDuration == animationDuration &&
        other.showLastMove == showLastMove &&
        other.blindfoldMode == blindfoldMode &&
        other.pieceOrientationBehavior == pieceOrientationBehavior;
  }

  @override
  int get hashCode => Object.hashAll([
    colorScheme,
    pieceAssets,
    border,
    borderRadius,
    boxShadow,
    brightness,
    contrast,
    hue,
    enableCoordinates,
    fileNotation,
    rankNotation,
    animationDuration,
    showLastMove,
    blindfoldMode,
    pieceOrientationBehavior,
  ]);
}
