import 'package:dartshogi/dartshogi.dart' show Piece;
import 'package:flutter/widgets.dart';
import '../images.dart';
import '../piece_set.dart';

/// Widget that displays a shogi piece.
class PieceWidget extends StatefulWidget {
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
  State<PieceWidget> createState() => _PieceWidgetState();
}

class _PieceWidgetState extends State<PieceWidget> {
  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(PieceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadImage();
  }

  Future<void> _loadImage() async {
    if (widget.blindfoldMode) return;
    final asset = widget.imageProvider;
    if (ShogigroundImages.instance.get(asset) != null) return;
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    try {
      await ShogigroundImages.instance.load(asset, devicePixelRatio: dpr);
    } catch (_) {
      // The piece stays transparent.
      return;
    }
    // The build reads the image of the current widget, so a late load of a former one is harmless.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final PieceWidget(:size, :blindfoldMode, :imageProvider, :opacity) = widget;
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
