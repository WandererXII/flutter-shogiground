import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';
import 'package:shogiground/src/widgets/promotion.dart';
import 'package:shogiground/src/widgets/zoom.dart';

import '../test_utils.dart';

const _width = 360.0;
const _still = ShogiboardSettings(animationDuration: Duration.zero);

final _container = find.byKey(const ValueKey('board-container'));

/// The scale of the board on the screen.
double _scale(WidgetTester tester) => tester.getRect(_container).width / _geometry(tester).width;

ShogiboardGeometry _geometry(WidgetTester tester) =>
    tester.widget<Shogiboard>(find.byType(Shogiboard)).geometry;

/// The center of the square on the screen, which can be outside of the view.
Offset _at(WidgetTester tester, Square square) =>
    tester.getTopLeft(_container) + _geometry(tester).squareRect(square).center * _scale(tester);

/// The visible part of the board on the screen.
Rect _view(WidgetTester tester) => tester.getRect(find.byType(Shogiboard));

/// Puts two fingers on the board around the [center], moves them apart, then moves both by [pan].
Future<List<TestGesture>> _pinch(
  WidgetTester tester,
  Offset center, {
  double from = 40,
  double to = 40,
  Offset pan = Offset.zero,
  bool release = true,
}) async {
  Offset half(double span) => Offset(span / 2, 0);
  final left = await tester.startGesture(center - half(from), pointer: 11);
  final right = await tester.startGesture(center + half(from), pointer: 12);
  for (int i = 1; i <= 4; i++) {
    final span = from + (to - from) * i / 4;
    await left.moveTo(center - half(span));
    await right.moveTo(center + half(span));
  }
  for (int i = 1; i <= 4; i++) {
    await left.moveTo(center - half(to) + pan * (i / 4));
    await right.moveTo(center + half(to) + pan * (i / 4));
  }
  if (release) {
    await left.up();
    await right.up();
  }
  await tester.pump();
  return [left, right];
}

void main() {
  late ShogiboardController controller;
  late List<MoveOrDrop> moves;

  GameData gameOf(String sfen, {Rule rule = Rule.shogi, PlayerSide playerSide = PlayerSide.both}) {
    final position = parseSfen(rule, sfen).getOrThrow();
    return GameData(
      rule: rule,
      sfen: sfen,
      playerSide: playerSide,
      sideToMove: position.turn,
      validMoves: validMovesOf(position),
      validDrops: validDropsOf(position),
    );
  }

  Future<void> pumpBoard(
    WidgetTester tester, {
    ShogiboardSettings settings = _still,
    Side orientation = Side.sente,
    double width = _width,
    bool hand = false,
    ScrollController? scrollController,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          controller: scrollController,
          physics: scrollController == null ? const NeverScrollableScrollPhysics() : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Shogiboard(
                controller: controller,
                width: width,
                orientation: orientation,
                settings: settings,
                onMove: (move, {viaDragAndDrop}) => moves.add(move),
              ),
              if (hand)
                ShogiHand(
                  controller: controller,
                  side: orientation,
                  orientation: orientation,
                  squareWidth: 40,
                  settings: settings,
                ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    );
  }

  void create(GameData game) {
    controller = ShogiboardController(game: game);
    addTearDown(controller.dispose);
  }

  setUp(() {
    moves = [];
    create(gameOf(kInitialSfen));
  });

  Square? selected() => controller.highlightNotifier.selected;

  group('Zoom gesture', () {
    testWidgets('zooms around the middle of the fingers', (tester) async {
      await pumpBoard(tester);
      final center = _at(tester, Sq.s6d);
      await _pinch(tester, center, to: 80);
      expect(_scale(tester), closeTo(2, 0.001));
      expect(_at(tester, Sq.s6d), within(distance: 0.01, from: center));
      // the space taken by the board does not change
      expect(tester.getSize(find.byType(Shogiboard)).width, _width);
    });

    testWidgets('pans with two fingers, up to the edges', (tester) async {
      await pumpBoard(tester);
      await _pinch(tester, _view(tester).center, to: 80);
      final before = _at(tester, Sq.s5e);
      await _pinch(tester, _view(tester).center, pan: const Offset(30, -20));
      expect(_scale(tester), closeTo(2, 0.001));
      expect(_at(tester, Sq.s5e), within(distance: 0.01, from: before + const Offset(30, -20)));

      await _pinch(tester, _view(tester).center, pan: const Offset(1000, 1000));
      expect(tester.getTopLeft(_container), within(distance: 0.01, from: _view(tester).topLeft));
    });

    testWidgets('zooms out to the whole board, and has a largest scale', (tester) async {
      await pumpBoard(tester);
      await _pinch(tester, _at(tester, Sq.s8b), from: 20, to: 300);
      expect(_scale(tester), closeTo(9 / 4, 0.001));
      await _pinch(tester, _view(tester).center, from: 300, to: 20);
      expect(controller.zoomNotifier.value, BoardZoom.none);

      controller.updatePosition(gameOf(initialSfen(Rule.chushogi), rule: Rule.chushogi));
      await tester.pump();
      await _pinch(tester, _view(tester).center, from: 20, to: 300);
      expect(_scale(tester), closeTo(3, 0.001));
    });

    testWidgets('a tiny zoom is not kept', (tester) async {
      await pumpBoard(tester);
      await _pinch(tester, _view(tester).center, from: 100, to: 103);
      expect(_scale(tester), 1);
    });

    testWidgets('a third finger does not make the board jump', (tester) async {
      await pumpBoard(tester);
      final [left, right] = await _pinch(tester, _view(tester).center, to: 80, release: false);
      final third = await tester.startGesture(_view(tester).topLeft + const Offset(10, 10));
      await left.up();
      await tester.pump();
      expect(_scale(tester), closeTo(2, 0.001));
      final center = _at(tester, Sq.s5e);
      await right.moveBy(const Offset(4, 0));
      await tester.pump();
      expect((_at(tester, Sq.s5e) - center).distance, lessThan(10));
      await right.up();
      await third.up();
      expect(moves, isEmpty);
    });

    testWidgets('can be disabled', (tester) async {
      await pumpBoard(tester, settings: _still.copyWith(enableZoom: false));
      await _pinch(tester, _view(tester).center, to: 80);
      expect(_scale(tester), 1);

      // disabling it while zoomed shows the whole board
      await pumpBoard(tester);
      await _pinch(tester, _view(tester).center, to: 80);
      expect(_scale(tester), greaterThan(1));
      await pumpBoard(tester, settings: _still.copyWith(enableZoom: false));
      expect(_scale(tester), 1);
      await pumpBoard(tester);
      expect(_scale(tester), 1);
    });

    testWidgets('works on a non-interactive board', (tester) async {
      controller.updatePosition(gameOf(kInitialSfen, playerSide: PlayerSide.none));
      await pumpBoard(tester);
      await _pinch(tester, _view(tester).center, to: 80);
      expect(_scale(tester), closeTo(2, 0.001));
    });

    testWidgets('works with a border, which is a part of the board', (tester) async {
      await pumpBoard(tester, settings: _still.copyWith(enableBorder: true));
      final center = _at(tester, Sq.s5g);
      await _pinch(tester, center, to: 80);
      expect(_at(tester, Sq.s5g), within(distance: 0.01, from: center));
      await tester.tapAt(_at(tester, Sq.s5g));
      await tester.tapAt(_at(tester, Sq.s5f));
      expect(moves, [const NormalMove(from: Sq.s5g, to: Sq.s5f)]);

      // both fingers on the border
      controller.resetZoom();
      await tester.pump();
      final corner = _view(tester).topLeft + const Offset(2, 2);
      final a = await tester.startGesture(corner, pointer: 21);
      final b = await tester.startGesture(corner + const Offset(100, 0), pointer: 22);
      await b.moveBy(const Offset(100, 0));
      await a.up();
      await b.up();
      await tester.pump();
      expect(_scale(tester), closeTo(2, 0.001));
      expect(moves, hasLength(1));
      expect(selected(), isNull);
    });

    testWidgets('does not scroll a parent, one finger does', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpBoard(tester, scrollController: scroll);
      await _pinch(tester, _view(tester).center, to: 80, pan: const Offset(0, -60));
      expect(scroll.offset, 0);
      expect(_scale(tester), closeTo(2, 0.001));

      await tester.dragFrom(_view(tester).center, const Offset(0, -60));
      await tester.pump();
      expect(scroll.offset, greaterThan(0));
    });
  });

  group('Zoom and the state of the board', () {
    testWidgets('is kept with a new position, and reset by the app or a new variant', (
      tester,
    ) async {
      await pumpBoard(tester);
      await _pinch(tester, _view(tester).center, to: 80);
      controller.updatePosition(gameOf('4k4/9/9/9/9/9/9/9/4K4 b - 1'));
      await tester.pump();
      expect(_scale(tester), closeTo(2, 0.001));

      controller.resetZoom();
      await tester.pump();
      expect(_scale(tester), 1);

      await _pinch(tester, _view(tester).center, to: 80);
      controller.updatePosition(gameOf(initialSfen(Rule.minishogi), rule: Rule.minishogi));
      await tester.pump();
      expect(_scale(tester), 1);
    });

    testWidgets('shows the same squares after a flip or a resize', (tester) async {
      await pumpBoard(tester);
      await _pinch(tester, _at(tester, Sq.s2c), to: 80, pan: const Offset(-10, 10));
      final before = _at(tester, Sq.s2c) - _view(tester).topLeft;
      await pumpBoard(tester, width: _width / 2);
      expect(_at(tester, Sq.s2c) - _view(tester).topLeft, within(distance: 0.01, from: before / 2));
      await pumpBoard(tester, orientation: Side.gote);
      expect(_view(tester).bottomRight - _at(tester, Sq.s2c), within(distance: 0.01, from: before));
    });
  });

  group('Zoomed board', () {
    testWidgets('plays by tap and by drag', (tester) async {
      await pumpBoard(tester);
      await _pinch(tester, _at(tester, Sq.s7g), to: 80);
      await tester.tapAt(_at(tester, Sq.s7g));
      expect(selected(), Sq.s7g);
      await tester.tapAt(_at(tester, Sq.s7f));
      final from = _at(tester, Sq.s8g);
      await tester.dragFrom(from, _at(tester, Sq.s8f) - from);
      expect(moves, const [
        NormalMove(from: Sq.s7g, to: Sq.s7f),
        NormalMove(from: Sq.s8g, to: Sq.s8f),
      ]);
    });

    testWidgets('a piece can not be dropped on a hidden square', (tester) async {
      create(gameOf('4k4/9/9/9/9/9/9/9/4K4 b G 1'));
      await pumpBoard(tester, hand: true);
      final hand = find.byWidgetPredicate((w) => w is PieceWidget && w.piece == senteGold);
      final from = tester.getCenter(hand);
      await _pinch(tester, _view(tester).topLeft + const Offset(30, 30), to: 80);

      // the hidden rank is below the view, where the hand is
      final hiddenSquare = _at(tester, Sq.s9f);
      expect(_view(tester).contains(hiddenSquare), isFalse);
      await tester.dragFrom(from, hiddenSquare - from);
      expect(moves, isEmpty);

      await tester.dragFrom(from, _at(tester, Sq.s8b) - from);
      expect(moves, [const DropMove(role: Role.gold, to: Sq.s8b)]);
    });

    testWidgets('shows both choices of a promotion', (tester) async {
      create(gameOf('4k4/9/9/6S2/9/9/9/9/4K4 b - 1'));
      for (final border in [false, true]) {
        await pumpBoard(tester, settings: _still.copyWith(enableBorder: border));
        // the destination is on the last visible rank
        await _pinch(tester, _at(tester, Sq.s3c), to: 80);
        await _pinch(
          tester,
          _view(tester).center,
          pan: Offset(0, _view(tester).bottom - _at(tester, Sq.s3c).dy - 10),
        );
        controller.selectSquare(Sq.s3d);
        await tester.tapAt(_at(tester, Sq.s3c));
        await tester.pump();
        final choices = find.descendant(
          of: find.byType(PromotionSelector),
          matching: find.byType(PieceWidget),
        );
        expect(choices, findsNWidgets(2));
        for (int i = 0; i < 2; i++) {
          final rect = tester.getRect(choices.at(i));
          expect(_view(tester).inflate(0.01).contains(rect.topLeft), isTrue);
          expect(_view(tester).inflate(0.01).contains(rect.bottomRight), isTrue);
        }

        // the user can still zoom before choosing
        await _pinch(tester, _view(tester).center, from: 80, to: 60);
        expect(controller.pendingPromotion, isNotNull);
        await tester.tap(choices.last);
        await tester.pump();
        expect(moves.removeLast(), isA<NormalMove>());
        controller.resetZoom();
        await tester.pump();
      }
    });
  });

  group('The first finger of a zoom', () {
    testWidgets('does not play a move and keeps the selection', (tester) async {
      await pumpBoard(tester);
      await tester.tapAt(_at(tester, Sq.s5g));
      expect(selected(), Sq.s5g);
      final dests = controller.highlightNotifier.moveDests;

      // on a destination, on another piece, on the same piece, and on an empty square
      for (final square in [Sq.s5f, Sq.s4g, Sq.s5g, Sq.s5e]) {
        final a = await tester.startGesture(_at(tester, square), pointer: 21);
        final b = await tester.startGesture(_at(tester, Sq.s8d), pointer: 22);
        await a.moveBy(const Offset(5, 5));
        await a.up();
        // the remaining finger does nothing, and the zoom can go on with a new one
        await b.moveBy(const Offset(5, 5));
        final c = await tester.startGesture(_at(tester, Sq.s6g), pointer: 23);
        await b.up();
        await c.up();
        await tester.pump();
        expect(selected(), Sq.s5g, reason: '$square');
        expect(controller.highlightNotifier.moveDests, dests);
        controller.resetZoom();
        await tester.pump();
      }
      expect(moves, isEmpty);

      await tester.tapAt(_at(tester, Sq.s5f));
      expect(moves, const [NormalMove(from: Sq.s5g, to: Sq.s5f)]);
    });

    testWidgets('keeps the selected piece in hand', (tester) async {
      create(gameOf('4k4/9/9/9/9/9/9/9/4K4 b G 1'));
      await pumpBoard(tester, hand: true);
      await tester.tap(find.byWidgetPredicate((w) => w is PieceWidget && w.piece == senteGold));
      expect(controller.selectedHandPiece, senteGold);
      await _pinch(tester, _at(tester, Sq.s5e), to: 80);
      expect(controller.selectedHandPiece, senteGold);
      expect(moves, isEmpty);
      await tester.tapAt(_at(tester, Sq.s5e));
      expect(moves, [const DropMove(role: Role.gold, to: Sq.s5e)]);
    });

    testWidgets('keeps the premove and the drawn shapes', (tester) async {
      controller.updatePosition(gameOf(kInitialSfen, playerSide: PlayerSide.gote));
      await pumpBoard(tester);
      const premove = NormalMove(from: Sq.s5c, to: Sq.s5d);
      const shape = Circle(color: Color(0xFF00FF00), orig: Sq.s1a);
      controller.toggleDrawnShape(shape);
      controller.premove = premove;
      for (final square in [Sq.s5e, Sq.s5c]) {
        await _pinch(tester, _at(tester, square), from: 10, to: 20);
        expect(controller.premove, premove);
        expect(controller.drawnShapes, [shape]);
        controller.resetZoom();
        await tester.pump();
      }
      // a tap still cancels it
      await tester.tapAt(_at(tester, Sq.s5e));
      expect(controller.premove, isNull);
    });

    testWidgets('draws nothing', (tester) async {
      await pumpBoard(
        tester,
        settings: _still.copyWith(drawShape: const DrawShapeOptions(enable: true)),
      );
      await _pinch(tester, _view(tester).center, to: 80);
      expect(controller.drawnShapes, isEmpty);
      expect(_scale(tester), closeTo(2, 0.001));
      await tester.tapAt(_at(tester, Sq.s5e));
      expect(controller.drawnShapes.single, isA<Circle>().having((c) => c.orig, 'orig', Sq.s5e));
    });

    testWidgets('only a touch waits for a second finger', (tester) async {
      await pumpBoard(tester);
      controller.selectSquare(Sq.s5g);
      final mouse = await tester.startGesture(_at(tester, Sq.s5f), kind: PointerDeviceKind.mouse);
      expect(moves, hasLength(1));
      await mouse.up();
    });
  });
}
