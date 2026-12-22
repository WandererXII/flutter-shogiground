import 'dart:async';
import 'package:shogiground/src/widgets/promotion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:dartshogi/dartshogi.dart';
import 'package:shogiground/shogiground.dart';
import 'package:mocktail/mocktail.dart';

import '../test_utils.dart';

const boardSize = 198.0;
const squareWidth = 22.0;
const squareHeight = 24.0;

/// The side to move of the [sfen].
Side turnOf(String sfen) => Side.fromLetter(sfen.split(' ')[1])!;

/// The place of the piece in one of the hands on the screen.
Finder handPiece(Piece piece) => find.descendant(
  of: find.byWidgetPredicate((w) => w is ShogiHand && w.side == piece.side),
  matching: find.byWidgetPredicate((w) => w is PieceWidget && w.piece == piece),
);

/// Drags a piece from the hand to the [square].
Future<void> dragFromHand(WidgetTester tester, Piece piece, Square square) async {
  final start = tester.getCenter(handPiece(piece));
  await tester.dragFrom(start, squareOffset(tester, square) - start);
  await tester.pumpAndSettle();
}

/// Builds a controller for a non-interactive board (PlayerSide.none).
ShogiboardController nonInteractiveController(String sfen) {
  return ShogiboardController(
    game: GameData(
      sfen: sfen,
      playerSide: PlayerSide.none,
      sideToMove: turnOf(sfen),
      validMoves: const <Square, Set<Square>>{},
    ),
  );
}

PiecesPainter _piecesPainter(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final widget = element.widget as CustomPaint;
    if (widget.painter is PiecesPainter) {
      return widget.painter! as PiecesPainter;
    }
  }
  throw StateError('PiecesPainter not found');
}

HighlightsPainter _highlightsPainter(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final widget = element.widget as CustomPaint;
    if (widget.painter is HighlightsPainter) {
      return widget.painter! as HighlightsPainter;
    }
  }
  throw StateError('HighlightsPainter not found');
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

FadingPiecesPainter? _fadingPiecesPainter(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final widget = element.widget as CustomPaint;
    if (widget.painter is FadingPiecesPainter) {
      return widget.painter! as FadingPiecesPainter;
    }
  }
  return null;
}

DragSquareTargetPainter? _dragSquareTargetPainter(WidgetTester tester) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final widget = element.widget as CustomPaint;
    if (widget.painter is DragSquareTargetPainter) {
      return widget.painter! as DragSquareTargetPainter;
    }
  }
  return null;
}

bool _isSelectedHighlight(WidgetTester tester, Square square) {
  return _highlightsPainter(tester).interactionNotifier.selected == square;
}

bool _isLastMoveHighlight(WidgetTester tester, Square square) {
  final p = _highlightsPainter(tester);
  return p.showLastMove &&
      p.interactionNotifier.lastMove != null &&
      p.interactionNotifier.lastMove!.hasSquare(square) &&
      (p.interactionNotifier.premove == null || !p.interactionNotifier.premove!.hasSquare(square));
}

bool _isPremoveHighlight(WidgetTester tester, Square square) {
  final p = _highlightsPainter(tester);
  return p.interactionNotifier.premove != null && p.interactionNotifier.premove!.hasSquare(square);
}

bool _isCheckSquareHighlight(WidgetTester tester, Square square) {
  return _highlightsPainter(tester).interactionNotifier.checks.contains(square);
}

int _moveDestHighlightCount(WidgetTester tester) {
  return _highlightsPainter(tester).interactionNotifier.moveDests.length;
}

int _premoveDestHighlightCount(WidgetTester tester) {
  return _highlightsPainter(tester).interactionNotifier.premoveDests.length;
}

class OnTappedSquareMock extends Mock {
  void call(Square square);
}

void main() {
  group('Non-interactive board', () {
    final onTouchedSquare = OnTappedSquareMock();
    tearDown(() {
      reset(onTouchedSquare);
    });

    final viewOnlyBoard = StaticShogiboard(
      width: boardSize,
      orientation: Side.sente,
      sfen: kInitialSfen,
      onTouchedSquare: onTouchedSquare.call,
    );

    testWidgets('initial position display', (WidgetTester tester) async {
      await tester.pumpWidget(viewOnlyBoard);

      expect(find.byType(StaticShogiboard), findsOneWidget);
      expect(_piecesPainter(tester).pieces.length, 40);
    });

    testWidgets('cannot select piece', (WidgetTester tester) async {
      await tester.pumpWidget(viewOnlyBoard);
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

      verify(() => onTouchedSquare.call(Sq.s5g)).called(1);
      verifyNoMoreInteractions(onTouchedSquare);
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
      final painter = _translatingPiecesPainter(tester);
      expect(painter, isNotNull);
      expect(painter!.translatingPieces.length, 1);
      expect(painter.translatingPieces[Sq.s7f]?.from, Sq.s7g);
      expect(painter.translatingPieces[Sq.s7f]?.piece, sentePawn);
      expect(painter.geometry.orientation, Side.sente);

      await tester.pumpAndSettle();

      // After animation the pieces map is correct (pawn is at 7f, not 7g).
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s7g), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s7f], sentePawn);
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

    testWidgets('a piece moved by drag and drop is not animated', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -squareHeight));
      await tester.pump();

      // The dropped pawn is already at its destination, so it must not be
      // re-animated translating from 5g to 5f.
      expect(_translatingPiecesPainter(tester)!.translatingPieces, isEmpty);

      await tester.pumpAndSettle();
      expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5g), isFalse);
    });

    testWidgets('a piece moved by tap is animated', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();
      await tester.tapAt(squareOffset(tester, Sq.s5f));
      await tester.pump();

      // A tap move keeps the piece on its origin until the position changes, so
      // the pawn animates translating from 5g to 5f.
      final painter = _translatingPiecesPainter(tester);
      expect(painter!.translatingPieces[Sq.s5f]?.from, Sq.s5g);
      expect(painter.translatingPieces[Sq.s5f]?.piece, sentePawn);

      await tester.pumpAndSettle();
    });

    testWidgets('background is constrained to the size of the board', (WidgetTester tester) async {
      await tester.pumpWidget(viewOnlyBoard);

      final size = tester.getSize(find.byType(ShogiboardBackground));
      expect(size.width, boardSize);
      expect(size.height, 216.0);
    });

    testWidgets('displays a border', (WidgetTester tester) async {
      const board = StaticShogiboard(
        width: boardSize,
        orientation: Side.sente,
        sfen: kInitialSfen,
        settings: StaticShogiboardSettings(
          border: BoardBorder(width: 16.0, color: Color(0xFF000000)),
        ),
      );

      await tester.pumpWidget(board);

      final size = tester.getSize(find.byType(ShogiboardBackground));
      expect(size.width, boardSize - 32.0);
      expect(size.height, closeTo((boardSize - 32.0) / 11 * 12, 0.001));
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
  });

  group('Interactive board', () {
    testWidgets('change in contrast will use a color filter', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          settings: ShogiboardSettings(contrast: 1.5),
        ),
      );

      expect(find.byType(ColorFiltered), findsOneWidget);
    });

    testWidgets('initial lastMove and checks are highlighted on first paint', (
      WidgetTester tester,
    ) async {
      // The rook moved from 2c to 5c, the gote king on 5a is in check.
      const sfen = '4k4/9/4R4/9/9/9/9/9/4K4 w - 1';
      const lastMove = NormalMove(from: Sq.s2c, to: Sq.s5c);

      final controller = ShogiboardController(
        game: const GameData(
          sfen: sfen,
          playerSide: PlayerSide.sente,
          sideToMove: Side.gote,
          validMoves: {},
          lastMove: lastMove,
          checks: {Sq.s5a},
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(controller: controller, width: boardSize, orientation: Side.sente),
          ),
        ),
      );

      // No interaction required — highlights must be correct from the very first paint.
      expect(_isLastMoveHighlight(tester, Sq.s2c), isTrue);
      expect(_isLastMoveHighlight(tester, Sq.s5c), isTrue);
      expect(_isCheckSquareHighlight(tester, Sq.s5a), isTrue);
    });

    testWidgets('selecting and deselecting a square', (WidgetTester tester) async {
      for (final settings in [
        const ShogiboardSettings(),
        const ShogiboardSettings(border: BoardBorder(width: 16.0, color: Color(0xFF000000))),
      ]) {
        final onTouchedSquare = OnTappedSquareMock();
        await tester.pumpWidget(
          _TestApp(
            initialPlayerSide: PlayerSide.both,
            settings: settings,
            key: ValueKey(settings.hashCode),
            onTouchedSquare: onTouchedSquare.call,
          ),
        );
        await tester.tapAt(squareOffset(tester, Sq.s9g));
        await tester.pump();

        expect(_isSelectedHighlight(tester, Sq.s9g), isTrue);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 1);

        // selecting same deselects
        await tester.tapAt(squareOffset(tester, Sq.s9g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s9g), isFalse);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);

        // selecting another square
        await tester.tapAt(squareOffset(tester, Sq.s8i));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s8i), isTrue);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);

        // selecting an opposite piece deselects
        await tester.tapAt(squareOffset(tester, Sq.s5c));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s8i), isFalse);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);

        // selecting an empty square deselects
        await tester.tapAt(squareOffset(tester, Sq.s8i));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s8i), isTrue);
        await tester.tapAt(squareOffset(tester, Sq.s7e));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s8i), isFalse);

        // cannot select a piece whose side is not the turn to move
        await tester.tapAt(squareOffset(tester, Sq.s5c));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5c), isFalse);

        verifyInOrder([
          () => onTouchedSquare.call(Sq.s9g),
          () => onTouchedSquare.call(Sq.s9g),
          () => onTouchedSquare.call(Sq.s8i),
          () => onTouchedSquare.call(Sq.s5c),
          () => onTouchedSquare.call(Sq.s8i),
          () => onTouchedSquare.call(Sq.s7e),
          () => onTouchedSquare.call(Sq.s5c),
        ]);
        verifyNoMoreInteractions(onTouchedSquare);
      }
    });

    testWidgets('play 5g-5f move by tap', (WidgetTester tester) async {
      for (final settings in [
        const ShogiboardSettings(),
        const ShogiboardSettings(border: BoardBorder(width: 16.0, color: Color(0xFF000000))),
      ]) {
        await tester.pumpWidget(
          _TestApp(
            initialPlayerSide: PlayerSide.both,
            settings: settings,
            key: ValueKey(settings.hashCode),
          ),
        );
        await tester.tapAt(squareOffset(tester, Sq.s5g));
        await tester.pump();

        expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 1);

        await tester.tapAt(squareOffset(tester, Sq.s5f));
        await tester.pump();

        expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);

        // wait for the animations to finish
        await tester.pumpAndSettle();

        expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
        expect(_piecesPainter(tester).pieces.containsKey(Sq.s5g), isFalse);
        expect(_isLastMoveHighlight(tester, Sq.s5g), isTrue);
        expect(_isLastMoveHighlight(tester, Sq.s5f), isTrue);
      }
    });

    testWidgets('Cannot move by tap if piece shift method is drag', (WidgetTester tester) async {
      for (final settings in [
        const ShogiboardSettings(pieceShiftMethod: PieceShiftMethod.drag),
        const ShogiboardSettings(
          pieceShiftMethod: PieceShiftMethod.drag,
          border: BoardBorder(width: 16.0, color: Color(0xFF000000)),
        ),
      ]) {
        final onTouchedSquare = OnTappedSquareMock();
        await tester.pumpWidget(
          _TestApp(
            initialPlayerSide: PlayerSide.both,
            settings: settings,
            key: ValueKey(settings.hashCode),
            onTouchedSquare: onTouchedSquare.call,
          ),
        );
        await tester.tapAt(squareOffset(tester, Sq.s5g));
        await tester.pump();

        // Tapping a square should have no effect...
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);

        // ... but move by drag should work
        await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -squareHeight));
        await tester.pumpAndSettle();
        expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
        expect(_piecesPainter(tester).pieces.containsKey(Sq.s5g), isFalse);
        expect(_isLastMoveHighlight(tester, Sq.s5g), isTrue);
        expect(_isLastMoveHighlight(tester, Sq.s5f), isTrue);

        verifyInOrder([() => onTouchedSquare.call(Sq.s5g), () => onTouchedSquare.call(Sq.s5g)]);
        verifyNoMoreInteractions(onTouchedSquare);
      }
    });

    testWidgets('Square is always deselected after drag if piece shift method is drag', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          settings: ShogiboardSettings(pieceShiftMethod: PieceShiftMethod.drag),
        ),
      );
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      // simluate a drag that leaves the piece on the same square
      await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -(squareHeight / 2)));
      await tester.pumpAndSettle();
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
    });

    testWidgets('dragging off target', (WidgetTester tester) async {
      for (final settings in [
        const ShogiboardSettings(),
        const ShogiboardSettings(border: BoardBorder(width: 16.0, color: Color(0xFF000000))),
      ]) {
        await tester.pumpWidget(
          _TestApp(
            initialPlayerSide: PlayerSide.both,
            settings: settings,
            key: ValueKey(settings.hashCode),
          ),
        );

        final center = squareOffset(tester, Sq.s5g);
        await tester.dragFrom(center, const Offset(0, -(squareHeight * 3)));
        await tester.pumpAndSettle();
        expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
      }
    });

    testWidgets('dragging off board', (WidgetTester tester) async {
      for (final settings in [
        const ShogiboardSettings(),
        const ShogiboardSettings(border: BoardBorder(width: 16.0, color: Color(0xFF000000))),
      ]) {
        await tester.pumpWidget(
          _TestApp(initialPlayerSide: PlayerSide.both, key: ValueKey(settings.hashCode)),
        );

        await tester.dragFrom(
          squareOffset(tester, Sq.s5g),
          squareOffset(tester, Sq.s5g) + const Offset(0, -boardSize),
        );
        await tester.pumpAndSettle();
        expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
      }
    });

    testWidgets('5g-5f drag move', (WidgetTester tester) async {
      for (final settings in [
        const ShogiboardSettings(),
        const ShogiboardSettings(border: BoardBorder(width: 16.0, color: Color(0xFF000000))),
      ]) {
        await tester.pumpWidget(
          _TestApp(initialPlayerSide: PlayerSide.both, key: ValueKey(settings.hashCode)),
        );
        await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -squareHeight));
        await tester.pumpAndSettle();
        expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
        expect(_piecesPainter(tester).pieces.containsKey(Sq.s5g), isFalse);
        expect(_isLastMoveHighlight(tester, Sq.s5g), isTrue);
        expect(_isLastMoveHighlight(tester, Sq.s5f), isTrue);
      }
    });

    testWidgets('Cannot move by drag if piece shift method is tapTwoSquares', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(
            animationDuration: Duration.zero,
            pieceShiftMethod: PieceShiftMethod.tapTwoSquares,
          ),
          initialPlayerSide: PlayerSide.sente,
        ),
      );
      await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -squareHeight));
      await tester.pumpAndSettle();
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5f), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
      expect(_isLastMoveHighlight(tester, Sq.s5g), isFalse);
      expect(_isLastMoveHighlight(tester, Sq.s5f), isFalse);

      // Original square is still selected after drag attempt
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 1);

      // ...so we can still tap to move
      await tester.tapAt(squareOffset(tester, Sq.s5f));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
      expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5g), isFalse);
      expect(_isLastMoveHighlight(tester, Sq.s5g), isTrue);
      expect(_isLastMoveHighlight(tester, Sq.s5f), isTrue);
    });

    testWidgets('2 simultaneous pointer down events will cancel current drag/selection', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));
      await TestAsyncUtils.guard<void>(() async {
        await tester.startGesture(squareOffset(tester, Sq.s5g));

        await tester.pump();

        expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

        await tester.startGesture(squareOffset(tester, Sq.s5f));

        await tester.pump();

        // move is cancelled
        expect(_piecesPainter(tester).pieces.containsKey(Sq.s5f), isFalse);
        expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
        // selection is cancelled
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
      });
    });

    testWidgets('while a finger stays down, subsequent pointer downs keep cancelling gestures', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));
      await TestAsyncUtils.guard<void>(() async {
        // finger 1 goes down and selects 5g; it stays down for the whole test
        final finger1 = await tester.startGesture(squareOffset(tester, Sq.s5g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

        // finger 2 goes down: it cancels the current selection
        final finger2 = await tester.startGesture(squareOffset(tester, Sq.s5f));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        await finger2.up();
        await tester.pump();

        // a second pointer-down attempt while finger 1 is still down must also
        // be ignored (does not select the piece)
        final finger3 = await tester.startGesture(squareOffset(tester, Sq.s5g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        await finger3.up();
        await tester.pump();

        // finger 1 finally releases: the board can be interacted with again
        await finger1.up();
        await tester.pump();
        await tester.tapAt(squareOffset(tester, Sq.s5g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
      });
    });

    testWidgets('while a finger stays down on an empty square, other pointer gestures are no-op', (
      WidgetTester tester,
    ) async {
      // Draw shapes are disabled here: when enabled, holding an empty square
      // enters draw mode and a second finger would draw a shape, short-circuiting
      // before the play-gesture lock (_currentPointerDownEvent) is consulted. We
      // disable it so this test actually exercises that lock.
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, settings: ShogiboardSettings()),
      );
      await TestAsyncUtils.guard<void>(() async {
        // finger 1 goes down on an empty square (5f) and stays down
        final finger1 = await tester.startGesture(squareOffset(tester, Sq.s5f));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5f), isFalse);

        // finger 2 tries to select a piece: must be a no-op
        final finger2 = await tester.startGesture(squareOffset(tester, Sq.s5g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        await finger2.up();
        await tester.pump();

        // a second pointer-down attempt while finger 1 is still down must also
        // be ignored
        final finger3 = await tester.startGesture(squareOffset(tester, Sq.s5g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
        await finger3.up();
        await tester.pump();

        // finger 1 finally releases: the board can be interacted with again
        await finger1.up();
        await tester.pump();
        await tester.tapAt(squareOffset(tester, Sq.s5g));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
      });
    });

    testWidgets(
      'a leftover finger blocks gestures even after the first finger that owned the gesture lifts',
      (WidgetTester tester) async {
        // Draw shapes disabled so all fingers stay on the play-gesture path
        // (see the empty-square test above for why).
        await tester.pumpWidget(
          const _TestApp(initialPlayerSide: PlayerSide.both, settings: ShogiboardSettings()),
        );
        await TestAsyncUtils.guard<void>(() async {
          // finger 1 goes down and selects 5g (it owns the gesture)
          final finger1 = await tester.startGesture(squareOffset(tester, Sq.s5g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

          // finger 2 goes down on another piece: it cancels the selection and
          // stays down
          final finger2 = await tester.startGesture(squareOffset(tester, Sq.s6g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

          // the gesture owner (finger 1) lifts, but finger 2 is still down
          await finger1.up();
          await tester.pump();

          // a fresh finger 3 must still be ignored, because a finger remains
          // down on the board
          final finger3 = await tester.startGesture(squareOffset(tester, Sq.s5g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

          await finger3.up();
          await finger2.up();
          await tester.pump();

          // all fingers released: the board can be interacted with again
          await tester.tapAt(squareOffset(tester, Sq.s5g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
        });
      },
    );

    testWidgets(
      'a leftover finger blocks gestures even after the owner lifts, with draw mode enabled',
      (WidgetTester tester) async {
        // Draw shapes enabled (the default): all fingers land on pieces so none
        // of them enters draw mode (which is triggered by holding an empty
        // square), keeping every finger on the play-gesture path.
        await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));
        await TestAsyncUtils.guard<void>(() async {
          // finger 1 goes down on a piece and selects 5g (it owns the gesture)
          final finger1 = await tester.startGesture(squareOffset(tester, Sq.s5g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

          // finger 2 goes down on another piece: it cancels the selection and
          // stays down
          final finger2 = await tester.startGesture(squareOffset(tester, Sq.s6g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

          // the gesture owner (finger 1) lifts, but finger 2 is still down
          await finger1.up();
          await tester.pump();

          // a fresh finger 3 on a piece must still be ignored, because a finger
          // remains down on the board
          final finger3 = await tester.startGesture(squareOffset(tester, Sq.s5g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

          await finger3.up();
          await finger2.up();
          await tester.pump();

          // all fingers released: the board can be interacted with again
          await tester.tapAt(squareOffset(tester, Sq.s5g));
          await tester.pump();
          expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
        });
      },
    );

    testWidgets('while dragging a piece, other pointer events will cancel', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      // drag a piece and tap on another own square while dragging
      await TestAsyncUtils.guard<void>(() async {
        final dragGesture = await tester.startGesture(squareOffset(tester, Sq.s5g));
        await tester.pump();

        // trigger a piece drag by moving the pointer by 4 pixels
        await dragGesture.moveTo(const Offset(0, -1));
        await dragGesture.moveTo(const Offset(0, -1));
        await dragGesture.moveTo(const Offset(0, -1));
        await dragGesture.moveTo(const Offset(0, -1));

        expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

        await tester.tapAt(squareOffset(tester, Sq.s6g));

        // finish the move as to release the piece
        await dragGesture.moveTo(squareOffset(tester, Sq.s5f));
        await dragGesture.up();
      });

      await tester.pump();

      // the piece should not have moved
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5f), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
      // the piece should not be selected
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

      // drag a piece and tap on an empty square while dragging
      await TestAsyncUtils.guard<void>(() async {
        final dragGesture = await tester.startGesture(squareOffset(tester, Sq.s6g));
        await tester.pump();

        // trigger a piece drag by moving the pointer by 4 pixels
        await dragGesture.moveTo(const Offset(0, -1));
        await dragGesture.moveTo(const Offset(0, -1));
        await dragGesture.moveTo(const Offset(0, -1));
        await dragGesture.moveTo(const Offset(0, -1));

        expect(_isSelectedHighlight(tester, Sq.s6g), isTrue);

        // tap on an empty square
        await tester.tapAt(squareOffset(tester, Sq.s4e));

        // finish the move as to release the piece
        await dragGesture.moveTo(squareOffset(tester, Sq.s6f));
        await dragGesture.up();
      });

      await tester.pump();

      // the piece should not have moved
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6f), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s6g], sentePawn);
      // the piece should not be selected
      expect(_isSelectedHighlight(tester, Sq.s6g), isFalse);
    });

    testWidgets('dragging an unselected piece to the same square should keep the piece selected', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));
      final center = squareOffset(tester, Sq.s5g);
      await tester.dragFrom(center, const Offset(0, -(squareHeight / 3)));
      await tester.pumpAndSettle();

      expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
    });

    testWidgets('dragging an already selected piece should not deselect it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));
      final center = squareOffset(tester, Sq.s5g);
      await tester.tapAt(center);
      await tester.pump();
      final dragFuture = tester.timedDragFrom(
        center,
        const Offset(0, -squareHeight),
        const Duration(milliseconds: 200),
      );

      expectSync(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
      expectSync(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      await dragFuture;
      await tester.pumpAndSettle();

      expectSync(_isSelectedHighlight(tester, Sq.s5g), isFalse);
    });

    testWidgets('king check square gote', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(sfen: '4k4/9/9/9/9/9/9/R8/4K4 b - 1', initialPlayerSide: PlayerSide.sente),
      );
      await makeMove(tester, Sq.s9h, Sq.s5h);
      expect(_isCheckSquareHighlight(tester, Sq.s5a), isTrue);
    });

    testWidgets('king check square sente', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(sfen: '4k4/r8/9/9/9/9/9/9/4K4 w - 1', initialPlayerSide: PlayerSide.gote),
      );
      await makeMove(tester, Sq.s9b, Sq.s5b);
      expect(_isCheckSquareHighlight(tester, Sq.s5i), isTrue);
    });

    testWidgets('piece is still selected when the position changes externally', (
      WidgetTester tester,
    ) async {
      final controller = StreamController<GameEvent>.broadcast();

      addTearDown(() {
        controller.close();
      });

      await tester.pumpWidget(
        _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
          gameEventStream: controller.stream,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      // 10 premoves destinations are highlighted
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);

      controller.add(GameEvent.externalMove);
      await tester.pump(const Duration(milliseconds: 1));

      // Selection should not be cleared
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      // now 5 moves destinations are highlighted instead of 10
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 5);
    });

    testWidgets('cancel piece selection if board is made non interactive again', (
      WidgetTester tester,
    ) async {
      final controller = StreamController<GameEvent>.broadcast();

      addTearDown(() {
        controller.close();
      });

      await tester.pumpWidget(
        _TestApp(initialPlayerSide: PlayerSide.sente, gameEventStream: controller.stream),
      );

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      controller.add(GameEvent.nonInteractiveBoardEvent);
      await tester.pump(const Duration(milliseconds: 1));

      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
    });

    testWidgets('cancel piece current pointer event if board is made non interactive again', (
      WidgetTester tester,
    ) async {
      final controller = StreamController<GameEvent>.broadcast();

      addTearDown(() {
        controller.close();
      });

      await tester.pumpWidget(
        _TestApp(initialPlayerSide: PlayerSide.sente, gameEventStream: controller.stream),
      );

      await TestAsyncUtils.guard<void>(() async {
        await tester.startGesture(squareOffset(tester, Sq.s2h));
        await tester.pump();
        expect(_isSelectedHighlight(tester, Sq.s2h), isTrue);
      });

      // make board non interactive in the middle of the gesture
      controller.add(GameEvent.nonInteractiveBoardEvent);
      await tester.pump(const Duration(milliseconds: 1));

      expect(_isSelectedHighlight(tester, Sq.s2h), isFalse);

      // board is not interactive
      await tester.tapAt(squareOffset(tester, Sq.s2h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s2h), isFalse);

      // make board interactive again
      controller.add(GameEvent.interactiveBoardEvent);
      await tester.pump(const Duration(milliseconds: 1));

      // the piece selection should work (which would not be the case if the
      // pointer event was not cancelled)
      await tester.tapAt(squareOffset(tester, Sq.s2h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s2h), isTrue);
    });
  });

  group('Position changes under the selected piece', () {
    // The rook of the user is on 5g, unless something else took its place.
    String sfen(String rank7, {String turn = 'b'}) => '8k/9/9/9/9/9/$rank7/8P/K8 $turn - 1';

    GameData gameOf(String sfen, {PlayerSide playerSide = PlayerSide.sente}) => GameData(
      sfen: sfen,
      playerSide: playerSide,
      sideToMove: turnOf(sfen),
      validMoves: validMovesOf(parseSfen(Rule.shogi, sfen).getOrThrow()),
    );

    /// Shows a board that adds the moves of the user to [moves], without playing them.
    Future<ShogiboardController> pumpBoard(
      WidgetTester tester,
      GameData game,
      List<MoveOrDrop> moves, {
      ShogiboardSettings settings = const ShogiboardSettings(),
    }) async {
      final controller = ShogiboardController(game: game);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(
              controller: controller,
              width: boardSize,
              orientation: Side.sente,
              settings: settings,
              onMove: (move, {viaDragAndDrop}) => moves.add(move),
            ),
          ),
        ),
      );
      return controller;
    }

    Future<TestGesture> startDrag(WidgetTester tester, Square from, Square over) async {
      final gesture = await tester.startGesture(squareOffset(tester, from));
      await gesture.moveTo(squareOffset(tester, over));
      await tester.pump();
      expect(_dragSquareTargetPainter(tester), isNotNull);
      return gesture;
    }

    testWidgets('a selected piece that is gone is deselected', (tester) async {
      final controller = await pumpBoard(tester, gameOf(sfen('4R4')), []);
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      controller.updatePosition(gameOf(sfen('9')));
      await tester.pumpAndSettle();
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
      expect(_moveDestHighlightCount(tester), 0);
    });

    testWidgets('a square selected by the app is deselected when its piece is gone', (
      tester,
    ) async {
      final controller = await pumpBoard(tester, gameOf(sfen('4R4')), []);
      controller.selectSquare(Sq.s5g);
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      controller.updatePosition(gameOf(sfen('9')));
      await tester.pumpAndSettle();
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
    });

    testWidgets('the drag ends when the piece is captured', (tester) async {
      final asset = const ShogiboardSettings().pieceAssets.assetFor(goteRook, facingUp: false);
      ShogigroundImages.instance.add(asset, await createSolidImage());
      addTearDown(() => ShogigroundImages.instance.evict(asset));

      final moves = <MoveOrDrop>[];
      final controller = await pumpBoard(tester, gameOf(sfen('4R4', turn: 'w')), moves);
      final gesture = await startDrag(tester, Sq.s5g, Sq.s5e);

      controller.updatePosition(gameOf(sfen('4r4')));
      await tester.pumpAndSettle();
      expect(_dragSquareTargetPainter(tester), isNull);
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
      final painter = _piecesPainter(tester);
      expect(
        (Canvas canvas) => painter.paint(canvas, painter.geometry.size),
        paints..something(
          (method, arguments) =>
              method == #drawImageRect && arguments[2] == painter.geometry.squareRect(Sq.s5g),
        ),
      );

      // the finger is still down, but it does not drag anything anymore
      await gesture.moveTo(squareOffset(tester, Sq.s5d));
      await tester.pump();
      expect(_dragSquareTargetPainter(tester), isNull);
      await gesture.up();
      await tester.pump();
      expect(moves, isEmpty);
      expect(controller.premove, isNull);

      // the next gesture works
      await tester.dragFrom(squareOffset(tester, Sq.s1h), const Offset(0, -squareHeight));
      await tester.pump();
      expect(moves, [const NormalMove(from: Sq.s1h, to: Sq.s1g)]);
    });

    testWidgets('the drag ends when another own piece takes the place', (tester) async {
      final moves = <MoveOrDrop>[];
      final controller = await pumpBoard(tester, gameOf(sfen('4R4')), moves);
      final gesture = await startDrag(tester, Sq.s5g, Sq.s5f);

      controller.updatePosition(gameOf(sfen('4G4')));
      await tester.pumpAndSettle();
      expect(_dragSquareTargetPainter(tester), isNull);
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

      // the gold could make this move
      await gesture.up();
      await tester.pump();
      expect(moves, isEmpty);

      await makeMove(tester, Sq.s5g, Sq.s5f);
      expect(moves, [const NormalMove(from: Sq.s5g, to: Sq.s5f)]);
    });

    testWidgets('a piece is deselected when its side can no longer play', (tester) async {
      final controller = await pumpBoard(
        tester,
        gameOf(sfen('4R4'), playerSide: PlayerSide.both),
        [],
      );
      final undone = gameOf(sfen('4R4', turn: 'w'), playerSide: PlayerSide.both);
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
      controller.updatePosition(undone);
      await tester.pumpAndSettle();
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);

      controller.updatePosition(gameOf(sfen('4R4'), playerSide: PlayerSide.both));
      final gesture = await startDrag(tester, Sq.s5g, Sq.s5e);
      controller.updatePosition(undone);
      await tester.pumpAndSettle();
      expect(_dragSquareTargetPainter(tester), isNull);
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
      await gesture.up();
    });

    testWidgets('a move on release is canceled when the piece is gone', (tester) async {
      final moves = <MoveOrDrop>[];
      final controller = await pumpBoard(
        tester,
        gameOf(sfen('4R4')),
        moves,
        settings: const ShogiboardSettings(moveOnRelease: true),
      );
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      final gesture = await tester.startGesture(squareOffset(tester, Sq.s5f));
      await tester.pump();
      expect(_dragSquareTargetPainter(tester), isNotNull);

      controller.updatePosition(gameOf(sfen('4G4')));
      await tester.pumpAndSettle();
      expect(_dragSquareTargetPainter(tester), isNull);
      await gesture.up();
      await tester.pump();
      expect(moves, isEmpty);
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
    });

    testWidgets('a pending premove is kept until the release when the held piece is captured', (
      tester,
    ) async {
      const premove = NormalMove(from: Sq.s1h, to: Sq.s1g);
      final controller = await pumpBoard(tester, gameOf(sfen('4R4', turn: 'w')), []);
      controller.premove = premove;
      final gesture = await startDrag(tester, Sq.s5g, Sq.s5e);

      controller.updatePosition(gameOf(sfen('4r4')));
      await tester.pumpAndSettle();
      expect(_dragSquareTargetPainter(tester), isNull);
      expect(controller.premove, premove);

      await gesture.up();
      expect(controller.premove, isNull);
    });

    testWidgets('a piece can be held through the move of the opponent', (tester) async {
      final moves = <MoveOrDrop>[];
      final controller = await pumpBoard(tester, gameOf(sfen('4R4', turn: 'w')), moves);
      final gesture = await startDrag(tester, Sq.s5g, Sq.s5e);

      final next = gameOf('9/8k/9/9/9/9/4R4/8P/K8 b - 1');
      controller.updatePosition(next);
      // the same position again changes nothing
      controller.updatePosition(next);
      await tester.pumpAndSettle();
      expect(_dragSquareTargetPainter(tester), isNotNull);
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      await gesture.up();
      await tester.pump();
      expect(moves, [const NormalMove(from: Sq.s5g, to: Sq.s5e)]);
      expect(controller.premove, isNull);
    });
  });

  testWidgets('onTouchedSquare callback', (WidgetTester tester) async {
    final controller = StreamController<GameEvent>.broadcast();

    addTearDown(() {
      controller.close();
    });

    final onTouchedSquare = OnTappedSquareMock();
    await tester.pumpWidget(
      _TestApp(
        initialPlayerSide: PlayerSide.sente,
        gameEventStream: controller.stream,
        onTouchedSquare: onTouchedSquare.call,
      ),
    );

    // Trigger callback by tapping a square with a piece on it
    await tester.tapAt(squareOffset(tester, Sq.s9i));

    // Trigger callback by tapping an empty square
    await tester.tapAt(squareOffset(tester, Sq.s5e));

    // Drag a piece to the same square -> should trigger callback
    await tester.dragFrom(squareOffset(tester, Sq.s9g), const Offset(0, -(squareHeight / 2)));

    // Drag from a empty square to the same square -> should trigger callback
    await tester.dragFrom(squareOffset(tester, Sq.s9e), const Offset(0, -(squareHeight / 2)));

    // Drag from an empty square another empty square -> should trigger callback on 1st square
    await tester.dragFrom(squareOffset(tester, Sq.s9e), const Offset(0, -squareHeight));

    // Drag piece to a different square (i.e. make a move) -> should trigger callback on 1st square
    await tester.dragFrom(squareOffset(tester, Sq.s9g), const Offset(0, -squareHeight));

    // Callback should be triggered even if the board is non-interactive
    controller.add(GameEvent.nonInteractiveBoardEvent);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.tapAt(squareOffset(tester, Sq.s5f));

    verifyInOrder([
      () => onTouchedSquare(Sq.s9i),
      () => onTouchedSquare(Sq.s5e),
      () => onTouchedSquare(Sq.s9g),
      () => onTouchedSquare(Sq.s9e),
      () => onTouchedSquare(Sq.s9e),
      () => onTouchedSquare(Sq.s9g),
      () => onTouchedSquare(Sq.s5f),
    ]);
    verifyNoMoreInteractions(onTouchedSquare);
  });

  group('moveOnRelease', () {
    const settings = ShogiboardSettings(animationDuration: Duration.zero, moveOnRelease: true);

    testWidgets('move is committed on pointer up, not on pointer down', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(settings: settings, initialPlayerSide: PlayerSide.sente),
      );

      // Select the pawn.
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      await TestAsyncUtils.guard<void>(() async {
        // Press on the destination square: the move must NOT be made yet.
        final gesture = await tester.startGesture(squareOffset(tester, Sq.s5f));
        await tester.pump();
        expect(_piecesPainter(tester).pieces.containsKey(Sq.s5f), isFalse);
        expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);

        // Releasing commits the move.
        await gesture.up();
        await tester.pump();
      });

      expect(_piecesPainter(tester).pieces[Sq.s5f], sentePawn);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5g), isFalse);
      expect(_isLastMoveHighlight(tester, Sq.s5g), isTrue);
      expect(_isLastMoveHighlight(tester, Sq.s5f), isTrue);
    });

    testWidgets('sliding the finger changes the destination before release', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(settings: settings, initialPlayerSide: PlayerSide.sente),
      );

      // Select the rook.
      await tester.tapAt(squareOffset(tester, Sq.s2h));
      await tester.pump();

      await TestAsyncUtils.guard<void>(() async {
        // Press on 4h, then slide to 5h and release there.
        final gesture = await tester.startGesture(squareOffset(tester, Sq.s4h));
        await tester.pump();
        await gesture.moveTo(squareOffset(tester, Sq.s5h));
        await tester.pump();
        await gesture.up();
        await tester.pump();
      });

      // The move lands on the square under the released pointer (5h), not 4h.
      expect(_piecesPainter(tester).pieces[Sq.s5h], senteRook);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s4h), isFalse);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s2h), isFalse);
    });

    testWidgets('square target follows the finger before release', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(settings: settings, initialPlayerSide: PlayerSide.sente),
      );

      // Select the pawn.
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      await TestAsyncUtils.guard<void>(() async {
        // No target is shown before a destination is pressed.
        expect(_dragSquareTargetPainter(tester), isNull);

        // Press on 5f: a square target appears.
        final gesture = await tester.startGesture(squareOffset(tester, Sq.s5f));
        await tester.pump();
        final posOn5f = _dragSquareTargetPainter(tester)?.positionNotifier.value;
        expect(posOn5f, isNotNull);

        // Slide up one rank to 5e: the target tracks the finger by one square.
        await gesture.moveTo(squareOffset(tester, Sq.s5e));
        await tester.pump();
        final posOn5e = _dragSquareTargetPainter(tester)?.positionNotifier.value;
        expect(posOn5e, isNotNull);
        expect(posOn5e! - posOn5f!, const Offset(0, -squareHeight));

        // Slide right one file to 4e: the target tracks the finger horizontally.
        await gesture.moveTo(squareOffset(tester, Sq.s4e));
        await tester.pump();
        final posOn4e = _dragSquareTargetPainter(tester)?.positionNotifier.value;
        expect(posOn4e, isNotNull);
        expect(posOn4e! - posOn5e, const Offset(squareWidth, 0));

        await gesture.up();
        await tester.pump();
      });

      // The target is removed once the pointer is released.
      expect(_dragSquareTargetPainter(tester), isNull);
    });

    testWidgets('releasing on an invalid square keeps the piece in place', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(settings: settings, initialPlayerSide: PlayerSide.sente),
      );

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      await TestAsyncUtils.guard<void>(() async {
        // 5e is not a legal destination for the 5g pawn.
        final gesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tester.pump();
        await gesture.up();
        await tester.pump();
      });

      expect(_piecesPainter(tester).pieces[Sq.s5g], sentePawn);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5e), isFalse);
      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
    });

    testWidgets('tapping another own piece selects it', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(settings: settings, initialPlayerSide: PlayerSide.sente),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8i));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8i), isTrue);

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
      expect(_isSelectedHighlight(tester, Sq.s8i), isFalse);
    });

    testWidgets('dragging another own piece moves the dragged piece', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(settings: settings, initialPlayerSide: PlayerSide.sente),
      );

      // Select the gold: 3h is one of its destinations.
      await tester.tapAt(squareOffset(tester, Sq.s4i));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s4i), isTrue);

      // Drag the 3i silver to 3h: the silver must move, not the gold.
      await tester.dragFrom(squareOffset(tester, Sq.s3i), const Offset(0, -squareHeight));
      await tester.pump();

      expect(_piecesPainter(tester).pieces[Sq.s3h], senteSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s3i), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s4i], senteGold);
    });
  });

  group('Drops', () {
    testWidgets('dragging a piece onto the board triggers DropMove', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: '$_initialBoard b Sn 1',
          showHands: true,
        ),
      );

      await dragFromHand(tester, senteSilver, Sq.s5e);
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteSilver);
      expect(_isLastMoveHighlight(tester, Sq.s5e), isTrue);
      // Just to make sure we didn't play a normal move
      expect(_piecesPainter(tester).pieces.length, 41);

      await dragFromHand(tester, goteKnight, Sq.s4e);
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteSilver);
      expect(_piecesPainter(tester).pieces[Sq.s4e], goteKnight);
    });

    testWidgets('Cannot drop pieces where they could not move', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: '4k4/9/9/9/9/9/9/9/4K4 b GP 1',
          showHands: true,
        ),
      );

      await dragFromHand(tester, sentePawn, Sq.s9a);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s9a), isFalse);

      // Dropping other pieces onto the last rank should work though
      await dragFromHand(tester, senteGold, Sq.s9a);
      expect(_piecesPainter(tester).pieces[Sq.s9a], senteGold);
    });

    testWidgets('valid drops depend on the role', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: '4k4/9/9/9/9/9/P8/9/4K4 b GP 1',
          showHands: true,
        ),
      );

      // two unpromoted pawns on the same file
      await dragFromHand(tester, sentePawn, Sq.s9e);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s9e), isFalse);

      await dragFromHand(tester, senteGold, Sq.s9e);
      expect(_piecesPainter(tester).pieces[Sq.s9e], senteGold);
    });

    testWidgets('Cannot play illegal drop moves', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          // sente is in check, so we can't drag the gold onto a square that doesn't block the check.
          sfen: '4r3k/9/9/9/9/9/9/9/4K4 b G 1',
          showHands: true,
        ),
      );

      // This square is empty, but this move wouldn't block the check, so it should not be allowed
      await dragFromHand(tester, senteGold, Sq.s9e);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s9e), isFalse);

      // This one blocks the check
      await dragFromHand(tester, senteGold, Sq.s5e);
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteGold);
    });

    testWidgets(
      'drop hover circle renders without crashing when dragging a hand piece over a square',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const _TestApp(
            initialPlayerSide: PlayerSide.both,
            sfen: '$_initialBoard b S 1',
            showHands: true,
          ),
        );

        final gesture = await tester.startGesture(tester.getCenter(handPiece(senteSilver)));
        await gesture.moveTo(squareOffset(tester, Sq.s5e));
        await tester.pump();
        expect(
          _dragSquareTargetPainter(tester)!.positionNotifier.value! +
              const Offset(squareWidth / 2, squareHeight / 2),
          offsetMoreOrLessEquals(squareOffset(tester, Sq.s5e)),
        );

        await gesture.moveTo(squareOffset(tester, Sq.s6e));
        await tester.pump();
        expect(
          _dragSquareTargetPainter(tester)!.positionNotifier.value! +
              const Offset(squareWidth / 2, squareHeight / 2),
          offsetMoreOrLessEquals(squareOffset(tester, Sq.s6e)),
        );

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('drop hover circle disappears after hand piece is dropped', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: '$_initialBoard b S 1',
          showHands: true,
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(handPiece(senteSilver)));
      await gesture.moveTo(squareOffset(tester, Sq.s5e));
      await tester.pump();
      expect(
        _dragSquareTargetPainter(tester)!.positionNotifier.value! +
            const Offset(squareWidth / 2, squareHeight / 2),
        offsetMoreOrLessEquals(squareOffset(tester, Sq.s5e)),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      // Circle is gone after the drop.
      expect(_dragSquareTargetPainter(tester), isNull);
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteSilver);
    });

    testWidgets("sets drop premove when dragging own hand piece on opponent's turn", (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.sente,
          sfen: '$_initialBoard w R 1',
          showHands: true,
        ),
      );

      await dragFromHand(tester, senteRook, Sq.s5e);
      expect(_isPremoveHighlight(tester, Sq.s5e), isTrue);
    });

    testWidgets('does not set drop premove when enablePremoves is false', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.sente,
          sfen: '$_initialBoard w R 1',
          settings: ShogiboardSettings(enablePremoves: false),
          showHands: true,
        ),
      );

      await dragFromHand(tester, senteRook, Sq.s5e);
      expect(_isPremoveHighlight(tester, Sq.s5e), isFalse);
    });

    testWidgets('does not execute drop premove that was set on own turn', (
      WidgetTester tester,
    ) async {
      // Dragging a hand piece to a square not in validDrops while it is
      // already the player's own turn should NOT register a premove. Without a
      // sideToMove guard, a stale DropMove would sit in the controller and fire
      // automatically after the opponent responds.
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.sente,
          sfen: '$_initialBoard b R 1',
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          // 5e is deliberately absent from validDrops
          validDrops: {
            Role.rook: {Sq.s9e},
          },
          shouldPlayOpponentMove: true,
          showHands: true,
        ),
      );

      // Drag the rook to 5e while it is sente's own turn (5e not in validDrops)
      await dragFromHand(tester, senteRook, Sq.s5e);

      // Sente then makes a regular pawn move
      await makeMove(tester, Sq.s7g, Sq.s7f);

      // Wait for the opponent's auto-move and any premove execution
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(); // drain microtask for premove
      expect(_piecesPainter(tester).pieces[Sq.s7f], sentePawn);

      // Rook must NOT be at 5e: no premove should have been set
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5e), isFalse);
    });

    testWidgets('does not set drop premove for pawn dragged to the last rank', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.sente,
          sfen: '4k4/9/9/9/9/9/9/9/4K4 w P 1',
          showHands: true,
        ),
      );

      await dragFromHand(tester, sentePawn, Sq.s9a);
      expect(_isPremoveHighlight(tester, Sq.s9a), isFalse);

      await dragFromHand(tester, sentePawn, Sq.s9b);
      expect(_isPremoveHighlight(tester, Sq.s9b), isTrue);
    });
  });

  group('Promotion', () {
    testWidgets('selector is shown when pendingPromotion is set on the controller', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: _promotionSfen,
          initialPromotionMove: NormalMove(from: Sq.s6d, to: Sq.s6c),
        ),
      );

      expect(find.byType(PromotionSelector), findsOneWidget);
      // the silver on 6d is hidden by the painter while the selector is open
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6d);
    });

    testWidgets('promotes a silver', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: _promotionSfen),
      );
      await makeMove(tester, Sq.s6d, Sq.s6c);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6d);

      await tester.tapAt(squareOffset(tester, Sq.s6c));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6c], sentePromotedSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('declines the promotion of a silver', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: _promotionSfen),
      );
      await makeMove(tester, Sq.s6d, Sq.s6c);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6d);

      await tester.tapAt(squareOffset(tester, Sq.s6d));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6c], senteSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('player on top promotes', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: _gotePromotionSfen),
      );
      await makeMove(tester, Sq.s6f, Sq.s6g);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6f);

      await tester.tapAt(squareOffset(tester, Sq.s6g));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6g], gotePromotedSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6f), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('player on top declines', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: _gotePromotionSfen),
      );
      await makeMove(tester, Sq.s6f, Sq.s6g);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6f);

      await tester.tapAt(squareOffset(tester, Sq.s6h));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6g], goteSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6f), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('the choices are inside of the board when the destination is on the last row', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: '4k4/9/9/9/9/9/9/3s5/8K w - 1'),
      );
      await makeMove(tester, Sq.s6h, Sq.s6i);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6h);

      await tester.tapAt(squareOffset(tester, Sq.s6h));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6i], goteSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6h), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('promotes on flipped board (orientation gote)', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: _promotionSfen,
          orientation: Side.gote,
        ),
      );
      await makeMove(tester, Sq.s6d, Sq.s6c);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6d);

      await tester.tapAt(squareOffset(tester, Sq.s6c, orientation: Side.gote));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6c], sentePromotedSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('declines on flipped board (orientation gote)', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: _promotionSfen,
          orientation: Side.gote,
        ),
      );
      await makeMove(tester, Sq.s6d, Sq.s6c);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6d);

      await tester.tapAt(squareOffset(tester, Sq.s6b, orientation: Side.gote));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6c], senteSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('player at bottom promotes on flipped board (orientation gote)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: _gotePromotionSfen,
          orientation: Side.gote,
        ),
      );
      await makeMove(tester, Sq.s6f, Sq.s6g);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6f);

      await tester.tapAt(squareOffset(tester, Sq.s6g, orientation: Side.gote));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6g], gotePromotedSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6f), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('player at bottom declines on flipped board (orientation gote)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: _gotePromotionSfen,
          orientation: Side.gote,
        ),
      );
      await makeMove(tester, Sq.s6f, Sq.s6g);

      final piecesInSelector = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(piecesInSelector.length, 2);
      // the promoting piece is hidden by the painter
      expect(_piecesPainter(tester).promotionMoveFrom, Sq.s6f);

      await tester.tapAt(squareOffset(tester, Sq.s6f, orientation: Side.gote));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6g], goteSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6f), isFalse);
      // painter no longer hides the piece after promotion completes
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('the selector pieces face the same way as the piece on the board', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: _gotePromotionSfen),
      );
      await makeMove(tester, Sq.s6f, Sq.s6g);
      final pieces = tester.widgetList<PieceWidget>(
        find.descendant(of: find.byType(PromotionSelector), matching: find.byType(PieceWidget)),
      );
      expect(pieces.map((p) => p.piece).toSet(), {goteSilver, gotePromotedSilver});
      expect(pieces.every((p) => !p.facingUp), isTrue);
    });

    testWidgets('onMove is called exactly once with the complete move after promoting', (
      WidgetTester tester,
    ) async {
      final recorded = <(MoveOrDrop, bool?)>[];
      final position = parseSfen(Rule.shogi, _promotionSfen).getOrThrow();
      final controller = ShogiboardController(
        game: GameData(
          sfen: _promotionSfen,
          playerSide: PlayerSide.both,
          sideToMove: Side.sente,
          validMoves: validMovesOf(position),
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(
              controller: controller,
              width: boardSize,
              orientation: Side.sente,
              onMove: (move, {viaDragAndDrop}) => recorded.add((move, viaDragAndDrop)),
            ),
          ),
        ),
      );

      await makeMove(tester, Sq.s6d, Sq.s6c);
      expect(find.byType(PromotionSelector), findsOneWidget);
      // no callback fired before the user makes the choice
      expect(recorded, isEmpty);

      await tester.tapAt(squareOffset(tester, Sq.s6c));
      await tester.pump();

      expect(recorded, [
        (const NormalMove(from: Sq.s6d, to: Sq.s6c, promotion: true), false), // tap move, not drag
      ]);
      expect(find.byType(PromotionSelector), findsNothing);
    });

    testWidgets('onMove is called exactly once with the complete move after declining', (
      WidgetTester tester,
    ) async {
      final recorded = <(MoveOrDrop, bool?)>[];
      final position = parseSfen(Rule.shogi, _promotionSfen).getOrThrow();
      final controller = ShogiboardController(
        game: GameData(
          sfen: _promotionSfen,
          playerSide: PlayerSide.both,
          sideToMove: Side.sente,
          validMoves: validMovesOf(position),
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(
              controller: controller,
              width: boardSize,
              orientation: Side.sente,
              onMove: (move, {viaDragAndDrop}) => recorded.add((move, viaDragAndDrop)),
            ),
          ),
        ),
      );

      await makeMove(tester, Sq.s6d, Sq.s6c);
      expect(find.byType(PromotionSelector), findsOneWidget);
      // no callback fired before the user makes the choice
      expect(recorded, isEmpty);

      await tester.tapAt(squareOffset(tester, Sq.s6d));
      await tester.pump();

      expect(recorded, [
        (const NormalMove(from: Sq.s6d, to: Sq.s6c), false), // tap move, not drag
      ]);
      expect(find.byType(PromotionSelector), findsNothing);
    });

    testWidgets('onMove is not called when promotion is cancelled', (WidgetTester tester) async {
      final recorded = <MoveOrDrop>[];
      final position = parseSfen(Rule.shogi, _promotionSfen).getOrThrow();
      final controller = ShogiboardController(
        game: GameData(
          sfen: _promotionSfen,
          playerSide: PlayerSide.both,
          sideToMove: Side.sente,
          validMoves: validMovesOf(position),
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(
              controller: controller,
              width: boardSize,
              orientation: Side.sente,
              onMove: (move, {viaDragAndDrop}) => recorded.add(move),
            ),
          ),
        ),
      );

      await makeMove(tester, Sq.s6d, Sq.s6c);
      expect(find.byType(PromotionSelector), findsOneWidget);

      // tap outside the selector to cancel
      await tester.tapAt(squareOffset(tester, Sq.s2f));
      await tester.pump();

      expect(find.byType(PromotionSelector), findsNothing);
      expect(recorded, isEmpty);
      expect(_piecesPainter(tester).promotionMoveFrom, isNull);
    });

    testWidgets('promotion via drag calls onMove with viaDragAndDrop: true', (
      WidgetTester tester,
    ) async {
      final recorded = <(MoveOrDrop, bool?)>[];
      final position = parseSfen(Rule.shogi, _promotionSfen).getOrThrow();
      final controller = ShogiboardController(
        game: GameData(
          sfen: _promotionSfen,
          playerSide: PlayerSide.both,
          sideToMove: Side.sente,
          validMoves: validMovesOf(position),
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(
              controller: controller,
              width: boardSize,
              orientation: Side.sente,
              onMove: (move, {viaDragAndDrop}) => recorded.add((move, viaDragAndDrop)),
            ),
          ),
        ),
      );

      await tester.dragFrom(squareOffset(tester, Sq.s6d), const Offset(0, -squareHeight));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsOneWidget);
      expect(recorded, isEmpty);

      await tester.tapAt(squareOffset(tester, Sq.s6c));
      await tester.pump();

      expect(recorded, [
        // drag-and-drop flag preserved
        (const NormalMove(from: Sq.s6d, to: Sq.s6c, promotion: true), true),
      ]);
      expect(find.byType(PromotionSelector), findsNothing);
    });

    testWidgets('cancels promotion', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: _promotionSfen),
      );
      await makeMove(tester, Sq.s6d, Sq.s6c);
      expect(find.byType(PromotionSelector), findsOneWidget);

      // tap outside the promotion dialog
      await tester.tapAt(squareOffset(tester, Sq.s2f));
      await tester.pump();

      // promotion dialog is closed, move is cancelled
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6d], senteSilver);
    });

    testWidgets('forced promotion does not show the selector', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: '8k/3P5/9/9/9/9/9/9/4K4 b - 1'),
      );
      await makeMove(tester, Sq.s6b, Sq.s6a);
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6a], senteTokin);
    });

    testWidgets('no selector for pieces that do not promote or outside of the zone', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(initialPlayerSide: PlayerSide.both, sfen: '8k/9/9/3G5/3S5/9/9/9/4K4 b - 1'),
      );
      await makeMove(tester, Sq.s6d, Sq.s6c);
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_piecesPainter(tester).pieces[Sq.s6c], senteGold);
    });

    testWidgets('all moves promote in kyotoshogi', (WidgetTester tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: initialSfen(Rule.kyotoshogi),
          rule: Rule.kyotoshogi,
        ),
      );
      final from = Square.parse('5e')!;
      final to = Square.parse('5d')!;
      final piece = _piecesPainter(tester).pieces[from]!;
      await makeMove(tester, from, to);
      expect(find.byType(PromotionSelector), findsNothing);
      expect(
        _piecesPainter(tester).pieces[to],
        Piece(side: Side.sente, role: promote(Rule.kyotoshogi, piece.role)!),
      );
    });

    testWidgets('promotion works by drag when there are hands', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          initialPlayerSide: PlayerSide.both,
          sfen: '4k4/9/9/3S5/9/9/9/9/4K4 b P 1',
          showHands: true,
        ),
      );

      // Drag the silver into the promotion zone
      await tester.dragFrom(squareOffset(tester, Sq.s6d), const Offset(0, -squareHeight));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsOneWidget);

      await tester.tapAt(squareOffset(tester, Sq.s6c));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);

      expect(_piecesPainter(tester).pieces[Sq.s6c], sentePromotedSilver);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
    });
  });

  group('premoves', () {
    testWidgets('select and deselect with empty square', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);

      await tester.tapAt(squareOffset(tester, Sq.s1e));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isFalse);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
    });

    testWidgets('select and deselect with opponent piece', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);

      await tester.tapAt(squareOffset(tester, Sq.s8b));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isFalse);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
    });

    testWidgets('select and deselect with same piece', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isFalse);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
    });

    testWidgets('dragging an unselected piece to the same square should keep the piece selected', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      final f1 = squareOffset(tester, Sq.s8h);
      await tester.dragFrom(f1, const Offset(0, -(squareHeight / 3)));
      await tester.pumpAndSettle();

      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);
    });

    testWidgets('dragging off target unselects', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);

      await tester.dragFrom(
        squareOffset(tester, Sq.s8h),
        squareOffset(tester, Sq.s8h) + const Offset(0, -squareHeight * 3),
      );
      await tester.pumpAndSettle();

      expect(_isSelectedHighlight(tester, Sq.s8h), isFalse);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
    });

    testWidgets('dragging off board unselects', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8h));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8h), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 10);

      await tester.dragFrom(
        squareOffset(tester, Sq.s8h),
        squareOffset(tester, Sq.s8h) + const Offset(0, -boardSize),
      );
      await tester.pumpAndSettle();

      expect(_isSelectedHighlight(tester, Sq.s8h), isFalse);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 0);
    });

    testWidgets('set/unset by tapping empty square or opponent piece', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      // set premove
      await makeMove(tester, Sq.s7f, Sq.s7e);
      expect(_isPremoveHighlight(tester, Sq.s7f), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s7e), isTrue);

      // unset by tapping empty square
      await tester.tapAt(squareOffset(tester, Sq.s5e));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s7f), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s7e), isFalse);

      // unset by tapping opponent's piece
      await makeMove(tester, Sq.s2h, Sq.s2d);
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s2d), isTrue);
      await tester.tapAt(squareOffset(tester, Sq.s3a));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2d), isFalse);
    });

    testWidgets('unset by dragging off board', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      // set premove
      await makeMove(tester, Sq.s7f, Sq.s7e);
      expect(_isPremoveHighlight(tester, Sq.s7f), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s7e), isTrue);

      // unset by dragging off board
      await tester.dragFrom(
        squareOffset(tester, Sq.s7f),
        squareOffset(tester, Sq.s7f) + const Offset(0, -boardSize),
      );
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s7f), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s7e), isFalse);
    });

    testWidgets('unset by dragging to an empty square', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      // set premove
      await makeMove(tester, Sq.s7f, Sq.s7e);
      expect(_isPremoveHighlight(tester, Sq.s7f), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s7e), isTrue);

      // unset by dragging to an empty square
      await tester.dragFrom(squareOffset(tester, Sq.s7f), const Offset(squareWidth * 2, 0));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s7f), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s7e), isFalse);
    });

    testWidgets('unset by tapping same origin square again', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      // set premove
      await makeMove(tester, Sq.s7f, Sq.s7e);
      expect(_isPremoveHighlight(tester, Sq.s7f), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s7e), isTrue);

      // unset by tapping same origin square again
      await tester.tapAt(squareOffset(tester, Sq.s7f));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s7f), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s7e), isFalse);
    });

    testWidgets('set and change by tap', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await makeMove(tester, Sq.s2h, Sq.s2d);
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s2d), isTrue);
      await tester.tapAt(squareOffset(tester, Sq.s6g));
      await tester.pump();
      // premove is canceled, 6g is selected
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2d), isFalse);
      expect(_isSelectedHighlight(tester, Sq.s6g), isTrue);
      expect(_moveDestHighlightCount(tester) + _premoveDestHighlightCount(tester), 1);
      await tester.tapAt(squareOffset(tester, Sq.s6f));
      await tester.pump();
      // premove is changed
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2d), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s6g), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s6f), isTrue);
    });

    testWidgets('set and change by drag', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await makeMove(tester, Sq.s2h, Sq.s2d);
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s2d), isTrue);
      await tester.dragFrom(squareOffset(tester, Sq.s6g), const Offset(0, -squareHeight));
      await tester.pump();
      // premove is changed
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2d), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s6g), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s6f), isTrue);
    });

    testWidgets('drag to set', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.dragFrom(squareOffset(tester, Sq.s7f), const Offset(0, -squareHeight));
      await tester.pumpAndSettle();
      expect(_isPremoveHighlight(tester, Sq.s7f), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s7e), isTrue);
      expect(_isSelectedHighlight(tester, Sq.s7f), isFalse);
    });

    testWidgets('tapping another piece from same side unsets and selects it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await makeMove(tester, Sq.s2h, Sq.s2g);
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s2g), isTrue);

      await tester.tapAt(squareOffset(tester, Sq.s5i));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2g), isFalse);
      expect(_isSelectedHighlight(tester, Sq.s5i), isTrue);
    });

    testWidgets('holding another piece from same side keeps premove until release', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await makeMove(tester, Sq.s2h, Sq.s2g);
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);

      final gesture = await tester.startGesture(squareOffset(tester, Sq.s5i));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s2g), isTrue);

      await gesture.moveBy(const Offset(0, -squareHeight));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s2h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s2g), isTrue);

      // dropped back on its origin square: no new premove, so it is canceled
      await gesture.moveBy(const Offset(0, squareHeight));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2g), isFalse);
    });

    testWidgets('dragging another piece unsets premove unless it sets a new one', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await makeMove(tester, Sq.s2h, Sq.s2g);
      await tester.dragFrom(squareOffset(tester, Sq.s8i), const Offset(0, -squareHeight));
      await tester.pumpAndSettle();
      expect(_isPremoveHighlight(tester, Sq.s2h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s2g), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s8i), isFalse);

      await tester.dragFrom(squareOffset(tester, Sq.s6g), const Offset(0, -squareHeight));
      await tester.pumpAndSettle();
      expect(_isPremoveHighlight(tester, Sq.s6g), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s6f), isTrue);
    });

    testWidgets('select another piece from same side when selected piece cannot premove there', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          initialPlayerSide: PlayerSide.sente,
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s8i));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8i), isTrue);

      await tester.tapAt(squareOffset(tester, Sq.s1g));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s8i), isFalse);
      expect(_isSelectedHighlight(tester, Sq.s1g), isTrue);
    });

    testWidgets('play premove', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          shouldPlayOpponentMove: true,
        ),
      );

      await makeMove(tester, Sq.s7g, Sq.s7f);

      await makeMove(tester, Sq.s8h, Sq.s5e);
      expect(_isPremoveHighlight(tester, Sq.s8h), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s5e), isTrue);

      // wait for opponent move to be played
      await tester.pump(const Duration(milliseconds: 200));

      // opponent move is played
      expect(_piecesPainter(tester).pieces[_opponentMove.to], _opponentPiece);

      // wait for the premove to be played
      await tester.pump();

      expect(_isPremoveHighlight(tester, Sq.s8h), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s5e), isFalse);

      // premove has been played
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s8h), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteBishop);
    });

    testWidgets('play drop premove', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          sfen: '$_initialBoard b R 1',
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          shouldPlayOpponentMove: true,
          showHands: true,
        ),
      );

      await makeMove(tester, Sq.s7g, Sq.s7f);

      final handRook = tester.getCenter(handPiece(senteRook));
      await tester.dragFrom(handRook, squareOffset(tester, Sq.s5e) - handRook);
      await tester.pump(); // Wait for piece to drop and board to redraw
      expect(_isPremoveHighlight(tester, Sq.s5e), isTrue);

      // wait for opponent move to be played
      await tester.pump(const Duration(milliseconds: 200));

      // opponent move is played
      expect(_piecesPainter(tester).pieces[_opponentMove.to], _opponentPiece);

      // wait for the premove to be played
      await tester.pump();

      expect(_isPremoveHighlight(tester, Sq.s5e), isFalse);

      // premove has been played
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteRook);
    });

    testWidgets('a premove that can promote asks for it, and promotes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          sfen: _promotionSfen,
          shouldPlayOpponentMove: true,
        ),
      );

      await makeMove(tester, Sq.s5i, Sq.s5h);
      await makeMove(tester, Sq.s6d, Sq.s6c);

      // the choice is made when the premove is set
      expect(find.byType(PromotionSelector), findsOneWidget);
      await tester.tapAt(squareOffset(tester, Sq.s6c));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_isPremoveHighlight(tester, Sq.s6d), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s6c), isTrue);

      // wait for opponent move to be played, then the premove
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(find.byType(PromotionSelector), findsNothing);
      expect(_isPremoveHighlight(tester, Sq.s6d), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s6c), isFalse);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s6c], sentePromotedSilver);
    });

    testWidgets('a premove that can promote asks for it, and does not promote', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          sfen: _promotionSfen,
          shouldPlayOpponentMove: true,
        ),
      );

      await makeMove(tester, Sq.s5i, Sq.s5h);
      await makeMove(tester, Sq.s6d, Sq.s6c);

      // the choice is made when the premove is set
      expect(find.byType(PromotionSelector), findsOneWidget);
      await tester.tapAt(squareOffset(tester, Sq.s6d));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_isPremoveHighlight(tester, Sq.s6d), isTrue);
      expect(_isPremoveHighlight(tester, Sq.s6c), isTrue);

      // wait for opponent move to be played, then the premove
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(find.byType(PromotionSelector), findsNothing);
      expect(_isPremoveHighlight(tester, Sq.s6d), isFalse);
      expect(_isPremoveHighlight(tester, Sq.s6c), isFalse);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s6d), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s6c], senteSilver);
    });

    testWidgets('a forced promotion premove does not ask', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          sfen: '8k/3P5/9/9/9/9/9/9/4K4 b - 1',
          shouldPlayOpponentMove: true,
        ),
      );

      await makeMove(tester, Sq.s5i, Sq.s5h);
      await makeMove(tester, Sq.s6b, Sq.s6a);

      expect(find.byType(PromotionSelector), findsNothing);
      expect(_isPremoveHighlight(tester, Sq.s6a), isTrue);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(_piecesPainter(tester).pieces[Sq.s6a], senteTokin);
    });

    testWidgets('cancel a premove promotion', (WidgetTester tester) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          sfen: _promotionSfen,
          shouldPlayOpponentMove: true,
        ),
      );

      await makeMove(tester, Sq.s5i, Sq.s5h);
      await makeMove(tester, Sq.s6d, Sq.s6c);

      // the choice is made when the premove is set
      expect(find.byType(PromotionSelector), findsOneWidget);

      // cancel promotion dialog
      await tester.tapAt(squareOffset(tester, Sq.s2f));
      await tester.pump();

      // promotion dialog is closed, no premove was set
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_isPremoveHighlight(tester, Sq.s6d), isFalse);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(_piecesPainter(tester).pieces[Sq.s6d], senteSilver);
    });

    testWidgets('the choice can still be made after the opponent has moved', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const _TestApp(
          settings: ShogiboardSettings(animationDuration: Duration.zero),
          initialPlayerSide: PlayerSide.sente,
          sfen: _promotionSfen,
          shouldPlayOpponentMove: true,
        ),
      );

      await makeMove(tester, Sq.s5i, Sq.s5h);
      await makeMove(tester, Sq.s6d, Sq.s6c);

      // the choice is made when the premove is set
      expect(find.byType(PromotionSelector), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsOneWidget);
      expect(_piecesPainter(tester).pieces[Sq.s6d], senteSilver);

      // it is a move now, not a premove
      await tester.tapAt(squareOffset(tester, Sq.s6c));
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s6c), isFalse);
      expect(_piecesPainter(tester).pieces[Sq.s6c], sentePromotedSilver);

      // wait for other opponent move to be played
      await tester.pump(const Duration(milliseconds: 200));
    });
  });

  group('variants', () {
    testWidgets('the board has the size and the pieces of the variant', (tester) async {
      for (final (rule, pieces, height) in [
        (Rule.minishogi, 12, 216.0),
        (Rule.chushogi, 92, 216.0),
        (Rule.dobutsu, 8, 288.0),
      ]) {
        await tester.pumpWidget(
          _TestApp(
            key: ValueKey(rule),
            initialPlayerSide: PlayerSide.both,
            rule: rule,
            sfen: initialSfen(rule),
          ),
        );
        expect(_piecesPainter(tester).pieces.length, pieces, reason: rule.name);
        final size = tester.getSize(find.byType(Shogiboard));
        expect(size.width, closeTo(boardSize, 0.001), reason: rule.name);
        expect(size.height, closeTo(height, 0.001), reason: rule.name);
      }
    });

    testWidgets('can play on another board size', (tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          rule: Rule.dobutsu,
          sfen: initialSfen(Rule.dobutsu),
        ),
      );
      final from = Square.parse('2c')!;
      final to = Square.parse('2b')!;
      expect(_piecesPainter(tester).pieces[from], sentePawn);
      await makeMove(tester, from, to);
      expect(_piecesPainter(tester).pieces[to], sentePawn);
      expect(_piecesPainter(tester).pieces.containsKey(from), isFalse);
    });

    testWidgets('changing the variant resizes the board without animation', (tester) async {
      GameData gameOf(Rule rule) => GameData(
        rule: rule,
        sfen: initialSfen(rule),
        playerSide: PlayerSide.sente,
        sideToMove: Side.gote,
        validMoves: const {},
      );
      final controller = ShogiboardController(game: gameOf(Rule.shogi));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: Shogiboard(controller: controller, width: boardSize, orientation: Side.sente),
          ),
        ),
      );
      controller.premove = const NormalMove(from: Sq.s7g, to: Sq.s7f);
      await tester.pump();
      expect(_isPremoveHighlight(tester, Sq.s7f), isTrue);

      controller.updatePosition(gameOf(Rule.dobutsu));
      await tester.pump();
      expect(tester.getSize(find.byType(Shogiboard)).height, closeTo(288.0, 0.001));
      expect(_piecesPainter(tester).pieces.length, 8);
      expect(_translatingPiecesPainter(tester)?.translatingPieces ?? const {}, isEmpty);
      expect(controller.premove, isNull);
    });

    testWidgets('several squares can be in check', (tester) async {
      final controller = ShogiboardController(
        game: const GameData(
          rule: Rule.chushogi,
          sfen: '',
          playerSide: PlayerSide.none,
          sideToMove: Side.sente,
          validMoves: {},
          checks: {Sq.s5i, Sq.s1a},
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Shogiboard(controller: controller, width: boardSize, orientation: Side.sente),
        ),
      );
      expect(_isCheckSquareHighlight(tester, Sq.s5i), isTrue);
      expect(_isCheckSquareHighlight(tester, Sq.s1a), isTrue);
    });
  });

  group('Drawing shapes', () {
    testWidgets('preconfigure board to draw a circle', (WidgetTester tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {const Circle(orig: Sq.s5e, color: Color(0xFF0000FF))},
        ),
      );

      expect(find.byType(BoardShapeWidget), paints..path(color: const Color(0xFF0000FF)));
    });

    testWidgets('preconfigure board to draw an arrow', (WidgetTester tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {const Arrow(orig: Sq.s5g, dest: Sq.s5e, color: Color(0xFF0000FF))},
        ),
      );

      expect(
        find.byType(BoardShapeWidget),
        paints
          ..line(color: const Color(0xFF0000FF))
          ..path(color: const Color(0xFF0000FF)),
      );
    });

    testWidgets('preconfigure board to draw a piece shape', (WidgetTester tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {
            const PieceShape(orig: Sq.s5e, piece: sentePawn, pieceAssets: kDefaultPieceAssets),
          },
        ),
      );

      expect(find.byType(BoardShapeWidget), findsOneWidget);

      final shapeSize = tester.getSize(find.byType(BoardShapeWidget));
      expect(shapeSize.width, closeTo(squareWidth, 0.001));
      expect(shapeSize.height, closeTo(squareHeight, 0.001));
    });

    testWidgets('preconfigure board to draw a custom shape', (WidgetTester tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {
            const CustomShape(
              orig: Sq.s5e,
              scale: 0.5,
              child: Icon(IconData(0x2605, fontFamily: 'MaterialIcons')),
            ),
          },
        ),
      );

      expect(find.byType(Icon), findsOneWidget);

      // The child is laid out in a box of `scale` times the square size, centered on the square.
      final iconSize = tester.getSize(find.byType(Icon));
      expect(iconSize.width, squareWidth * 0.5);
      expect(iconSize.height, squareHeight * 0.5);
      expect(tester.getCenter(find.byType(Icon)), squareOffset(tester, Sq.s5e));
    });

    testWidgets('a custom shape does not intercept board gestures', (WidgetTester tester) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {
            const CustomShape(
              orig: Sq.s5g,
              child: Icon(IconData(0x2605, fontFamily: 'MaterialIcons')),
            ),
          },
        ),
      );

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
    });

    testWidgets('cannot draw if not enabled', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      await TestAsyncUtils.guard<void>(() async {
        // keep pressing an empty square to enable drawing shapes
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

        // drawing a circle with another tap
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();

        await pressGesture.up();
      });

      expect(find.byType(BoardShapeWidget), findsNothing);
    });

    testWidgets('draw a circle by hand', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      await TestAsyncUtils.guard<void>(() async {
        // keep pressing an empty square to enable drawing shapes
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

        // drawing a circle with another tap
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();

        await pressGesture.up();
      });

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      expect(find.byType(BoardShapeWidget), paints..path(color: const Color(0xFF0000FF)));
    });

    testWidgets('draw an arrow by hand', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      // keep pressing an empty square to enable drawing shapes
      final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

      await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -(squareHeight * 2)));

      await pressGesture.up();

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      expect(
        find.byType(BoardShapeWidget),
        paints
          ..line(color: const Color(0xFF0000FF))
          ..path(color: const Color(0xFF0000FF)),
      );
    });

    testWidgets('can draw shapes on an non-interactive board', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.none));

      // keep pressing an empty square to enable drawing shapes
      final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

      await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -(squareHeight * 2)));

      await pressGesture.up();

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      expect(
        find.byType(BoardShapeWidget),
        paints
          ..line(color: const Color(0xFF0000FF))
          ..path(color: const Color(0xFF0000FF)),
      );
    });

    testWidgets('double tap to clear shapes', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      await TestAsyncUtils.guard<void>(() async {
        // keep pressing an empty square to enable drawing shapes
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

        // drawing a circle with another tap
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();

        await pressGesture.up();
      });

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      // keep pressing an empty square to enable drawing shapes
      final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

      await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -(squareHeight * 2)));

      await pressGesture.up();

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      expect(find.byType(BoardShapeWidget), findsNWidgets(2));

      await tester.tapAt(squareOffset(tester, Sq.s9e));
      await tester.tapAt(squareOffset(tester, Sq.s9e));
      await tester.pump();

      expect(find.byType(BoardShapeWidget), findsNothing);
    });

    testWidgets('selecting one piece should clear user drawn shapes', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      await TestAsyncUtils.guard<void>(() async {
        // keep pressing an empty square to enable drawing shapes
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));

        // drawing a circle with another tap
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();

        await pressGesture.up();
      });

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      expect(find.byType(BoardShapeWidget), findsOneWidget);

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      expect(find.byType(BoardShapeWidget), findsNothing);
    });

    testWidgets('drawing the same circle twice removes it', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      Future<void> drawCircle() async {
        await TestAsyncUtils.guard<void>(() async {
          final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));
          final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
          await tapGesture.up();
          await pressGesture.up();
        });
        await tester.pump(const Duration(milliseconds: 210));
      }

      await drawCircle();
      expect(find.byType(BoardShapeWidget), findsOneWidget);

      await drawCircle();
      expect(find.byType(BoardShapeWidget), findsNothing);
    });

    testWidgets('drawing the same arrow twice removes it', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      Future<void> drawArrow() async {
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));
        await tester.dragFrom(squareOffset(tester, Sq.s5g), const Offset(0, -(squareHeight * 2)));
        await pressGesture.up();
        await tester.pump(const Duration(milliseconds: 210));
      }

      await drawArrow();
      expect(find.byType(BoardShapeWidget), findsOneWidget);

      await drawArrow();
      expect(find.byType(BoardShapeWidget), findsNothing);
    });

    testWidgets('drawing a different shape on the same square adds to the set', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      // draw a circle on 5e
      await TestAsyncUtils.guard<void>(() async {
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();
        await pressGesture.up();
      });
      await tester.pump(const Duration(milliseconds: 210));

      // draw an arrow from 5e to 5c — different shape, same origin square
      final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));
      await tester.dragFrom(squareOffset(tester, Sq.s5e), const Offset(0, -(squareHeight * 2)));
      await pressGesture.up();
      await tester.pump(const Duration(milliseconds: 210));

      expect(find.byType(BoardShapeWidget), findsNWidgets(2));
    });

    testWidgets('external shapes are displayed alongside drawn shapes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {const Arrow(orig: Sq.s6i, dest: Sq.s6f, color: Color(0xFFFF0000))},
        ),
      );

      // external shape is visible
      expect(find.byType(BoardShapeWidget), findsOneWidget);

      await TestAsyncUtils.guard<void>(() async {
        // draw a circle by hand
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();
        await pressGesture.up();
      });

      // wait for the double tap delay to expire
      await tester.pump(const Duration(milliseconds: 210));

      // both external and drawn shapes are visible
      expect(find.byType(BoardShapeWidget), findsNWidgets(2));
    });

    testWidgets('clearing drawn shapes does not affect external shapes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _TestApp(
          initialPlayerSide: PlayerSide.both,
          initialShapes: {const Circle(orig: Sq.s6f, color: Color(0xFFFF0000))},
        ),
      );

      await TestAsyncUtils.guard<void>(() async {
        // draw a circle by hand
        final pressGesture = await tester.startGesture(squareOffset(tester, Sq.s9e));
        final tapGesture = await tester.startGesture(squareOffset(tester, Sq.s5e));
        await tapGesture.up();
        await pressGesture.up();
      });

      await tester.pump(const Duration(milliseconds: 210));

      expect(find.byType(BoardShapeWidget), findsNWidgets(2));

      // double tap to clear drawn shapes
      await tester.tapAt(squareOffset(tester, Sq.s9e));
      await tester.tapAt(squareOffset(tester, Sq.s9e));
      await tester.pump();

      // only the external shape remains
      expect(find.byType(BoardShapeWidget), findsOneWidget);
    });
  });

  group('piece orientation behavior', () {
    void checkUpsideDownPieces(
      WidgetTester tester, {
      required bool expectSenteUpsideDown,
      required bool expectGoteUpsideDown,
    }) {
      final painter = _piecesPainter(tester);
      for (final entry in painter.pieces.entries) {
        final isUpsideDown =
            !painter.pieceOrientationBehavior.isFacingUp(
              entry.value.side,
              orientation: painter.geometry.orientation,
              sideToMove: painter.sideToMove,
            );
        if (entry.value.side == Side.sente) {
          expect(isUpsideDown, expectSenteUpsideDown, reason: 'sente is upside down');
        } else {
          expect(isUpsideDown, expectGoteUpsideDown, reason: 'gote is upside down');
        }
      }
    }

    testWidgets('facing user', (WidgetTester tester) async {
      for (final orientation in Side.values) {
        await tester.pumpWidget(
          _TestApp(
            key: ValueKey(orientation),
            settings: const ShogiboardSettings(
              animationDuration: Duration.zero,
              pieceOrientationBehavior: PieceOrientationBehavior.facingUser,
            ),
            initialPlayerSide: PlayerSide.both,
            orientation: orientation,
          ),
        );

        checkUpsideDownPieces(tester, expectSenteUpsideDown: false, expectGoteUpsideDown: false);

        await makeMove(tester, Sq.s5g, Sq.s5f);

        checkUpsideDownPieces(tester, expectSenteUpsideDown: false, expectGoteUpsideDown: false);
      }
    });

    testWidgets('opponent upside down', (WidgetTester tester) async {
      for (final orientation in Side.values) {
        await tester.pumpWidget(
          _TestApp(
            key: ValueKey(orientation),
            initialPlayerSide: PlayerSide.both,
            orientation: orientation,
            settings: const ShogiboardSettings(animationDuration: Duration.zero),
          ),
        );

        checkUpsideDownPieces(
          tester,
          expectSenteUpsideDown: orientation != Side.sente,
          expectGoteUpsideDown: orientation == Side.sente,
        );

        await makeMove(tester, Sq.s5g, Sq.s5f);

        checkUpsideDownPieces(
          tester,
          expectSenteUpsideDown: orientation != Side.sente,
          expectGoteUpsideDown: orientation == Side.sente,
        );
      }
    });

    testWidgets('side to play', (WidgetTester tester) async {
      for (final orientation in Side.values) {
        await tester.pumpWidget(
          _TestApp(
            key: ValueKey(orientation),
            initialPlayerSide: PlayerSide.both,
            orientation: orientation,
            settings: const ShogiboardSettings(
              animationDuration: Duration.zero,
              pieceOrientationBehavior: PieceOrientationBehavior.sideToPlay,
            ),
          ),
        );

        checkUpsideDownPieces(
          tester,
          expectSenteUpsideDown: orientation != Side.sente,
          expectGoteUpsideDown: orientation != Side.sente,
        );

        await makeMove(tester, Sq.s5g, Sq.s5f);

        checkUpsideDownPieces(
          tester,
          expectSenteUpsideDown: orientation == Side.sente,
          expectGoteUpsideDown: orientation == Side.sente,
        );
      }
    });
  });

  group('ShogiboardController tree reattachment', () {
    late ShogiboardController controller;

    setUp(() {
      controller = nonInteractiveController(kInitialSfen);
    });

    tearDown(() {
      controller.dispose();
    });

    // Regression: toggling a widget above the board in a Column shifts the
    // Shogiboard from index 0 to index 1. Flutter deactivates the old
    // _BoardState and creates a new one before disposing the old one, which
    // previously triggered the "ShogiboardController is already attached"
    // assertion in attachTo().
    testWidgets('does not crash when a sibling is inserted before the board in a Column', (
      WidgetTester tester,
    ) async {
      bool showExtra = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              // NoSplash avoids loading ink_sparkle.frag shader in tests;
              // Flutter 3.44 changed the shader format and it fails in the test environment.
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  if (showExtra) const SizedBox(height: 10),
                  Shogiboard(controller: controller, width: boardSize, orientation: Side.sente),
                  ElevatedButton(
                    onPressed: () => setState(() => showExtra = !showExtra),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      expect(find.byType(Shogiboard), findsOneWidget);
      expect(_piecesPainter(tester).pieces.length, 40);

      await tester.tap(find.text('toggle'));
      await tester.pump();

      expect(find.byType(Shogiboard), findsOneWidget);
      expect(_piecesPainter(tester).pieces.length, 40);
    });

    testWidgets('controller remains functional after the board shifts position in a Column', (
      WidgetTester tester,
    ) async {
      bool showExtra = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  if (showExtra) const SizedBox(height: 10),
                  Shogiboard(controller: controller, width: boardSize, orientation: Side.sente),
                  ElevatedButton(
                    onPressed: () => setState(() => showExtra = !showExtra),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Shift the board to a new position in the tree.
      await tester.tap(find.text('toggle'));
      await tester.pump();

      // Controller should still drive the board correctly.
      controller.updatePosition(
        const GameData(
          sfen: 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2',
          playerSide: PlayerSide.none,
          sideToMove: Side.gote,
          validMoves: {},
        ),
        animate: false,
        resetPremove: true,
      );
      await tester.pump();

      expect(_piecesPainter(tester).pieces.containsKey(Sq.s7f), isTrue);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s7g), isFalse);
    });

    // Regression: after a tree shift, the old _BoardState.dispose() called
    // detach() on the controller, nulling the animations that the new state had
    // just set up in its initState(). Any subsequent rebuild (e.g. from setState
    // triggered by piece selection) then crashed with "not attached".
    testWidgets('board is still interactive after tree shift (setState-triggered rebuild)', (
      WidgetTester tester,
    ) async {
      bool showExtra = false;
      final position = parseSfen(Rule.shogi, kInitialSfen).getOrThrow();
      final interactiveController = ShogiboardController(
        game: GameData(
          sfen: kInitialSfen,
          playerSide: PlayerSide.both,
          sideToMove: Side.sente,
          validMoves: validMovesOf(position),
        ),
      );
      addTearDown(interactiveController.dispose);

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  if (showExtra) const SizedBox(height: 10),
                  Shogiboard(
                    controller: interactiveController,
                    width: boardSize,
                    orientation: Side.sente,
                    onMove: (_, {viaDragAndDrop}) {},
                  ),
                  ElevatedButton(
                    onPressed: () => setState(() => showExtra = !showExtra),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Shift the board (inserts a sibling before it).
      await tester.tap(find.text('toggle'));
      await tester.pump();
      // At this point the old _BoardState has been disposed. Without the fix,
      // dispose() would have nulled the controller's animations.

      // Tapping a piece triggers setState inside _BoardState, which rebuilds
      // the board and accesses _controller.fadeAnimation — crashing without fix.
      await tester.tapAt(squareOffset(tester, Sq.s7g));
      await tester.pump();

      expect(_isSelectedHighlight(tester, Sq.s7g), isTrue);
    });

    // Regression: same bug but in the reverse direction — removing the sibling
    // shifts the board from index 1 back to index 0, going through the same
    // deactivate → new initState → old dispose sequence.
    testWidgets('board is still interactive after reverse tree shift (sibling removal)', (
      WidgetTester tester,
    ) async {
      bool showExtra = true;
      final position = parseSfen(Rule.shogi, kInitialSfen).getOrThrow();
      final interactiveController = ShogiboardController(
        game: GameData(
          sfen: kInitialSfen,
          playerSide: PlayerSide.both,
          sideToMove: Side.sente,
          validMoves: validMovesOf(position),
        ),
      );
      addTearDown(interactiveController.dispose);

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  if (showExtra) const SizedBox(height: 10),
                  Shogiboard(
                    controller: interactiveController,
                    width: boardSize,
                    orientation: Side.sente,
                    onMove: (_, {viaDragAndDrop}) {},
                  ),
                  ElevatedButton(
                    onPressed: () => setState(() => showExtra = !showExtra),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Remove the sibling to shift board back to index 0.
      await tester.tap(find.text('toggle'));
      await tester.pump();

      await tester.tapAt(squareOffset(tester, Sq.s7g));
      await tester.pump();

      expect(_isSelectedHighlight(tester, Sq.s7g), isTrue);
    });

    testWidgets('board survives repeated back-and-forth tree shifts', (WidgetTester tester) async {
      bool showExtra = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  if (showExtra) const SizedBox(height: 10),
                  Shogiboard(controller: controller, width: boardSize, orientation: Side.sente),
                  ElevatedButton(
                    onPressed: () => setState(() => showExtra = !showExtra),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Toggle three times. Each toggle shifts the board in the Column and
      // goes through the full deactivate → new initState → old dispose cycle.
      // updatePosition(animate: false) forces a rebuild after each shift so
      // that any broken animation state is exercised immediately.
      const altSfen = 'lnsgkgsnl/1r5b1/ppppppppp/9/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL w - 2';
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('toggle'));
        await tester.pump();
        final sfen = i.isEven ? altSfen : kInitialSfen;
        controller.updatePosition(
          GameData(
            sfen: sfen,
            playerSide: PlayerSide.none,
            sideToMove: turnOf(sfen),
            validMoves: const {},
          ),
          animate: false,
          resetPremove: true,
        );
        await tester.pump();
      }

      expect(find.byType(Shogiboard), findsOneWidget);
      expect(_piecesPainter(tester).pieces.length, 40);
    });

    // Regression (lichess-org/mobile#3272): a tree shift detaches and re-attaches
    // the controller, creating a fresh AnimationController at value 0.0. If an
    // animated move had left the fading/translating notifiers populated, that
    // fresh controller would repaint the captured piece at full opacity and the
    // moved piece at its origin — overlapping ghosts on the board. On device this
    // is hit by reparenting during an Android predictive-back gesture after
    // navigating a move. The controller now commits a finished animation to the
    // static position as soon as it completes, so by the time the board settles
    // there are no stale animation pieces left to resurrect.
    testWidgets('tree shift after an animated capture leaves no stale animation pieces', (
      WidgetTester tester,
    ) async {
      // Sente knight on 6g, gote pawn on 5e (plus kings).
      final captureController = nonInteractiveController('4k4/9/9/9/4p4/9/3N5/9/4K4 b - 1');
      addTearDown(captureController.dispose);

      // The board carries a GlobalKey and lives in one of two branches. Flipping
      // `moved` relocates it to the other branch, which forces Flutter to
      // reparent the element (deactivate then activate) — the same lifecycle the
      // Android predictive-back gesture triggers, and which detaches then
      // re-attaches the controller.
      final boardKey = GlobalKey();
      bool moved = false;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            final board = Shogiboard(
              key: boardKey,
              controller: captureController,
              width: boardSize,
              orientation: Side.sente,
            );
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  Expanded(child: moved ? const SizedBox.shrink() : board),
                  Expanded(child: moved ? board : const SizedBox.shrink()),
                  ElevatedButton(
                    onPressed: () => setState(() => moved = !moved),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Animate Nx5e: the knight translates 6g -> 5e and the captured pawn fades
      // out on 5e.
      captureController.updatePosition(
        const GameData(
          sfen: '4k4/9/9/9/4N4/9/9/9/4K4 w P 2',
          playerSide: PlayerSide.none,
          sideToMove: Side.gote,
          validMoves: {},
        ),
      );
      await tester.pumpAndSettle();

      // Precondition: the animation has finished and been committed to the static
      // position, so no animation pieces linger.
      expect(_translatingPiecesPainter(tester)?.translatingPieces ?? const {}, isEmpty);
      expect(_fadingPiecesPainter(tester)?.fadingPieces ?? const {}, isEmpty);

      // Reparent the board: detaches and re-attaches the controller.
      await tester.tap(find.text('toggle'));
      await tester.pump();

      // The freshly attached controller is at value 0.0; with nothing committed
      // to animate, no ghosts are painted over the static position.
      expect(_translatingPiecesPainter(tester)?.translatingPieces ?? const {}, isEmpty);
      expect(_fadingPiecesPainter(tester)?.fadingPieces ?? const {}, isEmpty);

      // The static position is intact: knight on 5e, pawn gone.
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteKnight);
      expect(_piecesPainter(tester).pieces.containsKey(Sq.s5e), isTrue);
      expect(_piecesPainter(tester).pieces.values.where((p) => p == gotePawn), isEmpty);
    });

    // Regression (lichess-org/mobile#3272 follow-up): clearing the translating
    // notifier on detach (above) is not enough — the static PiecesPainter skips
    // squares listed in that notifier, so an animated piece is drawn only by the
    // TranslatingPiecesPainter while the move is in flight or resting. The static
    // painter must repaint when the notifier is cleared, otherwise it keeps a
    // stale frame in which the destination square was left blank and the animated
    // piece visibly disappears on the canvas. This asserts the actual rendered
    // pixels, which the notifier-only check above cannot catch.
    testWidgets('animated piece stays painted after a tree shift clears the animation', (
      WidgetTester tester,
    ) async {
      // Render real (solid blue) piece images so we can read painted pixels.
      final pieceAssets = const ShogiboardSettings().pieceAssets;
      for (final asset in pieceAssets.values.toSet()) {
        ShogigroundImages.instance.add(asset, await createSolidImage());
      }
      addTearDown(() {
        for (final asset in pieceAssets.values.toSet()) {
          ShogigroundImages.instance.evict(asset);
        }
      });

      final captureController = nonInteractiveController('4k4/9/9/9/4p4/9/3N5/9/4K4 b - 1');
      addTearDown(captureController.dispose);

      final boundaryKey = GlobalKey();
      final boardKey = GlobalKey();
      bool moved = false;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            final board = RepaintBoundary(
              key: boundaryKey,
              child: Shogiboard(
                key: boardKey,
                controller: captureController,
                width: boardSize,
                orientation: Side.sente,
              ),
            );
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  Expanded(child: moved ? const SizedBox.shrink() : board),
                  Expanded(child: moved ? board : const SizedBox.shrink()),
                  ElevatedButton(
                    onPressed: () => setState(() => moved = !moved),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Animate Nx5e: the knight translates 6g -> 5e (skipped by the static
      // painter) and the captured pawn fades out on 5e.
      captureController.updatePosition(
        const GameData(
          sfen: '4k4/9/9/9/4N4/9/9/9/4K4 w P 2',
          playerSide: PlayerSide.none,
          sideToMove: Side.gote,
          validMoves: {},
        ),
      );
      await tester.pumpAndSettle();

      // Reparent the board: deactivate() -> detach() clears the translating
      // notifier, activate() -> attachTo() re-attaches a fresh controller.
      await tester.tap(find.text('toggle'));
      await tester.pumpAndSettle();

      // The knight must remain visible on 5e (solid blue piece), not vanish.
      // Offset is relative to the board's own origin (the RepaintBoundary), sente
      // orientation: file 5 -> column 4, rank e -> row 4.
      const center5e = Offset(4.5 * squareWidth, 4.5 * squareHeight);
      final color = await _renderedColorAt(tester, boundaryKey, center5e);
      expect(color.a, greaterThan(0.75), reason: '5e should be opaque (piece present)');
      expect(color.b, greaterThan(0.75), reason: '5e should show the blue knight');
      expect(color.r, lessThan(0.3), reason: '5e should not show the bare board square');
    });

    // When a tree shift interrupts an animation that is still in flight, the
    // fresh controller is re-attached at value 0.0. Re-attaching commits the
    // interrupted pieces to the static position so the translating painter does
    // not leave the knight frozen at its origin.
    testWidgets('interrupting an in-flight animation with a tree shift commits the pieces', (
      WidgetTester tester,
    ) async {
      final captureController = nonInteractiveController('4k4/9/9/9/4p4/9/3N5/9/4K4 b - 1');
      addTearDown(captureController.dispose);

      final boardKey = GlobalKey();
      bool moved = false;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            final board = Shogiboard(
              key: boardKey,
              controller: captureController,
              width: boardSize,
              orientation: Side.sente,
            );
            return MaterialApp(
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              home: Column(
                children: [
                  Expanded(child: moved ? const SizedBox.shrink() : board),
                  Expanded(child: moved ? board : const SizedBox.shrink()),
                  ElevatedButton(
                    onPressed: () => setState(() => moved = !moved),
                    child: const Text('toggle'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      captureController.updatePosition(
        const GameData(
          sfen: '4k4/9/9/9/4N4/9/9/9/4K4 w P 2',
          playerSide: PlayerSide.none,
          sideToMove: Side.gote,
          validMoves: {},
        ),
      );
      // Pump only partway through the 250ms animation: it is still in flight.
      await tester.pump(const Duration(milliseconds: 100));
      expect(_translatingPiecesPainter(tester)!.translatingPieces, isNotEmpty);

      // Reparent mid-animation: detach disposes the controller, attachTo commits
      // the interrupted pieces straight to the static position.
      await tester.tap(find.text('toggle'));
      await tester.pump();

      expect(_translatingPiecesPainter(tester)?.translatingPieces ?? const {}, isEmpty);
      expect(_fadingPiecesPainter(tester)?.fadingPieces ?? const {}, isEmpty);
      expect(_piecesPainter(tester).pieces[Sq.s5e], senteKnight);
      expect(_piecesPainter(tester).pieces.values.where((p) => p == gotePawn), isEmpty);
    });
  });

  group('board piece rendering', () {
    testWidgets('all pieces are rendered by PiecesPainter regardless of cache state', (
      WidgetTester tester,
    ) async {
      // Cache is empty — pieces should still be tracked in PiecesPainter.
      await tester.pumpWidget(
        const StaticShogiboard(width: boardSize, orientation: Side.sente, sfen: kInitialSfen),
      );

      expect(_piecesPainter(tester).pieces.length, 40);
      // No fallback PieceWidget in the tree for static board pieces.
      expect(find.byType(PieceWidget), findsNothing);
    });

    testWidgets('PiecesPainter renders pieces when all images are pre-cached', (
      WidgetTester tester,
    ) async {
      final pieceAssets = const ShogiboardSettings().pieceAssets;
      for (final asset in pieceAssets.values.toSet()) {
        ShogigroundImages.instance.add(asset, await createSolidImage());
      }
      addTearDown(() {
        for (final asset in pieceAssets.values.toSet()) {
          ShogigroundImages.instance.evict(asset);
        }
      });

      await tester.pumpWidget(
        const StaticShogiboard(width: boardSize, orientation: Side.sente, sfen: kInitialSfen),
      );

      expect(_piecesPainter(tester).pieces.length, 40);
      expect(find.byType(PieceWidget), findsNothing);
    });
  });

  group('drag avatar rendering', () {
    testWidgets('drag piece is drawn by _DragPiecePainter on canvas (no PieceWidget overlay)', (
      WidgetTester tester,
    ) async {
      final asset = const ShogiboardSettings().pieceAssets.assetFor(sentePawn, facingUp: true);
      final fakeImage = await createSolidImage();
      ShogigroundImages.instance.add(asset, fakeImage);
      addTearDown(() => ShogigroundImages.instance.evict(asset));

      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.both));

      // No PieceWidget in tree — all static pieces rendered by PiecesPainter.
      expect(find.byType(PieceWidget), findsNothing);

      await TestAsyncUtils.guard<void>(() async {
        final gesture = await tester.startGesture(squareOffset(tester, Sq.s5g));
        await tester.pump();
        // Exceed the _kDragDistanceThreshold of 3.0 px to start a drag.
        await gesture.moveBy(const Offset(0, -4));
        await tester.pump();

        // Drag avatar uses _DragPiecePainter — still no PieceWidget in tree.
        expect(find.byType(PieceWidget), findsNothing);

        await gesture.up();
      });
      await tester.pump();
    });
  });

  group('no unnecessary rebuilds', () {
    testWidgets('selecting a piece does not rebuild the board widget', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.sente));

      final highlightsBefore = _highlightsPainter(tester);
      final piecesBefore = _piecesPainter(tester);

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);
      expect(
        identical(_highlightsPainter(tester), highlightsBefore),
        isTrue,
        reason: 'HighlightsPainter was recreated — build() was called',
      );
      expect(
        identical(_piecesPainter(tester), piecesBefore),
        isTrue,
        reason: 'PiecesPainter was recreated — build() was called',
      );
    });

    testWidgets('deselecting a piece does not rebuild the board widget', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.sente));

      // Select 5g first.
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();
      expect(_isSelectedHighlight(tester, Sq.s5g), isTrue);

      final highlightsBefore = _highlightsPainter(tester);
      final piecesBefore = _piecesPainter(tester);

      // Deselect by tapping the same square.
      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();

      expect(_isSelectedHighlight(tester, Sq.s5g), isFalse);
      expect(
        identical(_highlightsPainter(tester), highlightsBefore),
        isTrue,
        reason: 'HighlightsPainter was recreated — build() was called',
      );
      expect(
        identical(_piecesPainter(tester), piecesBefore),
        isTrue,
        reason: 'PiecesPainter was recreated — build() was called',
      );
    });

    testWidgets('making a move does not rebuild the board widget', (WidgetTester tester) async {
      await tester.pumpWidget(const _TestApp(initialPlayerSide: PlayerSide.sente));

      final highlightsBefore = _highlightsPainter(tester);
      final piecesBefore = _piecesPainter(tester);

      await tester.tapAt(squareOffset(tester, Sq.s5g));
      await tester.pump();
      await tester.tapAt(squareOffset(tester, Sq.s5f));
      await tester.pump();

      expect(_isLastMoveHighlight(tester, Sq.s5f), isTrue);
      expect(
        identical(_highlightsPainter(tester), highlightsBefore),
        isTrue,
        reason: 'HighlightsPainter was recreated — build() was called',
      );
      expect(
        identical(_piecesPainter(tester), piecesBefore),
        isTrue,
        reason: 'PiecesPainter was recreated — build() was called',
      );
    });

    testWidgets('controller.updatePosition does not rebuild the board widget', (
      WidgetTester tester,
    ) async {
      final gameEventController = StreamController<GameEvent>();
      addTearDown(gameEventController.close);

      await tester.pumpWidget(
        _TestApp(initialPlayerSide: PlayerSide.sente, gameEventStream: gameEventController.stream),
      );

      final highlightsBefore = _highlightsPainter(tester);
      final piecesBefore = _piecesPainter(tester);

      // Trigger an external move via the controller (no setState on parent).
      gameEventController.add(GameEvent.externalMove);
      await tester.pump();

      expect(
        identical(_highlightsPainter(tester), highlightsBefore),
        isTrue,
        reason: 'HighlightsPainter was recreated — build() was called',
      );
      expect(
        identical(_piecesPainter(tester), piecesBefore),
        isTrue,
        reason: 'PiecesPainter was recreated — build() was called',
      );
    });
  });
}

/// The move of the opponent in tests that play one, starting from [kInitialSfen].
const _opponentMove = NormalMove(from: Sq.s9c, to: Sq.s9d);
const _opponentPiece = gotePawn;

/// The board part of [kInitialSfen].
const _initialBoard = 'lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL';

/// The sente silver on 6d can promote.
const _promotionSfen = '4k4/9/9/3S5/9/9/9/9/4K4 b - 1';

/// The gote silver on 6f can promote.
const _gotePromotionSfen = '4k4/9/9/9/9/3s5/9/9/4K4 w - 1';

Future<void> makeMove(WidgetTester tester, Square from, Square to) async {
  final orientation = tester.widget<Shogiboard>(find.byType(Shogiboard)).orientation;
  await tester.tapAt(squareOffset(tester, from, orientation: orientation));
  await tester.pump();
  await tester.tapAt(squareOffset(tester, to, orientation: orientation));
  await tester.pump();
}

enum GameEvent {
  /// Simulates an event that would make the board non interactive
  nonInteractiveBoardEvent,

  /// Simulates an event that would make the board interactive again
  interactiveBoardEvent,

  /// Simulates an external move (e.g. opponent move from server)
  externalMove,
}

class _TestApp extends StatefulWidget {
  const _TestApp({
    required this.initialPlayerSide,
    this.sfen = kInitialSfen,
    this.rule = Rule.shogi,
    this.orientation = Side.sente,
    this.settings,
    this.validDrops,
    this.initialPromotionMove,
    this.initialShapes = const {},
    this.shouldPlayOpponentMove = false,
    this.gameEventStream,
    this.onTouchedSquare,
    this.showHands = false,
    super.key,
  });

  final PlayerSide initialPlayerSide;
  final String sfen;
  final Rule rule;
  final ShogiboardSettings? settings;
  final Side orientation;
  final ValidDrops? validDrops;

  final MoveOrDrop? initialPromotionMove;
  final Set<Shape> initialShapes;

  /// play the first available move for the opponent after a delay of 200ms
  final bool shouldPlayOpponentMove;

  /// A stream of game events
  final Stream<GameEvent>? gameEventStream;

  final void Function(Square)? onTouchedSquare;

  /// Whether to put a hand above the board and another one below it.
  final bool showHands;

  @override
  State<_TestApp> createState() => _TestAppState();
}

class _TestAppState extends State<_TestApp> {
  late ShogiboardController _controller;
  late PlayerSide interactiveSide;
  late Position position;
  MoveOrDrop? lastMove;

  StreamSubscription<GameEvent>? _gameEventSub;

  ShogiboardSettings get defaultSettings => const ShogiboardSettings(
    drawShape: DrawShapeOptions(enable: true, newShapeColor: Color(0xFF0000FF)),
  );

  @override
  void initState() {
    super.initState();
    interactiveSide = widget.initialPlayerSide;
    position = parseSfen(widget.rule, widget.sfen).getOrThrow();
    lastMove = widget.initialPromotionMove;
    _controller = ShogiboardController(game: _buildGame());
    if (widget.initialPromotionMove != null) {
      _controller.pendingPromotion = widget.initialPromotionMove;
    }
    _gameEventSub = widget.gameEventStream?.listen(_onGameEvent);
  }

  @override
  void dispose() {
    _controller.dispose();
    _gameEventSub?.cancel();
    super.dispose();
  }

  GameData _buildGame() {
    return GameData(
      rule: widget.rule,
      sfen: makeSfen(position),
      lastMove: lastMove,
      playerSide: interactiveSide,
      checks: position.checks().squares.toSet(),
      sideToMove: position.turn,
      validMoves: validMovesOf(position),
      validDrops: widget.validDrops ?? validDropsOf(position),
    );
  }

  void _onGameEvent(GameEvent event) {
    switch (event) {
      case GameEvent.nonInteractiveBoardEvent:
        interactiveSide = PlayerSide.none;
        _controller.updatePosition(_buildGame());
      case GameEvent.interactiveBoardEvent:
        interactiveSide = widget.initialPlayerSide;
        _controller.updatePosition(_buildGame());
      case GameEvent.externalMove:
        final move = _firstMove();
        position = position.playUnchecked(move);
        lastMove = move;
        _controller.updatePosition(_buildGame());
    }
  }

  /// The move that is played by the opponent: [_opponentMove] if possible.
  NormalMove _firstMove() {
    final moves = validMovesOf(position);
    if (moves[_opponentMove.from]?.contains(_opponentMove.to) ?? false) return _opponentMove;
    final MapEntry(key: from, value: dests) = moves.entries.firstWhere((e) => e.value.isNotEmpty);
    return NormalMove(from: from, to: dests.first);
  }

  void _playMove(MoveOrDrop move) {
    position = position.playUnchecked(move);
    if (position.isEnd()) {
      interactiveSide = PlayerSide.none;
    }
    lastMove = move;
  }

  void _onMove(MoveOrDrop move, {bool? viaDragAndDrop}) {
    _playMove(move);
    _controller.updatePosition(_buildGame());

    if (widget.shouldPlayOpponentMove) {
      Timer(const Duration(milliseconds: 200), () {
        final opponentMove = _firstMove();
        position = position.playUnchecked(opponentMove);
        if (position.isEnd()) {
          interactiveSide = PlayerSide.none;
        }
        lastMove = opponentMove;
        _controller.updatePosition(_buildGame());

        // play premove just after the opponent move
        final premove = _controller.premove;
        if (premove != null) {
          if (position.isLegal(premove)) {
            scheduleMicrotask(() {
              position = position.playUnchecked(premove);
              if (position.isEnd()) interactiveSide = PlayerSide.none;
              lastMove = premove;
              _controller.premove = null;
              _controller.updatePosition(_buildGame());
            });
          }
        }
      });
    }
  }

  Widget _hand(Side side) => ShogiHand(
    controller: _controller,
    side: side,
    orientation: widget.orientation,
    squareWidth: squareWidth,
    settings: widget.settings ?? defaultSettings,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: Column(
          children: [
            if (widget.showHands) _hand(widget.orientation.opposite),
            Shogiboard(
              controller: _controller,
              width: boardSize,
              settings: widget.settings ?? defaultSettings,
              orientation: widget.orientation,
              onMove: _onMove,
              onTouchedSquare: widget.onTouchedSquare,
              shapes: widget.initialShapes,
            ),
            if (widget.showHands) _hand(widget.orientation),
          ],
        ),
      ),
    );
  }
}

/// The center of the square on the screen.
Offset squareOffset(WidgetTester tester, Square id, {Side orientation = Side.sente}) {
  // Use the geometry of the widget (based on its width) rather than the rendered
  // rect: that is unreliable when the board is pumped without a parent
  // that provides loose constraints (e.g. direct pumpWidget without MaterialApp
  // causes RenderView tight constraints to expand board-container to fill screen).
  final boardFinder = find.byType(Shogiboard);
  final geometry =
      boardFinder.evaluate().isNotEmpty
          ? tester.widget<Shogiboard>(boardFinder).geometry
          : tester.widget<StaticShogiboard>(find.byType(StaticShogiboard)).geometry;
  final topLeft = tester.getTopLeft(find.byKey(const ValueKey('board-container')));
  final x = orientation == Side.gote ? id.file : geometry.files - 1 - id.file;
  final y = orientation == Side.gote ? geometry.ranks - 1 - id.rank : id.rank;
  return topLeft + Offset((x + 0.5) * geometry.squareWidth, (y + 0.5) * geometry.squareHeight);
}

/// Reads the rendered color at [offset] (in logical pixels) from the
/// [RenderRepaintBoundary] identified by [boundaryKey].
///
/// `toImage` only completes outside the test's fake-async zone, so the capture
/// must run inside [WidgetTester.runAsync].
Future<Color> _renderedColorAt(WidgetTester tester, GlobalKey boundaryKey, Offset offset) async {
  final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final color = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final byteData = (await image.toByteData())!;
    final bytes = byteData.buffer.asUint8List();
    final i = ((offset.dy.toInt() * image.width) + offset.dx.toInt()) * 4;
    return Color.fromARGB(bytes[i + 3], bytes[i], bytes[i + 1], bytes[i + 2]);
  });
  return color!;
}
