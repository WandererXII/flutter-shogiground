import 'package:flutter/widgets.dart';
import 'models.dart';

/// Options that control the shape drawing gesture on the board.
///
/// When [enable] is true, the user can hold an empty square with one finger
/// and tap or drag with another to draw [Circle]s and [Arrow]s. Completed
/// shapes are stored in [ShogiboardController.drawnShapes] and can be
/// cleared with [ShogiboardController.clearDrawnShapes].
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

  /// Whether to enable shape drawing.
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
