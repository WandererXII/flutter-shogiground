import 'dart:math';

import 'package:dartshogi/dartshogi.dart';
import 'package:shogiground/shogiground.dart';

/// The initial position of the [rule].
Position initialPosition(Rule rule) =>
    parseSfen(rule, initialSfen(rule)).getOrThrow();

/// The data of the board for a [position].
GameData gameData(
  Position position, {
  MoveOrDrop? lastMove,
  PlayerSide playerSide = PlayerSide.both,
}) {
  final isOver = position.isEnd();
  return GameData(
    rule: position.rule,
    sfen: makeSfen(position),
    playerSide: isOver ? PlayerSide.none : playerSide,
    sideToMove: position.turn,
    validMoves: {
      for (final MapEntry(key: from, value: dests)
          in position.allMoveDests().entries)
        from: dests.squares.toSet(),
    },
    validDrops: {
      for (final MapEntry(key: piece, value: dests)
          in position.allDropDests().entries)
        piece.role: dests.squares.toSet(),
    },
    lastMove: lastMove,
    checks: position.checks().squares.toSet(),
  );
}

/// A description of the state of the game.
String statusText(Position position) {
  final outcome = position.outcome();
  if (outcome == null) return '${_sideName(position.turn)} to move';
  final winner = outcome.winner;
  final result = winner == null ? 'Draw' : '${_sideName(winner)} wins';
  return '$result (${outcome.result.name})';
}

String _sideName(Side side) => side == Side.sente ? 'Sente' : 'Gote';

/// A random legal move or drop, or `null` if there is none.
///
/// It does not play the two-step moves of chushogi, nor drops of promoted pieces.
MoveOrDrop? randomMove(Position position, Random random) {
  final moves = <MoveOrDrop>[
    for (final MapEntry(key: from, value: dests)
        in position.allMoveDests().entries)
      for (final to in dests.squares) NormalMove(from: from, to: to),
    for (final MapEntry(key: piece, value: dests)
        in position.allDropDests().entries)
      for (final to in dests.squares) DropMove(role: piece.role, to: to),
  ];
  if (moves.isEmpty) return null;
  final move = moves[random.nextInt(moves.length)];
  if (move is! NormalMove) return move;

  final piece = position.board.pieceAt(move.from)!;
  final canPromote = pieceCanPromote(
    position.rule,
    piece,
    move.from,
    move.to,
    position.board.pieceAt(move.to),
  );
  final promotion = canPromote &&
      (pieceForcePromote(position.rule, piece, move.to) || random.nextBool());
  return move.withPromotion(promotion);
}
