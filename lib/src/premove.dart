import 'package:dartshogi/dartshogi.dart';

import 'models.dart';

/// Returns the set of squares that the piece on [square] can potentially premove to.
///
/// These are the squares the piece attacks on an otherwise empty board, so other pieces never
/// block it, and squares occupied by the player's own pieces are included since they can be
/// captured by the time the premove is played.
Set<Square> premovesOf(Square square, Pieces pieces, {Rule rule = Rule.shogi}) {
  final piece = pieces[square];
  if (piece == null) return {};

  final dests = attacks(
    _movesLike(square, piece, pieces, rule),
    square,
    SquareSet.empty,
  ).intersect(fullSquareSet(rule));

  // In dobutsu the bishop and the rook only move one step.
  return (rule == Rule.dobutsu ? dests.intersect(kingAttacks(square)) : dests).squares.toSet();
}

/// Returns the set of squares that the [piece] in hand can potentially be predropped to.
///
/// Squares occupied by the opponent are included, since they can be vacated by the time the
/// predrop is played.
Set<Square> predropsOf(Piece piece, Pieces pieces, {Rule rule = Rule.shogi}) {
  final canBeStuck = switch (rule) {
    Rule.kyotoshogi || Rule.annanshogi || Rule.dobutsu => true,
    _ => false,
  };
  return {
    for (final square in fullSquareSet(rule).squares)
      if (pieces[square]?.side != piece.side &&
          (canBeStuck || !pieceForcePromote(rule, piece, square)))
        square,
  };
}

/// The piece whose movement the [piece] on [square] uses.
///
/// In annanshogi a piece moves like the friendly piece directly behind it.
Piece _movesLike(Square square, Piece piece, Pieces pieces, Rule rule) {
  if (rule != Rule.annanshogi) return piece;
  final behind = square.offset(piece.side == Side.sente ? 16 : -16);
  final pieceBehind = behind != null ? pieces[behind] : null;
  return pieceBehind != null && pieceBehind.side == piece.side ? pieceBehind : piece;
}
