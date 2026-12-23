import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

const _sfen = '4k4/9/9/9/9/9/9/9/4K4 b G2Pn 1';

Widget _app(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: Center(child: child));

List<Role> _roles(WidgetTester tester) => [
  for (final piece in tester.widgetList<PieceWidget>(find.byType(PieceWidget))) piece.piece.role,
];

void main() {
  group('StaticShogiHand', () {
    testWidgets('has a place for each role', (tester) async {
      await tester.pumpWidget(
        _app(
          const StaticShogiHand(
            sfen: _sfen,
            side: Side.sente,
            orientation: Side.sente,
            squareWidth: 22,
          ),
        ),
      );
      expect(_roles(tester), handRoles(Rule.shogi).reversed);
      expect(tester.getSize(find.byType(StaticShogiHand)), const Size(7 * 22, 24));
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('only shows the pieces in hand if compact', (tester) async {
      await tester.pumpWidget(
        _app(
          const StaticShogiHand(
            sfen: _sfen,
            side: Side.sente,
            orientation: Side.sente,
            squareWidth: 22,
            compact: true,
          ),
        ),
      );
      expect(_roles(tester).toSet(), {Role.pawn, Role.gold});
      expect(find.text('2'), findsOneWidget);
      expect(tester.getSize(find.byType(StaticShogiHand)).height, 24);

      await tester.pumpWidget(
        _app(
          const StaticShogiHand(
            sfen: _sfen,
            side: Side.gote,
            orientation: Side.sente,
            squareWidth: 22,
            compact: true,
          ),
        ),
      );
      expect(_roles(tester), [Role.knight]);
      expect(tester.widget<PieceWidget>(find.byType(PieceWidget)).facingUp, isFalse);
    });

    testWidgets('scales down a compact hand that is too long', (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 60,
            child: StaticShogiHand(
              sfen: '4k4/9/9/9/9/9/9/9/4K4 b RBGSNL9P 1',
              side: Side.sente,
              orientation: Side.sente,
              squareWidth: 22,
              compact: true,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(StaticShogiHand)), const Size(60, 24));
    });
  });
}
