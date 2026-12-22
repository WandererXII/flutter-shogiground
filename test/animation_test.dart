import 'package:dartshogi/dartshogi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/src/widgets/animation.dart';

import 'test_utils.dart';

void main() {
  test('a capture translates the piece and fades out the captured one', () {
    final (translating, fading) = preparePieceAnimations(
      {Sq.s2h: senteRook, Sq.s2d: gotePawn},
      {Sq.s2d: senteRook},
    );
    expect(translating, {Sq.s2d: (piece: senteRook, from: Sq.s2h)});
    expect(fading, {Sq.s2d: gotePawn});
  });

  test('a promoting piece is translated in its new form', () {
    final (translating, fading) = preparePieceAnimations(
      {Sq.s4d: senteSilver},
      {Sq.s4c: sentePromotedSilver},
    );
    expect(translating, {Sq.s4c: (piece: sentePromotedSilver, from: Sq.s4d)});
    expect(fading, isEmpty);
  });

  test('a promotion that is taken back is translated too', () {
    final (translating, fading) = preparePieceAnimations(
      {Sq.s4c: sentePromotedSilver},
      {Sq.s4d: senteSilver},
    );
    expect(translating, {Sq.s4d: (piece: senteSilver, from: Sq.s4c)});
    expect(fading, isEmpty);
  });

  test('what a piece promotes to depends on the variant', () {
    const before = {Sq.s5e: sentePawn};
    const after = {Sq.s5d: senteRook};
    expect(preparePieceAnimations(before, after, rule: Rule.kyotoshogi).$1, {
      Sq.s5d: (piece: senteRook, from: Sq.s5e),
    });
    expect(preparePieceAnimations(before, after).$1, isEmpty);
  });

  test('two new pieces do not come from the same one', () {
    final (translating, _) = preparePieceAnimations(
      {Sq.s5e: sentePawn},
      {Sq.s5d: sentePawn, Sq.s5c: senteTokin},
    );
    expect(translating.length, 1);
  });

  test('a piece dropped from the hand appears on its square', () {
    final (translating, fading) = preparePieceAnimations(
      {Sq.s5i: senteKing},
      {Sq.s5i: senteKing, Sq.s5e: senteGold},
    );
    expect(translating, isEmpty);
    expect(fading, isEmpty);
  });

  test('a dropped piece is not matched with a piece that left the board', () {
    final (translating, fading) = preparePieceAnimations(
      {Sq.s9c: sentePawn},
      {Sq.s5e: sentePawn},
      droppedOn: Sq.s5e,
    );
    expect(translating, {Sq.s5e: (piece: sentePawn, from: null)});
    expect(fading, {Sq.s9c: sentePawn});
  });
}
