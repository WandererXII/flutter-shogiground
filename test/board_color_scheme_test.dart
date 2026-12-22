import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

void main() {
  group('ShogiboardColorScheme', () {
    test('implements hashCode/==', () {
      expect(ShogiboardColorScheme.natural, ShogiboardColorScheme.natural);
      expect(ShogiboardColorScheme.natural.hashCode, ShogiboardColorScheme.natural.hashCode);

      expect(ShogiboardColorScheme.natural, isNot(ShogiboardColorScheme.blue));
      expect(ShogiboardColorScheme.natural.hashCode, isNot(ShogiboardColorScheme.blue.hashCode));
    });

    test('copyWith', () {
      expect(ShogiboardColorScheme.natural.copyWith(), ShogiboardColorScheme.natural);

      expect(
        ShogiboardColorScheme.natural.copyWith(validMoves: const Color(0xFFFFFFFF)).validMoves,
        const Color(0xFFFFFFFF),
      );

      expect(
        ShogiboardColorScheme.natural.copyWith(board: ShogiboardColorScheme.blue.board).board,
        ShogiboardColorScheme.blue.board,
      );

      final copy = ShogiboardColorScheme.natural.copyWith(
        grid: const Color(0xFF111111),
        validPremoves: const Color(0xFF123456),
      );
      expect(copy.grid, const Color(0xFF111111));
      expect(copy.validPremoves, const Color(0xFF123456));
      // unchanged fields are preserved
      expect(copy.board, ShogiboardColorScheme.natural.board);
      expect(copy.boardImage, isNull);
      expect(copy.lastMove, ShogiboardColorScheme.natural.lastMove);
    });

    test('themes use all the board images, and only existing ones', () {
      final used =
          {
            for (final ShogiboardTheme(:colorScheme) in ShogiboardTheme.values) ...[
              colorScheme.boardImage?.assetName,
              colorScheme.flippedBoardImage?.assetName,
            ],
          }.nonNulls.toSet();
      final onDisk = Directory('assets/boards').listSync().map((file) => file.path).toSet();
      expect(used, onDisk);
    });
  });
}
