import 'dart:math';

import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

/// The largest width of the pieces in hand.
const _maxHandSquareWidth = 48.0;

/// The width of the pieces in hand next to a board of the given width.
double handSquareWidth(Rule rule, double boardWidth) =>
    min(boardWidth / dimensions(rule).files, _maxHandSquareWidth);

/// The largest width of a board that fits in the given size.
double fitBoardWidth(
  Rule rule,
  ShogiboardSettings settings, {
  required double maxWidth,
  required double maxHeight,
}) {
  final size = dimensions(rule);
  final border = 2 * (settings.border?.width ?? 0);
  final inner =
      (maxHeight - border) * kSquareAspectRatio * size.files / size.ranks;
  return max(0, min(maxWidth, inner + border));
}

/// A board with both hands, above and below it, that fits in the available space.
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
        final maxHandsHeight = handRoles(rule).isEmpty
            ? 0.0
            : 2 *
                handSquareWidth(rule, constraints.maxWidth) /
                kSquareAspectRatio;
        final width = fitBoardWidth(
          rule,
          settings,
          maxWidth: constraints.maxWidth,
          maxHeight: constraints.maxHeight - maxHandsHeight,
        );
        Widget hand(Side side) => ShogiHand(
              controller: controller,
              side: side,
              orientation: orientation,
              squareWidth: handSquareWidth(rule, width),
              settings: settings,
            );
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            hand(orientation.opposite),
            Shogiboard(
              controller: controller,
              width: width,
              orientation: orientation,
              settings: settings,
              onMove: onMove,
            ),
            hand(orientation),
          ],
        );
      },
    );
  }
}
