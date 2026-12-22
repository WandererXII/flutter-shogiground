import 'package:dartshogi/dartshogi.dart';

import 'models.dart';

final _separator = RegExp(r'[\s_]+');

/// Parses the board part of an SFEN string.
///
/// The [sfen] can be a full SFEN or its board part alone. The [rule] decides the board dimensions
/// and the meaning of the piece letters.
///
/// Never throws: an invalid board part gives an empty position.
Pieces readBoardSfen(Rule rule, String sfen) {
  final boardPart = sfen.trim().split(_separator).first;
  return parseBoardSfen(rule, boardPart).fold(
    (board) => {for (final (square, piece) in board.pieces) square: piece},
    (_) => <Square, Piece>{},
  );
}

/// Converts the pieces to the board part of an SFEN string.
///
/// Pieces outside of the board of this [rule] are ignored. All other pieces must have a role that
/// exists in this [rule].
String writeBoardSfen(Rule rule, Pieces pieces) {
  Board board = Board.empty;
  for (final MapEntry(key: square, value: piece) in pieces.entries) {
    board = board.setPieceAt(square, piece);
  }
  return makeBoardSfen(rule, board);
}

/// Parses the hands part of an SFEN string.
///
/// The [sfen] must be a full SFEN ("board turn hands ..."). If the hands part is missing or
/// invalid the hands are empty.
///
/// Never throws. The hands are always empty in chushogi, which uses that part of the SFEN for the
/// last lion capture.
Hands readHandsSfen(Rule rule, String sfen) {
  if (handRoles(rule).isEmpty) return Hands.empty;
  final parts = sfen.trim().split(_separator);
  if (parts.length < 3) return Hands.empty;
  return parseHandsSfen(rule, parts[2]).fold((hands) => hands, (_) => Hands.empty);
}

/// Converts the hands to the hands part of an SFEN string.
///
/// Gives `-` if both hands are empty.
String writeHandsSfen(Rule rule, Hands hands) => makeHandsSfen(rule, hands);
