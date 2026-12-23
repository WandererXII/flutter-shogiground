import 'dart:ui' show PictureRecorder;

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

    test('paints a board of any width, also narrower than a line', () {
      const dashed = ShogiboardColorScheme(
        board: Color(0xFFFFFFFF),
        grid: Color(0xFF000000),
        dashedGrid: true,
        lastMove: HighlightDetails(solidColor: Color(0xFF000000)),
        selected: HighlightDetails(solidColor: Color(0xFF000000)),
        validMoves: Color(0xFF000000),
        validPremoves: Color(0xFF000000),
      );
      for (final rule in Rule.values) {
        for (final colorScheme in [ShogiboardColorScheme.natural, dashed]) {
          for (final width in [0.0, 0.5, 2.0]) {
            final geometry = ShogiboardGeometry.fromRule(
              rule,
              width: width,
              orientation: Side.sente,
            );
            final recorder = PictureRecorder();
            final canvas = Canvas(recorder);
            BoardGridPainter(
              geometry: geometry,
              colorScheme: colorScheme,
            ).paint(canvas, geometry.size);
            CoordinatesPainter(
              geometry: geometry,
              colorScheme: colorScheme,
            ).paint(canvas, geometry.size);
            recorder.endRecording().dispose();
          }
        }
      }
    });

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

  testWidgets('the coordinates are painted above the pieces', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: StaticShogiboard(
            width: 300,
            orientation: Side.sente,
            sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1',
            settings: StaticShogiboardSettings(enableCoordinates: true),
          ),
        ),
      ),
    );
    final painters =
        tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((w) => w.painter).toList();
    expect(
      painters.indexWhere((p) => p is CoordinatesPainter),
      greaterThan(painters.lastIndexWhere((p) => p is PiecesPainter)),
    );
  });
}
