import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

import 'test_utils.dart';

void main() {
  group('Shape', () {
    test('implements hashCode/==', () {
      expect(
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h),
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h),
      );
      expect(
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h).hashCode,
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h).hashCode,
      );
      expect(
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h),
        isNot(const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9g, scale: 0.9)),
      );
      expect(
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h).hashCode,
        isNot(
          const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9g, scale: 0.2).hashCode,
        ),
      );

      expect(
        const Circle(color: Color(0xFF000000), orig: Sq.s9i),
        const Circle(color: Color(0xFF000000), orig: Sq.s9i),
      );

      expect(
        const Circle(color: Color(0xFF000000), orig: Sq.s9i).hashCode,
        const Circle(color: Color(0xFF000000), orig: Sq.s9i).hashCode,
      );

      expect(
        const Circle(color: Color(0xFF000000), orig: Sq.s9i),
        isNot(const Circle(color: Color(0xFF000000), orig: Sq.s9i, scale: 0.1)),
      );

      expect(
        const PieceShape(
          orig: Sq.s9i,
          piece: senteKnight,
          pieceAssets: kDefaultPieceAssets,
          opacity: 0.1,
          color: Color(0xFF000000),
        ),
        const PieceShape(
          orig: Sq.s9i,
          piece: senteKnight,
          pieceAssets: kDefaultPieceAssets,
          opacity: 0.1,
          color: Color(0xFF000000),
        ),
      );

      expect(
        const PieceShape(
          orig: Sq.s9i,
          piece: senteKnight,
          pieceAssets: kDefaultPieceAssets,
          opacity: 0.1,
          color: Color(0xFF000000),
        ).hashCode,
        const PieceShape(
          orig: Sq.s9i,
          piece: senteKnight,
          pieceAssets: kDefaultPieceAssets,
          opacity: 0.1,
          color: Color(0xFF000000),
        ).hashCode,
      );

      expect(
        const PieceShape(
          orig: Sq.s9i,
          piece: senteKnight,
          pieceAssets: kDefaultPieceAssets,
          color: Color(0xFF000000),
        ),
        isNot(
          const PieceShape(
            orig: Sq.s9i,
            piece: senteKnight,
            pieceAssets: kDefaultPieceAssets,
            color: Color(0xFF000000),
            scale: 0.123,
          ),
        ),
      );
    });

    test('Circle.newDest', () {
      const circle = Circle(color: Color(0xFF000000), orig: Sq.s9i);

      expect(
        circle.newDest(Sq.s9h),
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h),
      );

      expect(circle.newDest(Sq.s9i), const Circle(color: Color(0xFF000000), orig: Sq.s9i));
    });

    test('Arrow.newDest', () {
      const arrow = Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h);

      expect(
        arrow.newDest(Sq.s9g),
        const Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9g),
      );

      expect(arrow.newDest(Sq.s9i), const Circle(color: Color(0xFF000000), orig: Sq.s9i));
    });

    test('copyWith', () {
      const arrow = Arrow(color: Color(0xFF000000), orig: Sq.s9i, dest: Sq.s9h);

      expect(
        arrow.copyWith(color: const Color(0xFF000001), orig: Sq.s9g, dest: Sq.s9f),
        const Arrow(color: Color(0xFF000001), orig: Sq.s9g, dest: Sq.s9f),
      );

      const circle = Circle(color: Color(0xFF000000), orig: Sq.s9i);

      expect(
        circle.copyWith(color: const Color(0xFF000001), orig: Sq.s9h),
        const Circle(color: Color(0xFF000001), orig: Sq.s9h),
      );

      const pieceShape = PieceShape(
        orig: Sq.s9i,
        piece: senteKnight,
        pieceAssets: kDefaultPieceAssets,
        color: Color(0xFF000000),
      );

      expect(
        pieceShape.copyWith(orig: Sq.s9h, opacity: 0.123, color: const Color(0xFF000001)),
        const PieceShape(
          orig: Sq.s9h,
          piece: senteKnight,
          pieceAssets: kDefaultPieceAssets,
          opacity: 0.123,
          color: Color(0xFF000001),
        ),
      );
    });
  });

  group('Annotation', () {
    test('implements hashCode/==', () {
      expect(
        const Annotation(symbol: '!', color: Color(0xFF000000)),
        const Annotation(symbol: '!', color: Color(0xFF000000)),
      );

      expect(
        const Annotation(symbol: '!', color: Color(0xFF000000)).hashCode,
        const Annotation(symbol: '!', color: Color(0xFF000000)).hashCode,
      );

      expect(
        const Annotation(symbol: '!', color: Color(0xFF000000)),
        isNot(const Annotation(symbol: '?', color: Color(0xFF000000))),
      );

      expect(
        const Annotation(symbol: '!', color: Color(0xFF000000)).hashCode,
        isNot(const Annotation(symbol: '?', color: Color(0xFF000000)).hashCode),
      );

      expect(
        const Annotation(symbol: '!', color: Color(0xFF000000)),
        isNot(const Annotation(symbol: '!', color: Color(0xFF000001))),
      );

      expect(
        const Annotation(symbol: '!', color: Color(0xFF000000)).hashCode,
        isNot(const Annotation(symbol: '!', color: Color(0xFF000001)).hashCode),
      );
    });
  });
}
