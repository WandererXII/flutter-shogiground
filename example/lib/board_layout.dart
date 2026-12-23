import 'dart:math';

import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

/// The largest width of the pieces in hand.
const _maxHandSquareWidth = 48.0;

/// The width of the border on both sides of a board, in squares.
double _borderSquares(ShogiboardSettings settings) =>
    settings.enableBorder ? 2 * kBorderRatio : 0;

/// The width of the pieces in hand next to a board of the given width.
double handSquareWidth(
        Rule rule, ShogiboardSettings settings, double boardWidth) =>
    min(boardWidth / (dimensions(rule).files + _borderSquares(settings)),
        _maxHandSquareWidth);

/// The largest width of a board that fits in the given size.
double fitBoardWidth(
  Rule rule,
  ShogiboardSettings settings, {
  required double maxWidth,
  required double maxHeight,
}) {
  final size = dimensions(rule);
  final border = _borderSquares(settings);
  final squareWidth = maxHeight / (size.ranks / kSquareAspectRatio + border);
  return max(0, min(maxWidth, squareWidth * (size.files + border)));
}

/// A board with both hands that fits in the available space: the hands are above and below it, or
/// at its sides if the space is wide.
class BoardWithHands extends StatelessWidget {
  const BoardWithHands({
    super.key,
    required this.controller,
    required this.orientation,
    required this.settings,
    required this.onMove,
  });

  final ShogiboardController controller;
  final Side orientation;
  final ShogiboardSettings settings;
  final void Function(MoveOrDrop, {bool? viaDragAndDrop}) onMove;

  @override
  Widget build(BuildContext context) {
    final rule = controller.rule;
    return LayoutBuilder(
      builder: (context, constraints) {
        final roles = handRoles(rule).length;
        final sides = roles > 0 && constraints.maxWidth > constraints.maxHeight;
        double fit({double reservedWidth = 0, double reservedHeight = 0}) =>
            fitBoardWidth(
              rule,
              settings,
              maxWidth: constraints.maxWidth - reservedWidth,
              maxHeight: constraints.maxHeight - reservedHeight,
            );
        // Seven pieces on top of each other must fit too.
        double sideHandWidth(double boardWidth) => min(
              handSquareWidth(rule, settings, boardWidth),
              constraints.maxHeight * kSquareAspectRatio / roles,
            );
        final double width;
        if (sides) {
          width = fit(reservedWidth: 2 * sideHandWidth(fit()));
        } else if (roles > 0) {
          width = _widthBetweenHands(rule, constraints, fit);
        } else {
          width = fit();
        }
        Widget hand(Side side) => ShogiHand(
              controller: controller,
              side: side,
              orientation: orientation,
              axis: sides ? Axis.vertical : Axis.horizontal,
              squareWidth: sides
                  ? sideHandWidth(width)
                  : handSquareWidth(rule, settings, width),
              settings: settings,
            );
        final board = Shogiboard(
          controller: controller,
          width: width,
          orientation: orientation,
          settings: settings,
          onMove: onMove,
        );
        if (sides) {
          return Center(
            child: SizedBox(
              height: board.geometry.height +
                  (settings.enableBorder ? 2 * board.geometry.borderWidth : 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                textDirection: TextDirection.ltr,
                children: [
                  hand(orientation.opposite),
                  board,
                  Align(
                    alignment: Alignment.bottomCenter,
                    widthFactor: 1,
                    child: hand(orientation),
                  ),
                ],
              ),
            ),
          );
        }
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            hand(orientation.opposite),
            board,
            hand(orientation),
          ],
        );
      },
    );
  }

  /// The largest width of a board that leaves room for the hands above and below it, whose height
  /// depends on that width.
  double _widthBetweenHands(
    Rule rule,
    BoxConstraints constraints,
    double Function({double reservedHeight}) fit,
  ) {
    final size = dimensions(rule);
    final border = _borderSquares(settings);
    // Solves board height + 2 * hand height = max height for the width of a square.
    final squareWidth = constraints.maxHeight /
        ((size.ranks + 2) / kSquareAspectRatio + border);
    if (squareWidth > _maxHandSquareWidth) {
      return fit(reservedHeight: 2 * _maxHandSquareWidth / kSquareAspectRatio);
    }
    return max(
        0, min(constraints.maxWidth, squareWidth * (size.files + border)));
  }
}
