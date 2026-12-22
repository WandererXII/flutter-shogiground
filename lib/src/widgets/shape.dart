import 'dart:math' as math;
import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

import '../board_settings.dart';
import '../models.dart';
import 'geometry.dart';
import 'board.dart';
import 'positioned_square.dart';

/// A Widget that displays a shape overlay on the [Shogiboard].
///
/// Typically used to display arrows, circles, and piece masks on the board.
class BoardShapeWidget extends StatelessWidget {
  const BoardShapeWidget({
    super.key,
    required this.shape,
    required this.geometry,
    this.pieceOrientationBehavior = PieceOrientationBehavior.opponentUpsideDown,
    this.sideToMove,
  });

  /// The shape to display on the board.
  ///
  /// Currently supported shapes are [Arrow], [Circle], [PieceShape] and [CustomShape].
  final Shape shape;

  /// The geometry of the board.
  final ShogiboardGeometry geometry;

  /// How the piece of a [PieceShape] is oriented relative to the board.
  final PieceOrientationBehavior pieceOrientationBehavior;

  /// The side to move, if [pieceOrientationBehavior] depends on it.
  final Side? sideToMove;

  @override
  Widget build(BuildContext context) {
    switch (shape) {
      case Arrow(:final color, :final orig, :final dest, :final scale):
        return SizedBox.fromSize(
          size: geometry.size,
          child: CustomPaint(
            painter: _ArrowPainter(
              color,
              geometry.squareRect(orig).center,
              geometry.squareRect(dest).center,
              geometry.squareSize.shortestSide,
              scale,
            ),
          ),
        );
      case Circle(:final color, :final orig, :final scale):
        return SizedBox.fromSize(
          size: geometry.size,
          child: CustomPaint(
            painter: _CirclePainter(
              color,
              geometry.squareRect(orig).center,
              geometry.squareSize.shortestSide,
              scale,
            ),
          ),
        );
      case PieceShape(
        :final color,
        :final orig,
        :final piece,
        :final pieceAssets,
        :final opacity,
        :final scale,
      ):
        {
          final asset = pieceAssets.assetFor(
            piece,
            facingUp: pieceOrientationBehavior.isFacingUp(
              piece.side,
              orientation: geometry.orientation,
              sideToMove: sideToMove,
            ),
          );
          return PositionedSquare(
            geometry: geometry,
            square: orig,
            child: Image.asset(
              asset.assetName,
              bundle: asset.bundle,
              package: asset.package,
              color: color,
              opacity: AlwaysStoppedAnimation(opacity),
              width: scale * geometry.squareWidth,
              height: scale * geometry.squareHeight,
            ),
          );
        }
      case CustomShape(:final orig, :final child, :final scale):
        return PositionedSquare(
          geometry: geometry,
          square: orig,
          child: IgnorePointer(
            child: Center(
              child: SizedBox.fromSize(size: geometry.squareSize * scale, child: child),
            ),
          ),
        );
    }
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.color, this.origCenter, this.destCenter, this.squareSize, this.scale);

  final Color color;
  final Offset origCenter;
  final Offset destCenter;
  final double squareSize;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final lineWidth = scale * squareSize / 4;
    final paint =
        Paint()
          ..strokeWidth = lineWidth
          ..color = color
          ..style = PaintingStyle.stroke;

    final margin = squareSize / 3;

    final angle = (destCenter - origCenter).direction;
    final fromMarginOffset = Offset(margin * math.cos(angle), margin * math.sin(angle));
    final arrowSize = scale * squareSize * 0.48;
    const arrowAngle = math.pi / 5;

    final from = origCenter + fromMarginOffset;
    final to = destCenter;

    final path = Path();
    path.moveTo(
      to.dx - arrowSize * math.cos(angle - arrowAngle),
      to.dy - arrowSize * math.sin(angle - arrowAngle),
    );
    path.lineTo(to.dx, to.dy);
    path.lineTo(
      to.dx - arrowSize * math.cos(angle + arrowAngle),
      to.dy - arrowSize * math.sin(angle + arrowAngle),
    );
    path.close();

    final arrowHeight = arrowSize * math.sin((math.pi - (arrowAngle * 2)) / 2);
    final arrowOffset = Offset(arrowHeight * math.cos(angle), arrowHeight * math.sin(angle));

    canvas.drawLine(from, to - arrowOffset, paint);

    final pathPaint =
        paint
          ..strokeWidth = 0
          ..style = PaintingStyle.fill;
    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) {
    return color != oldDelegate.color ||
        origCenter != oldDelegate.origCenter ||
        destCenter != oldDelegate.destCenter ||
        squareSize != oldDelegate.squareSize ||
        scale != oldDelegate.scale;
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter(this.color, this.center, this.squareSize, this.scale);
  final Color color;
  final Offset center;
  final double squareSize;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final lineWidth = scale * squareSize / 16;
    final paint =
        Paint()
          ..strokeWidth = lineWidth
          ..color = color
          ..style = PaintingStyle.stroke;

    final circle =
        Path()..addOval(Rect.fromCircle(center: center, radius: squareSize / 2 - lineWidth / 2));
    canvas.drawPath(circle, paint);
  }

  @override
  bool shouldRepaint(_CirclePainter oldDelegate) {
    return color != oldDelegate.color ||
        center != oldDelegate.center ||
        squareSize != oldDelegate.squareSize ||
        scale != oldDelegate.scale;
  }
}
