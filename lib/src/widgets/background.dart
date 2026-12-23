import 'dart:math' as math;

import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

import '../board_color_scheme.dart';
import '../coordinates.dart';
import 'geometry.dart';

/// The background of a shogiboard: the board itself, with its border if any, and its grid.
class ShogiboardBackground extends StatelessWidget {
  const ShogiboardBackground({
    super.key,
    required this.geometry,
    required this.colorScheme,
    this.border = false,
  });

  /// Geometry of the board, excluding the border.
  final ShogiboardGeometry geometry;

  /// Colors of the board and of the grid.
  final ShogiboardColorScheme colorScheme;

  /// Whether the board extends beyond the grid, by [ShogiboardGeometry.borderWidth].
  final bool border;

  @override
  Widget build(BuildContext context) {
    final image =
        geometry.orientation == Side.gote
            ? colorScheme.flippedBoardImage ?? colorScheme.boardImage
            : colorScheme.boardImage;
    final borderWidth = border ? geometry.borderWidth : 0.0;
    return SizedBox(
      width: geometry.width + borderWidth * 2,
      height: geometry.height + borderWidth * 2,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.topLeft,
        children: [
          if (image != null)
            Image(image: image, fit: BoxFit.cover)
          else
            ColoredBox(color: colorScheme.board),
          Padding(
            padding: EdgeInsets.all(borderWidth),
            child: CustomPaint(
              painter: BoardGridPainter(
                geometry: geometry,
                colorScheme: colorScheme,
                border: border,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints the squares, grid lines and star points.
class BoardGridPainter extends CustomPainter {
  const BoardGridPainter({required this.geometry, required this.colorScheme, this.border = false});

  /// Geometry of the board.
  final ShogiboardGeometry geometry;

  /// Colors and style of the grid.
  final ShogiboardColorScheme colorScheme;

  /// Whether there is a border around the grid, that the outer lines can extend to.
  final bool border;

  @override
  void paint(Canvas canvas, Size size) {
    if (colorScheme.lightSquares != null) _paintSquares(canvas);
    if (colorScheme.gridWidth > 0) {
      _paintGrid(canvas);
      if (colorScheme.starPoints) _paintStarPoints(canvas);
    }
  }

  void _paintSquares(Canvas canvas) {
    final light = colorScheme.lightSquares!;
    final zone = colorScheme.lightZoneSquares ?? light;
    // Only the 9x9 board has its promotion zones shaded.
    final zoneRanks = geometry.files == 9 && geometry.ranks == 9 ? 3 : 0;
    final paint = Paint()..isAntiAlias = false;
    for (int row = 0; row < geometry.ranks; row++) {
      final inZone = row < zoneRanks || row >= geometry.ranks - zoneRanks;
      paint.color = inZone ? zone : light;
      for (int column = 1 - row % 2; column < geometry.files; column += 2) {
        canvas.drawRect(
          Offset(column * geometry.squareWidth, row * geometry.squareHeight) & geometry.squareSize,
          paint,
        );
      }
    }
  }

  void _paintGrid(Canvas canvas) {
    final lineWidth = colorScheme.gridWidth;
    final paint =
        Paint()
          ..color = colorScheme.grid
          ..strokeWidth = lineWidth;
    final ShogiboardGeometry(:width, :height, :files, :ranks, :squareWidth, :squareHeight) =
        geometry;

    // Without a border the outer lines are moved inside of the board, not to be cut in half.
    // The board can be narrower than a line.
    double inside(double position, double max) =>
        border
            ? position
            : position.clamp(lineWidth / 2, math.max(lineWidth / 2, max - lineWidth / 2));
    // With a border the outer lines are centered on the edges, so they need it to join in corners.
    final overhang = border ? lineWidth / 2 : 0.0;

    void drawLine(Offset from, Offset to) {
      if (!colorScheme.dashedGrid) {
        canvas.drawLine(from, to, paint);
        return;
      }
      final dash = lineWidth * 3;
      final length = (to - from).distance;
      if (length == 0) return;
      final direction = (to - from) / length;
      for (double start = 0; start < length; start += dash * 2) {
        final end = (start + dash).clamp(0.0, length);
        canvas.drawLine(from + direction * start, from + direction * end, paint);
      }
    }

    for (int column = 0; column <= files; column++) {
      final x = inside(column * squareWidth, width);
      drawLine(Offset(x, -overhang), Offset(x, height + overhang));
    }
    for (int row = 0; row <= ranks; row++) {
      final y = inside(row * squareHeight, height);
      drawLine(Offset(-overhang, y), Offset(width + overhang, y));
    }
  }

  void _paintStarPoints(Canvas canvas) {
    // Number of lines between the star points and the edges.
    final (int fileInset, int rankInset) = switch ((geometry.files, geometry.ranks)) {
      (9, 9) => (3, 3),
      (12, 12) => (4, 4),
      (5, 5) || (3, 4) => (1, 1),
      _ => (0, 0),
    };
    if (fileInset == 0) return;

    final paint = Paint()..color = colorScheme.grid;
    final radius = (geometry.squareWidth * 0.08).clamp(1.0, 5.0) + colorScheme.gridWidth / 2 - 0.5;
    for (final column in [fileInset, geometry.files - fileInset]) {
      for (final row in [rankInset, geometry.ranks - rankInset]) {
        canvas.drawCircle(
          Offset(column * geometry.squareWidth, row * geometry.squareHeight),
          radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(BoardGridPainter oldDelegate) {
    return geometry != oldDelegate.geometry ||
        colorScheme != oldDelegate.colorScheme ||
        border != oldDelegate.border;
  }
}

/// Paints the coordinates inside of the squares, along the top and right edges.
///
/// It goes above the pieces, which would hide the labels of the squares they are on.
class CoordinatesPainter extends CustomPainter {
  const CoordinatesPainter({
    required this.geometry,
    required this.colorScheme,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.numeric,
  });

  /// Geometry of the board.
  final ShogiboardGeometry geometry;

  /// Colors of the board, with that of the coordinates.
  final ShogiboardColorScheme colorScheme;

  /// Notation of the file coordinates.
  final CoordinateNotation fileNotation;

  /// Notation of the rank coordinates.
  final CoordinateNotation rankNotation;

  @override
  void paint(Canvas canvas, Size size) {
    const edgeOffset = 2.0;
    final style = TextStyle(
      inherit: false,
      fontWeight: FontWeight.bold,
      fontSize: 8.0,
      color: colorScheme.coordinates ?? colorScheme.grid,
      fontFamily: 'Roboto',
      height: 1.0,
    );
    TextPainter layout(String text) =>
        TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)
          ..layout();

    for (int column = 0; column < geometry.files; column++) {
      final text = layout(fileNotation.label(geometry.fileOfColumn(column)));
      text.paint(canvas, Offset(column * geometry.squareWidth + edgeOffset, edgeOffset));
      text.dispose();
    }
    for (int row = 0; row < geometry.ranks; row++) {
      final text = layout(rankNotation.label(geometry.rankOfRow(row)));
      text.paint(
        canvas,
        Offset(
          geometry.width - text.width - edgeOffset,
          (row + 1) * geometry.squareHeight - text.height - edgeOffset,
        ),
      );
      text.dispose();
    }
  }

  // The pieces below stay reachable.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(CoordinatesPainter oldDelegate) {
    return geometry != oldDelegate.geometry ||
        colorScheme != oldDelegate.colorScheme ||
        fileNotation != oldDelegate.fileNotation ||
        rankNotation != oldDelegate.rankNotation;
  }
}
