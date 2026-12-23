import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

void main() {
  Widget board(double width) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Align(
        alignment: Alignment.topLeft,
        child: ShogiboardEditor(
          width: width,
          rule: Rule.chushogi,
          orientation: Side.sente,
          pieces: const {},
          settings: const ShogiboardSettings(
            enableBorder: true,
            fileNotation: CoordinateNotation.japanese,
            rankNotation: CoordinateNotation.japanese,
          ),
        ),
      ),
    ),
  );

  // The first of each label is the file, at the top.
  Finder file(String label) => find.text(label).first;
  Finder rank(String label) => find.text(label).last;

  testWidgets('labels of a small board are scaled down to fit', (tester) async {
    await tester.pumpWidget(board(126));
    final geometry = tester.widget<ShogiboardEditor>(find.byType(ShogiboardEditor)).geometry;
    for (final label in ['一', '十', '十一', '十二']) {
      expect(tester.getSize(file(label)).height, 12, reason: 'one line');
      expect(tester.getRect(file(label)).width, lessThanOrEqualTo(geometry.squareWidth + 0.01));
      expect(tester.getRect(rank(label)).height, lessThanOrEqualTo(geometry.squareHeight + 0.01));
      expect(tester.getRect(rank(label)).width, lessThanOrEqualTo(geometry.borderWidth + 0.01));
    }
  });

  testWidgets('labels of a large board keep their size', (tester) async {
    await tester.pumpWidget(board(960));
    expect(tester.getRect(file('十二')).size, const Size(24, 12));
    // Stacked in the narrow border.
    expect(tester.getSize(rank('十二')).height, 24);
  });

  testWidgets('has the proportions of a traditional board', (tester) async {
    const board = ShogiboardEditor(
      width: 330,
      orientation: Side.sente,
      pieces: {},
      settings: ShogiboardSettings(enableBorder: true),
    );
    // 2.5 bu for a board of 110 bu
    expect(board.geometry.borderWidth, closeTo(7.5, 0.001));
    expect(board.geometry.width, closeTo(315, 0.001));
  });

  testWidgets('the board and its border are a single surface', (tester) async {
    for (final scheme in [ShogiboardColorScheme.blue, ShogiboardColorScheme.wood]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: StaticShogiboard(
              width: 330,
              orientation: Side.sente,
              sfen: '9/9/9/9/9/9/9/9/9',
              settings: StaticShogiboardSettings(
                colorScheme: scheme,
                enableBorder: true,
                enableCoordinates: true,
              ),
            ),
          ),
        ),
      );
      final surface = find.descendant(
        of: find.byType(ShogiboardBackground),
        matching: find.byType(scheme.boardImage != null ? Image : ColoredBox),
      );
      expect(surface, findsOneWidget);
      expect(tester.getRect(surface), tester.getRect(find.byType(StaticShogiboard)));
      final label = tester.widget<Text>(find.text('9').first);
      expect(label.style!.color, scheme.coordinates ?? scheme.grid);
    }
  });

  testWidgets('the squares of an editor are where they are painted', (tester) async {
    final edited = <Square>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ShogiboardEditor(
            width: 330,
            orientation: Side.sente,
            pieces: const {},
            pointerMode: EditorPointerMode.edit,
            settings: const ShogiboardSettings(enableBorder: true),
            onEditedSquare: edited.add,
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(9, 9));
    await tester.tapAt(const Offset(41, 9));
    await tester.tapAt(const Offset(44, 9));
    // On the border.
    await tester.tapAt(const Offset(5, 5));
    expect(edited, [Square.parse('9a'), Square.parse('9a'), Square.parse('8a')]);
  });
}
