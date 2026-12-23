import 'package:flutter/widgets.dart';
import 'models.dart';

/// Options that control the drawing of shapes on the board.
///
/// When [enable] is true, the gestures of the user draw instead of moving pieces: a tap on a square
/// draws a [Circle], and dragging from one square to another an [Arrow]. Drawing the same shape
/// again removes it. Pieces on the board and in hand cannot be moved in the meantime.
///
/// Completed shapes stay on the board when [enable] is set back to false, until the user selects a
/// piece. They can also be cleared with [ShogiboardController.clearDrawnShapes].
///
/// Externally supplied shapes (engine arrows, analysis annotations, etc.)
/// are passed separately via [Shogiboard.shapes]; the board renders the
/// union of both sets.
@immutable
class DrawShapeOptions {
  const DrawShapeOptions({
    this.enable = false,
    this.newShapeColor = const Color(0xAA15781b), // default to lishogi.org green
  });

  /// Whether the user draws shapes instead of moving pieces.
  final bool enable;

  /// The color of the shape being drawn.
  final Color newShapeColor;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;

    return other is DrawShapeOptions &&
        other.enable == enable &&
        other.newShapeColor == newShapeColor;
  }

  @override
  int get hashCode => Object.hash(enable, newShapeColor);
}
