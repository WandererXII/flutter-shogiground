import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import '../piece_set.dart';
import 'geometry.dart';
import 'piece.dart';

/// A widget that allows the user to choose whether a piece promotes.
///
/// This widget should be displayed when a move can promote but does not have to, or when a piece
/// can be dropped on either side. The promoted piece is shown on the destination square and the
/// unpromoted one next to it. The choice can be canceled by tapping outside of both pieces.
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

  @override
  Widget build(BuildContext context) {
    final squareSize = geometry.squareSize;
    final offset = geometry.squareOffset(square);

    // The promoted piece is always on the destination square, with the other one below it unless
    // that is outside of the board.
    final isLastRow = geometry.rowOf(square) == geometry.ranks - 1;
    final choices = isLastRow ? const [false, true] : const [true, false];

    return GestureDetector(
      onTap: onCancel,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: const Color(0xB3161512),
        child: Stack(
          alignment: Alignment.topLeft,
          children: [
            Positioned(
              left: offset.dx,
              top: isLastRow ? offset.dy - squareSize.height : offset.dy,
              child: Column(
                children: [
                  for (final promotion in choices)
                    GestureDetector(
                      onTap: () => onSelect(promotion),
                      child: Container(
                        width: squareSize.width,
                        height: squareSize.height,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Color(0xFFb0b0b0)),
                            BoxShadow(
                              color: Color(0xFF808080),
                              blurRadius: 25.0,
                              spreadRadius: -3.0,
                            ),
                          ],
                        ),
                        child: PieceWidget(
                          piece: promotion ? promotedPiece : piece,
                          size: squareSize * 0.85,
                          pieceAssets: pieceAssets,
                          facingUp: facingUp,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
