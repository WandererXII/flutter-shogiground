import 'package:dartshogi/dartshogi.dart' show Piece;
import 'package:flutter/widgets.dart';
import '../images.dart';
import '../piece_set.dart';

/// Widget that displays a shogi piece.
class PieceWidget extends StatelessWidget {
  const PieceWidget({
    super.key,
    required this.piece,
    required this.size,
    required this.pieceAssets,
    this.opacity,
    this.blindfoldMode = false,
    this.facingUp = true,
  });

  /// Specifies the role and side of the piece.
  final Piece piece;

  /// Size of the board square the piece will occupy.
  final Size size;

  /// Piece set assets.
  final PieceAssets pieceAssets;

  /// Pieces are hidden in blindfold mode.
  final bool blindfoldMode;

  /// Whether the piece points to the top of the screen, like the pieces of the user.
  final bool facingUp;

  /// This value is used to animate the opacity of the piece.
  final Animation<double>? opacity;

  /// [AssetImage] provider for the piece.
  AssetImage get imageProvider => pieceAssets.assetFor(piece, facingUp: facingUp);

  @override
  Widget build(BuildContext context) {
    if (blindfoldMode) {
      return SizedBox.fromSize(size: size);
    }

    final cachedImage = ShogigroundImages.instance.get(imageProvider);
    if (cachedImage == null) {
      // Transparent but opaque to hit tests, so Draggable children remain
      // interactive while the image loads.
      return SizedBox.fromSize(size: size, child: const ColoredBox(color: Color(0x00000000)));
    }

    return RawImage(
      image: cachedImage,
      debugImageLabel: 'PieceWidgetCache(${imageProvider.assetName})',
      width: size.width,
      height: size.height,
      fit: BoxFit.contain,
      opacity: opacity,
    );
  }
}
