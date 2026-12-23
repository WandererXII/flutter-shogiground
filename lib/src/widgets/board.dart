import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'board_border.dart';
import 'board_controller.dart';
import 'board_painter.dart';
import 'background.dart';
import 'color_filter.dart';
import 'geometry.dart';
import 'promotion.dart';
import 'shape.dart';
import 'board_annotation.dart';
import 'static_board.dart';
import 'zoom.dart';
import '../images.dart';
import '../models.dart';
import '../piece_set.dart';
import '../premove.dart';
import '../sfen.dart';
import '../board_settings.dart';

/// Number of logical pixels that have to be dragged before a drag starts.
const double _kDragDistanceThreshold = 3.0;

/// A shogiboard widget.
///
/// This widget is primarily used to display a shogiboard with interactive pieces.
///
/// For a view-only board, see also [StaticShogiboard].
///
/// ## Drops
///
/// Put a [ShogiHand] with the same controller anywhere in the same overlay as the board to let the
/// user drop pieces, by tap or by drag and drop. The destinations are in [GameData.validDrops].
///
/// ## Zoom
///
/// The user can zoom in and out with two fingers, and move around the zoomed board by moving both of
/// them. This helps on large boards like the one of chushogi, whose squares are tiny on a phone. It
/// can be disabled with [ShogiboardSettings.enableZoom].
///
/// ## Moves in two steps
///
/// In chushogi the lion, and the pieces with some of its power, can move twice in a turn. The board
/// does not know about it: [onMove] is called with a plain [NormalMove] for each step, and the app
/// decides what to do after the first one:
///
/// ```dart
/// void onMove(MoveOrDrop move, {bool? viaDragAndDrop}) {
///   final first = firstStep;
///   if (move is! NormalMove) return;
///   // Empty if this is not the first step of a piece that can move twice.
///   final dests = position.secondLionStepDests(move.from, move.to);
///   if (first == null && dests.isNotEmpty) {
///     firstStep = move;
///     final pieces = readBoardSfen(Rule.chushogi, makeSfen(position));
///     pieces[move.to] = pieces.remove(move.from)!;
///     controller.updatePosition(
///       GameData(
///         rule: Rule.chushogi,
///         sfen: writeBoardSfen(Rule.chushogi, pieces),
///         // It is still the turn of the same side, and only the lion can move.
///         playerSide: playerSide,
///         sideToMove: position.turn,
///         validMoves: {
///           move.to: {...dests.squares, move.to},
///         },
///         lastMove: move,
///       ),
///     );
///     controller.selectSquare(move.to);
///   } else if (first == null) {
///     play(move);
///   } else {
///     firstStep = null;
///     play(
///       move.to == first.to
///           ? first
///           : NormalMove(from: first.from, midStep: first.to, to: move.to),
///     );
///   }
/// }
/// ```
///
/// A square can be one of its own destinations in [GameData.validMoves], like above. Tapping the
/// piece once it is selected then calls [onMove] with a move from the square to itself, which here
/// ends the turn after a single step. To cancel the first step, update the controller with the
/// previous game data.
class Shogiboard extends StatefulWidget {
  /// Creates a new shogiboard widget with interactive pieces.
  ///
  /// Provide a [controller] to control the board position and game state.
  ///
  /// The board is [width] wide. Its height depends on the dimensions of the
  /// variant, given by the [GameData.rule] of the controller.
  ///
  /// [onMove] is called when the user completes a move or a drop, including after
  /// the user has chosen whether to promote. [NormalMove.promotion] is already
  /// set at that point.
  ///
  /// To make the board non-interactive (e.g. at the end of a game), drive the
  /// [controller] with game data whose `playerSide` is [PlayerSide.none]. For a
  /// fully static board, use [StaticShogiboard] instead.
  const Shogiboard({
    super.key,
    required this.width,
    required this.controller,
    this.settings = const ShogiboardSettings(),
    required this.orientation,
    this.onMove,
    this.onTouchedSquare,
    this.shapes = const {},
    this.annotations = const {},
  });

  /// Visual width of the board in logical pixels, including the optional border.
  final double width;

  /// Geometry of the board, excluding the optional border.
  ShogiboardGeometry get geometry => ShogiboardGeometry.fromRule(
    controller.game.rule,
    width: width,
    orientation: orientation,
    border: settings.enableBorder,
  );

  /// Side by which the board is oriented.
  final Side orientation;

  /// Settings that control the theme and behavior of the board.
  final ShogiboardSettings settings;

  /// Controller that drives the board position, game state, and piece animations.
  final ShogiboardController controller;

  /// Called after the user completes a move or a drop, including after the user has chosen whether
  /// to promote. [NormalMove.promotion] is already set.
  final void Function(MoveOrDrop, {bool? viaDragAndDrop})? onMove;

  /// Callback called after a square has been touched.
  ///
  /// This will be called even when the board is not interactable, with each [PointerDownEvent] that
  /// targets a square.
  final void Function(Square)? onTouchedSquare;

  /// Optional set of [Shape] to be drawn on the board.
  final Set<Shape> shapes;

  /// Move annotations to be displayed on the board.
  final Map<Square, Annotation> annotations;

  /// Whether the pieces can be moved by one side or both.
  bool get interactive => controller.interactive;

  @override
  // No need to make this class public, as it is only used internally.
  // ignore: library_private_types_in_public_api
  _BoardState createState() => _BoardState();
}

/// What the first finger of a zoom gesture can have changed on the board.
typedef _StateBeforeGesture = ({Square? selected, Piece? handPiece, Set<Shape> drawnShapes});

class _BoardState extends State<Shogiboard>
    with TickerProviderStateMixin
    implements HandGestureDelegate {
  ShogiboardController get _controller => widget.controller;
  bool _controllerDetached = false;
  Side? _lastSideToMove;

  Pieces get pieces => _controller.pieces;

  /// Geometry of the board, updated on each build.
  late ShogiboardGeometry _geometry;

  /// Variant of the last build.
  late Rule _rule;

  /// Currently selected square.
  ///
  /// Always `null` if a piece in hand is selected, and the other way around.
  Square? selected;

  /// The piece that was on the [selected] square when it was selected.
  Piece? _selectedPiece;

  /// Currently selected piece in hand.
  Piece? get _selectedHandPiece => _controller.selectedHandPiece;

  /// Squares that the selected piece can premove to.
  Set<Square>? _premoveDests;

  /// Whether the selected piece should be deselected on the next tap up event.
  ///
  /// This is used to prevent the deselection of a piece when the user drags it,
  /// but to allow the deselection when the user taps on the selected piece.
  bool _shouldDeselectOnTapUp = false;

  /// Premove to cancel when the current gesture ends.
  ///
  /// Like on lishogi website, any gesture on the board cancels the current
  /// premove, unless it sets a new one. When the gesture starts by touching one
  /// of the player's own pieces, the cancelation is deferred to the pointer up
  /// event, so the user can hold a piece (to prepare the next move) while the
  /// premove is still pending.
  MoveOrDrop? _premoveToCancelOnPointerUp;

  /// Avatar for the piece that is currently being dragged.
  _DragAvatar? _dragAvatar;

  /// Target follower shown while a tap-to-move destination is being chosen with
  /// the pointer still down, when [ShogiboardSettings.moveOnRelease] is enabled.
  ///
  /// When non-null, the move is deferred until the pointer is released.
  _DragAvatar? _releaseMoveTarget;

  /// Once a piece is dragged, holds the square id of the piece.
  late final ValueNotifier<Square?> _draggedPieceSquareNotifier;

  /// Pointer down event that owns the current play gesture.
  ///
  /// Reset to null when the pointer is released (up or cancel) or when the
  /// gesture is cancelled. Used to match subsequent move and up events against
  /// the pointer that started the gesture (e.g. a drag).
  PointerDownEvent? _gesturePointerDownEvent;

  /// Whether the current play gesture has started on a piece in hand.
  bool _isHandGesture = false;

  /// Number of pointers currently down on the board and on its hands.
  ///
  /// The board only allows a single pointer to drive a play gesture: while more
  /// than one pointer is down, any additional pointer cancels the current
  /// gesture and is ignored. This ensures a finger left on the board keeps
  /// blocking gestures, even after the pointer that started the gesture has been
  /// lifted.
  int _activePointers = 0;

  /// State of the board before the current gesture, to restore if it turns into a zoom.
  ///
  /// This is only set if the gesture has started with a single pointer on the board.
  _StateBeforeGesture? _stateBeforeGesture;

  /// Scale of the board when the current zoom gesture started.
  double _zoomStartScale = 1.0;

  /// Pointer down event that started the shape being drawn.
  PointerDownEvent? _drawOrigin;

  /// Avatar of the shape being drawn.
  Shape? _shapeAvatar;

  /// Whether all piece images are available in the cache.
  bool _imagesLoaded = false;

  /// Whether all highlight images are available in the cache.
  bool _highlightImagesLoaded = false;

  /// Whether the pending promotion move was initiated via drag and drop.
  bool _pendingPromotionViaDragAndDrop = false;

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final colorScheme = settings.colorScheme;
    final shapes = {...widget.shapes, ..._controller.drawnShapes};
    final annotations = widget.annotations;
    final geometry = _geometry = widget.geometry;
    final game = _controller.game;
    _rule = game.rule;

    final background = ColorAdjustFilter(
      brightness: settings.brightness,
      contrast: settings.contrast,
      hue: settings.hue,
      child: ShogiboardBackground(geometry: geometry, colorScheme: colorScheme),
    );

    final highlightsPainter = HighlightsPainter(
      interactionNotifier: _controller.highlightNotifier,
      geometry: geometry,
      showLastMove: settings.showLastMove,
      premoveColor: colorScheme.validPremoves,
      lastMoveDetails: colorScheme.lastMove,
      selectedDetails: colorScheme.selected,
      validMoveColor: colorScheme.validMoves,
      squareHighlights: const {},
      highlightImagesLoaded: _highlightImagesLoaded,
    );

    final piecesPainter = PiecesPainter(
      piecesNotifier: _controller.piecesNotifier,
      translatingPiecesNotifier: _controller.translatingPiecesNotifier,
      pieceAssets: settings.pieceAssets,
      geometry: geometry,
      draggedPieceSquareNotifier: _draggedPieceSquareNotifier,
      pendingPromotionNotifier: _controller.pendingPromotionNotifier,
      blindfoldMode: settings.blindfoldMode,
      imagesLoaded: _imagesLoaded,
    );

    final fadingPiecesPainter = FadingPiecesPainter(
      fadingPiecesNotifier: _controller.fadingPiecesNotifier,
      geometry: geometry,
      pieceAssets: settings.pieceAssets,
      blindfoldMode: settings.blindfoldMode,
      animation: _controller.fadeAnimation,
    );

    final translatingPiecesPainter = TranslatingPiecesPainter(
      translatingPiecesNotifier: _controller.translatingPiecesNotifier,
      geometry: geometry,
      pieceAssets: settings.pieceAssets,
      blindfoldMode: settings.blindfoldMode,
      animation: _controller.translationAnimation,
    );

    final List<Widget> highlightedBackground = [
      if (!settings.enableBorder) background,
      CustomPaint(size: geometry.size, painter: highlightsPainter),
    ];

    final board = Listener(
      behavior: HitTestBehavior.opaque, // stops hit test traversal immediately
      onPointerDown: (event) {
        _activePointers++;
        if (_activePointers == 1) {
          _stateBeforeGesture = (
            selected: selected,
            handPiece: _selectedHandPiece,
            drawnShapes: _controller.drawnShapesNotifier.value,
          );
        }
        _onPointerDown(event);
      },
      // The local positions of the events are not used, because they don't follow a change of the
      // zoom during the gesture.
      onPointerMove: (event) {
        if (mounted) _onPointerMove(event, _globalToBoard(event.position));
      },
      onPointerUp: (event) {
        if (_activePointers > 0) _activePointers--;
        if (mounted) _onPointerUp(event, _globalToBoard(event.position));
        if (_activePointers == 0) _stateBeforeGesture = null;
      },
      onPointerCancel: (event) {
        if (_activePointers > 0) _activePointers--;
        _onPointerCancel(event);
        if (_activePointers == 0) _stateBeforeGesture = null;
      },
      child: SizedBox.fromSize(
        key: const ValueKey('board-container'),
        size: geometry.size,
        child: Stack(
          alignment: Alignment.topLeft,
          clipBehavior: Clip.none,
          children: [
            if (!settings.enableBorder &&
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
            CustomPaint(size: geometry.size, painter: fadingPiecesPainter, willChange: true),
            // RepaintBoundary isolates this layer so that animation ticks from the
            // fading/translating painters and highlight changes do not cause the
            // static pieces to be re-rasterized. isComplex hints to the raster cache
            // that this picture (dozens of drawImageRect calls) is worth keeping.
            RepaintBoundary(
              child: CustomPaint(size: geometry.size, isComplex: true, painter: piecesPainter),
            ),
            CustomPaint(size: geometry.size, painter: translatingPiecesPainter, willChange: true),
            if (!settings.enableBorder && settings.enableCoordinates)
              CustomPaint(
                size: geometry.size,
                painter: CoordinatesPainter(
                  geometry: geometry,
                  colorScheme: settings.colorScheme,
                  fileNotation: settings.fileNotation,
                  rankNotation: settings.rankNotation,
                ),
              ),
            for (final shape in shapes) BoardShapeWidget(shape: shape, geometry: geometry),
            if (_shapeAvatar != null) BoardShapeWidget(shape: _shapeAvatar!, geometry: geometry),
            for (final entry in annotations.entries)
              BoardAnnotation(geometry: geometry, square: entry.key, annotation: entry.value),
            ValueListenableBuilder<MoveOrDrop?>(
              valueListenable: _controller.pendingPromotionNotifier,
              builder: (context, pendingMove, _) {
                if (pendingMove == null) return const SizedBox.shrink();
                final piece = _pieceOf(pendingMove);
                final promotedRole = piece != null ? promote(_rule, piece.role) : null;
                if (piece == null || promotedRole == null) return const SizedBox.shrink();
                return PromotionSelector(
                  pieceAssets: settings.pieceAssets,
                  square: pendingMove.to,
                  piece: piece,
                  promotedPiece: piece.copyWith(role: promotedRole),
                  geometry: geometry,
                  facingUp: _isFacingUp(piece.side),
                  onSelect: (promotion) {
                    final viaDragAndDrop = _pendingPromotionViaDragAndDrop;
                    _cancelPendingPromotion();
                    _completeMove(
                      switch (pendingMove) {
                        NormalMove() => pendingMove.withPromotion(promotion),
                        DropMove(:final to, :final role) => DropMove(
                          to: to,
                          role: promotion ? promotedRole : role,
                        ),
                      },
                      piece.side,
                      drop: viaDragAndDrop,
                    );
                  },
                  onCancel: _cancelPendingPromotion,
                );
              },
            ),
          ],
        ),
      ),
    );

    final borderedShogiboard =
        settings.enableBorder
            ? BorderedShogiboard(
              geometry: geometry,
              colorScheme: settings.colorScheme,
              showCoordinates: settings.enableCoordinates,
              fileNotation: settings.fileNotation,
              rankNotation: settings.rankNotation,
              borderRadius: settings.borderRadius,
              boxShadow: settings.boxShadow,
              brightness: settings.brightness,
              contrast: settings.contrast,
              hue: settings.hue,
              child: board,
            )
            : board;

    // RepaintBoundary stops board repaints from propagating to the app's widget
    // tree. Without it, every animation tick or piece selection would dirty the
    // nearest ancestor compositing layer outside the board.
    return RepaintBoundary(
      child: RawGestureDetector(
        gestures: {
          if (settings.enableZoom)
            TwoFingerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TwoFingerGestureRecognizer>(
                  () => TwoFingerGestureRecognizer(
                    debugOwner: this,
                    supportedDevices: const {PointerDeviceKind.touch},
                  ),
                  (recognizer) {
                    recognizer
                      ..onStart = _onZoomStart
                      ..onUpdate = _onZoomUpdate
                      ..onEnd = _onZoomEnd;
                  },
                ),
        },
        // Only this part is rebuilt while zooming.
        child: ValueListenableBuilder<BoardZoom>(
          valueListenable: _controller.zoomNotifier,
          builder:
              (context, _, child) => ZoomView(
                zoom: _zoom,
                size: _boardSize,
                borderRadius: settings.borderRadius,
                boxShadow: settings.boxShadow,
                child: child!,
              ),
          child: RepaintBoundary(child: borderedShogiboard),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _controller.attachTo(this, widget.settings.animationDuration, handGestureDelegate: this);
    _controller.addListener(_onControllerChange);
    _lastSideToMove = _controller.game.sideToMove;
    _controller.drawnShapesNotifier.addListener(_onDrawnShapesChange);
    _controller.premoveNotifier.addListener(_onPremoveChange);
    _syncHighlightNotifier();
    _draggedPieceSquareNotifier = ValueNotifier<Square?>(null);
    _imagesLoaded = ShogigroundImages.instance.isAllLoaded(widget.settings.pieceAssets);
    if (!_imagesLoaded) _loadImages(widget.settings.pieceAssets);
    _highlightImagesLoaded = _areHighlightImagesLoaded();
    if (!_highlightImagesLoaded) _loadHighlightImages();
  }

  Future<void> _loadImages(PieceAssets assets) async {
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    await ShogigroundImages.instance.loadAll(assets, devicePixelRatio: dpr);
    if (mounted) setState(() => _imagesLoaded = true);
  }

  bool _areHighlightImagesLoaded() {
    final colorScheme = widget.settings.colorScheme;
    if (colorScheme.lastMove.image != null &&
        ShogigroundImages.instance.get(colorScheme.lastMove.image!) == null) {
      return false;
    }
    if (colorScheme.selected.image != null &&
        ShogigroundImages.instance.get(colorScheme.selected.image!) == null) {
      return false;
    }
    return true;
  }

  Future<void> _loadHighlightImages() async {
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    final colorScheme = widget.settings.colorScheme;
    final images = <AssetImage>[];
    if (colorScheme.lastMove.image != null) images.add(colorScheme.lastMove.image!);
    if (colorScheme.selected.image != null) images.add(colorScheme.selected.image!);
    if (images.isEmpty) return;
    await Future.wait<void>([
      for (final img in images) ShogigroundImages.instance.load(img, devicePixelRatio: dpr),
    ]);
    if (mounted) setState(() => _highlightImagesLoaded = true);
  }

  @override
  void deactivate() {
    _controller.detach();
    _controllerDetached = true;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _controller.attachTo(this, widget.settings.animationDuration, handGestureDelegate: this);
    _controllerDetached = false;
  }

  @override
  void dispose() {
    _controller.drawnShapesNotifier.removeListener(_onDrawnShapesChange);
    _controller.premoveNotifier.removeListener(_onPremoveChange);
    _controller.removeListener(_onControllerChange);
    // deactivate() already called detach(); only call it here if activate()
    // re-attached us (i.e. the widget was temporarily removed then reinserted).
    if (!_controllerDetached) {
      _controller.detach();
    }
    _draggedPieceSquareNotifier.dispose();
    _dragAvatar?.cancel();
    _releaseMoveTarget?.cancel();
    super.dispose();
  }

  void _onDrawnShapesChange() {
    setState(() {});
  }

  void _onPremoveChange() {
    _syncHighlightNotifier();
  }

  void _onControllerChange() {
    if (!_controller.interactive || _controller.game.rule != _rule) {
      _gesturePointerDownEvent = null;
      _activePointers = 0;
      _dragAvatar?.cancel();
      _dragAvatar = null;
      _releaseMoveTarget?.cancel();
      _releaseMoveTarget = null;
      _draggedPieceSquareNotifier.value = null;
      selected = null;
      _selectedPiece = null;
      _premoveDests = null;
      _controller.selectedHandPieceNotifier.value = null;
      _cancelPendingPromotion();
    }
    final currentSideToMove = _controller.game.sideToMove;
    if (currentSideToMove != _lastSideToMove) {
      _premoveDests = null;
      _lastSideToMove = currentSideToMove;
    }
    // A promotion can be pending for a premove that turns out to be impossible.
    final pending = _controller.pendingPromotion;
    if (pending != null && !_isStillPossible(pending)) _cancelPendingPromotion();
    // The selected piece can be gone, for example after a capture or a jump in the history. The
    // pointer still owns the gesture, so that its release cancels the pending premove as usual.
    final handPiece = _selectedHandPiece;
    if ((handPiece != null && !_isSelectableInHand(handPiece)) ||
        (selected != null && !_isSelectionValid())) {
      _onDragEnd();
      _endReleaseMoveTarget();
      _draggedPieceSquareNotifier.value = null;
      _shouldDeselectOnTapUp = false;
      _setSelection(null);
    }
    _syncHighlightNotifier();
    // The board dimensions depend on the variant, so this is the only change of
    // the game data that requires a rebuild.
    if (_controller.game.rule != _rule) {
      setState(() {
        _drawOrigin = null;
        _shapeAvatar = null;
      });
    }
  }

  @override
  void didUpdateWidget(Shogiboard oldBoard) {
    super.didUpdateWidget(oldBoard);
    if (oldBoard.controller != widget.controller) {
      oldBoard.controller.removeListener(_onControllerChange);
      oldBoard.controller.drawnShapesNotifier.removeListener(_onDrawnShapesChange);
      oldBoard.controller.premoveNotifier.removeListener(_onPremoveChange);
      oldBoard.controller.detach();
      oldBoard.controller.selectedHandPieceNotifier.value = null;
      _controller.attachTo(this, widget.settings.animationDuration, handGestureDelegate: this);
      _controller.addListener(_onControllerChange);
      _controller.drawnShapesNotifier.addListener(_onDrawnShapesChange);
      _controller.premoveNotifier.addListener(_onPremoveChange);
      _lastSideToMove = _controller.game.sideToMove;
      _pendingPromotionViaDragAndDrop = false;
    }

    if (!widget.settings.enableZoom) {
      _controller.resetZoom();
    } else if (oldBoard.orientation != widget.orientation) {
      _controller.zoomNotifier.value = _zoom.flipped;
    }

    if (oldBoard.settings.drawShape.enable != widget.settings.drawShape.enable) {
      _drawOrigin = null;
      _shapeAvatar = null;
      // pieces cannot be played while drawing
      if (widget.settings.drawShape.enable) {
        _cancelGesture();
        _cancelPendingPromotion();
      }
    }

    _syncHighlightNotifier();

    if (oldBoard.settings.pieceAssets != widget.settings.pieceAssets) {
      _imagesLoaded = ShogigroundImages.instance.isAllLoaded(widget.settings.pieceAssets);
      if (!_imagesLoaded) _loadImages(widget.settings.pieceAssets);
    }

    if (oldBoard.settings.colorScheme != widget.settings.colorScheme) {
      _highlightImagesLoaded = _areHighlightImagesLoaded();
      if (!_highlightImagesLoaded) _loadHighlightImages();
    }

    if (oldBoard.settings.animationDuration != widget.settings.animationDuration) {
      _controller.animationDuration = widget.settings.animationDuration;
    }
  }

  /// Updates the highlight notifier with the current selection state so
  /// [HighlightsPainter] repaints without a full widget rebuild.
  void _syncHighlightNotifier() {
    final game = _controller.game;
    final handPiece = _selectedHandPiece;
    Set<Square> moveDests = const {};
    Set<Square> premoveDests = const {};
    if (widget.settings.showValidMoves) {
      if (handPiece == null) {
        moveDests = game.validMoves[selected] ?? const {};
        premoveDests = _premoveDests ?? const {};
      } else if (_isMovable(handPiece)) {
        moveDests = {for (final role in _dropRoles(handPiece)) ...?game.validDrops[role]};
      } else if (_isPremovable(handPiece)) {
        premoveDests = predropsOf(handPiece, pieces, rule: game.rule);
      }
    }
    _controller.highlightNotifier.update(
      selected: selected,
      moveDests: moveDests,
      premoveDests: premoveDests,
      occupiedSquares: _controller.pieces.keys.toSet(),
      lastMove: _controller.lastMove,
      premove: _controller.waitingPremove,
      checks: game.checks,
    );
  }

  /// Selects a square, or nothing, and triggers a highlights repaint via the notifier.
  ///
  /// This always deselects the piece in hand.
  void _setSelection(Square? newSelected, {Set<Square>? newPremoveDests}) {
    selected = newSelected;
    _selectedPiece = pieces[newSelected];
    _premoveDests = newPremoveDests;
    _controller.selectedHandPieceNotifier.value = null;
    _syncHighlightNotifier();
  }

  /// Selects a piece in hand, which deselects the current square.
  void _setHandSelection(Piece piece) {
    selected = null;
    _selectedPiece = null;
    _premoveDests = null;
    _controller.selectedHandPieceNotifier.value = piece;
    _syncHighlightNotifier();
  }

  /// The part of the board that is visible.
  BoardZoom get _zoom =>
      widget.settings.enableZoom ? _controller.zoomNotifier.value : BoardZoom.none;

  /// Position of the grid on the board, which is not zero if there is a border.
  Offset get _gridOffset =>
      widget.settings.enableBorder
          ? Offset(_geometry.borderWidth, _geometry.borderWidth)
          : Offset.zero;

  /// Size of the board, including the border.
  Size get _boardSize => _geometry.size + _gridOffset * 2;

  /// The size of a square on the screen.
  Size get _visibleSquareSize => _geometry.squareSize * _zoom.scale;

  RenderBox get _renderBox => context.findRenderObject()! as RenderBox;

  /// Returns the square at a position on the board, or `null` if there is none or if it is hidden
  /// because the board is zoomed.
  Square? _squareAt(Offset localPosition) {
    final viewPosition = _zoom.boardToView(localPosition + _gridOffset, _boardSize);
    // When not zoomed, the edges are those of the grid.
    if (_zoom.isZoomed && !(Offset.zero & _boardSize).contains(viewPosition)) return null;
    return _geometry.offsetSquare(localPosition);
  }

  /// Returns the top left corner of the square under the pointer as a global offset.
  Offset? _squareTargetGlobalOffset(Offset localPosition) {
    final square = _squareAt(localPosition);
    if (square == null) return null;
    return _renderBox.localToGlobal(
      _zoom.boardToView(_geometry.squareOffset(square) + _gridOffset, _boardSize),
    );
  }

  /// Converts a global position to a position on the board, excluding the border.
  Offset _globalToBoard(Offset position) =>
      _zoom.viewToBoard(_renderBox.globalToLocal(position), _boardSize) - _gridOffset;

  /// Handles a second finger on the board: the user is not playing but zooming.
  void _onZoomStart() {
    _zoomStartScale = _zoom.scale;
    _cancelDrawing();
    final before = _stateBeforeGesture;
    if (before == null) return;
    _stateBeforeGesture = null;
    // The first finger was not meant to select or deselect anything.
    _cancelGesture();
    if (_controller.interactive) {
      final handPiece = before.handPiece;
      if (handPiece != null && _isSelectableInHand(handPiece)) {
        _setHandSelection(handPiece);
      } else if (before.selected != null) {
        onSelectSquare(before.selected);
      }
    }
    _controller.drawnShapesNotifier.value = before.drawnShapes;
  }

  void _onZoomUpdate(Offset from, Offset to, double scale) {
    if (!mounted) return;
    _controller.zoomNotifier.value = _zoom.moved(
      from: _renderBox.globalToLocal(from),
      to: _renderBox.globalToLocal(to),
      scale: (_zoomStartScale * scale).clamp(1.0, BoardZoom.maxScale(_geometry)),
      size: _boardSize,
    );
  }

  void _onZoomEnd() {
    if (!mounted) return;
    _controller.zoomNotifier.value = _zoom.settled;
  }

  @override
  void onHandPointerDown(PointerDownEvent event, Piece? piece) {
    _activePointers++;
    _stateBeforeGesture = null;
    if (event.buttons != kPrimaryButton) return;

    if (widget.settings.drawShape.enable) {
      _cancelDrawing();
      return;
    }

    if (!_controller.interactive) return;

    // same as on the board: only one pointer can play
    if (_activePointers > 1) {
      _cancelGesture();
      return;
    }

    _gesturePointerDownEvent = event;
    _isHandGesture = true;
    _cancelPendingPromotion();

    final premoveBefore = _controller.premove;
    if (piece == null || !_isSelectableInHand(piece)) {
      _setSelection(null);
    } else {
      if (_controller.drawnShapes.isNotEmpty) _controller.clearDrawnShapes();
      if (piece == _selectedHandPiece) {
        _shouldDeselectOnTapUp = true;
      } else {
        _setHandSelection(piece);
      }
    }

    if (premoveBefore != null) {
      if (_selectedHandPiece != null) {
        _premoveToCancelOnPointerUp = premoveBefore;
      } else {
        _controller.premove = null;
      }
    }

    if (widget.settings.pieceShiftMethod == PieceShiftMethod.drag) {
      _shouldDeselectOnTapUp = true;
    }
  }

  @override
  void onHandPointerMove(PointerMoveEvent event) {
    if (!mounted) return;
    _onPointerMove(event, _globalToBoard(event.position));
  }

  @override
  void onHandPointerUp(PointerUpEvent event, {required bool isOverOrigin}) {
    if (_activePointers > 0) _activePointers--;
    if (!mounted) return;
    _onPointerUp(event, _globalToBoard(event.position), isOverHandOrigin: isOverOrigin);
  }

  @override
  void onSelectSquare(Square? square) {
    final piece = pieces[square];
    if (square != null && _isMovable(piece)) {
      _setSelection(square);
    } else if (square != null && _isPremovable(piece)) {
      _setSelection(square, newPremoveDests: premovesOf(square, pieces, rule: _rule));
    } else {
      _setSelection(null);
    }
  }

  @override
  void onHandPointerCancel(PointerCancelEvent event) {
    if (_activePointers > 0) _activePointers--;
    _onPointerCancel(event);
  }

  void _onPointerDown(PointerDownEvent details) {
    if (details.buttons != kPrimaryButton) return;

    final square = _squareAt(details.localPosition);
    if (square == null) return;

    widget.onTouchedSquare?.call(square);

    // The promotion selector covers the board and has its own gestures.
    if (_controller.pendingPromotion != null) return;

    final Piece? piece = pieces[square];

    // Drawing replaces playing. As when playing, an additional pointer cancels the current gesture.
    if (widget.settings.drawShape.enable) {
      if (_activePointers > 1) {
        _cancelDrawing();
        return;
      }
      setState(() {
        _drawOrigin = details;
        _shapeAvatar = Circle(
          color: widget.settings.drawShape.newShapeColor,
          orig: square,
          scale: 0.80,
        );
      });
      return;
    }

    // selecting a piece to move should clear drawn shapes
    if ((_isMovable(piece) || _isPremovable(piece)) && _controller.drawnShapes.isNotEmpty) {
      _controller.clearDrawnShapes();
    }

    if (!_controller.interactive) return;

    // From here on, we only allow 1 pointer to interact with the board. While
    // more than one pointer is down, any additional pointer cancels the current
    // gesture and is ignored.
    if (_activePointers > 1) {
      // With no gesture to cancel, the user can be zooming again: this must not deselect the piece.
      if (_gesturePointerDownEvent != null || !_isPossibleZoom(details)) _cancelGesture();
      return;
    }

    // keep a reference to the pointer that owns this gesture, so its move and up
    // events can be matched against it
    _gesturePointerDownEvent = details;
    _isHandGesture = false;

    final premoveBefore = _controller.premove;

    // a piece was selected and the user taps on a different square:
    // - try to move the piece to the target square
    // - if the move was not possible but there is a movable piece under the
    // target square, select it
    if (_selectedHandPiece != null || (selected != null && square != selected)) {
      // When moveOnRelease or zoom is enabled, don't move yet: arm the move and show a
      // target following the finger. The move is committed on pointer up.
      if (widget.settings.moveOnRelease || _isPossibleZoom(details)) {
        final selectedPiece = _selectedHandPiece ?? pieces[selected];
        final canMoveSelected =
            _selectedHandPiece != null
                ? _dropChoices(_selectedHandPiece!, square).isNotEmpty
                : (_isMovable(selectedPiece) && _canMoveTo(selected!, square)) ||
                    (_isPremovable(selectedPiece) && _canPremoveTo(selected!, square));
        // The selected piece cannot go to the touched square, but another
        // piece of the player is there: select it right away so it can be
        // dragged, instead of arming a move of the previously selected piece.
        if (!canMoveSelected && _isMovable(piece)) {
          _setSelection(square);
        } else if (!canMoveSelected && _isPremovable(piece)) {
          _setSelection(square, newPremoveDests: premovesOf(square, pieces, rule: _rule));
        } else {
          _beginReleaseMove(details);
        }
      } else {
        _moveSelectedOrSelect(square);
      }
    }
    // the selected piece is touched again:
    // - deselect the piece on the next tap up event (as we don't want to deselect
    // the piece when the user drags it)
    else if (selected == square) {
      _shouldDeselectOnTapUp = true;
    }
    // no piece was selected yet and a movable piece is touched:
    // - select the piece
    else if (_isMovable(piece)) {
      _setSelection(square);
    }
    // no piece was selected yet and a premovable piece is touched:
    // - select the piece
    // - make the premove destinations
    else if (_isPremovable(piece)) {
      _setSelection(square, newPremoveDests: premovesOf(square, pieces, rule: _rule));
    }

    // a premove was set before this gesture and it was not replaced by a new one:
    // - if the user is holding one of their pieces, or if a second finger can follow to zoom,
    //   cancel the premove on pointer up
    // - otherwise cancel it right away
    if (premoveBefore != null && identical(_controller.premove, premoveBefore)) {
      if (selected == square || _isPossibleZoom(details)) {
        _premoveToCancelOnPointerUp = premoveBefore;
      } else {
        _controller.premove = null;
      }
    }

    // prevent moving the piece by 2 taps when the piece shift method is drag only
    if (widget.settings.pieceShiftMethod == PieceShiftMethod.drag) {
      _shouldDeselectOnTapUp = true;
    }
  }

  /// Whether the pointer can be one of the two fingers of a zoom gesture.
  bool _isPossibleZoom(PointerDownEvent event) =>
      widget.settings.enableZoom && event.kind == PointerDeviceKind.touch;

  /// Handles a pointer that moves to [localPosition] on the board, or outside of it.
  void _onPointerMove(PointerMoveEvent details, Offset localPosition) {
    if (details.buttons != kPrimaryButton) return;
    if (!mounted) return;

    if (_drawOrigin != null) {
      if (_drawOrigin!.pointer != details.pointer) return;
      final distance = (details.position - _drawOrigin!.position).distance;
      final square = _squareAt(localPosition);
      if (square == null || distance <= _kDragDistanceThreshold) return;
      final shape = _shapeAvatar!.newDest(square);
      if (shape != _shapeAvatar) setState(() => _shapeAvatar = shape);
      return;
    }

    // While a moveOnRelease destination is being chosen, the square target
    // follows the finger; the move is committed on pointer up.
    if (_releaseMoveTarget != null) {
      if (_gesturePointerDownEvent != null &&
          _gesturePointerDownEvent!.pointer == details.pointer) {
        _releaseMoveTarget!.updateSquareTarget(_squareTargetGlobalOffset(localPosition));
      }
      return;
    }

    if (_gesturePointerDownEvent == null ||
        _gesturePointerDownEvent!.pointer != details.pointer ||
        widget.settings.pieceShiftMethod == PieceShiftMethod.tapTwoSquares) {
      return;
    }

    final distance = (details.position - _gesturePointerDownEvent!.position).distance;
    if (_dragAvatar == null && distance > _kDragDistanceThreshold) {
      _onDragStart(_gesturePointerDownEvent!);
    }

    _dragAvatar?.update(details);
    _dragAvatar?.updateSquareTarget(_squareTargetGlobalOffset(localPosition));
  }

  /// Handles a pointer released at [localPosition] on the board, or outside of it.
  ///
  /// For a gesture that has started in hand, [isOverHandOrigin] tells if it ends on the same piece.
  void _onPointerUp(PointerUpEvent details, Offset localPosition, {bool isOverHandOrigin = false}) {
    if (!mounted) return;

    if (_drawOrigin != null) {
      if (_drawOrigin!.pointer != details.pointer) return;
      final shape = _shapeAvatar!.withScale(1.0);
      _cancelDrawing();
      _controller.toggleDrawnShape(shape);
      return;
    }

    if (_gesturePointerDownEvent == null || _gesturePointerDownEvent!.pointer != details.pointer) {
      return;
    }

    final square = _squareAt(localPosition);

    // handle pointer up while choosing a moveOnRelease destination: commit the
    // move on the square under the released pointer
    if (_releaseMoveTarget != null) {
      _endReleaseMoveTarget();
      if (square != null && square != selected) {
        _moveSelectedOrSelect(square);
      } else {
        _setSelection(null);
      }
      _cancelPendingPremove();
      _shouldDeselectOnTapUp = false;
      _gesturePointerDownEvent = null;
      return;
    }

    // handle pointer up while dragging a piece
    if (_dragAvatar != null) {
      bool shouldDeselect = true;

      if (square != null) {
        if (square != selected) {
          // a successful move has already cleared the selection, and the app can have set a new one
          shouldDeselect = !_tryMoveOrPremoveTo(square, drop: true);
        } else {
          // if piece shift method is drag only we always deselect the piece after a drag
          shouldDeselect = widget.settings.pieceShiftMethod == PieceShiftMethod.drag;
        }
      } else if (isOverHandOrigin) {
        shouldDeselect = widget.settings.pieceShiftMethod == PieceShiftMethod.drag;
      }
      _onDragEnd();
      if (shouldDeselect) _setSelection(null);
      _draggedPieceSquareNotifier.value = null;
    }
    // handle pointer up while not dragging a piece
    else if (_selectedHandPiece != null) {
      if (_isHandGesture && isOverHandOrigin && _shouldDeselectOnTapUp) _setSelection(null);
    } else if (selected != null) {
      if (square == selected && _shouldDeselectOnTapUp) {
        _shouldDeselectOnTapUp = false;
        _setSelection(null);
        _playInPlace(square!);
      }
    }

    _cancelPendingPremove();
    _shouldDeselectOnTapUp = false;
    _gesturePointerDownEvent = null;
  }

  /// Cancels the premove that was pending when the current gesture started,
  /// unless the gesture has replaced it with a new premove.
  void _cancelPendingPremove() {
    final premove = _premoveToCancelOnPointerUp;
    _premoveToCancelOnPointerUp = null;
    if (premove != null && identical(_controller.premove, premove)) {
      _controller.premove = null;
    }
  }

  void _onPointerCancel(PointerCancelEvent details) {
    if (!mounted) return;

    if (_drawOrigin != null) {
      if (_drawOrigin!.pointer == details.pointer) _cancelDrawing();
      return;
    }

    if (_gesturePointerDownEvent == null || _gesturePointerDownEvent!.pointer != details.pointer) {
      return;
    }

    _onDragEnd();
    _endReleaseMoveTarget();
    _draggedPieceSquareNotifier.value = null;
    _gesturePointerDownEvent = null;
    _premoveToCancelOnPointerUp = null;
    _shouldDeselectOnTapUp = false;
  }

  void _onDragStart(PointerEvent origin) {
    final bool isMousePointer = origin.kind == PointerDeviceKind.mouse;
    final localPosition = _globalToBoard(origin.position);
    final square = _isHandGesture ? null : _squareAt(localPosition);
    final Piece? piece;
    if (_isHandGesture) {
      piece = _selectedHandPiece;
    } else {
      // The touched piece is not selected if it has just been moved there by a tap.
      piece = square != null && square == selected ? pieces[square] : null;
    }
    final squareSize = _visibleSquareSize;
    // The dragged piece is enlarged to be visible around the finger, which a zoomed one already is.
    final isEnlarged = !isMousePointer && widget.settings.dragFeedbackScale != 1;
    final feedbackSize =
        isEnlarged
            ? _geometry.squareSize * math.max(widget.settings.dragFeedbackScale, _zoom.scale)
            : squareSize;
    if (piece != null && (_isMovable(piece) || _isPremovable(piece))) {
      _draggedPieceSquareNotifier.value = square;

      final Offset feedbackOffset =
          !isEnlarged
              ? Offset(-feedbackSize.width / 2, -feedbackSize.height / 2)
              : Offset(
                (widget.settings.dragFeedbackOffset.dx - 1) * feedbackSize.width / 2,
                (widget.settings.dragFeedbackOffset.dy - 1) * feedbackSize.height / 2,
              );

      final targetKind =
          isMousePointer && widget.settings.dragTargetKind != DragTargetKind.none
              ? DragTargetKind.square
              : widget.settings.dragTargetKind;

      final image = ShogigroundImages.instance.get(
        widget.settings.pieceAssets.assetFor(piece, facingUp: _isFacingUp(piece.side)),
      );

      _dragAvatar = _DragAvatar(
        overlayState: Overlay.of(context, debugRequiredFor: widget),
        initialPosition: origin.position,
        initialTargetPosition: _squareTargetGlobalOffset(localPosition),
        image: image,
        feedbackSize: feedbackSize,
        feedbackOffset: feedbackOffset,
        targetKind: targetKind,
        squareSize: squareSize,
      );
    }
  }

  void _onDragEnd() {
    _dragAvatar?.end();
    _dragAvatar = null;
  }

  /// Tries to move the selected piece to [square]; if that is not possible but a
  /// movable piece sits on [square], selects it instead; otherwise clears the
  /// selection.
  void _moveSelectedOrSelect(Square square) {
    final couldMove = _tryMoveOrPremoveTo(square);
    // The selection is already cleared, unless the app has set a new one.
    if (couldMove) return;
    if (_isMovable(pieces[square])) {
      _setSelection(square);
    } else if (_isPremovable(pieces[square])) {
      _setSelection(square, newPremoveDests: premovesOf(square, pieces, rule: _rule));
    } else {
      _setSelection(null);
    }
  }

  /// Starts following the pointer with a square target so the user can choose a
  /// move destination, committed on pointer up (see [ShogiboardSettings.moveOnRelease]).
  void _beginReleaseMove(PointerDownEvent origin) {
    final bool isMousePointer = origin.kind == PointerDeviceKind.mouse;
    final targetKind =
        isMousePointer && widget.settings.dragTargetKind != DragTargetKind.none
            ? DragTargetKind.square
            : widget.settings.dragTargetKind;
    _releaseMoveTarget = _DragAvatar(
      overlayState: Overlay.of(context, debugRequiredFor: widget),
      initialPosition: origin.position,
      initialTargetPosition: _squareTargetGlobalOffset(origin.localPosition),
      image: null,
      feedbackSize: _visibleSquareSize,
      feedbackOffset: Offset.zero,
      targetKind: targetKind,
      squareSize: _visibleSquareSize,
    );
  }

  void _endReleaseMoveTarget() {
    _releaseMoveTarget?.end();
    _releaseMoveTarget = null;
  }

  /// Discards the shape being drawn.
  void _cancelDrawing() {
    if (_drawOrigin == null) return;
    setState(() {
      _drawOrigin = null;
      _shapeAvatar = null;
    });
  }

  /// Cancels the current gesture and stops current selection/drag.
  void _cancelGesture() {
    _dragAvatar?.end();
    _dragAvatar = null;
    _releaseMoveTarget?.end();
    _releaseMoveTarget = null;
    _setSelection(null);
    _draggedPieceSquareNotifier.value = null;
    _gesturePointerDownEvent = null;
    _shouldDeselectOnTapUp = false;
    _premoveToCancelOnPointerUp = null;
  }

  /// Whether the pieces of this side point to the top of the screen.
  bool _isFacingUp(Side side) => side == widget.orientation;

  /// Whether the piece in hand can be selected, to drop it now or as a premove.
  bool _isSelectableInHand(Piece piece) =>
      (_isMovable(piece) || _isPremovable(piece)) &&
      readHandsSfen(_controller.rule, _controller.sfen).side(piece.side).countOf(piece.role) > 0;

  bool _isSelectionValid() {
    final piece = pieces[selected];
    return piece == _selectedPiece && (_isMovable(piece) || _isPremovable(piece));
  }

  /// Whether the piece is movable by the current side to move.
  bool _isMovable(Piece? piece) {
    final game = _controller.game;
    return piece != null &&
        (game.playerSide == PlayerSide.both || game.playerSide.name == piece.side.name) &&
        game.sideToMove == piece.side;
  }

  /// Whether the piece is premovable by the current side to move.
  bool _isPremovable(Piece? piece) {
    return piece != null && _isPremovableSide(piece.side);
  }

  /// Whether the side can make premoves, because it is waiting for its turn.
  bool _isPremovableSide(Side side) {
    final game = _controller.game;
    return widget.settings.enablePremoves &&
        game.playerSide.name == side.name &&
        game.sideToMove != side;
  }

  /// Whether the piece is allowed to be moved to the target square.
  bool _canMoveTo(Square orig, Square dest) {
    final validDests = _controller.game.validMoves[orig];
    return orig != dest && validDests != null && validDests.contains(dest);
  }

  /// Whether the piece is allowed to be premoved to the target square.
  bool _canPremoveTo(Square orig, Square dest) {
    return orig != dest && premovesOf(orig, pieces, rule: _rule).contains(dest);
  }

  /// The roles that a piece in hand can take when it is dropped.
  ///
  /// Only the pieces of kyotoshogi have two: the role in hand comes first, then the promoted one.
  List<Role> _dropRoles(Piece piece) {
    final rule = _controller.rule;
    final promotedRole = promotableOnDrop(rule, piece) ? promote(rule, piece.role) : null;
    return [piece.role, if (promotedRole != null) promotedRole];
  }

  /// The roles as which the piece in hand can be dropped, or predropped, to the target square.
  List<Role> _dropChoices(Piece piece, Square dest) {
    final roles = _dropRoles(piece);
    if (_isPremovable(piece)) {
      return predropsOf(piece, pieces, rule: _controller.rule).contains(dest) ? roles : const [];
    }
    if (!_isMovable(piece)) return const [];
    // The game data can have the destinations of only one of the roles, which then apply to both.
    final validDrops = _controller.game.validDrops;
    final known = roles.where(validDrops.containsKey);
    final allowed = known.where((role) => validDrops[role]!.contains(dest)).toList();
    return allowed.isNotEmpty && known.length == 1 ? roles : allowed;
  }

  /// The piece that is moved or dropped by the user.
  Piece? _pieceOf(MoveOrDrop move) => switch (move) {
    NormalMove(:final from) => pieces[from],
    DropMove(:final role) => Piece(
      side: switch (_controller.game.playerSide) {
        PlayerSide.sente => Side.sente,
        PlayerSide.gote => Side.gote,
        PlayerSide.both || PlayerSide.none => _controller.game.sideToMove,
      },
      role: role,
    ),
  };

  /// Whether the [move], for which a promotion is pending, can still be made after a change of the
  /// position.
  bool _isStillPossible(MoveOrDrop move) {
    final piece = _pieceOf(move);
    if (piece == null) return false;
    return switch (move) {
      NormalMove(:final from, :final to) =>
        _canMoveTo(from, to) || (_isPremovable(piece) && _canPremoveTo(from, to)),
      DropMove(:final to) => _isSelectableInHand(piece) && _dropChoices(piece, to).length > 1,
    };
  }

  /// Asks the user whether to promote before making the [move] of the [side].
  void _askPromotion(MoveOrDrop move, Side side, {required bool drop}) {
    _setSelection(null);
    _pendingPromotionViaDragAndDrop = drop;
    _controller.pendingPromotion = move;
    // Both choices must be visible.
    if (_zoom.isZoomed) {
      final rect = PromotionSelector.choicesRect(move.to, side, _geometry);
      _controller.zoomNotifier.value = _zoom.revealing(rect.shift(_gridOffset), _boardSize);
    }
  }

  void _cancelPendingPromotion() {
    _pendingPromotionViaDragAndDrop = false;
    _controller.pendingPromotion = null;
  }

  /// Plays a move that stays on the [square], if the game data allows it.
  ///
  /// See the documentation of [Shogiboard] about the lion.
  void _playInPlace(Square square) {
    final piece = pieces[square];
    if (_isMovable(piece) && (_controller.game.validMoves[square]?.contains(square) ?? false)) {
      _completeMove(NormalMove(from: square, to: square), piece!.side, drop: false);
    }
  }

  /// Tries to drop or set a predrop of the [piece] in hand to the target square.
  ///
  /// Returns true if the drop/predrop was successful.
  bool _tryDropOrPredropTo(Piece piece, Square square, {required bool drop}) {
    final choices = _dropChoices(piece, square);
    if (choices.isEmpty) return false;
    if (choices.length > 1) {
      _askPromotion(DropMove(to: square, role: piece.role), piece.side, drop: drop);
    } else {
      _completeMove(DropMove(to: square, role: choices.single), piece.side, drop: drop);
    }
    return true;
  }

  /// Tries to move or set a premove the selected piece to the target square.
  ///
  /// Returns true if the move/premove was successful.
  bool _tryMoveOrPremoveTo(Square square, {bool drop = false}) {
    final handPiece = _selectedHandPiece;
    if (handPiece != null) return _tryDropOrPredropTo(handPiece, square, drop: drop);

    final from = selected;
    final piece = from != null ? pieces[from] : null;
    if (from == null || piece == null) return false;
    if (!_canMoveTo(from, square) && !(_isPremovable(piece) && _canPremoveTo(from, square))) {
      return false;
    }

    final move = NormalMove(from: from, to: square);
    if (!pieceCanPromote(_rule, piece, from, square, pieces[square])) {
      _completeMove(move, piece.side, drop: drop);
    } else if (pieceForcePromote(_rule, piece, square)) {
      _completeMove(move.withPromotion(true), piece.side, drop: drop);
    } else {
      _askPromotion(move, piece.side, drop: drop);
    }
    return true;
  }

  /// Plays the [move] of the [side], or registers it as a premove if it isn't its turn.
  ///
  /// The promotion of the [move] must be already decided. This clears the selection first, so that the
  /// app can select another square when it receives the move.
  void _completeMove(MoveOrDrop move, Side side, {required bool drop}) {
    _setSelection(null);
    if (_isPremovableSide(side)) {
      _controller.premove = move;
    } else {
      if (drop) _controller.recordDropMove(move);
      widget.onMove?.call(move, viaDragAndDrop: drop);
    }
  }
}

// For the logic behind this see:
// https://github.com/flutter/flutter/blob/stable/packages/flutter/lib/src/widgets/drag_target.dart#L805
// and:
// https://github.com/flutter/flutter/blob/ee4e09cce01d6f2d7f4baebd247fde02e5008851/packages/flutter/lib/src/widgets/overlay.dart#L58
class _DragAvatar {
  final OverlayState overlayState;
  final ValueNotifier<Offset> _positionNotifier;
  final ValueNotifier<Offset?> _squareTargetNotifier;
  late final OverlayEntry _pieceEntry;
  late final OverlayEntry _squareTargetEntry;

  _DragAvatar({
    required this.overlayState,
    required Offset initialPosition,
    Offset? initialTargetPosition,
    required ui.Image? image,
    required Size feedbackSize,
    required Offset feedbackOffset,
    required DragTargetKind targetKind,
    required Size squareSize,
  }) : _positionNotifier = ValueNotifier<Offset>(initialPosition),
       _squareTargetNotifier = ValueNotifier<Offset?>(initialTargetPosition) {
    // Only the paint phase runs on each pointer move.
    _pieceEntry = OverlayEntry(
      builder:
          (_) => Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: DragPiecePainter(
                  image: image,
                  feedbackSize: feedbackSize,
                  feedbackOffset: feedbackOffset,
                  positionNotifier: _positionNotifier,
                ),
              ),
            ),
          ),
    );
    _squareTargetEntry = OverlayEntry(
      builder:
          (_) => Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: DragSquareTargetPainter(
                  squareSize: squareSize,
                  targetKind: targetKind,
                  positionNotifier: _squareTargetNotifier,
                ),
              ),
            ),
          ),
    );
    overlayState.insert(_squareTargetEntry);
    overlayState.insert(_pieceEntry);
  }

  void update(PointerEvent details) {
    _positionNotifier.value = _positionNotifier.value + details.delta;
  }

  void updateSquareTarget(Offset? squareTargetOffset) {
    if (_squareTargetNotifier.value != squareTargetOffset) {
      _squareTargetNotifier.value = squareTargetOffset;
    }
  }

  void end() {
    _finishDrag();
  }

  void cancel() {
    _finishDrag();
  }

  void _finishDrag() {
    _pieceEntry.remove();
    _squareTargetEntry.remove();
    _positionNotifier.dispose();
    _squareTargetNotifier.dispose();
  }
}
