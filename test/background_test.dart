import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

void main() {
  test('CoordinateNotation covers all indexes', () {
    String labels(CoordinateNotation notation) => List.generate(16, notation.label).join(' ');

    expect(labels(CoordinateNotation.numeric), '1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16');
    expect(labels(CoordinateNotation.engine), 'a b c d e f g h i j k l m n o p');
    expect(labels(CoordinateNotation.hex), '1 2 3 4 5 6 7 8 9 a b c d e f 10');
    expect(CoordinateNotation.japanese.label(0), '一');
    expect(CoordinateNotation.japanese.label(15), '十六');
    expect(CoordinateNotation.dizhi.label(11), '亥');
    expect(CoordinateNotation.dizhi.label(12), '');
  });

  group('BoardGridPainter', () {
    BoardGridPainter painter(Rule rule, ShogiboardColorScheme colorScheme) => BoardGridPainter(
      geometry: ShogiboardGeometry.fromRule(rule, width: 360, orientation: Side.sente),
      colorScheme: colorScheme,
    );
    void Function(Canvas) paint(BoardGridPainter painter) =>
        (canvas) => painter.paint(canvas, painter.geometry.size);

    test('draws the star points of the 9x9 board', () {
      final p = painter(Rule.shogi, ShogiboardColorScheme.natural);
      final top = p.geometry.squareHeight * 3;
      final bottom = p.geometry.squareHeight * 6;
      expect(
        paint(p),
        paints
          ..circle(x: 120, y: top)
          ..circle(x: 120, y: bottom)
          ..circle(x: 240, y: top)
          ..circle(x: 240, y: bottom),
      );
    });

    for (final rule in Rule.values) {
      test('draws lines and four star points for ${rule.name}', () {
        final size = dimensions(rule);
        final p = paint(painter(rule, ShogiboardColorScheme.natural));
        expect(p, paintsExactlyCountTimes(#drawLine, size.files + size.ranks + 2));
        expect(p, paintsExactlyCountTimes(#drawCircle, 4));
      });

      test('draws the light squares and no grid of a checkered board for ${rule.name}', () {
        final size = dimensions(rule);
        final p = paint(painter(rule, ShogiboardColorScheme.blue));
        expect(p, paintsExactlyCountTimes(#drawRect, size.files * size.ranks ~/ 2));
        expect(p, paintsExactlyCountTimes(#drawLine, 0));
        expect(p, paintsExactlyCountTimes(#drawCircle, 0));
      });
    }

    test('shades the light squares of the promotion zones', () {
      expect(
        paint(painter(Rule.shogi, ShogiboardColorScheme.gray)),
        paints
          ..rect(color: ShogiboardColorScheme.gray.lightZoneSquares)
          ..something((method, args) {
            return method == #drawRect &&
                (args[1] as Paint).color.toARGB32() ==
                    ShogiboardColorScheme.gray.lightSquares!.toARGB32();
          }),
      );
    });
  });
}
