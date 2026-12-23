import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import '../piece_set.dart';
import 'geometry.dart';
import 'piece.dart';

const _overlayColor = Color(0x3F000000);
const _panelColor = Color(0xFF2E2E2E);
const _shadowColor = Color(0xAA000000);

/// A widget that allows the user to choose whether a piece promotes.
///
/// This widget should be displayed when a move can promote but does not have to, or when a piece
/// can be dropped on either side. The promoted piece is shown on the destination square and the
/// unpromoted one next to it, towards the player moving the piece. The choice can be canceled by
/// tapping outside of both pieces.
class PromotionSelector extends StatelessWidget {
  const PromotionSelector({
    super.key,
    required this.square,
    required this.piece,
    required this.promotedPiece,
    required this.geometry,
    required this.facingUp,
    required this.onSelect,
    required this.onCancel,
    required this.pieceAssets,
  });

  /// The square the piece is moving to.
  final Square square;

  /// The unpromoted piece.
  final Piece piece;

  /// The promoted piece.
  final Piece promotedPiece;

  /// The piece assets to use.
  final PieceAssets pieceAssets;

  /// The geometry of the board.
  final ShogiboardGeometry geometry;

  /// Whether the pieces point to the top of the screen.
  final bool facingUp;

  /// Called with `true` if the promoted piece is selected, `false` for the unpromoted one.
  final void Function(bool promotion) onSelect;

  /// Callback when the promotion is canceled.
  final void Function() onCancel;

  /// Whether the unpromoted piece is below the promoted one.
  ///
  /// The promoted piece is always on the destination square. The other one is on the side of the
  /// player moving the piece, unless that is outside of the board.
  static bool _isUnpromotedBelow(Square square, Side side, ShogiboardGeometry geometry) {
    final row = geometry.rowOf(square);
    return side == geometry.orientation ? row < geometry.ranks - 1 : row == 0;
  }

  /// The area of the board covered by both pieces, for a piece of the [side] moving to the [square].
  static Rect choicesRect(Square square, Side side, ShogiboardGeometry geometry) {
    final rect = geometry.squareRect(square);
    final offset = Offset(0, geometry.squareHeight);
    return rect.expandToInclude(
      rect.shift(_isUnpromotedBelow(square, side, geometry) ? offset : -offset),
    );
  }

  @override
  Widget build(BuildContext context) {
    final squareSize = geometry.squareSize;
    final offset = choicesRect(square, piece.side, geometry).topLeft;
    final choices =
        _isUnpromotedBelow(square, piece.side, geometry)
            ? const [true, false]
            : const [false, true];

    return GestureDetector(
      onTap: onCancel,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: _overlayColor,
        child: Stack(
          alignment: Alignment.topLeft,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: offset.dx,
              top: offset.dy,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _panelColor,
                  borderRadius: BorderRadius.circular(squareSize.width * 0.18),
                  boxShadow: const [
                    BoxShadow(color: _shadowColor, offset: Offset(3, 3), blurRadius: 7),
                  ],
                ),
                child: Column(
                  children: [
                    for (final promotion in choices)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(promotion),
                        child: PieceWidget(
                          piece: promotion ? promotedPiece : piece,
                          size: squareSize,
                          pieceAssets: pieceAssets,
                          facingUp: facingUp,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
