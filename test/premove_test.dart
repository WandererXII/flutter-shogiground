import 'package:dartshogi/dartshogi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

import 'test_utils.dart';

void main() {
  Set<String> premoves(
    Square square,
    Side side,
    Role role, {
    Rule rule = Rule.shogi,
    Pieces others = const {},
  }) =>
      premovesOf(square, {
        ...others,
        square: Piece(side: side, role: role),
      }, rule: rule).map((s) => s.name).toSet();

  final initial = readBoardSfen(Rule.shogi, kInitialSfen);

  test('no piece, no premoves', () {
    expect(premovesOf(Sq.s5e, initial), isEmpty);
  });

  test('pawn premoves', () {
    expect(premovesOf(Sq.s5g, initial), {Sq.s5f});
    expect(premovesOf(Sq.s5c, initial), {Sq.s5d});
    // on the last rank
    expect(premoves(Sq.s5a, Side.sente, Role.pawn), isEmpty);
    expect(premoves(Sq.s5i, Side.gote, Role.pawn), isEmpty);
  });

  test('step movers include squares occupied by own pieces', () {
    expect(premovesOf(Sq.s2i, initial), {Sq.s1g, Sq.s3g});
    expect(premovesOf(Sq.s2a, initial), {Sq.s1c, Sq.s3c});
    expect(premovesOf(Sq.s3i, initial), {Sq.s2h, Sq.s3h, Sq.s4h});
    expect(premovesOf(Sq.s4i, initial), {Sq.s3h, Sq.s4h, Sq.s5h, Sq.s3i, Sq.s5i});
    expect(premovesOf(Sq.s5i, initial), {Sq.s4h, Sq.s5h, Sq.s6h, Sq.s4i, Sq.s6i});
  });

  test('silver and gold premoves depend on the side', () {
    expect(premoves(Sq.s5e, Side.sente, Role.silver), {'4d', '5d', '6d', '4f', '6f'});
    expect(premoves(Sq.s5e, Side.gote, Role.silver), {'4f', '5f', '6f', '4d', '6d'});
    for (final role in [
      Role.gold,
      Role.tokin,
      Role.promotedlance,
      Role.promotedknight,
      Role.promotedsilver,
    ]) {
      expect(premoves(Sq.s5e, Side.sente, role), {'4d', '5d', '6d', '4e', '6e', '5f'});
      expect(premoves(Sq.s5e, Side.gote, role), {'4f', '5f', '6f', '4e', '6e', '5d'});
    }
  });

  test('range movers are not blocked', () {
    expect(premovesOf(Sq.s8h, initial), {
      Sq.s9g, Sq.s9i, Sq.s7i, //
      Sq.s7g, Sq.s6f, Sq.s5e, Sq.s4d, Sq.s3c, Sq.s2b, Sq.s1a,
    });
    expect(premovesOf(Sq.s2h, initial).map((s) => s.name).toSet(), {
      for (final file in [1, 3, 4, 5, 6, 7, 8, 9]) '${file}h',
      for (final rank in 'abcdefgi'.split('')) '2$rank',
    });
    expect(premoves(Sq.s9i, Side.sente, Role.lance), {
      for (final rank in 'abcdefgh'.split('')) '9$rank',
    });
    expect(premoves(Sq.s1c, Side.gote, Role.lance), {
      for (final rank in 'defghi'.split('')) '1$rank',
    });
  });

  test('horse and dragon premoves', () {
    expect(
      premoves(Sq.s5e, Side.sente, Role.horse),
      premoves(Sq.s5e, Side.sente, Role.bishop).union({'5d', '5f', '4e', '6e'}),
    );
    expect(
      premoves(Sq.s5e, Side.sente, Role.dragon),
      premoves(Sq.s5e, Side.sente, Role.rook).union({'4d', '6d', '4f', '6f'}),
    );
  });

  test('all roles of all variants stay on the board', () {
    for (final rule in Rule.values) {
      final board = fullSquareSet(rule).squares.toSet();
      for (final role in allRoles(rule)) {
        for (final side in Side.values) {
          final piece = Piece(side: side, role: role);
          final dests = {
            for (final square in board) ...premovesOf(square, {square: piece}, rule: rule),
          };
          expect(dests, isNotEmpty, reason: '${rule.name} $piece');
          expect(board.containsAll(dests), isTrue, reason: '${rule.name} $piece');
        }
      }
    }
  });

  test('chushogi lion premoves reach two squares', () {
    final dests = premoves(Sq.s6f, Side.sente, Role.lion, rule: Rule.chushogi);
    expect(dests.length, 24);
    expect(dests, containsAll(['8d', '4h', '7d', '6d', '6e']));
  });

  test('dobutsu pieces only move one step', () {
    expect(premoves(Sq.s2b, Side.sente, Role.rook, rule: Rule.dobutsu), {'2a', '2c', '1b', '3b'});
    expect(premoves(Sq.s2b, Side.sente, Role.bishop, rule: Rule.dobutsu), {'1a', '3a', '1c', '3c'});
    expect(premoves(Sq.s3d, Side.sente, Role.rook, rule: Rule.dobutsu), {'3c', '2d'});
  });

  test('annanshogi pieces move like the friendly piece behind them', () {
    Set<String> annan(Side side, Pieces others) =>
        premoves(Sq.s5e, side, Role.pawn, rule: Rule.annanshogi, others: others);

    expect(annan(Side.sente, const {}), {'5d'});
    expect(annan(Side.sente, const {Sq.s5f: senteKnight}), {'4c', '6c'});
    expect(annan(Side.sente, const {Sq.s5f: goteKnight}), {'5d'});
    expect(annan(Side.sente, const {Sq.s5d: senteKnight}), {'5d'});
    expect(annan(Side.gote, const {Sq.s5d: goteKnight}), {'4g', '6g'});
  });

  group('predrops', () {
    test('anywhere but on own pieces', () {
      final dests = predropsOf(senteGold, initial);
      expect(dests.length, 81 - 20);
      expect(dests, containsAll([Sq.s5e, Sq.s5c, Sq.s5a]));
      expect(dests, isNot(contains(Sq.s5g)));
    });

    test('pieces that could not move are not allowed', () {
      expect(predropsOf(sentePawn, const {}).length, 72);
      expect(predropsOf(sentePawn, const {}), isNot(contains(Sq.s1a)));
      expect(predropsOf(gotePawn, const {}), isNot(contains(Sq.s1i)));
      expect(predropsOf(senteLance, const {}).length, 72);
      expect(predropsOf(senteKnight, const {}).length, 63);
      expect(predropsOf(goteKnight, const {}), isNot(contains(Sq.s1h)));
    });

    test('some variants allow stuck pieces', () {
      expect(predropsOf(sentePawn, const {}, rule: Rule.annanshogi).length, 81);
      expect(predropsOf(sentePawn, const {}, rule: Rule.kyotoshogi).length, 25);
      expect(predropsOf(sentePawn, const {}, rule: Rule.dobutsu).length, 12);
    });
  });
}
