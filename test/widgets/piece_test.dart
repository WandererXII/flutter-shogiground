import 'package:dartshogi/dartshogi.dart' show Rule;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

import '../test_utils.dart';

void main() {
  Widget piece({bool blindfoldMode = false, bool facingUp = true}) => Center(
    child: PieceWidget(
      piece: sentePawn,
      size: const Size(22, 24),
      pieceAssets: kDefaultPieceAssets,
      blindfoldMode: blindfoldMode,
      facingUp: facingUp,
    ),
  );

  Future<void> load(WidgetTester tester) async {
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
  }

  setUp(ShogigroundImages.instance.clear);

  testWidgets('PieceWidget shows its image once it is loaded', (tester) async {
    await tester.pumpWidget(piece());
    expect(find.byType(RawImage), findsNothing);
    await load(tester);
    expect(find.byType(RawImage), findsOneWidget);

    // Another image is loaded too.
    await tester.pumpWidget(piece(facingUp: false));
    await load(tester);
    expect(find.byType(RawImage), findsOneWidget);

    // A cached image is shown in the first frame.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(piece());
    expect(find.byType(RawImage), findsOneWidget);
  });

  testWidgets('PieceWidget with a missing image stays transparent', (tester) async {
    await tester.pumpWidget(
      const Center(
        child: PieceWidget(
          piece: sentePawn,
          size: Size(22, 24),
          pieceAssets: PieceAssets.directory('missing', rule: Rule.shogi),
        ),
      ),
    );
    await load(tester);
    expect(find.byType(RawImage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PieceWidget loads its image when blindfold mode ends', (tester) async {
    await tester.pumpWidget(piece(blindfoldMode: true));
    await load(tester);
    expect(ShogigroundImages.instance.keys, isEmpty);

    await tester.pumpWidget(piece());
    await load(tester);
    expect(find.byType(RawImage), findsOneWidget);
  });
}
