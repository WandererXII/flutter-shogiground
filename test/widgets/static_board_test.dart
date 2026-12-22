import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dartshogi/dartshogi.dart';
import 'package:shogiground/shogiground.dart';

import '../test_utils.dart';

const boardSize = 198.0;

PiecesPainter _piecesPainter(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final widget = element.widget as CustomPaint;
    if (widget.painter is PiecesPainter) {
      return widget.painter! as PiecesPainter;
    }
  }
  throw StateError('PiecesPainter not found');
}

TranslatingPiecesPainter? _translatingPiecesPainter(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final widget = element.widget as CustomPaint;
    if (widget.painter is TranslatingPiecesPainter) {
      return widget.painter! as TranslatingPiecesPainter;
    }
  }
  return null;
}

void main() {
  const board = StaticShogiboard(width: boardSize, orientation: Side.sente, sfen: kInitialSfen);

  testWidgets('initial position display', (WidgetTester tester) async {
    await tester.pumpWidget(board);

    expect(find.byType(StaticShogiboard), findsOneWidget);
    expect(_piecesPainter(tester).pieces.length, 40);
  });

  testWidgets('background is constrained to the size of the board', (WidgetTester tester) async {
    await tester.pumpWidget(board);

    final size = tester.getSize(find.byType(ShogiboardBackground));
    expect(size.width, boardSize);
    expect(size.height, boardSize / 9 / 11 * 12 * 9);
  });

  testWidgets('change in hue will use a color filter', (WidgetTester tester) async {
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      settings: StaticShogiboardSettings(hue: 100.0),
    );

    await tester.pumpWidget(board);

    expect(find.byType(ColorFiltered), findsOneWidget);
  });

  testWidgets('change in contrast will use a color filter', (WidgetTester tester) async {
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      settings: StaticShogiboardSettings(contrast: 1.5),
    );

    await tester.pumpWidget(board);

    expect(find.byType(ColorFiltered), findsOneWidget);
  });

  testWidgets('brightness is applied before contrast in a single color filter', (
    WidgetTester tester,
  ) async {
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      settings: StaticShogiboardSettings(brightness: 0.5, contrast: 2.0),
    );

    await tester.pumpWidget(board);

    final filter = tester.widget<ColorFiltered>(find.byType(ColorFiltered));
    // contrast(brightness(x)) = 2 * (0.5 * x) + 127.5 * (1 - 2)
    expect(
      filter.colorFilter,
      const ColorFilter.matrix(<double>[
        // dart format off
        1, 0, 0, 0, -127.5,
        0, 1, 0, 0, -127.5,
        0, 0, 1, 0, -127.5,
        0, 0, 0, 1, 0,
        // dart format on
      ]),
    );
  });

  testWidgets('change in brightness will use a color filter', (WidgetTester tester) async {
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      settings: StaticShogiboardSettings(brightness: 0.9),
    );

    await tester.pumpWidget(board);

    expect(find.byType(ColorFiltered), findsOneWidget);
  });

  testWidgets('color filter is applied to the border too', (WidgetTester tester) async {
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      settings: StaticShogiboardSettings(
        brightness: 0.8,
        border: BoardBorder(width: 16.0, color: Color(0xFF000000)),
      ),
    );

    await tester.pumpWidget(board);

    expect(
      find.descendant(of: find.byType(BorderedShogiboard), matching: find.byType(ColorFiltered)),
      findsNWidgets(2),
    );
  });

  testWidgets('border has the board radius', (WidgetTester tester) async {
    const radius = BorderRadius.all(Radius.circular(5.0));
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      settings: StaticShogiboardSettings(
        borderRadius: radius,
        border: BoardBorder(width: 16.0, color: Color(0xFF000000)),
      ),
    );

    await tester.pumpWidget(board);

    final clip = tester.widget<ClipRRect>(
      find.descendant(of: find.byType(BorderedShogiboard), matching: find.byType(ClipRRect)),
    );
    expect(clip.borderRadius, radius);
  });

  testWidgets('moved piece is animated when the position change', (WidgetTester tester) async {
    const board = StaticShogiboard(width: boardSize, orientation: Side.sente, sfen: kInitialSfen);

    await tester.pumpWidget(board);

    expect(_translatingPiecesPainter(tester)!.translatingPieces, isEmpty);
    expect(_piecesPainter(tester).pieces.length, 40);

    const board2 = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
    );

    await tester.pumpWidget(board2);

    expect(_piecesPainter(tester).pieces.length, 40);
    final painter = _translatingPiecesPainter(tester)!;
    expect(painter.translatingPieces.length, 1);
    expect(painter.translatingPieces[Sq.s7f]?.from, Sq.s7g);
    expect(painter.translatingPieces[Sq.s7f]?.piece, sentePawn);
    expect(painter.geometry.orientation, Side.sente);

    await tester.pumpAndSettle();
  });

  testWidgets('several pieces can be animated when the position change', (
    WidgetTester tester,
  ) async {
    const board = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
    );

    await tester.pumpWidget(board);

    expect(_translatingPiecesPainter(tester)!.translatingPieces, isEmpty);
    expect(_piecesPainter(tester).pieces.length, 40);

    const board2 = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: 'lnsgkgsnl/1r5b1/p1ppppppp/1p7/9/2P6/PP1PPPPPP/1B1R5/LNSGKGSNL b - 3',
    );

    await tester.pumpWidget(board2);

    expect(_piecesPainter(tester).pieces.length, 40);
    expect(_translatingPiecesPainter(tester)!.translatingPieces.length, 2);

    await tester.pumpAndSettle();
  });
}
