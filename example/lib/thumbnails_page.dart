import 'dart:math';

import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

import 'game.dart';
import 'settings.dart';

/// A scrolling grid of static boards, each a few random moves into a game.
class ThumbnailsPage extends StatelessWidget {
  const ThumbnailsPage({super.key});

  static (Position, MoveOrDrop?) _game(Rule rule, int seed) {
    final random = Random(seed);
    var position = initialPosition(rule);
    MoveOrDrop? lastMove;
    for (var i = 0; i < seed % 12; i++) {
      final move = randomMove(position, random);
      if (move == null) break;
      position = position.playUnchecked(move);
      lastMove = move;
    }
    return (position, lastMove);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Thumbnails'), actions: const [SettingsButton()]),
      body: ValueListenableBuilder(
        valueListenable: appSettings,
        builder: (context, settings, _) => GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            // Tall enough for dobutsu, which has the highest board.
            childAspectRatio: 0.62,
          ),
          itemCount: 100,
          itemBuilder: (context, index) {
            final rule = Rule.values[index % Rule.values.length];
            final (position, lastMove) = _game(rule, index);
            return Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => StaticShogiboard(
                    width: constraints.maxWidth,
                    rule: rule,
                    orientation: Side.sente,
                    sfen: makeSfen(position),
                    lastMove: lastMove,
                    settings: StaticShogiboardSettings.fromBoardSettings(
                      settings.boardSettings(rule),
                    ),
                  ),
                ),
                Text(rule.name),
              ],
            );
          },
        ),
      ),
    );
  }
}
