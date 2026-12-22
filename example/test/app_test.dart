import 'package:board_example/main.dart';
import 'package:board_example/settings.dart';
import 'package:dartshogi/dartshogi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

void main() {
  tearDown(() => appSettings.value = const AppSettings());

  Future<void> open(WidgetTester tester, String page,
      {Size size = const Size(360, 780)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 32, bottom: 16);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ExampleApp());
    await tester.tap(find.text(page));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, Rule rule) async {
    await tester.tap(find.byType(RulePicker));
    await tester.pumpAndSettle();
    await tester.tap(find.text(rule.name).last);
    await tester.pumpAndSettle();
  }

  void expectOnScreen(WidgetTester tester, Finder finder) {
    for (final element in finder.evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      expect(rect.top >= 0 && rect.bottom <= 780, isTrue, reason: '$rect');
      expect(rect.left >= -0.01 && rect.right <= 360.01, isTrue,
          reason: '$rect');
    }
  }

  for (final border in [false, true]) {
    testWidgets('boards and hands fit the screen, border: $border',
        (tester) async {
      appSettings.value = AppSettings(border: border);
      await open(tester, 'Play');
      for (final rule in Rule.values) {
        await choose(tester, rule);
        expect(tester.takeException(), isNull, reason: rule.name);
        expect(find.byType(ShogiHand), findsNWidgets(2));
        expectOnScreen(tester, find.byType(Shogiboard));
        expectOnScreen(tester, find.byType(ShogiHand));
      }
    });

    testWidgets('the editor fits the screen, border: $border', (tester) async {
      appSettings.value = AppSettings(border: border);
      await open(tester, 'Editor');
      for (final rule in Rule.values) {
        await choose(tester, rule);
        expect(tester.takeException(), isNull, reason: rule.name);
        expectOnScreen(tester, find.byType(ShogiboardEditor));
        expectOnScreen(tester, find.byKey(const ValueKey('sfen')));
      }
    });
  }

  for (final border in [false, true]) {
    for (final page in ['Play', 'Editor']) {
      testWidgets('$page fits a phone in landscape, border: $border',
          (tester) async {
        appSettings.value = AppSettings(border: border);
        await open(tester, page, size: const Size(780, 360));
        final board = page == 'Play'
            ? find.byType(Shogiboard)
            : find.byType(ShogiboardEditor);
        const screen = Rect.fromLTWH(0, 0, 780, 360);
        void expectInside(Finder finder) {
          final rect = tester.getRect(finder);
          expect(screen.expandToInclude(rect), screen, reason: '$rect');
        }

        for (final rule in Rule.values) {
          await choose(tester, rule);
          expect(tester.takeException(), isNull, reason: rule.name);
          // Dobutsu is much taller than wide.
          expect(tester.getSize(board).height, greaterThan(180),
              reason: rule.name);
          expectInside(board);
          if (page == 'Play') {
            final hands = find.byType(ShogiHand);
            for (int i = 0; i < hands.evaluate().length; i++) {
              expectInside(hands.at(i));
              expect(
                  tester.getRect(hands.at(i)).overlaps(tester.getRect(board)),
                  isFalse,
                  reason: rule.name);
            }
          } else {
            expectInside(find.byKey(const ValueKey('sfen')));
          }
        }
      });
    }
  }

  testWidgets('a chushogi lion moves twice', (tester) async {
    await open(tester, 'Play');
    await choose(tester, Rule.chushogi);
    final geometry =
        tester.widget<Shogiboard>(find.byType(Shogiboard)).geometry;
    final origin = tester.getTopLeft(find.byType(Shogiboard));
    Future<void> tap(String square) async {
      await tester
          .tapAt(origin + geometry.squareRect(Square.parse(square)!).center);
      await tester.pumpAndSettle();
    }

    final controller =
        tester.widget<Shogiboard>(find.byType(Shogiboard)).controller;
    // The sente lion jumps over its pieces to get some room.
    await tap('7j');
    await tap('8h');
    await tap('1d');
    await tap('1e');
    // After the first step the turn is not over, and the lion stays selected.
    await tap('8h');
    await tap('8g');
    expect(find.textContaining('Second step'), findsOneWidget);
    expect(controller.game.sideToMove, Side.sente);
    // Tapping it again ends the turn.
    await tap('8g');
    expect(controller.game.sideToMove, Side.gote);
    expect(controller.lastMove,
        NormalMove(from: Square.parse('8h')!, to: Square.parse('8g')!));
  });

  testWidgets('the editor gives the SFEN', (tester) async {
    await open(tester, 'Editor');
    String sfen() =>
        tester.widget<Text>(find.byKey(const ValueKey('sfen'))).data!;
    expect(sfen(), initialSfen(Rule.shogi));
    await tester.tap(find.byTooltip('Clear'));
    await tester.tap(find.byKey(const ValueKey('hand-sente-pawn')));
    await tester.pump();
    expect(sfen(), '9/9/9/9/9/9/9/9/9 b P 1');
  });

  testWidgets('the opponent replies and the premove is played', (tester) async {
    await open(tester, 'Premoves');
    final board = find.byType(Shogiboard);
    final geometry = tester.widget<Shogiboard>(board).geometry;
    final origin = tester.getTopLeft(board);
    Future<void> tap(String square) async {
      await tester
          .tapAt(origin + geometry.squareRect(Square.parse(square)!).center);
      await tester.pump(const Duration(milliseconds: 300));
    }

    await tap('7g');
    await tap('7f');
    await tap('2g');
    await tap('2f');
    final controller = tester.widget<Shogiboard>(board).controller;
    expect(controller.premove,
        NormalMove(from: Square.parse('2g')!, to: Square.parse('2f')!));
    await tester.pump(const Duration(seconds: 2));
    expect(controller.premove, isNull);
    expect(controller.pieces[Square.parse('2f')!], isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('thumbnails and settings open', (tester) async {
    await open(tester, 'Thumbnails');
    expect(find.byType(StaticShogiboard), findsWidgets);
    await tester.drag(find.byType(GridView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Board theme'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
