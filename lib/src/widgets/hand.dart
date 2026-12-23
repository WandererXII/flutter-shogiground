import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

import '../board_settings.dart';
import '../images.dart';
import '../models.dart';
import '../piece_set.dart';
import '../sfen.dart';
import 'board_controller.dart';
import 'geometry.dart';
import 'piece.dart';

/// Opacity of the pieces that are not in hand.
const _kEmptyOpacity = AlwaysStoppedAnimation<double>(0.2);

const _kCountBackground = Color(0xE6333333);
const _kCountColor = Color(0xFFFFFFFF);

/// The pieces that one side has in hand.
///
/// Give it the [controller] of a [Shogiboard] that is in the same overlay, for example above or
/// below it in a [Column]. The user can then drop the pieces: either tap a piece and then a square
/// of the board, or drag the piece to the square. This depends on the
/// [ShogiboardSettings.pieceShiftMethod] of the board, which also shows the destinations and the
/// dragged piece. A drop played before the turn of the user is a premove.
///
/// There is always a place for each role that can be in hand, so the size only depends on the
/// variant. It is empty for the variants without drops.
class ShogiHand extends StatefulWidget {
  /// Creates a widget for the pieces that the [side] has in hand.
  const ShogiHand({
    super.key,
    required this.controller,
    required this.side,
    required this.orientation,
    required this.squareWidth,
    this.axis = Axis.horizontal,
    this.settings = const ShogiboardSettings(),
  });

  /// The controller of the board, whose [GameData.sfen] contains the hands.
  final ShogiboardController controller;

  /// The owner of the pieces.
  final Side side;

  /// Side by which the board is oriented, which decides the direction of the pieces.
  final Side orientation;

  /// Width of each piece.
  ///
  /// Use [ShogiboardGeometry.squareWidth] to make the pieces as big as those on the board. The
  /// height has the ratio of a square.
  final double squareWidth;

  /// The direction in which the pieces are laid out.
  final Axis axis;

  /// Settings of the board.
  ///
  /// The hand uses its pieces and the colors of its highlights.
  final ShogiboardSettings settings;

  /// Size of each piece.
  Size get squareSize => Size(squareWidth, squareWidth / kSquareAspectRatio);

  @override
  State<ShogiHand> createState() => _ShogiHandState();
}

class _ShogiHandState extends State<ShogiHand> {
  late Rule _rule;
  late Hand _hand;
  late Side _sideToMove;

  @override
  void initState() {
    super.initState();
    _readGame();
    widget.controller.gameNotifier.addListener(_onGameChange);
    _loadImages();
  }

  @override
  void didUpdateWidget(ShogiHand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.gameNotifier.removeListener(_onGameChange);
      widget.controller.gameNotifier.addListener(_onGameChange);
    }
    _readGame();
    if (oldWidget.settings.pieceAssets != widget.settings.pieceAssets) _loadImages();
  }

  @override
  void dispose() {
    widget.controller.gameNotifier.removeListener(_onGameChange);
    super.dispose();
  }

  void _readGame() {
    final game = widget.controller.game;
    _rule = game.rule;
    _hand = readHandsSfen(game.rule, game.sfen).side(widget.side);
    _sideToMove = game.sideToMove;
  }

  void _onGameChange() {
    final (rule, hand, facingUp) = (_rule, _hand, _facingUp);
    _readGame();
    if (rule != _rule || hand != _hand || facingUp != _facingUp) setState(() {});
  }

  Future<void> _loadImages() async {
    final assets = widget.settings.pieceAssets;
    if (ShogigroundImages.instance.isAllLoaded(assets)) return;
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    await ShogigroundImages.instance.loadAll(assets, devicePixelRatio: dpr);
    if (mounted) setState(() {});
  }

  bool get _facingUp => widget.settings.pieceOrientationBehavior.isFacingUp(
    widget.side,
    orientation: widget.orientation,
    sideToMove: _sideToMove,
  );

  @override
  Widget build(BuildContext context) {
    final roles = handRoles(_rule);
    if (roles.isEmpty) return const SizedBox.shrink();

    // Same order as on lishogi: the strongest pieces are on the right, or next to the middle of the
    // screen if both hands are on the side of the board.
    final isReversed = widget.axis == Axis.horizontal || widget.side != widget.orientation;

    return RepaintBoundary(
      child: Flex(
        direction: widget.axis,
        // The order must not depend on the direction of the text of the app.
        textDirection: TextDirection.ltr,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final role in isReversed ? roles.reversed : roles)
            _HandPiece(
              key: ValueKey(role),
              controller: widget.controller,
              piece: Piece(side: widget.side, role: role),
              count: _hand.countOf(role),
              size: widget.squareSize,
              facingUp: _facingUp,
              settings: widget.settings,
            ),
        ],
      ),
    );
  }
}

/// The place of one role in hand.
class _HandPiece extends StatelessWidget {
  const _HandPiece({
    super.key,
    required this.controller,
    required this.piece,
    required this.count,
    required this.size,
    required this.facingUp,
    required this.settings,
  });

  final ShogiboardController controller;
  final Piece piece;
  final int count;
  final Size size;
  final bool facingUp;
  final ShogiboardSettings settings;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    final size = this.size;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown:
          (event) =>
              controller.handGestureDelegate?.onHandPointerDown(event, count > 0 ? piece : null),
      onPointerMove: (event) => controller.handGestureDelegate?.onHandPointerMove(event),
      onPointerUp:
          (event) => controller.handGestureDelegate?.onHandPointerUp(
            event,
            isOverOrigin: size.contains(event.localPosition),
          ),
      onPointerCancel: (event) => controller.handGestureDelegate?.onHandPointerCancel(event),
      child: SizedBox.fromSize(
        size: size,
        child: CustomPaint(
          painter: HandHighlightPainter(
            controller: controller,
            piece: piece,
            selectedDetails: settings.colorScheme.selected,
            premoveColor: settings.colorScheme.validPremoves,
          ),
          child: _HandPieceImage(
            piece: piece,
            count: count,
            size: size,
            facingUp: facingUp,
            pieceAssets: settings.pieceAssets,
            blindfoldMode: settings.blindfoldMode,
          ),
        ),
      ),
    );
  }
}

/// A piece in hand with its count, transparent if there is none.
class _HandPieceImage extends StatelessWidget {
  const _HandPieceImage({
    required this.piece,
    required this.count,
    required this.size,
    required this.facingUp,
    required this.pieceAssets,
    this.blindfoldMode = false,
  });

  final Piece piece;
  final int count;
  final Size size;
  final bool facingUp;
  final PieceAssets pieceAssets;
  final bool blindfoldMode;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topLeft,
      children: [
        PieceWidget(
          piece: piece,
          size: size,
          pieceAssets: pieceAssets,
          blindfoldMode: blindfoldMode,
          facingUp: facingUp,
          opacity: count > 0 ? null : _kEmptyOpacity,
        ),
        if (count > 1)
          Positioned(
            right: 0,
            bottom: 0,
            child: _CountBadge(count: count, height: size.height * 0.36),
          ),
      ],
    );
  }
}

/// The pieces that one side has in hand, for display only.
///
/// It goes with a [StaticShogiboard], as [ShogiHand] does with a [Shogiboard].
///
/// With [compact], only the pieces that are in hand are shown, followed by their count as a text in
/// the ambient [DefaultTextStyle]. This stays readable next to a thumbnail, where the pieces are
/// small. The length then depends on the position, and the pieces that do not fit are scaled down
/// if the parent limits it.
class StaticShogiHand extends StatefulWidget {
  /// Creates a widget for the pieces that the [side] has in hand in the [sfen].
  const StaticShogiHand({
    super.key,
    this.rule = Rule.shogi,
    required this.sfen,
    required this.side,
    required this.orientation,
    required this.squareWidth,
    this.axis = Axis.horizontal,
    this.compact = false,
    this.pieceAssets = kDefaultPieceAssets,
  });

  /// The shogi variant, which decides which pieces can be in hand.
  final Rule rule;

  /// The full SFEN of the position.
  final String sfen;

  /// The owner of the pieces.
  final Side side;

  /// Side by which the board is oriented, which decides the direction of the pieces.
  final Side orientation;

  /// Width of each piece. The height has the ratio of a square.
  final double squareWidth;

  /// The direction in which the pieces are laid out.
  final Axis axis;

  /// Whether to only show the pieces that are in hand.
  final bool compact;

  /// The images of the pieces.
  final PieceAssets pieceAssets;

  @override
  State<StaticShogiHand> createState() => _StaticShogiHandState();
}

class _StaticShogiHandState extends State<StaticShogiHand> {
  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  @override
  void didUpdateWidget(StaticShogiHand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pieceAssets != widget.pieceAssets) _loadImages();
  }

  Future<void> _loadImages() async {
    final assets = widget.pieceAssets;
    if (ShogigroundImages.instance.isAllLoaded(assets)) return;
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    await ShogigroundImages.instance.loadAll(assets, devicePixelRatio: dpr);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final roles = handRoles(widget.rule);
    if (roles.isEmpty) return const SizedBox.shrink();

    final hand = readHandsSfen(widget.rule, widget.sfen).side(widget.side);
    final isReversed = widget.axis == Axis.horizontal || widget.side != widget.orientation;
    final size = Size(widget.squareWidth, widget.squareWidth / kSquareAspectRatio);
    final facingUp = widget.side == widget.orientation;

    final pieces = Flex(
      direction: widget.axis,
      textDirection: TextDirection.ltr,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final role in isReversed ? roles.reversed : roles)
          if (!widget.compact || hand.countOf(role) > 0) ...[
            _HandPieceImage(
              piece: Piece(side: widget.side, role: role),
              count: widget.compact ? 1 : hand.countOf(role),
              size: size,
              facingUp: facingUp,
              pieceAssets: widget.pieceAssets,
            ),
            if (widget.compact && hand.countOf(role) > 1)
              Text(
                '${hand.countOf(role)}',
                textDirection: TextDirection.ltr,
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: size.height * 0.65, height: 1),
              ),
          ],
      ],
    );
    return RepaintBoundary(
      child:
          widget.compact
              ? SizedBox(
                width: widget.axis == Axis.vertical ? size.width : null,
                height: widget.axis == Axis.horizontal ? size.height : null,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: pieces,
                ),
              )
              : pieces,
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.height});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: height),
      padding: EdgeInsets.symmetric(horizontal: height * 0.2),
      decoration: BoxDecoration(
        color: _kCountBackground,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          '$count',
          textDirection: TextDirection.ltr,
          // The badge has the scale of the piece.
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: _kCountColor,
            fontSize: height * 0.75,
            height: 1,
            fontWeight: FontWeight.bold,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

/// Paints the highlight of a piece in hand that is selected, or that is about to be dropped by a
/// premove.
///
/// Repaints are driven by the notifiers of the [controller], without a widget rebuild.
class HandHighlightPainter extends CustomPainter {
  /// Creates a painter for the highlight of the [piece].
  HandHighlightPainter({
    required this.controller,
    required this.piece,
    required this.selectedDetails,
    required this.premoveColor,
  }) : super(
         repaint: Listenable.merge([
           controller.selectedHandPieceNotifier,
           controller.premoveNotifier,
           controller.gameNotifier,
         ]),
       );

  /// The controller that holds the selection and the premove.
  final ShogiboardController controller;

  /// The piece in hand.
  final Piece piece;

  /// How the selected piece is highlighted.
  final HighlightDetails selectedDetails;

  /// The color of the piece used by the premove.
  final Color premoveColor;

  /// Whether the piece is selected.
  bool get isSelected => controller.selectedHandPiece == piece;

  /// Whether the premove drops this piece.
  bool get isPremove => switch (controller.waitingPremove) {
    DropMove(:final role) =>
      controller.game.sideToMove != piece.side &&
          (unpromoteForHand(controller.rule, role) ?? role) == piece.role,
    _ => false,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (isPremove) canvas.drawRect(rect, Paint()..color = premoveColor);
    if (!isSelected) return;
    if (selectedDetails.solidColor != null) {
      canvas.drawRect(rect, Paint()..color = selectedDetails.solidColor!);
    }
    final image =
        selectedDetails.image != null
            ? ShogigroundImages.instance.get(selectedDetails.image!)
            : null;
    if (image != null) {
      final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
      canvas.drawImageRect(image, src, rect, Paint()..filterQuality = FilterQuality.medium);
    }
  }

  @override
  bool shouldRepaint(HandHighlightPainter oldDelegate) {
    return controller != oldDelegate.controller ||
        piece != oldDelegate.piece ||
        selectedDetails != oldDelegate.selectedDetails ||
        premoveColor != oldDelegate.premoveColor;
  }
}
