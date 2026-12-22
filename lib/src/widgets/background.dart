import 'dart:math' as math;

import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

import '../board_color_scheme.dart';
import '../coordinates.dart';
import 'geometry.dart';

/// The background of a shogiboard: the board itself, its grid and optionally the coordinates.
class ShogiboardBackground extends StatelessWidget {
  const ShogiboardBackground({
    super.key,
    required this.geometry,
    required this.colorScheme,
    this.coordinates = false,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.numeric,
  });

  /// Geometry of the board.
  final ShogiboardGeometry geometry;

  /// Colors of the board and of the grid.
  final ShogiboardColorScheme colorScheme;

  /// Whether to draw the coordinates inside of the squares, along the top and right edges.
  final bool coordinates;

  /// Notation of the file coordinates.
  final CoordinateNotation fileNotation;

  /// Notation of the rank coordinates.
  final CoordinateNotation rankNotation;

  @override
  Widget build(BuildContext context) {
    final image =
        geometry.orientation == Side.gote
            ? colorScheme.flippedBoardImage ?? colorScheme.boardImage
            : colorScheme.boardImage;
    return SizedBox.fromSize(
      size: geometry.size,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.topLeft,
        children: [
          if (image != null)
            Image(image: image, fit: BoxFit.cover)
          else
            ColoredBox(color: colorScheme.board),
          CustomPaint(
            painter: BoardGridPainter(
              geometry: geometry,
              colorScheme: colorScheme,
              coordinates: coordinates,
              fileNotation: fileNotation,
              rankNotation: rankNotation,
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints the squares, grid lines, star points and optionally the coordinates.
class BoardGridPainter extends CustomPainter {
  const BoardGridPainter({
    required this.geometry,
    required this.colorScheme,
    this.coordinates = false,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.numeric,
  });

  /// Geometry of the board.
  final ShogiboardGeometry geometry;

  /// Colors and style of the grid.
  final ShogiboardColorScheme colorScheme;

  /// Whether to draw the coordinates.
  final bool coordinates;

  /// Notation of the file coordinates.
  final CoordinateNotation fileNotation;

  /// Notation of the rank coordinates.
  final CoordinateNotation rankNotation;

  @override
  void paint(Canvas canvas, Size size) {
    if (colorScheme.lightSquares != null) _paintSquares(canvas);
    if (colorScheme.gridWidth > 0) {
      _paintGrid(canvas);
      if (colorScheme.starPoints) _paintStarPoints(canvas);
    }
    if (coordinates) _paintCoordinates(canvas);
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

    // The outer lines are moved inside of the board, not to be cut in half.
    // The board can be narrower than a line.
    double inside(double position, double max) =>
        position.clamp(lineWidth / 2, math.max(lineWidth / 2, max - lineWidth / 2));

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
      drawLine(Offset(x, 0), Offset(x, height));
    }
    for (int row = 0; row <= ranks; row++) {
      final y = inside(row * squareHeight, height);
      drawLine(Offset(0, y), Offset(width, y));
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

  void _paintCoordinates(Canvas canvas) {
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

  @override
  bool shouldRepaint(BoardGridPainter oldDelegate) {
    return geometry != oldDelegate.geometry ||
        colorScheme != oldDelegate.colorScheme ||
        coordinates != oldDelegate.coordinates ||
        fileNotation != oldDelegate.fileNotation ||
        rankNotation != oldDelegate.rankNotation;
  }
}
