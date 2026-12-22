import 'package:dartshogi/dartshogi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

import 'test_utils.dart';

void main() {
  group('board', () {
    test('reads a full sfen or its board part', () {
      final pieces = readBoardSfen(Rule.shogi, kInitialSfen);
      expect(pieces.length, 40);
      expect(pieces[Sq.s8h], senteBishop);
      expect(pieces[Sq.s2h], senteRook);
      expect(pieces[Sq.s8b], goteRook);
      expect(pieces[Sq.s5i], senteKing);
      expect(readBoardSfen(Rule.shogi, kInitialSfen.split(' ').first), pieces);
    });

    test('the initial position of all variants makes a round trip', () {
      for (final rule in Rule.values) {
        final sfen = initialSfen(rule);
        final pieces = readBoardSfen(rule, sfen);
        expect(pieces, isNotEmpty, reason: rule.name);
        expect(writeBoardSfen(rule, pieces), sfen.split(' ').first, reason: rule.name);
      }
    });

    test('promoted pieces and several digits', () {
      expect(readBoardSfen(Rule.shogi, '8+P/9/9/9/9/9/9/9/9'), {Sq.s1a: senteTokin});
      expect(writeBoardSfen(Rule.shogi, {Sq.s1a: senteTokin}), '8+P/9/9/9/9/9/9/9/9');

      const chu = '12/12/12/12/12/12/12/12/12/12/12/11P';
      expect(readBoardSfen(Rule.chushogi, chu), {const Square(11 * 16): sentePawn});
      expect(writeBoardSfen(Rule.chushogi, {const Square(11 * 16): sentePawn}), chu);
    });

    test('invalid input gives an empty board', () {
      for (final sfen in ['', ' ', '/', 'x', '9/9', '9/9/9/9/9/9/9/9/10', '9/9/9/9/9/9/9/9/8+']) {
        expect(readBoardSfen(Rule.shogi, sfen), isEmpty, reason: '"$sfen"');
      }
      // a valid sfen, but of another variant
      expect(readBoardSfen(Rule.minishogi, kInitialSfen), isEmpty);
    });
  });

  group('hands', () {
    const board = '4k4/9/9/9/9/9/9/9/4K4';

    test('round trip', () {
      final hands = readHandsSfen(Rule.shogi, '$board b R2P10p 1');
      expect(hands.side(Side.sente).countOf(Role.rook), 1);
      expect(hands.side(Side.sente).countOf(Role.pawn), 2);
      expect(hands.side(Side.gote).countOf(Role.pawn), 10);
      expect(writeHandsSfen(Rule.shogi, hands), 'R2P10p');
      expect(writeHandsSfen(Rule.shogi, Hands.empty), '-');
    });

    test('missing or invalid hands are empty', () {
      for (final sfen in ['', board, '$board b', '$board b -', '$board b X 1']) {
        expect(readHandsSfen(Rule.shogi, sfen).isEmpty, isTrue, reason: '"$sfen"');
      }
    });

    test('chushogi has no hands', () {
      expect(readHandsSfen(Rule.chushogi, '${initialSfen(Rule.chushogi)} ').isEmpty, isTrue);
    });
  });
}
