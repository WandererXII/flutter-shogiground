import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

void main() {
  const border = BoardBorder(width: 12, color: Color(0xFF000000));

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
            border: border,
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
      expect(tester.getRect(rank(label)).width, lessThanOrEqualTo(border.width + 0.01));
    }
  });

  testWidgets('labels of a large board keep their size', (tester) async {
    await tester.pumpWidget(board(384));
    expect(tester.getRect(file('十二')).size, const Size(24, 12));
    // Stacked in the narrow border.
    expect(tester.getRect(rank('十二')).size, const Size(12, 24));
  });
}
