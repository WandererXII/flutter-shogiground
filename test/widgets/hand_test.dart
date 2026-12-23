import 'package:dartshogi/dartshogi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';
import 'package:shogiground/src/widgets/promotion.dart';

import '../test_utils.dart';

const _squareWidth = 22.0;
const _dropSfen = '4k4/9/9/9/9/9/9/9/4K4 b G2Pn 1';

Finder _hand(Side side) => find.byWidgetPredicate((w) => w is ShogiHand && w.side == side);

Finder _handPiece(Piece piece) => find.descendant(
  of: _hand(piece.side),
  matching: find.byWidgetPredicate((w) => w is PieceWidget && w.piece == piece),
);

HandHighlightPainter _handPainter(WidgetTester tester, Piece piece) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: _hand(piece.side), matching: find.byType(CustomPaint)),
    )
    .map((w) => w.painter)
    .whereType<HandHighlightPainter>()
    .singleWhere((p) => p.piece == piece);

T? _painter<T extends CustomPainter>(WidgetTester tester) =>
    tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<T>()
        .firstOrNull;

BoardHighlightNotifier _highlights(WidgetTester tester) =>
    _painter<HighlightsPainter>(tester)!.interactionNotifier;

Pieces _pieces(WidgetTester tester) => _painter<PiecesPainter>(tester)!.pieces;

/// The center of the square on the screen.
Offset _at(WidgetTester tester, Square square) {
  final geometry = tester.widget<Shogiboard>(find.byType(Shogiboard)).geometry;
  return tester.getTopLeft(find.byKey(const ValueKey('board-container'))) +
      geometry.squareRect(square).center;
}

Future<void> _tapHand(WidgetTester tester, Piece piece) async {
  await tester.tapAt(tester.getCenter(_handPiece(piece)));
  await tester.pump();
}

Future<void> _tapSquare(WidgetTester tester, Square square) async {
  await tester.tapAt(_at(tester, square));
  await tester.pump();
}

Future<void> _drag(WidgetTester tester, Piece piece, Offset to) async {
  final from = tester.getCenter(_handPiece(piece));
  await tester.dragFrom(from, to - from);
  await tester.pump();
}

/// Settings for tests that don't look at animations.
const _still = ShogiboardSettings(animationDuration: Duration.zero);

void main() {
  group('Layout', () {
    testWidgets('has a place for each role of the variant', (tester) async {
      for (final rule in Rule.values) {
        await tester.pumpWidget(_App(key: ValueKey(rule), rule: rule, sfen: initialSfen(rule)));
        for (final side in Side.values) {
          final roles = tester
              .widgetList<PieceWidget>(
                find.descendant(of: _hand(side), matching: find.byType(PieceWidget)),
              )
              .map((w) => w.piece.role);
          expect(roles, unorderedEquals(handRoles(rule)), reason: rule.name);
          expect(
            tester.getSize(_hand(side)),
            handRoles(rule).isEmpty
                ? Size.zero
                : within<Size>(
                  distance: 0.001,
                  from: Size(_squareWidth * handRoles(rule).length, 24),
                ),
          );
        }
      }
    });

    testWidgets('lays out the pieces vertically', (tester) async {
      await tester.pumpWidget(const _App(axis: Axis.vertical));
      expect(
        tester.getSize(_hand(Side.sente)),
        within<Size>(distance: 0.001, from: const Size(_squareWidth, 24 * 7)),
      );
      // the strongest pieces are the closest to the other hand
      expect(
        tester.getCenter(_handPiece(senteRook)).dy,
        lessThan(tester.getCenter(_handPiece(sentePawn)).dy),
      );
      expect(
        tester.getCenter(_handPiece(goteRook)).dy,
        greaterThan(tester.getCenter(_handPiece(gotePawn)).dy),
      );
    });

    testWidgets('shows the counts and dims the missing pieces', (tester) async {
      await tester.pumpWidget(const _App(settings: _still));

      PieceWidget widgetOf(Piece piece) => tester.widget(_handPiece(piece));
      expect(widgetOf(sentePawn).opacity, isNull);
      expect(widgetOf(senteGold).opacity, isNull);
      expect(widgetOf(senteRook).opacity!.value, lessThan(0.5));
      expect(widgetOf(goteKnight).opacity, isNull);
      expect(widgetOf(gotePawn).opacity!.value, lessThan(0.5));
      // only the pawns have a badge
      expect(find.byType(Text), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, Sq.s9e);
      expect(find.byType(Text), findsNothing);
      expect(widgetOf(sentePawn).opacity, isNull);
    });

    testWidgets('pieces face like those on the board', (tester) async {
      bool facingUp(Piece piece) => tester.widget<PieceWidget>(_handPiece(piece)).facingUp;

      await tester.pumpWidget(const _App());
      expect(facingUp(sentePawn), isTrue);
      expect(facingUp(gotePawn), isFalse);

      await tester.pumpWidget(const _App(orientation: Side.gote));
      expect(facingUp(sentePawn), isFalse);
      expect(facingUp(gotePawn), isTrue);

      await tester.pumpWidget(
        const _App(
          settings: ShogiboardSettings(
            animationDuration: Duration.zero,
            pieceOrientationBehavior: PieceOrientationBehavior.sideToPlay,
          ),
        ),
      );
      expect(facingUp(sentePawn), isTrue);
      expect(facingUp(gotePawn), isTrue);
      // follows the turn
      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, Sq.s9e);
      expect(facingUp(sentePawn), isFalse);
      expect(facingUp(gotePawn), isFalse);
    });

    testWidgets('does nothing without a board', (tester) async {
      final controller = ShogiboardController(game: _gameOf(Rule.shogi, _dropSfen));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        Center(
          child: ShogiHand(
            controller: controller,
            side: Side.sente,
            orientation: Side.sente,
            squareWidth: _squareWidth,
          ),
        ),
      );
      await _tapHand(tester, sentePawn);
      expect(controller.selectedHandPiece, isNull);
    });
  });

  group('Tap', () {
    for (final orientation in Side.values) {
      testWidgets('drops a piece, orientation ${orientation.name}', (tester) async {
        await tester.pumpWidget(_App(orientation: orientation));
        await _tapHand(tester, senteGold);
        expect(_handPainter(tester, senteGold).isSelected, isTrue);
        expect(_handPainter(tester, sentePawn).isSelected, isFalse);
        // all the empty squares
        expect(_highlights(tester).moveDests, hasLength(79));
        expect(_highlights(tester).premoveDests, isEmpty);

        await _tapSquare(tester, Sq.s3d);
        expect(_state(tester).moves, [
          (const DropMove(to: Sq.s3d, role: Role.gold), viaDragAndDrop: false),
        ]);
        expect(_pieces(tester)[Sq.s3d], senteGold);
        expect(_handPainter(tester, senteGold).isSelected, isFalse);
        expect(_highlights(tester).moveDests, isEmpty);

        // then the other side, from the other hand
        await _tapHand(tester, goteKnight);
        await _tapSquare(tester, Sq.s8b);
        expect(_pieces(tester)[Sq.s8b], goteKnight);
        await tester.pumpAndSettle();
      });
    }

    testWidgets('works with a border', (tester) async {
      await tester.pumpWidget(
        const _App(
          settings: ShogiboardSettings(
            animationDuration: Duration.zero,
            border: BoardBorder(color: Color(0xFF000000), width: 15),
          ),
        ),
      );
      await _tapHand(tester, senteGold);
      await _tapSquare(tester, Sq.s9i);
      expect(_pieces(tester)[Sq.s9i], senteGold);
      await _drag(tester, goteKnight, _at(tester, Sq.s1c));
      expect(_pieces(tester)[Sq.s1c], goteKnight);
    });

    testWidgets('tapping the piece again deselects it', (tester) async {
      await tester.pumpWidget(const _App());
      await _tapHand(tester, sentePawn);
      expect(_state(tester).controller.selectedHandPiece, sentePawn);
      await _tapHand(tester, sentePawn);
      expect(_state(tester).controller.selectedHandPiece, isNull);
      expect(_highlights(tester).moveDests, isEmpty);
    });

    testWidgets('tapping another piece selects it, tapping an empty place deselects', (
      tester,
    ) async {
      await tester.pumpWidget(const _App());
      await _tapHand(tester, sentePawn);
      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, senteGold);
      await _tapHand(tester, senteRook);
      expect(_state(tester).controller.selectedHandPiece, isNull);

      await _tapHand(tester, senteGold);
      // the hand of the opponent
      await _tapHand(tester, goteKnight);
      expect(_state(tester).controller.selectedHandPiece, isNull);
      expect(_state(tester).moves, isEmpty);
    });

    testWidgets('tapping a square that is not a destination deselects', (tester) async {
      await tester.pumpWidget(const _App());
      await _tapHand(tester, sentePawn);
      // a pawn can not be dropped on the last rank
      await _tapSquare(tester, Sq.s9a);
      expect(_state(tester).controller.selectedHandPiece, isNull);
      expect(_state(tester).moves, isEmpty);
    });

    testWidgets('only one of the board and the hand has a selection', (tester) async {
      await tester.pumpWidget(const _App());
      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, Sq.s5i);
      expect(_state(tester).controller.selectedHandPiece, isNull);
      expect(_highlights(tester).selected, Sq.s5i);
      expect(_highlights(tester).moveDests, hasLength(5));

      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, senteGold);
      expect(_highlights(tester).selected, isNull);
      expect(_highlights(tester).moveDests, hasLength(79));
    });

    testWidgets('shows no destinations if the settings hide them', (tester) async {
      await tester.pumpWidget(const _App(settings: ShogiboardSettings(showValidMoves: false)));
      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, senteGold);
      expect(_highlights(tester).moveDests, isEmpty);
    });

    testWidgets('the player can not use the hand of the opponent', (tester) async {
      await tester.pumpWidget(const _App(playerSide: PlayerSide.gote));
      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, isNull);
    });

    testWidgets('a non-interactive board has no selection in hand', (tester) async {
      await tester.pumpWidget(const _App(playerSide: PlayerSide.none));
      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, isNull);
    });

    testWidgets('no tap if the piece shift method is drag', (tester) async {
      await tester.pumpWidget(
        const _App(settings: ShogiboardSettings(pieceShiftMethod: PieceShiftMethod.drag)),
      );
      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, isNull);
      await _drag(tester, senteGold, _at(tester, Sq.s5e));
      expect(_pieces(tester)[Sq.s5e], senteGold);
    });

    testWidgets('moveOnRelease drops where the pointer is released', (tester) async {
      await tester.pumpWidget(const _App(settings: ShogiboardSettings(moveOnRelease: true)));
      await _tapHand(tester, senteGold);
      final gesture = await tester.startGesture(_at(tester, Sq.s5e));
      await tester.pump();
      expect(_state(tester).moves, isEmpty);
      await gesture.moveTo(_at(tester, Sq.s4e));
      await gesture.up();
      await tester.pump();
      expect(_state(tester).moves.single.$1, const DropMove(to: Sq.s4e, role: Role.gold));
      await tester.pumpAndSettle();
    });

    testWidgets('the selection ends when the piece is no longer in hand', (tester) async {
      await tester.pumpWidget(const _App());
      final state = _state(tester);
      await _tapHand(tester, senteGold);
      state.controller.updatePosition(_gameOf(Rule.shogi, '4k4/9/9/9/9/9/9/9/4K4 b P 1'));
      await tester.pump();
      expect(state.controller.selectedHandPiece, isNull);
      expect(_highlights(tester).moveDests, isEmpty);
    });
  });

  group('Drag', () {
    for (final orientation in Side.values) {
      testWidgets('drops a piece, orientation ${orientation.name}', (tester) async {
        await tester.pumpWidget(_App(orientation: orientation));
        await _drag(tester, senteGold, _at(tester, Sq.s3d));
        expect(_state(tester).moves, [
          (const DropMove(to: Sq.s3d, role: Role.gold), viaDragAndDrop: true),
        ]);
        expect(_pieces(tester)[Sq.s3d], senteGold);
        expect(_state(tester).controller.selectedHandPiece, isNull);
        // it is already there, so there is nothing to animate
        expect(_painter<TranslatingPiecesPainter>(tester)!.translatingPieces, isEmpty);
        expect(_painter<DragPiecePainter>(tester), isNull);
        expect(_painter<DragSquareTargetPainter>(tester), isNull);

        await _drag(tester, goteKnight, _at(tester, Sq.s8b));
        expect(_pieces(tester)[Sq.s8b], goteKnight);
      });
    }

    testWidgets('has the same feedback as a drag on the board', (tester) async {
      await tester.pumpWidget(const _App());

      Future<(DragPiecePainter, DragSquareTargetPainter)> dragPainters(Offset from) async {
        final gesture = await tester.startGesture(from);
        await gesture.moveTo(_at(tester, Sq.s5e));
        await tester.pump();
        final painters = (
          _painter<DragPiecePainter>(tester)!,
          _painter<DragSquareTargetPainter>(tester)!,
        );
        expect(painters.$1.positionNotifier.value, _at(tester, Sq.s5e));
        expect(
          painters.$2.positionNotifier.value! + const Offset(_squareWidth / 2, 12),
          offsetMoreOrLessEquals(_at(tester, Sq.s5e)),
        );
        // outside of the board there is no target
        await gesture.moveTo(const Offset(700, 500));
        await tester.pump();
        expect(painters.$2.positionNotifier.value, isNull);
        await gesture.up();
        await tester.pump();
        return painters;
      }

      final (boardPiece, boardTarget) = await dragPainters(_at(tester, Sq.s5i));
      final (handPiece, handTarget) = await dragPainters(tester.getCenter(_handPiece(senteGold)));
      expect(handPiece.feedbackSize, boardPiece.feedbackSize);
      expect(handPiece.feedbackOffset, boardPiece.feedbackOffset);
      expect(handTarget.squareSize, boardTarget.squareSize);
      expect(handTarget.targetKind, boardTarget.targetKind);
      expect(_state(tester).moves, isEmpty);
      expect(_state(tester).controller.selectedHandPiece, isNull);
    });

    testWidgets('releasing on an invalid square does nothing', (tester) async {
      await tester.pumpWidget(const _App());
      await _drag(tester, sentePawn, _at(tester, Sq.s9a));
      expect(_state(tester).moves, isEmpty);
      expect(_state(tester).controller.selectedHandPiece, isNull);
    });

    testWidgets('releasing on the origin keeps the piece selected', (tester) async {
      await tester.pumpWidget(const _App());
      await _drag(tester, senteGold, tester.getCenter(_handPiece(senteGold)) + const Offset(5, 0));
      expect(_state(tester).controller.selectedHandPiece, senteGold);
    });

    testWidgets('no drag of a missing piece, or if the piece shift method is tap', (tester) async {
      await tester.pumpWidget(const _App());
      await _drag(tester, senteRook, _at(tester, Sq.s5e));
      expect(_state(tester).moves, isEmpty);

      await tester.pumpWidget(
        const _App(settings: ShogiboardSettings(pieceShiftMethod: PieceShiftMethod.tapTwoSquares)),
      );
      await _drag(tester, senteGold, _at(tester, Sq.s5e));
      expect(_state(tester).moves, isEmpty);
    });

    testWidgets('a second pointer on the board cancels the drag', (tester) async {
      await tester.pumpWidget(const _App());
      final gesture = await tester.startGesture(tester.getCenter(_handPiece(senteGold)));
      await gesture.moveTo(_at(tester, Sq.s5e));
      await tester.pump();
      final other = await tester.startGesture(_at(tester, Sq.s5i), pointer: 7);
      await tester.pump();
      expect(_painter<DragPiecePainter>(tester), isNull);
      await gesture.up();
      await other.up();
      await tester.pump();
      expect(_state(tester).moves, isEmpty);

      // and the next gesture works again
      await _drag(tester, senteGold, _at(tester, Sq.s5e));
      expect(_state(tester).moves, hasLength(1));
    });

    testWidgets('the drag ends if the piece leaves the hand', (tester) async {
      await tester.pumpWidget(const _App());
      final gesture = await tester.startGesture(tester.getCenter(_handPiece(senteGold)));
      await gesture.moveTo(_at(tester, Sq.s5e));
      _state(tester).controller.updatePosition(_gameOf(Rule.shogi, '4k4/9/9/9/9/9/9/9/4K4 b P 1'));
      await tester.pump();
      expect(_painter<DragPiecePainter>(tester), isNull);
      await gesture.moveTo(_at(tester, Sq.s4e));
      await gesture.up();
      await tester.pump();
      expect(_state(tester).moves, isEmpty);
    });
  });

  group('Animation', () {
    testWidgets('a tapped piece appears on its square', (tester) async {
      await tester.pumpWidget(const _App());
      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, Sq.s5e);
      expect(_painter<TranslatingPiecesPainter>(tester)!.translatingPieces, {
        Sq.s5e: (piece: sentePawn, from: null),
      });
      await tester.pumpAndSettle();
      expect(_painter<TranslatingPiecesPainter>(tester)!.translatingPieces, isEmpty);
      expect(_pieces(tester)[Sq.s5e], sentePawn);
    });
  });

  group('Predrops', () {
    const sfen = '4k4/9/9/9/9/9/9/9/4K4 w G2Pn 1';

    testWidgets('are set by tap and highlighted', (tester) async {
      await tester.pumpWidget(const _App(sfen: sfen, playerSide: PlayerSide.sente));
      final controller = _state(tester).controller;
      await _tapHand(tester, sentePawn);
      expect(_highlights(tester).moveDests, isEmpty);
      // not on the last rank nor on the king
      expect(_highlights(tester).premoveDests, hasLength(71));

      await _tapSquare(tester, Sq.s5e);
      expect(controller.premove, const DropMove(to: Sq.s5e, role: Role.pawn));
      expect(_highlights(tester).premove, controller.premove);
      expect(_handPainter(tester, sentePawn).isPremove, isTrue);
      expect(_handPainter(tester, senteGold).isPremove, isFalse);
      expect(_handPainter(tester, gotePawn).isPremove, isFalse);
      expect(_state(tester).moves, isEmpty);
    });

    testWidgets('are set by drag', (tester) async {
      await tester.pumpWidget(const _App(sfen: sfen, playerSide: PlayerSide.sente));
      await _drag(tester, senteGold, _at(tester, Sq.s5e));
      expect(_state(tester).controller.premove, const DropMove(to: Sq.s5e, role: Role.gold));
    });

    testWidgets('any gesture cancels them', (tester) async {
      await tester.pumpWidget(const _App(sfen: sfen, playerSide: PlayerSide.sente));
      final controller = _state(tester).controller;
      const predrop = DropMove(to: Sq.s5e, role: Role.gold);

      Future<void> expectCanceled(Future<void> Function() gesture) async {
        controller.premove = predrop;
        await gesture();
        expect(controller.premove, isNull);
      }

      await expectCanceled(() => _tapSquare(tester, Sq.s1e));
      await expectCanceled(() => _tapHand(tester, goteKnight));
      await expectCanceled(() => _tapHand(tester, senteRook));
      await expectCanceled(() => _tapHand(tester, sentePawn));
      expect(controller.selectedHandPiece, sentePawn);
      await expectCanceled(() => _drag(tester, senteGold, const Offset(700, 500)));

      // holding a piece keeps the premove until the release
      controller.premove = predrop;
      final gesture = await tester.startGesture(tester.getCenter(_handPiece(sentePawn)));
      await tester.pump();
      expect(controller.premove, predrop);
      await gesture.up();
      expect(controller.premove, isNull);

      // unless a new one is set
      controller.premove = predrop;
      await _drag(tester, sentePawn, _at(tester, Sq.s1e));
      expect(controller.premove, const DropMove(to: Sq.s1e, role: Role.pawn));
    });

    testWidgets('are not possible if premoves are disabled', (tester) async {
      await tester.pumpWidget(
        const _App(
          sfen: sfen,
          playerSide: PlayerSide.sente,
          settings: ShogiboardSettings(enablePremoves: false),
        ),
      );
      await _tapHand(tester, senteGold);
      expect(_state(tester).controller.selectedHandPiece, isNull);
    });

    testWidgets('the selection becomes a drop when the turn changes', (tester) async {
      await tester.pumpWidget(const _App(sfen: sfen, playerSide: PlayerSide.sente));
      final state = _state(tester);
      await _tapHand(tester, senteGold);
      expect(_highlights(tester).premoveDests, isNotEmpty);
      state.play(const NormalMove(from: Sq.s5a, to: Sq.s5b));
      await tester.pump();
      expect(state.controller.selectedHandPiece, senteGold);
      expect(_highlights(tester).premoveDests, isEmpty);
      expect(_highlights(tester).moveDests, hasLength(79));
      await _tapSquare(tester, Sq.s5e);
      expect(state.moves.single.$1, const DropMove(to: Sq.s5e, role: Role.gold));
      await tester.pumpAndSettle();
    });
  });

  group('Kyotoshogi drops', () {
    const sfen = '2k2/5/5/5/2K2 b PTs 1';
    final target = Square.parse('4c')!;

    for (final orientation in Side.values) {
      testWidgets('the user chooses the face, orientation ${orientation.name}', (tester) async {
        await tester.pumpWidget(
          _App(rule: Rule.kyotoshogi, sfen: sfen, orientation: orientation, settings: _still),
        );
        await _tapHand(tester, sentePawn);
        await _tapSquare(tester, target);
        expect(find.byType(PromotionSelector), findsOneWidget);
        expect(_state(tester).moves, isEmpty);
        // promoted on the target square
        await _tapSquare(tester, target);
        expect(_state(tester).moves, [
          (DropMove(to: target, role: Role.rook), viaDragAndDrop: false),
        ]);
        expect(_pieces(tester)[target], senteRook);

        // unpromoted next to it, on the side of gote
        await _drag(tester, goteSilver, _at(tester, Square.parse('2c')!));
        final choice = find.descendant(
          of: find.byType(PromotionSelector),
          matching: find.byWidgetPredicate((w) => w is PieceWidget && w.piece == goteSilver),
        );
        expect(
          tester.getCenter(choice),
          offsetMoreOrLessEquals(
            _at(tester, Square.parse('2c')!) + Offset(0, orientation == Side.gote ? 24 : -24),
          ),
        );
        expect(tester.widget<PieceWidget>(choice).facingUp, orientation == Side.gote);
        await tester.tapAt(tester.getCenter(choice));
        await tester.pump();
        expect(_state(tester).moves.last, (
          DropMove(to: Square.parse('2c')!, role: Role.silver),
          viaDragAndDrop: true,
        ));
      });
    }

    testWidgets('tapping outside or on the hand cancels', (tester) async {
      await tester.pumpWidget(const _App(rule: Rule.kyotoshogi, sfen: sfen));
      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, target);
      await _tapSquare(tester, Square.parse('3e')!);
      expect(find.byType(PromotionSelector), findsNothing);
      // the tap was only for the selector
      expect(_highlights(tester).selected, isNull);

      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, target);
      expect(find.byType(PromotionSelector), findsOneWidget);
      await _tapHand(tester, senteTokin);
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_state(tester).controller.selectedHandPiece, senteTokin);
      expect(_state(tester).moves, isEmpty);
    });

    testWidgets('the valid drops of each role are respected', (tester) async {
      final other = Square.parse('5c')!;
      await tester.pumpWidget(
        _App(
          rule: Rule.kyotoshogi,
          sfen: sfen,
          settings: _still,
          validDrops: {
            Role.pawn: {target},
            Role.rook: {target, other},
          },
        ),
      );
      await _tapHand(tester, sentePawn);
      expect(_highlights(tester).moveDests, {target, other});
      await _tapSquare(tester, other);
      // only one face is possible, so there is no choice
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_state(tester).moves.single.$1, DropMove(to: other, role: Role.rook));
    });

    testWidgets('valid drops given for the promoted role only', (tester) async {
      await tester.pumpWidget(
        _App(
          rule: Rule.kyotoshogi,
          sfen: sfen,
          validDrops: {
            Role.rook: {target},
          },
        ),
      );
      await _drag(tester, sentePawn, _at(tester, target));
      expect(find.byType(PromotionSelector), findsOneWidget);
    });

    testWidgets('a predrop asks when it is set', (tester) async {
      await tester.pumpWidget(
        const _App(
          rule: Rule.kyotoshogi,
          sfen: '2k2/5/5/5/2K2 w PTs 1',
          playerSide: PlayerSide.sente,
        ),
      );
      final controller = _state(tester).controller;
      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, target);
      expect(controller.premove, isNull);
      expect(controller.pendingPromotion, DropMove(to: target, role: Role.pawn));
      await _tapSquare(tester, target);
      expect(controller.premove, DropMove(to: target, role: Role.rook));
      // the piece in hand is highlighted even if it is dropped promoted
      expect(_handPainter(tester, sentePawn).isPremove, isTrue);
    });

    testWidgets('a pending choice ends when the drop becomes impossible', (tester) async {
      await tester.pumpWidget(
        const _App(
          rule: Rule.kyotoshogi,
          sfen: '2k2/5/5/5/2K2 w PTs 1',
          playerSide: PlayerSide.sente,
        ),
      );
      final state = _state(tester);
      await _tapHand(tester, sentePawn);
      await _tapSquare(tester, target);
      expect(find.byType(PromotionSelector), findsOneWidget);
      state.play(DropMove(to: target, role: Role.silver));
      await tester.pump();
      expect(find.byType(PromotionSelector), findsNothing);
      await tester.pumpAndSettle();
    });
  });

  group('Promotion', () {
    testWidgets('both choices are inside of the board for all variants', (tester) async {
      for (final rule in Rule.values) {
        for (final orientation in Side.values) {
          await tester.pumpWidget(
            _App(
              key: ValueKey((rule, orientation)),
              rule: rule,
              sfen: initialSfen(rule),
              orientation: orientation,
            ),
          );
          final geometry = tester.widget<Shogiboard>(find.byType(Shogiboard)).geometry;
          final board = tester.getRect(find.byKey(const ValueKey('board-container'))).inflate(0.01);
          final from = _pieces(
            tester,
          ).entries.firstWhere((e) => promote(rule, e.value.role) != null);
          for (final to in geometry.squares) {
            _state(tester).controller.pendingPromotion = NormalMove(from: from.key, to: to);
            await tester.pump();
            final choices = find.descendant(
              of: find.byType(PromotionSelector),
              matching: find.byType(PieceWidget),
            );
            expect(choices, findsNWidgets(2));
            for (final element in choices.evaluate()) {
              final rect = tester.getRect(find.byElementPredicate((e) => e == element));
              expect(board.contains(rect.topLeft) && board.contains(rect.bottomRight), isTrue);
              if ((element.widget as PieceWidget).piece != from.value) {
                expect(rect.center, offsetMoreOrLessEquals(_at(tester, to)));
              }
            }
          }
        }
      }
    });

    testWidgets('is forced for a dobutsu chick on the last rank', (tester) async {
      await tester.pumpWidget(
        const _App(rule: Rule.dobutsu, sfen: 'l2/2P/3/L2 b - 1', settings: _still),
      );
      final from = Square.parse('1b')!;
      final to = Square.parse('1a')!;
      await _tapSquare(tester, from);
      await _tapSquare(tester, to);
      expect(find.byType(PromotionSelector), findsNothing);
      expect(_state(tester).moves.single.$1, NormalMove(from: from, to: to, promotion: true));
    });

    testWidgets('is optional for a chushogi pawn on the last rank', (tester) async {
      await tester.pumpWidget(
        const _App(rule: Rule.chushogi, sfen: '5k6/P11/12/12/12/12/12/12/12/12/12/5K6 b - 1'),
      );
      await _tapSquare(tester, Square.parse('12b')!);
      await _tapSquare(tester, Square.parse('12a')!);
      expect(find.byType(PromotionSelector), findsOneWidget);
    });
  });

  group('Chushogi lion', () {
    const sfen = '5k6/12/12/12/12/3p8/2pN8/12/12/12/12/5K6 b - 1';
    final from = Square.parse('9g')!;
    final mid = Square.parse('9f')!;

    /// Plays the first step, and gives the board a position for the second one.
    Future<_AppState> firstStep(WidgetTester tester) async {
      await tester.pumpWidget(
        const _App(rule: Rule.chushogi, sfen: sfen, settings: _still, twoSteps: true),
      );
      await _tapSquare(tester, from);
      await _tapSquare(tester, mid);
      final state = _state(tester);
      expect(state.moves.single.$1, NormalMove(from: from, to: mid));
      expect(state.position.turn, Side.sente);
      expect(_pieces(tester)[mid], const Piece(side: Side.sente, role: Role.lion));
      return state;
    }

    testWidgets('can move twice', (tester) async {
      final state = await firstStep(tester);
      final to = Square.parse('10g')!;
      await _tapSquare(tester, mid);
      expect(_highlights(tester).moveDests, contains(to));
      await _tapSquare(tester, to);
      expect(state.lastMove, NormalMove(from: from, midStep: mid, to: to));
      expect(state.position.turn, Side.gote);
      expect(_highlights(tester).lastMove!.squares, [from, mid, to]);
    });

    testWidgets('can capture without moving', (tester) async {
      final state = await firstStep(tester);
      await _tapSquare(tester, mid);
      await _tapSquare(tester, from);
      expect(state.lastMove, NormalMove(from: from, midStep: mid, to: from));

      // the origin is highlighted only once
      final painter = _painter<HighlightsPainter>(tester)!;
      final color = painter.lastMoveDetails!.solidColor;
      expect(
        (Canvas canvas) => painter.paint(canvas, painter.geometry.size),
        paints
          ..rect(color: color, rect: painter.geometry.squareRect(from))
          ..rect(color: color, rect: painter.geometry.squareRect(mid)),
      );
      expect(
        (Canvas canvas) => painter.paint(canvas, painter.geometry.size),
        paintsExactlyCountTimes(#drawRect, 2),
      );
    });

    testWidgets('can stop after the first step by tapping it twice', (tester) async {
      final state = await firstStep(tester);
      await _tapSquare(tester, mid);
      expect(state.position.turn, Side.sente);
      await _tapSquare(tester, mid);
      expect(state.lastMove, NormalMove(from: from, to: mid));
      expect(state.position.turn, Side.gote);
      expect(_highlights(tester).selected, isNull);
    });

    testWidgets('can be selected by the app for the second step', (tester) async {
      await tester.pumpWidget(
        const _App(
          rule: Rule.chushogi,
          sfen: sfen,
          settings: _still,
          twoSteps: true,
          selectLion: true,
        ),
      );
      final state = _state(tester);
      final to = Square.parse('10g')!;
      await _tapSquare(tester, from);
      await _tapSquare(tester, mid);
      expect(_highlights(tester).selected, mid);
      expect(_highlights(tester).moveDests, contains(to));
      await _tapSquare(tester, to);
      expect(state.lastMove, NormalMove(from: from, midStep: mid, to: to));
      expect(_highlights(tester).selected, isNull);
    });

    testWidgets('a single tap stops after a selected first step', (tester) async {
      await tester.pumpWidget(
        const _App(
          rule: Rule.chushogi,
          sfen: sfen,
          settings: _still,
          twoSteps: true,
          selectLion: true,
        ),
      );
      final board = tester.getRect(find.byType(Shogiboard));
      final geometry = _painter<HighlightsPainter>(tester)!.geometry;
      Offset center(Square square) => board.topLeft + geometry.squareRect(square).center;

      // the first step is a drag this time
      await tester.dragFrom(center(from), center(mid) - center(from));
      await tester.pump();
      expect(_highlights(tester).selected, mid);
      await _tapSquare(tester, mid);
      expect(_state(tester).lastMove, NormalMove(from: from, to: mid));
      expect(_state(tester).position.turn, Side.gote);
    });
  });

  group('no unnecessary rebuilds', () {
    testWidgets('selecting a piece in hand rebuilds neither the board nor the hand', (
      tester,
    ) async {
      await tester.pumpWidget(const _App());
      final highlights = _painter<HighlightsPainter>(tester);
      final pieces = _painter<PiecesPainter>(tester);
      final hand = _handPainter(tester, senteGold);

      void expectNoRebuild() {
        expect(identical(_painter<HighlightsPainter>(tester), highlights), isTrue);
        expect(identical(_painter<PiecesPainter>(tester), pieces), isTrue);
        expect(identical(_handPainter(tester, senteGold), hand), isTrue);
      }

      await _tapHand(tester, senteGold);
      expect(hand.isSelected, isTrue);
      expectNoRebuild();
      await _tapHand(tester, senteGold);
      expect(hand.isSelected, isFalse);
      expectNoRebuild();
    });

    testWidgets('a drop rebuilds only the hand', (tester) async {
      await tester.pumpWidget(const _App());
      final pieces = _painter<PiecesPainter>(tester);
      final hand = _handPainter(tester, senteGold);
      final otherHand = _handPainter(tester, goteKnight);
      await _tapHand(tester, senteGold);
      await _tapSquare(tester, Sq.s5e);
      expect(identical(_painter<PiecesPainter>(tester), pieces), isTrue);
      expect(identical(_handPainter(tester, senteGold), hand), isFalse);
      expect(identical(_handPainter(tester, goteKnight), otherHand), isTrue);
      await tester.pumpAndSettle();
    });
  });
}

_AppState _state(WidgetTester tester) => tester.state(find.byType(_App));

GameData _gameOf(Rule rule, String sfen) {
  final position = parseSfen(rule, sfen).getOrThrow();
  return GameData(
    rule: rule,
    sfen: sfen,
    playerSide: PlayerSide.both,
    sideToMove: position.turn,
    validMoves: validMovesOf(position),
    validDrops: validDropsOf(position),
  );
}

/// A board between two hands.
class _App extends StatefulWidget {
  const _App({
    super.key,
    this.rule = Rule.shogi,
    this.sfen = _dropSfen,
    this.orientation = Side.sente,
    this.playerSide = PlayerSide.both,
    this.settings = const ShogiboardSettings(),
    this.axis = Axis.horizontal,
    this.validDrops,
    this.twoSteps = false,
    this.selectLion = false,
  });

  final Rule rule;
  final String sfen;
  final Side orientation;
  final PlayerSide playerSide;
  final ShogiboardSettings settings;
  final Axis axis;
  final ValidDrops? validDrops;

  /// Whether a move of the lion can have a second step.
  final bool twoSteps;

  /// Whether the app selects the lion after its first step.
  final bool selectLion;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  late final ShogiboardController controller;
  late Position position;
  MoveOrDrop? lastMove;
  NormalMove? firstStep;

  /// All the moves reported by the board.
  final List<(MoveOrDrop, {bool? viaDragAndDrop})> moves = [];

  @override
  void initState() {
    super.initState();
    position = parseSfen(widget.rule, widget.sfen).getOrThrow();
    controller = ShogiboardController(game: _game());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  GameData _game() => GameData(
    rule: widget.rule,
    sfen: makeSfen(position),
    playerSide: widget.playerSide,
    sideToMove: position.turn,
    validMoves: validMovesOf(position),
    validDrops: widget.validDrops ?? validDropsOf(position),
    lastMove: lastMove,
  );

  void play(MoveOrDrop move) {
    position = position.playUnchecked(move);
    lastMove = move;
    controller.updatePosition(_game());
  }

  void _onMove(MoveOrDrop move, {bool? viaDragAndDrop}) {
    moves.add((move, viaDragAndDrop: viaDragAndDrop));
    if (widget.twoSteps && move is NormalMove) {
      _onLionMove(move);
    } else {
      play(move);
    }
  }

  // This is the example of the documentation of Shogiboard.
  void _onLionMove(NormalMove move) {
    final chushogi = position as Chushogi;
    final first = firstStep;
    if (first != null) {
      firstStep = null;
      play(
        move.to == first.to ? first : NormalMove(from: first.from, midStep: first.to, to: move.to),
      );
      return;
    }
    final dests = chushogi.secondLionStepDests(move.from, move.to);
    if (dests.isEmpty) return play(move);
    firstStep = move;
    final pieces = readBoardSfen(Rule.chushogi, makeSfen(position));
    pieces[move.to] = pieces.remove(move.from)!;
    controller.updatePosition(
      GameData(
        rule: Rule.chushogi,
        sfen: writeBoardSfen(Rule.chushogi, pieces),
        playerSide: widget.playerSide,
        sideToMove: position.turn,
        validMoves: {
          move.to: {...dests.squares, move.to},
        },
        lastMove: move,
      ),
    );
    if (widget.selectLion) controller.selectSquare(move.to);
  }

  Widget _hand(Side side) => ShogiHand(
    controller: controller,
    side: side,
    orientation: widget.orientation,
    squareWidth: _squareWidth,
    axis: widget.axis,
    settings: widget.settings,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: Flex(
          direction: widget.axis == Axis.horizontal ? Axis.vertical : Axis.horizontal,
          children: [
            _hand(widget.orientation.opposite),
            Shogiboard(
              controller: controller,
              width: _squareWidth * dimensions(widget.rule).files,
              orientation: widget.orientation,
              settings: widget.settings,
              onMove: _onMove,
            ),
            _hand(widget.orientation),
          ],
        ),
      ),
    );
  }
}
