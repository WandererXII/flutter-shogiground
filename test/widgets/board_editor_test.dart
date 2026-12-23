import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

import '../test_utils.dart';

const boardSize = 198.0;
const squareWidth = 22.0;
const squareHeight = 24.0;
const squareSize = Size(squareWidth, squareHeight);

void main() {
  group('PieceDragFeedback', () {
    testWidgets('applies correct translation for default settings', (tester) async {
      // Default: scale = 2.0, offset = Offset(0, -1).
      // Formula: dx = (0 - 1) * feedbackSize / 2 = -feedbackSize / 2
      //          dy = (-1 - 1) * feedbackSize / 2 = -feedbackSize
      // This centers the feedback horizontally at the pointer and shifts it up
      // by squareSize, matching how board piece drag positions the avatar.
      const squareSize = Size(50, 60);
      final feedbackSize = squareSize * 2.0;
      await tester.pumpWidget(
        const MaterialApp(
          home: PieceDragFeedback(
            piece: sentePawn,
            squareSize: squareSize,
            pieceAssets: kDefaultPieceAssets,
          ),
        ),
      );
      // Matrix4 stores translation at storage[12] (x) and storage[13] (y).
      final transform = tester.widget<Transform>(find.byType(Transform));
      expect(transform.transform.storage[12], closeTo(-feedbackSize.width / 2, 0.001));
      expect(transform.transform.storage[13], closeTo(-feedbackSize.height, 0.001));
    });

    testWidgets('applies correct translation for custom scale and offset', (tester) async {
      const squareSize = Size(40, 50);
      const scale = 1.5;
      const feedbackOffset = Offset(0.5, -0.5);
      final feedbackSize = squareSize * scale;
      await tester.pumpWidget(
        const MaterialApp(
          home: PieceDragFeedback(
            piece: sentePawn,
            squareSize: squareSize,
            pieceAssets: kDefaultPieceAssets,
            scale: scale,
            offset: feedbackOffset,
          ),
        ),
      );
      final transform = tester.widget<Transform>(find.byType(Transform));
      expect(
        transform.transform.storage[12],
        closeTo((feedbackOffset.dx - 1) * feedbackSize.width / 2, 0.001),
      );
      expect(
        transform.transform.storage[13],
        closeTo((feedbackOffset.dy - 1) * feedbackSize.height / 2, 0.001),
      );
    });
  });

  group('BoardEditor', () {
    testWidgets('empty board has no pieces', (WidgetTester tester) async {
      await tester.pumpWidget(buildBoard(pieces: {}));
      expect(find.byType(ShogiboardEditor), findsOneWidget);
      expect(find.byType(PieceWidget), findsNothing);

      final squares = fullSquareSet(Rule.shogi).squares;
      expect(squares.length, 81);
      for (final square in squares) {
        expect(find.byKey(Key('${square.name}-empty')), findsOneWidget);
      }
    });

    testWidgets('displays pieces on the correct squares', (WidgetTester tester) async {
      await tester.pumpWidget(
        buildBoard(
          pieces: {
            Sq.s5i: senteKing,
            Sq.s8h: senteBishop,
            Sq.s2h: senteRook,
            Sq.s7b: senteTokin,
            Sq.s5a: goteKing,
            Sq.s2a: goteKnight,
          },
        ),
      );
      void expectPiece(String key, Square square) {
        expect(tester.getCenter(find.byKey(Key(key))), squareOffset(square));
      }

      expectPiece('5i-senteking', Sq.s5i);
      expectPiece('8h-sentebishop', Sq.s8h);
      expectPiece('2h-senterook', Sq.s2h);
      expectPiece('7b-sentetokin', Sq.s7b);
      expectPiece('5a-goteking', Sq.s5a);
      expectPiece('2a-goteknight', Sq.s2a);

      expect(find.byType(PieceWidget), findsNWidgets(6));

      final facingUp = {
        for (final widget in tester.widgetList<PieceWidget>(find.byType(PieceWidget)))
          widget.piece: widget.facingUp,
      };
      expect(facingUp[senteKing], isTrue);
      expect(facingUp[goteKing], isFalse);
    });

    testWidgets('displays a border', (WidgetTester tester) async {
      const board = ShogiboardEditor(
        width: boardSize,
        orientation: Side.sente,
        pieces: {},
        settings: ShogiboardSettings(enableBorder: true),
      );

      await tester.pumpWidget(board);

      final size = tester.getSize(find.byType(ShogiboardBackground));
      // The board fills the width, with a border of 3/14 of a square on each side.
      const squareWidth = boardSize / (9 + 2 * 3 / 14);
      expect(size.width, closeTo(boardSize, 0.001));
      expect(size.height, closeTo(squareWidth * (9 * 12 / 11 + 2 * 3 / 14), 0.001));
    });

    testWidgets('change in hue will use a color filter', (WidgetTester tester) async {
      const board = ShogiboardEditor(
        width: boardSize,
        orientation: Side.sente,
        pieces: {},
        settings: ShogiboardSettings(hue: 100.0),
      );

      await tester.pumpWidget(board);

      expect(find.byType(ColorFiltered), findsOneWidget);
    });

    testWidgets('change in brightness will use a color filter', (WidgetTester tester) async {
      const board = ShogiboardEditor(
        width: boardSize,
        orientation: Side.sente,
        pieces: {},
        settings: ShogiboardSettings(brightness: 0.9),
      );

      await tester.pumpWidget(board);

      expect(find.byType(ColorFiltered), findsOneWidget);
    });

    testWidgets(
      'touching a square triggers the onEditedSquare callback when the board pointer tool mode is `edit`',
      (WidgetTester tester) async {
        for (final orientation in Side.values) {
          Square? tappedSquare;
          await tester.pumpWidget(
            buildBoard(
              pieces: {},
              pointerMode: EditorPointerMode.edit,
              onEditedSquare: (square) => tappedSquare = square,
              orientation: orientation,
            ),
          );

          await tester.tapAt(squareOffset(Sq.s9i, orientation: orientation));
          expect(tappedSquare, Sq.s9i);

          await tester.tapAt(squareOffset(Sq.s3b, orientation: orientation));
          expect(tappedSquare, Sq.s3b);
        }
      },
    );

    testWidgets(
      'touching a square does not trigger the onEditedSquare callback when the board pointer tool mode is `drag`',
      (WidgetTester tester) async {
        Square? tappedSquare;
        await tester.pumpWidget(
          buildBoard(pieces: {}, onEditedSquare: (square) => tappedSquare = square),
        );

        await tester.tapAt(squareOffset(Sq.s9i));
        expect(tappedSquare, null);

        await tester.tapAt(squareOffset(Sq.s3b));
        expect(tappedSquare, null);
      },
    );

    testWidgets('pan movements trigger the onEditedSquare callback', (WidgetTester tester) async {
      final Set<Square> touchedSquares = {};
      await tester.pumpWidget(
        buildBoard(
          pieces: {},
          pointerMode: EditorPointerMode.edit,
          onEditedSquare: (square) => touchedSquares.add(square),
        ),
      );

      // Pan from 9i to 9a
      await tester.timedDragFrom(
        squareOffset(Sq.s9i),
        const Offset(0, -(squareHeight * 8)),
        const Duration(seconds: 1),
      );
      expect(touchedSquares, {
        Sq.s9i, Sq.s9h, Sq.s9g, Sq.s9f, Sq.s9e, Sq.s9d, Sq.s9c, Sq.s9b, Sq.s9a, //
      });

      touchedSquares.clear();
      // Pan from 9i to 1i
      await tester.timedDragFrom(
        squareOffset(Sq.s9i),
        const Offset(squareWidth * 8, 0),
        const Duration(seconds: 1),
      );
      expect(touchedSquares, {
        Sq.s9i, Sq.s8i, Sq.s7i, Sq.s6i, Sq.s5i, Sq.s4i, Sq.s3i, Sq.s2i, Sq.s1i, //
      });
    });

    testWidgets('dragging pieces to a new square calls onDroppedPiece', (
      WidgetTester tester,
    ) async {
      (Square? origin, Square? destination, Piece? piece) callbackParams = (null, null, null);

      await tester.pumpWidget(
        buildBoard(
          pieces: readBoardSfen(Rule.shogi, kInitialSfen),
          onDroppedPiece: (o, d, p) => callbackParams = (o, d, p),
        ),
      );

      // Drag an empty square => nothing happens
      await tester.dragFrom(squareOffset(Sq.s5e), const Offset(0, -squareHeight));
      await tester.pumpAndSettle();
      expect(callbackParams, (null, null, null));

      // Play 5g-5f (legal move)
      await tester.dragFrom(squareOffset(Sq.s5g), const Offset(0, -squareHeight));
      await tester.pumpAndSettle();
      expect(callbackParams, (Sq.s5g, Sq.s5f, sentePawn));

      // Capture our own piece (illegal move)
      await tester.dragFrom(squareOffset(Sq.s9i), const Offset(squareWidth, 0));
      expect(callbackParams, (Sq.s9i, Sq.s8i, senteLance));
    });

    testWidgets('dragging a piece onto the board calls onDroppedPiece', (
      WidgetTester tester,
    ) async {
      (Square? origin, Square? destination, Piece? piece) callbackParams = (null, null, null);

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              ShogiboardEditor(
                width: boardSize,
                orientation: Side.sente,
                pieces: const {},
                onDroppedPiece: (o, d, p) {
                  callbackParams = (o, d, p);
                },
              ),
              const Draggable(
                key: Key('new piece'),
                hitTestBehavior: HitTestBehavior.translucent,
                data: sentePawn,
                feedback: SizedBox.shrink(),
                child: PieceWidget(
                  piece: sentePawn,
                  size: squareSize,
                  pieceAssets: kDefaultPieceAssets,
                ),
              ),
            ],
          ),
        ),
      );

      final pieceDraggable = find.byKey(const Key('new piece'));
      final pieceCenter = tester.getCenter(pieceDraggable);

      final newSquareCenter = tester.getCenter(find.byKey(const Key('5g-empty')));

      await tester.drag(pieceDraggable, newSquareCenter - pieceCenter);
      expect(callbackParams, (null, Sq.s5g, sentePawn));
    });

    testWidgets('dragging a piece off the board calls onDiscardedPiece', (
      WidgetTester tester,
    ) async {
      Square? discardedSquare;
      await tester.pumpWidget(
        buildBoard(
          pieces: readBoardSfen(Rule.shogi, kInitialSfen),
          onDiscardedPiece: (square) => discardedSquare = square,
        ),
      );

      await tester.dragFrom(squareOffset(Sq.s5i), const Offset(0, squareHeight));
      await tester.pumpAndSettle();
      expect(discardedSquare, Sq.s5i);
    });

    testWidgets('dropping a piece on a target outside of the board discards it', (tester) async {
      final List<String> events = [];
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShogiboardEditor(
                width: boardSize,
                orientation: Side.sente,
                pieces: readBoardSfen(Rule.shogi, kInitialSfen),
                onDroppedPiece: (o, d, p) => events.add('drop ${o?.name} ${d.name}'),
                onDiscardedPiece: (square) => events.add('discard ${square.name}'),
              ),
              DragTarget<Piece>(
                onAcceptWithDetails: (details) => events.add('target'),
                builder:
                    (context, _, _) => const ColoredBox(
                      key: Key('target'),
                      color: Color(0xFF000000),
                      child: SizedBox(width: boardSize, height: 50),
                    ),
              ),
              const Draggable(
                key: Key('spare'),
                data: sentePawn,
                feedback: SizedBox.shrink(),
                child: ColoredBox(color: Color(0xFF000000), child: SizedBox(width: 30, height: 30)),
              ),
            ],
          ),
        ),
      );

      final from = squareOffset(Sq.s5g);
      await tester.dragFrom(from, tester.getCenter(find.byKey(const Key('target'))) - from);
      await tester.pumpAndSettle();
      expect(events, ['target', 'discard 5g']);

      // A piece from outside has no origin afterwards.
      events.clear();
      final spare = tester.getCenter(find.byKey(const Key('spare')));
      await tester.dragFrom(spare, squareOffset(Sq.s5e) - spare);
      await tester.pumpAndSettle();
      expect(events, ['drop null 5e']);
    });

    testWidgets('a quick paint stroke edits the squares from where it started', (tester) async {
      final List<Square> edited = [];
      await tester.pumpWidget(
        buildBoard(pieces: {}, pointerMode: EditorPointerMode.edit, onEditedSquare: edited.add),
      );

      final gesture = await tester.startGesture(squareOffset(Sq.s9i));
      await gesture.moveBy(const Offset(squareWidth * 4, 0));
      await gesture.up();
      expect(edited, [Sq.s9i, Sq.s8i, Sq.s7i, Sq.s6i, Sq.s5i]);

      // A square that was edited when touched is not edited again by the pan.
      edited.clear();
      final slow = await tester.startGesture(squareOffset(Sq.s9i));
      await tester.pump(kPressTimeout * 2);
      await slow.moveBy(const Offset(squareWidth * 2, 0));
      await slow.up();
      expect(edited, [Sq.s9i, Sq.s8i, Sq.s7i]);
    });

    group('dragging two pieces at once', () {
      late Pieces pieces;
      late List<String> events;

      Widget editor() => MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: StatefulBuilder(
            builder:
                (context, setState) => ShogiboardEditor(
                  width: boardSize,
                  orientation: Side.sente,
                  pieces: pieces,
                  onDroppedPiece: (origin, destination, piece) {
                    events.add('drop ${origin?.name} ${destination.name}');
                    setState(() {
                      pieces = {...pieces};
                      if (origin != null) pieces.remove(origin);
                      pieces[destination] = piece;
                    });
                  },
                  onDiscardedPiece: (square) {
                    events.add('discard ${square.name}');
                    setState(() => pieces = {...pieces}..remove(square));
                  },
                ),
          ),
        ),
      );

      Future<(TestGesture, TestGesture)> dragBoth(
        WidgetTester tester,
        Square first,
        Square second,
      ) async {
        events = [];
        await tester.pumpWidget(editor());
        final a = await tester.startGesture(squareOffset(first), pointer: 1);
        await a.moveBy(const Offset(0, -30));
        await tester.pump();
        final b = await tester.startGesture(squareOffset(second), pointer: 2);
        await b.moveBy(const Offset(0, -30));
        await tester.pump();
        return (a, b);
      }

      Future<void> dropOn(WidgetTester tester, TestGesture gesture, Square square) async {
        await gesture.moveTo(squareOffset(square));
        await gesture.up();
        await tester.pumpAndSettle();
      }

      testWidgets('keeps the origin of each one', (tester) async {
        pieces = {Sq.s7g: sentePawn, Sq.s3g: sentePawn};
        final (a, b) = await dragBoth(tester, Sq.s7g, Sq.s3g);
        await dropOn(tester, a, Sq.s7e);
        await dropOn(tester, b, Sq.s3e);
        expect(events, ['drop 7g 7e', 'drop 3g 3e']);
        expect(pieces, {Sq.s7e: sentePawn, Sq.s3e: sentePawn});
      });

      testWidgets('discards each one from its own square', (tester) async {
        pieces = {Sq.s7g: sentePawn, Sq.s3g: senteRook};
        final (a, b) = await dragBoth(tester, Sq.s7g, Sq.s3g);
        await a.moveTo(const Offset(400, 400));
        await a.up();
        await b.moveTo(const Offset(400, 400));
        await b.up();
        await tester.pumpAndSettle();
        expect(events, ['discard 7g', 'discard 3g']);
        expect(pieces, isEmpty);
      });

      for (final other in [sentePawn, senteRook]) {
        testWidgets('keeps both when a ${other.role.name} is dropped on the origin of a pawn', (
          tester,
        ) async {
          pieces = {Sq.s7g: sentePawn, Sq.s3g: other};
          final (a, b) = await dragBoth(tester, Sq.s7g, Sq.s3g);
          await dropOn(tester, b, Sq.s7g);
          expect(find.byType(PieceWidget), findsAtLeastNWidgets(2));
          await dropOn(tester, a, Sq.s5e);
          expect(events, ['drop 3g 7g', 'drop null 5e']);
          expect(pieces, {Sq.s7g: other, Sq.s5e: sentePawn});
        });
      }

      testWidgets('does not discard the piece dropped on the origin of the other', (tester) async {
        pieces = {Sq.s7g: sentePawn, Sq.s3g: senteRook};
        final (a, b) = await dragBoth(tester, Sq.s7g, Sq.s3g);
        await dropOn(tester, b, Sq.s7g);
        await a.moveTo(const Offset(400, 400));
        await a.up();
        await tester.pumpAndSettle();
        expect(events, ['drop 3g 7g']);
        expect(pieces, {Sq.s7g: senteRook});
      });

      testWidgets('one of which is dropped back on its square', (tester) async {
        pieces = {Sq.s7g: sentePawn, Sq.s3g: sentePawn};
        final (a, b) = await dragBoth(tester, Sq.s7g, Sq.s3g);
        await dropOn(tester, a, Sq.s7g);
        await dropOn(tester, b, Sq.s3e);
        expect(events, ['drop 7g 7g', 'drop 3g 3e']);
        expect(pieces, {Sq.s7g: sentePawn, Sq.s3e: sentePawn});
      });

      testWidgets('cannot drag the same piece twice', (tester) async {
        pieces = {Sq.s7g: sentePawn};
        events = [];
        await tester.pumpWidget(editor());
        // Both fingers are down before either drag starts.
        final a = await tester.startGesture(squareOffset(Sq.s7g), pointer: 1);
        final b = await tester.startGesture(squareOffset(Sq.s7g), pointer: 2);
        await a.moveBy(const Offset(0, -30));
        await b.moveBy(const Offset(0, -30));
        await tester.pump();
        await dropOn(tester, a, Sq.s5e);
        await dropOn(tester, b, Sq.s3e);
        expect(pieces, {Sq.s5e: sentePawn});
      });
    });

    testWidgets('a board narrower than a grid line can be painted', (tester) async {
      for (final rule in Rule.values) {
        for (final colorScheme in [
          ShogiboardColorScheme.natural,
          ShogiboardColorScheme.blue,
          const ShogiboardColorScheme(
            board: Color(0xFFFFFFFF),
            grid: Color(0xFF000000),
            dashedGrid: true,
            lastMove: HighlightDetails(solidColor: Color(0xFF000000)),
            selected: HighlightDetails(solidColor: Color(0xFF000000)),
            validMoves: Color(0xFF000000),
            validPremoves: Color(0xFF000000),
          ),
        ]) {
          for (final width in [0.0, 0.5]) {
            await tester.pumpWidget(
              MaterialApp(
                home: Center(
                  child: ShogiboardEditor(
                    width: width,
                    rule: rule,
                    orientation: Side.sente,
                    pieces: readBoardSfen(rule, initialSfen(rule)),
                    settings: ShogiboardSettings(
                      colorScheme: colorScheme,
                      pieceAssets: pieceSetsFor(rule).first.assets,
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull, reason: '${rule.name} $width');
          }
        }
      }
    });

    testWidgets('works with the board of every variant', (tester) async {
      for (final rule in Rule.values) {
        final size = dimensions(rule);
        final width = squareWidth * size.files;
        final pieces = readBoardSfen(rule, initialSfen(rule));
        final squares = fullSquareSet(rule).squares.toList();
        final origin = pieces.keys.first;
        final empty = squares.firstWhere((square) => !pieces.containsKey(square));
        for (final orientation in Side.values) {
          final List<Square> edited = [];
          (Square?, Square)? dropped;
          Square? discarded;
          Widget editor(EditorPointerMode mode) => MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: ShogiboardEditor(
                width: width,
                rule: rule,
                orientation: orientation,
                pointerMode: mode,
                pieces: pieces,
                settings: ShogiboardSettings(pieceAssets: pieceSetsFor(rule).first.assets),
                onEditedSquare: edited.add,
                onDroppedPiece: (o, d, _) => dropped = (o, d),
                onDiscardedPiece: (square) => discarded = square,
              ),
            ),
          );
          final geometry = ShogiboardGeometry.fromRule(
            rule,
            width: width,
            orientation: orientation,
          );
          Offset center(Square square) => geometry.squareRect(square).center;

          await tester.pumpWidget(editor(EditorPointerMode.edit));
          expect(find.byType(PieceWidget), findsNWidgets(pieces.length), reason: rule.name);
          await tester.tapAt(center(empty));
          await tester.tapAt(center(squares.last));
          expect(edited, [empty, squares.last], reason: rule.name);

          await tester.pumpWidget(editor(EditorPointerMode.drag));
          await tester.dragFrom(center(origin), center(empty) - center(origin));
          await tester.pumpAndSettle();
          expect(dropped, (origin, empty), reason: rule.name);
          await tester.dragFrom(center(origin), Offset(0, geometry.height));
          await tester.pumpAndSettle();
          expect(discarded, origin, reason: rule.name);
        }
      }
    });

    testWidgets('piece draggable uses pointer drag anchor strategy', (tester) async {
      await tester.pumpWidget(buildBoard(pieces: readBoardSfen(Rule.shogi, kInitialSfen)));
      final draggable = tester.widget<Draggable<Piece>>(find.byType(Draggable<Piece>).first);
      expect(draggable.dragAnchorStrategy, pointerDragAnchorStrategy);
    });

    testWidgets(
      'drag feedback layout position matches pointer regardless of where within the piece the drag starts',
      (tester) async {
        await tester.pumpWidget(buildBoard(pieces: readBoardSfen(Rule.shogi, kInitialSfen)));

        // squareOffset returns the center; pieceTopLeft is the top-left of 5g.
        final pieceTopLeft = squareOffset(Sq.s5g) - const Offset(squareWidth / 2, squareHeight / 2);
        // Use mouse pointer: its hit slop is 1px, so any small move triggers the
        // drag (touch slop is 18px and would require a larger moveBy).
        const move = Offset(0.0, -10.0);

        // Drag starting near the top-left corner of the piece.
        final gesture1 = await tester.startGesture(
          pieceTopLeft + const Offset(2.0, 2.0),
          kind: PointerDeviceKind.mouse,
        );
        await gesture1.moveBy(move);
        await tester.pump();

        // With pointerDragAnchorStrategy the overlay Positioned is placed exactly
        // at the pointer, so getTopLeft == current pointer position.
        expect(
          tester.getTopLeft(find.byType(PieceDragFeedback)),
          pieceTopLeft + const Offset(2.0, -8.0),
        );

        await gesture1.cancel();
        await tester.pumpAndSettle();

        // Drag starting near the bottom-right corner of the same piece.
        final gesture2 = await tester.startGesture(
          pieceTopLeft + const Offset(squareWidth - 2.0, squareHeight - 2.0),
          kind: PointerDeviceKind.mouse,
        );
        await gesture2.moveBy(move);
        await tester.pump();

        // Pointer is now at a different absolute position, but the invariant
        // holds: feedback top-left == current pointer position.
        expect(
          tester.getTopLeft(find.byType(PieceDragFeedback)),
          pieceTopLeft + const Offset(squareWidth - 2.0, squareHeight - 12.0),
        );

        await gesture2.cancel();
        await tester.pumpAndSettle();
      },
    );
  });
}

Widget buildBoard({
  required Pieces pieces,
  Side orientation = Side.sente,
  EditorPointerMode pointerMode = EditorPointerMode.drag,
  void Function(Square square)? onEditedSquare,
  void Function(Square? origin, Square destination, Piece piece)? onDroppedPiece,
  void Function(Square square)? onDiscardedPiece,
}) {
  return MaterialApp(
    home: ShogiboardEditor(
      width: boardSize,
      orientation: orientation,
      pointerMode: pointerMode,
      pieces: pieces,
      onEditedSquare: onEditedSquare,
      onDiscardedPiece: onDiscardedPiece,
      onDroppedPiece: onDroppedPiece,
    ),
  );
}

/// The center of the square.
Offset squareOffset(Square id, {Side orientation = Side.sente}) {
  final x = orientation == Side.gote ? id.file : 8 - id.file;
  final y = orientation == Side.gote ? 8 - id.rank : id.rank;
  return Offset((x + 0.5) * squareWidth, (y + 0.5) * squareHeight);
}
