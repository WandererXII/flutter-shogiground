import 'dart:async';

import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import '../board_settings.dart';
import '../sfen.dart';
import '../images.dart';
import '../models.dart';
import '../piece_set.dart';
import 'animation.dart';
import 'background.dart';
import 'board_border.dart';
import 'board_painter.dart';
import 'color_filter.dart';
import 'geometry.dart';
import 'highlight.dart';
import 'shape.dart';

/// A shogiboard widget that cannot be interacted with (other than an optional
/// [onTouchedSquare] callback).
///
/// This widget makes use of [Scrollable.recommendDeferredLoadingForContext] to
/// avoid loading pieces when rapidly scrolling.
/// This should allow for a better scrolling experience when displaying a lot of
/// shogiboards in a [ListView] or [GridView].
///
/// The [sfen] property is used to describe the position of the board.
/// Pass a new SFEN to update the board position. The board will animate the pieces to their new positions.
class StaticShogiboard extends StatefulWidget {
  const StaticShogiboard({
    required this.width,
    this.rule = Rule.shogi,
    required this.orientation,
    required this.sfen,
    this.lastMove,
    this.settings = const StaticShogiboardSettings(),
    this.shapes = const {},
    this.squareHighlights = const {},
    this.onTouchedSquare,
    super.key,
  });

  /// Visual width of the board, including the optional border.
  final double width;

  /// The shogi variant, which decides the board dimensions and the pieces.
  final Rule rule;

  /// Geometry of the board, excluding the optional border.
  ShogiboardGeometry get geometry => ShogiboardGeometry.fromRule(
    rule,
    width: width - (settings.border?.width ?? 0) * 2,
    orientation: orientation,
  );

  /// Side by which the board is oriented.
  final Side orientation;

  /// SFEN string describing the position of the board.
  ///
  /// It can be a full SFEN or its board part alone.
  final String sfen;

  /// Last move played, used to highlight corresponding squares.
  final MoveOrDrop? lastMove;

  /// Visual settings of the board.
  final StaticShogiboardSettings settings;

  /// Optional set of [Shape] to be drawn on the board.
  final Set<Shape> shapes;

  /// Squares to highlight on the board.
  final Map<Square, SquareHighlight> squareHighlights;

  /// Called after a square has been touched, with the touched square.
  final void Function(Square)? onTouchedSquare;

  @override
  State<StaticShogiboard> createState() => _StaticShogiboardState();
}

class _StaticShogiboardState extends State<StaticShogiboard> with SingleTickerProviderStateMixin {
  bool _deferImagesLoading = false;
  bool _imagesLoaded = false;
  bool _highlightImagesLoaded = false;
  late final BoardHighlightNotifier _highlightNotifier;

  late final ValueNotifier<GameData?> _gameNotifier;
  late final ValueNotifier<Pieces> _piecesNotifier;
  late final ValueNotifier<TranslatingPieces> _translatingPiecesNotifier;
  late final ValueNotifier<FadingPieces> _fadingPiecesNotifier;
  final ValueNotifier<NormalMove?> _noPendingPromotionNotifier = ValueNotifier(null);

  Pieces get pieces => _piecesNotifier.value;
  TranslatingPieces get translatingPieces => _translatingPiecesNotifier.value;
  FadingPieces get fadingPieces => _fadingPiecesNotifier.value;

  late final AnimationController _pieceAnimationController;
  late final CurvedAnimation _translationAnimation;
  late final CurvedAnimation _fadeAnimation;

  StaticShogiboardSettings get settings => widget.settings;

  @override
  void initState() {
    super.initState();
    _gameNotifier = ValueNotifier(null);
    _piecesNotifier = ValueNotifier(readBoardSfen(widget.rule, widget.sfen));
    _translatingPiecesNotifier = ValueNotifier({});
    _fadingPiecesNotifier = ValueNotifier({});
    _pieceAnimationController = AnimationController(
      animationBehavior: AnimationBehavior.preserve,
      duration: settings.animationDuration,
      vsync: this,
    );
    _translationAnimation = CurvedAnimation(
      parent: _pieceAnimationController,
      curve: Curves.easeInOutCubic,
    );
    _fadeAnimation = CurvedAnimation(parent: _pieceAnimationController, curve: Curves.easeInQuad);
    _highlightNotifier =
        BoardHighlightNotifier()..update(
          selected: null,
          moveDests: const {},
          premoveDests: const {},
          occupiedSquares: const {},
          lastMove: settings.showLastMove ? widget.lastMove : null,
          premove: null,
          checks: const {},
        );
    _imagesLoaded = ShogigroundImages.instance.isAllLoaded(settings.pieceAssets);
    if (!_imagesLoaded) _loadImages(settings.pieceAssets);
    _highlightImagesLoaded = _areHighlightImagesLoaded();
    if (!_highlightImagesLoaded) _loadHighlightImages();
  }

  Future<void> _loadImages(PieceAssets assets) async {
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    await ShogigroundImages.instance.loadAll(assets, devicePixelRatio: dpr);
    if (mounted) setState(() => _imagesLoaded = true);
  }

  bool _areHighlightImagesLoaded() {
    final lastMoveImage = settings.colorScheme.lastMove.image;
    if (lastMoveImage != null && ShogigroundImages.instance.get(lastMoveImage) == null) {
      return false;
    }
    for (final highlight in widget.squareHighlights.values) {
      final image = highlight.details.image;
      if (image != null && ShogigroundImages.instance.get(image) == null) {
        return false;
      }
    }
    return true;
  }

  Future<void> _loadHighlightImages() async {
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    final images = <AssetImage>[];
    final lastMoveImage = settings.colorScheme.lastMove.image;
    if (lastMoveImage != null) images.add(lastMoveImage);
    for (final highlight in widget.squareHighlights.values) {
      final image = highlight.details.image;
      if (image != null) images.add(image);
    }
    if (images.isEmpty) return;
    await Future.wait<void>([
      for (final img in images) ShogigroundImages.instance.load(img, devicePixelRatio: dpr),
    ]);
    if (mounted) setState(() => _highlightImagesLoaded = true);
  }

  @override
  void dispose() {
    _gameNotifier.dispose();
    _piecesNotifier.dispose();
    _translatingPiecesNotifier.dispose();
    _fadingPiecesNotifier.dispose();
    _highlightNotifier.dispose();
    _noPendingPromotionNotifier.dispose();
    _fadeAnimation.dispose();
    _translationAnimation.dispose();
    _pieceAnimationController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StaticShogiboard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.settings.pieceAssets != settings.pieceAssets) {
      _imagesLoaded = ShogigroundImages.instance.isAllLoaded(settings.pieceAssets);
      if (!_imagesLoaded) _loadImages(settings.pieceAssets);
    }

    if (oldWidget.settings.colorScheme != settings.colorScheme ||
        oldWidget.squareHighlights != widget.squareHighlights) {
      _highlightImagesLoaded = _areHighlightImagesLoaded();
      if (!_highlightImagesLoaded) _loadHighlightImages();
    }

    if (oldWidget.settings.animationDuration != settings.animationDuration) {
      _pieceAnimationController.duration = settings.animationDuration;
    }

    if (oldWidget.lastMove != widget.lastMove ||
        oldWidget.settings.showLastMove != settings.showLastMove) {
      _highlightNotifier.update(
        selected: null,
        moveDests: const {},
        premoveDests: const {},
        occupiedSquares: const {},
        lastMove: settings.showLastMove ? widget.lastMove : null,
        premove: null,
        checks: const {},
      );
    }

    final isRuleChange = oldWidget.rule != widget.rule;
    if (oldWidget.sfen == widget.sfen && !isRuleChange) {
      return;
    }

    _translatingPiecesNotifier.value = {};
    _fadingPiecesNotifier.value = {};

    final newPieces = readBoardSfen(widget.rule, widget.sfen);

    if (settings.animationDuration > Duration.zero && !isRuleChange) {
      final (tp, fp) = preparePieceAnimations(pieces, newPieces, rule: widget.rule);
      _translatingPiecesNotifier.value = tp;
      _fadingPiecesNotifier.value = fp;
    }

    if (translatingPieces.isNotEmpty || fadingPieces.isNotEmpty) {
      _pieceAnimationController.forward(from: 0.0);
    } else {
      _pieceAnimationController.stop();
    }

    _piecesNotifier.value = newPieces;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    verifyRecommendedDeferredLoading();
  }

  void verifyRecommendedDeferredLoading() {
    if (!mounted) return;

    if (Scrollable.recommendDeferredLoadingForContext(context)) {
      _deferImagesLoading = true;
      SchedulerBinding.instance.scheduleFrameCallback((_) {
        scheduleMicrotask(() => verifyRecommendedDeferredLoading());
      });
    } else {
      setState(() => _deferImagesLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imagesLoaded = _imagesLoaded && !_deferImagesLoading;
    final hasBorder = settings.border != null;

    final geometry = widget.geometry;

    final piecesPainter = PiecesPainter(
      piecesNotifier: _piecesNotifier,
      translatingPiecesNotifier: _translatingPiecesNotifier,
      pieceAssets: settings.pieceAssets,
      geometry: geometry,
      draggedPieceSquareNotifier: null,
      gameNotifier: _gameNotifier,
      pendingPromotionNotifier: _noPendingPromotionNotifier,
      blindfoldMode: settings.blindfoldMode,
      pieceOrientationBehavior: settings.pieceOrientationBehavior,
      imagesLoaded: imagesLoaded,
    );

    final fadingPiecesPainter = FadingPiecesPainter(
      fadingPiecesNotifier: _fadingPiecesNotifier,
      geometry: geometry,
      pieceAssets: settings.pieceAssets,
      blindfoldMode: settings.blindfoldMode,
      pieceOrientationBehavior: settings.pieceOrientationBehavior,
      gameNotifier: _gameNotifier,
      animation: _fadeAnimation,
    );

    final translatingPiecesPainter = TranslatingPiecesPainter(
      translatingPiecesNotifier: _translatingPiecesNotifier,
      geometry: geometry,
      pieceAssets: settings.pieceAssets,
      blindfoldMode: settings.blindfoldMode,
      pieceOrientationBehavior: settings.pieceOrientationBehavior,
      gameNotifier: _gameNotifier,
      animation: _translationAnimation,
    );

    final Map<Square, HighlightDetails> customHighlights = {
      for (final MapEntry(key: square, value: highlight) in widget.squareHighlights.entries)
        square: highlight.details,
    };

    final highlightsPainter = HighlightsPainter(
      interactionNotifier: _highlightNotifier,
      geometry: geometry,
      showLastMove: settings.showLastMove,
      premoveColor: settings.colorScheme.validPremoves,
      lastMoveDetails: settings.colorScheme.lastMove,
      selectedDetails: settings.colorScheme.selected,
      validMoveColor: settings.colorScheme.validMoves,
      squareHighlights: customHighlights,
      highlightImagesLoaded: _highlightImagesLoaded,
    );

    final List<Widget> highlightedBackground = [
      ColorAdjustFilter(
        brightness: settings.brightness,
        contrast: settings.contrast,
        hue: settings.hue,
        child: ShogiboardBackground(geometry: geometry, colorScheme: settings.colorScheme),
      ),
      CustomPaint(size: geometry.size, painter: highlightsPainter),
    ];

    Widget board = SizedBox.fromSize(
      key: const ValueKey('board-container'),
      size: geometry.size,
      child: Stack(
        alignment: Alignment.topLeft,
        clipBehavior: Clip.none,
        children: [
          if (!hasBorder &&
              (settings.boxShadow.isNotEmpty || settings.borderRadius != BorderRadius.zero))
            Container(
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                borderRadius: settings.borderRadius,
                boxShadow: settings.boxShadow,
              ),
              child: Stack(alignment: Alignment.topLeft, children: highlightedBackground),
            )
          else
            ...highlightedBackground,
          CustomPaint(size: geometry.size, painter: fadingPiecesPainter),
          CustomPaint(size: geometry.size, painter: piecesPainter),
          CustomPaint(size: geometry.size, painter: translatingPiecesPainter),
          if (!hasBorder && settings.enableCoordinates)
            CustomPaint(
              size: geometry.size,
              painter: CoordinatesPainter(
                geometry: geometry,
                colorScheme: settings.colorScheme,
                fileNotation: settings.fileNotation,
                rankNotation: settings.rankNotation,
              ),
            ),
          for (final shape in widget.shapes)
            BoardShapeWidget(
              shape: shape,
              geometry: geometry,
              pieceOrientationBehavior: settings.pieceOrientationBehavior,
            ),
        ],
      ),
    );

    if (widget.onTouchedSquare != null) {
      board = Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          final square = geometry.offsetSquare(event.localPosition);
          if (square != null) widget.onTouchedSquare!(square);
        },
        child: board,
      );
    }

    if (hasBorder) {
      board = BorderedShogiboard(
        geometry: geometry,
        border: settings.border!,
        showCoordinates: settings.enableCoordinates,
        fileNotation: settings.fileNotation,
        rankNotation: settings.rankNotation,
        borderRadius: settings.borderRadius,
        boxShadow: settings.boxShadow,
        brightness: settings.brightness,
        contrast: settings.contrast,
        hue: settings.hue,
        child: board,
      );
    }

    return board;
  }
}
