import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dartshogi/dartshogi.dart';
import 'package:shogiground/shogiground.dart';

import '../test_utils.dart';

const squareSize = Size(22, 24);
const squareWidth = 22.0;
final geometry = ShogiboardGeometry.fromRule(Rule.shogi, width: 198, orientation: Side.sente);

/// Installs a distinct fake image for each piece asset so the painters actually
/// issue `drawImageRect` calls, and registers a tear-down that evicts them.
Future<void> _installFakePieceImages() async {
  final pieceAssets = const ShogiboardSettings().pieceAssets;
  for (final asset in pieceAssets.values) {
    ShogigroundImages.instance.add(asset, await createSolidImage());
  }
  addTearDown(() {
    for (final asset in pieceAssets.values) {
      ShogigroundImages.instance.evict(asset);
    }
  });
}

/// Wraps a painter so the `paints` matcher can drive its [CustomPainter.paint].
void Function(Canvas) _paintOf(CustomPainter painter) =>
    (Canvas canvas) => painter.paint(canvas, geometry.size);

// Distinct opaque highlight colors so `paints` color assertions are unambiguous.
const _lastMoveColor = Color(0xFFAA0000);
const _selectedColor = Color(0xFF00AA00);
const _validMoveColor = Color(0xFF0000AA);
const _premoveColor = Color(0xFFAAAA00);

/// The destination rect a piece/highlight on [square] occupies, sente orientation.
Rect _squareRect(Square square) =>
    Rect.fromLTWH((8 - square.file) * 22.0, square.rank * 24.0, 22.0, 24.0);

void main() {
  group('PiecesPainter paint() logic', () {
    PiecesPainter buildPainter({
      required Map<Square, Piece> pieces,
      Map<Square, ({Piece piece, Square from})> translatingPieces = const {},
      Square? draggedPieceSquare,
      NormalMove? pendingPromotion,
      bool blindfoldMode = false,
    }) {
      return PiecesPainter(
        piecesNotifier: ValueNotifier(pieces),
        translatingPiecesNotifier: ValueNotifier(translatingPieces),
        pieceAssets: const ShogiboardSettings().pieceAssets,
        geometry: geometry,
        draggedPieceSquareNotifier: ValueNotifier<Square?>(draggedPieceSquare),
        gameNotifier: ValueNotifier<GameData?>(null),
        pendingPromotionNotifier: ValueNotifier<NormalMove?>(pendingPromotion),
        blindfoldMode: blindfoldMode,
        pieceOrientationBehavior: PieceOrientationBehavior.opponentUpsideDown,
        imagesLoaded: true,
      );
    }

    testWidgets('draws each piece into its own square rect', (tester) async {
      await _installFakePieceImages();
      final pieceAssets = const ShogiboardSettings().pieceAssets;
      final sentePawnImage = ShogigroundImages.instance.get(
        pieceAssets.assetFor(sentePawn, facingUp: true),
      );
      final goteKnightImage = ShogigroundImages.instance.get(
        pieceAssets.assetFor(goteKnight, facingUp: false),
      );

      final painter = buildPainter(pieces: {Sq.s5f: sentePawn, Sq.s6e: goteKnight});

      expect(
        (Canvas canvas) => painter.paint(canvas, geometry.size),
        paints
          ..drawImageRect(destination: _squareRect(Sq.s5f), image: sentePawnImage)
          ..drawImageRect(destination: _squareRect(Sq.s6e), image: goteKnightImage),
      );
    });

    testWidgets('skips dragged, translating and promoting squares', (tester) async {
      await _installFakePieceImages();

      final painter = buildPainter(
        pieces: {
          Sq.s5f: sentePawn, // drawn here
          Sq.s2i: senteKnight, // dragged -> skipped
          Sq.s9a: goteRook, // translating -> skipped
          Sq.s4d: senteSilver, // pending promotion -> skipped
        },
        translatingPieces: {Sq.s9a: (from: Sq.s9b, piece: goteRook)},
        draggedPieceSquare: Sq.s2i,
        pendingPromotion: const NormalMove(from: Sq.s4d, to: Sq.s4c),
      );
      void paintCall(Canvas canvas) => painter.paint(canvas, geometry.size);

      // Only 5f is left for the static painter to draw.
      expect(paintCall, paintsExactlyCountTimes(#drawImageRect, 1));
      expect(paintCall, paints..drawImageRect(destination: _squareRect(Sq.s5f)));
      expect(paintCall, isNot(paints..drawImageRect(destination: _squareRect(Sq.s2i))));
    });

    testWidgets('paints nothing in blindfold mode', (tester) async {
      await _installFakePieceImages();

      final painter = buildPainter(
        pieces: {Sq.s5f: sentePawn, Sq.s6e: goteKnight},
        blindfoldMode: true,
      );

      expect((Canvas canvas) => painter.paint(canvas, geometry.size), paintsNothing);
    });
  });

  group('piece facing', () {
    // The painters must pick the art that faces the right way, for each side.
    for (final orientation in Side.values) {
      for (final sideToMove in Side.values) {
        for (final behavior in PieceOrientationBehavior.values) {
          testWidgets('$behavior, orientation: $orientation, to move: $sideToMove', (tester) async {
            await _installFakePieceImages();
            final painter = PiecesPainter(
              piecesNotifier: ValueNotifier({Sq.s5g: sentePawn, Sq.s5c: gotePawn}),
              translatingPiecesNotifier: ValueNotifier(const {}),
              pieceAssets: kDefaultPieceAssets,
              geometry: ShogiboardGeometry.fromRule(
                Rule.shogi,
                width: 198,
                orientation: orientation,
              ),
              draggedPieceSquareNotifier: null,
              gameNotifier: ValueNotifier(
                GameData(
                  sfen: '',
                  playerSide: PlayerSide.both,
                  sideToMove: sideToMove,
                  validMoves: const {},
                ),
              ),
              pendingPromotionNotifier: ValueNotifier(null),
              blindfoldMode: false,
              pieceOrientationBehavior: behavior,
              imagesLoaded: true,
            );
            final (senteUp, goteUp) = switch (behavior) {
              PieceOrientationBehavior.facingUser => (true, true),
              PieceOrientationBehavior.opponentUpsideDown => (
                orientation == Side.sente,
                orientation == Side.gote,
              ),
              PieceOrientationBehavior.sideToPlay => (
                sideToMove == orientation,
                sideToMove == orientation,
              ),
            };
            ui.Image? imageOf(Piece piece, bool facingUp) => ShogigroundImages.instance.get(
              kDefaultPieceAssets.assetFor(piece, facingUp: facingUp),
            );
            expect(
              _paintOf(painter),
              paints
                ..drawImageRect(image: imageOf(sentePawn, senteUp))
                ..drawImageRect(image: imageOf(gotePawn, goteUp)),
            );
          });
        }
      }
    }
  });

  group('TranslatingPiecesPainter paint() logic', () {
    TranslatingPiecesPainter buildPainter({
      required Map<Square, ({Piece piece, Square? from})> translatingPieces,
      required double t,
      bool blindfoldMode = false,
    }) {
      return TranslatingPiecesPainter(
        translatingPiecesNotifier: ValueNotifier(translatingPieces),
        geometry: geometry,
        pieceAssets: const ShogiboardSettings().pieceAssets,
        blindfoldMode: blindfoldMode,
        pieceOrientationBehavior: PieceOrientationBehavior.opponentUpsideDown,
        gameNotifier: ValueNotifier<GameData?>(null),
        animation: AlwaysStoppedAnimation<double>(t),
      );
    }

    // A knight in flight 8i -> 7g (changes both file and rank).
    const knightInFlight = {Sq.s7g: (from: Sq.s8i, piece: senteKnight)};

    testWidgets('draws the piece on its origin square at t=0', (tester) async {
      await _installFakePieceImages();
      final painter = buildPainter(translatingPieces: knightInFlight, t: 0.0);

      expect(_paintOf(painter), paints..drawImageRect(destination: _squareRect(Sq.s8i)));
    });

    testWidgets('draws the piece on its destination square at t=1', (tester) async {
      await _installFakePieceImages();
      final painter = buildPainter(translatingPieces: knightInFlight, t: 1.0);

      expect(_paintOf(painter), paints..drawImageRect(destination: _squareRect(Sq.s7g)));
    });

    testWidgets('interpolates the destination rect at t=0.5', (tester) async {
      await _installFakePieceImages();
      final painter = buildPainter(translatingPieces: knightInFlight, t: 0.5);

      // Halfway between 8i (22, 192) and 7g (44, 144).
      expect(
        _paintOf(painter),
        paints..drawImageRect(destination: const Offset(33, 168) & squareSize),
      );
    });

    testWidgets('a dropped piece shrinks to the size of its square', (tester) async {
      await _installFakePieceImages();
      const dropped = {Sq.s7g: (from: null, piece: senteKnight)};

      final rect = _squareRect(Sq.s7g);
      expect(
        _paintOf(buildPainter(translatingPieces: dropped, t: 0.5)),
        paints..drawImageRect(
          destination: Rect.fromCenter(
            center: rect.center,
            width: rect.width * 1.15,
            height: rect.height * 1.15,
          ),
        ),
      );
      expect(
        _paintOf(buildPainter(translatingPieces: dropped, t: 1.0)),
        paints..drawImageRect(destination: rect),
      );
    });

    testWidgets('paints nothing when empty or in blindfold mode', (tester) async {
      await _installFakePieceImages();

      expect(_paintOf(buildPainter(translatingPieces: const {}, t: 0.5)), paintsNothing);
      expect(
        _paintOf(buildPainter(translatingPieces: knightInFlight, t: 0.5, blindfoldMode: true)),
        paintsNothing,
      );
    });
  });

  group('HighlightsPainter paint() logic', () {
    HighlightsPainter buildPainter({
      Square? selected,
      Set<Square> moveDests = const {},
      Set<Square> premoveDests = const {},
      Set<Square> occupiedSquares = const {},
      MoveOrDrop? lastMove,
      MoveOrDrop? premove,
      Set<Square> checks = const {},
      bool showLastMove = true,
    }) {
      final notifier =
          BoardHighlightNotifier()
            ..selected = selected
            ..moveDests = moveDests
            ..premoveDests = premoveDests
            ..occupiedSquares = occupiedSquares
            ..lastMove = lastMove
            ..premove = premove
            ..checks = checks;
      return HighlightsPainter(
        interactionNotifier: notifier,
        geometry: geometry,
        showLastMove: showLastMove,
        premoveColor: _premoveColor,
        lastMoveDetails: const HighlightDetails(solidColor: _lastMoveColor),
        selectedDetails: const HighlightDetails(solidColor: _selectedColor),
        validMoveColor: _validMoveColor,
        squareHighlights: const {},
        highlightImagesLoaded: true,
      );
    }

    testWidgets('draws the last move squares as solid rects', (tester) async {
      final painter = buildPainter(lastMove: const NormalMove(from: Sq.s5g, to: Sq.s5f));

      // `rect` matches the next drawRect in order, so assert both (from, then to).
      expect(
        _paintOf(painter),
        paints
          ..rect(rect: _squareRect(Sq.s5g), color: _lastMoveColor)
          ..rect(rect: _squareRect(Sq.s5f), color: _lastMoveColor),
      );
    });

    testWidgets('does not draw the last move highlight when showLastMove is false', (tester) async {
      final painter = buildPainter(
        lastMove: const NormalMove(from: Sq.s5g, to: Sq.s5f),
        showLastMove: false,
      );

      expect(_paintOf(painter), isNot(paints..rect(color: _lastMoveColor)));
    });

    testWidgets('draws premove squares and suppresses the last move under them', (tester) async {
      final painter = buildPainter(
        lastMove: const NormalMove(from: Sq.s5g, to: Sq.s5f),
        premove: const NormalMove(from: Sq.s5f, to: Sq.s5e),
      );

      // The full ordered sequence: 5g keeps its last-move color, but 5f (shared
      // with the premove) is drawn with the premove color, not the last-move
      // color — proving the suppression. 5e completes the premove.
      expect(
        _paintOf(painter),
        paints
          ..rect(rect: _squareRect(Sq.s5g), color: _lastMoveColor)
          ..rect(rect: _squareRect(Sq.s5f), color: _premoveColor)
          ..rect(rect: _squareRect(Sq.s5e), color: _premoveColor),
      );
    });

    testWidgets('draws the selected square', (tester) async {
      final painter = buildPainter(selected: Sq.s6f);

      expect(_paintOf(painter), paints..rect(rect: _squareRect(Sq.s6f), color: _selectedColor));
    });

    testWidgets('draws move destinations as dots on empty squares', (tester) async {
      final painter = buildPainter(moveDests: {Sq.s5f});
      final center = _squareRect(Sq.s5f).center;

      expect(
        _paintOf(painter),
        paints..circle(x: center.dx, y: center.dy, radius: squareWidth / 6, color: _validMoveColor),
      );
    });

    testWidgets('draws move destinations as rings on occupied squares', (tester) async {
      final painter = buildPainter(moveDests: {Sq.s5e}, occupiedSquares: {Sq.s5e});
      final center = _squareRect(Sq.s5e).center;

      expect(
        _paintOf(painter),
        paints
          ..clipRect(rect: _squareRect(Sq.s5e))
          ..circle(
            x: center.dx,
            y: center.dy,
            radius: squareWidth - squareWidth / 3,
            color: _validMoveColor,
            style: PaintingStyle.stroke,
            // Paint stores it with single precision
            strokeWidth: Float32List.fromList([squareWidth / 5]).first,
          ),
      );
    });

    testWidgets('draws premove destinations with the premove color', (tester) async {
      final painter = buildPainter(premoveDests: {Sq.s5f});
      final center = _squareRect(Sq.s5f).center;

      expect(
        _paintOf(painter),
        paints..circle(x: center.dx, y: center.dy, radius: squareWidth / 6, color: _premoveColor),
      );
    });

    testWidgets('draws all the checks', (tester) async {
      final painter = buildPainter(checks: {Sq.s5i, Sq.s1a});

      // The check is a blurred radial gradient drawn as a rect over the square.
      expect(
        _paintOf(painter),
        paints
          ..rect(rect: _squareRect(Sq.s5i))
          ..rect(rect: _squareRect(Sq.s1a)),
      );
    });

    testWidgets('paints nothing when there are no highlights', (tester) async {
      expect(_paintOf(buildPainter()), paintsNothing);
    });
  });

  group('FadingPiecesPainter paint() logic', () {
    FadingPiecesPainter buildPainter({
      required Map<Square, Piece> fadingPieces,
      required double t,
      bool blindfoldMode = false,
    }) {
      return FadingPiecesPainter(
        fadingPiecesNotifier: ValueNotifier(fadingPieces),
        geometry: geometry,
        pieceAssets: const ShogiboardSettings().pieceAssets,
        blindfoldMode: blindfoldMode,
        pieceOrientationBehavior: PieceOrientationBehavior.opponentUpsideDown,
        gameNotifier: ValueNotifier<GameData?>(null),
        animation: AlwaysStoppedAnimation<double>(t),
      );
    }

    // A captured pawn fading out on 5e.
    const fadingPawn = {Sq.s5e: gotePawn};

    testWidgets('draws the piece fully opaque at t=0', (tester) async {
      await _installFakePieceImages();
      final painter = buildPainter(fadingPieces: fadingPawn, t: 0.0);

      // Modulating color carries the fade: full alpha at the start.
      expect(
        _paintOf(painter),
        paints..drawImageRect(
          destination: _squareRect(Sq.s5e),
          color: const Color.fromARGB(255, 255, 255, 255),
        ),
      );
    });

    testWidgets('draws the piece fully transparent at t=1', (tester) async {
      await _installFakePieceImages();
      final painter = buildPainter(fadingPieces: fadingPawn, t: 1.0);

      expect(
        _paintOf(painter),
        paints..drawImageRect(
          destination: _squareRect(Sq.s5e),
          color: const Color.fromARGB(0, 255, 255, 255),
        ),
      );
    });

    testWidgets('modulates alpha with the animation value at t=0.5', (tester) async {
      await _installFakePieceImages();
      final painter = buildPainter(fadingPieces: fadingPawn, t: 0.5);

      // alpha = (255 * (1 - 0.5)).round() == 128
      expect(
        _paintOf(painter),
        paints..drawImageRect(
          destination: _squareRect(Sq.s5e),
          color: const Color.fromARGB(128, 255, 255, 255),
        ),
      );
    });

    testWidgets('paints nothing when empty or in blindfold mode', (tester) async {
      await _installFakePieceImages();

      expect(_paintOf(buildPainter(fadingPieces: const {}, t: 0.5)), paintsNothing);
      expect(
        _paintOf(buildPainter(fadingPieces: fadingPawn, t: 0.5, blindfoldMode: true)),
        paintsNothing,
      );
    });
  });

  group('DragPiecePainter paint() logic', () {
    DragPiecePainter buildPainter({
      required ui.Image? image,
      Offset position = const Offset(100, 100),
      Offset feedbackOffset = const Offset(-25, -25),
      Size feedbackSize = const Size(44, 48),
    }) {
      return DragPiecePainter(
        image: image,
        feedbackSize: feedbackSize,
        feedbackOffset: feedbackOffset,
        positionNotifier: ValueNotifier(position),
      );
    }

    testWidgets('draws the image at the pointer position offset by feedbackOffset', (tester) async {
      final image = await createSolidImage();
      addTearDown(image.dispose);
      final painter = buildPainter(image: image);

      // dst = position + feedbackOffset, sized feedbackSize: (75, 75, 44, 48).
      expect(
        _paintOf(painter),
        paints..drawImageRect(image: image, destination: const Rect.fromLTWH(75, 75, 44, 48)),
      );
    });

    testWidgets('paints nothing when there is no image', (tester) async {
      expect(_paintOf(buildPainter(image: null)), paintsNothing);
    });
  });

  group('DragSquareTargetPainter paint() logic', () {
    // The translucent overlay the painter fills the target with.
    const targetColor = Color(0x33000000);

    DragSquareTargetPainter buildPainter({
      required DragTargetKind targetKind,
      Offset? position = const Offset(50, 50),
    }) {
      return DragSquareTargetPainter(
        squareSize: squareSize,
        targetKind: targetKind,
        positionNotifier: ValueNotifier<Offset?>(position),
      );
    }

    testWidgets('draws a square target as a filled rect at the position', (tester) async {
      final painter = buildPainter(targetKind: DragTargetKind.square);

      expect(
        _paintOf(painter),
        paints..rect(
          rect: const Offset(50, 50) & squareSize,
          color: targetColor,
          style: PaintingStyle.fill,
        ),
      );
    });

    testWidgets('draws a circle target centered on the square', (tester) async {
      final painter = buildPainter(targetKind: DragTargetKind.circle);

      // The position is the top left corner of the square, which the circle overflows.
      expect(
        _paintOf(painter),
        paints..circle(
          x: 50 + 11,
          y: 50 + 12,
          radius: 24,
          color: targetColor,
          style: PaintingStyle.fill,
        ),
      );
    });

    testWidgets('paints nothing for DragTargetKind.none', (tester) async {
      expect(_paintOf(buildPainter(targetKind: DragTargetKind.none)), paintsNothing);
    });

    testWidgets('paints nothing when there is no position', (tester) async {
      expect(
        _paintOf(buildPainter(targetKind: DragTargetKind.square, position: null)),
        paintsNothing,
      );
    });
  });
}
