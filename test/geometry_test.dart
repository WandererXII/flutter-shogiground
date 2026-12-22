import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

import 'test_utils.dart';

void main() {
  ShogiboardGeometry geometryOf(Rule rule, {Side orientation = Side.sente, double width = 198}) =>
      ShogiboardGeometry.fromRule(rule, width: width, orientation: orientation);

  test('the height is derived from the width', () {
    expect(geometryOf(Rule.shogi).squareSize, const Size(22, 24));
    expect(geometryOf(Rule.shogi).size, const Size(198, 216));
    expect(geometryOf(Rule.minishogi, width: 110).size, const Size(110, 120));
    expect(geometryOf(Rule.chushogi, width: 264).size, const Size(264, 288));
    expect(geometryOf(Rule.dobutsu, width: 33).size, const Size(33, 48));
  });

  test('file 1 is on the right and rank a at the top for sente', () {
    final sente = geometryOf(Rule.shogi);
    expect(sente.squareOffset(Sq.s9a), Offset.zero);
    expect(sente.squareOffset(Sq.s1a), const Offset(176, 0));
    expect(sente.squareRect(Sq.s8h), const Rect.fromLTWH(22, 168, 22, 24));

    final gote = geometryOf(Rule.shogi, orientation: Side.gote);
    expect(gote.squareOffset(Sq.s1i), Offset.zero);
    expect(gote.squareOffset(Sq.s9a), const Offset(176, 192));
  });

  test('offsets and squares convert back and forth in all variants', () {
    for (final rule in Rule.values) {
      for (final orientation in Side.values) {
        final geometry = geometryOf(rule, orientation: orientation);
        final squares = geometry.squares.toList();
        expect(squares.toSet(), fullSquareSet(rule).squares.toSet());
        expect(squares.length, geometry.files * geometry.ranks);
        for (final square in squares) {
          expect(geometry.offsetSquare(geometry.squareRect(square).center), square);
        }
      }
    }
  });

  test('offsets outside of the board have no square', () {
    final geometry = geometryOf(Rule.shogi);
    expect(geometry.offsetSquare(const Offset(-1, 10)), isNull);
    expect(geometry.offsetSquare(const Offset(10, -1)), isNull);
    expect(geometry.offsetSquare(const Offset(198, 10)), isNull);
    expect(geometry.offsetSquare(const Offset(10, 216)), isNull);
    // the board is higher than wide
    expect(geometry.offsetSquare(const Offset(10, 215)), Sq.s9i);
  });

  test('implements hashCode/==', () {
    // Dimensions are compared by value
    ShogiboardGeometry withFiles(int files) => ShogiboardGeometry(
      width: 100,
      dimensions: Dimensions(files: files, ranks: 9),
      orientation: Side.sente,
    );
    expect(withFiles(9), withFiles(9));
    expect(withFiles(9).hashCode, withFiles(9).hashCode);
    expect(withFiles(9), isNot(withFiles(8)));
    expect(geometryOf(Rule.shogi), geometryOf(Rule.annanshogi));
    expect(geometryOf(Rule.shogi), isNot(geometryOf(Rule.shogi, orientation: Side.gote)));
  });
}
