import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

import 'animation.dart';
import 'board_painter.dart';
import 'zoom.dart';
import '../sfen.dart';
import '../models.dart';

/// Receives the gestures made on a [ShogiHand], implemented by the board of its controller.
///
/// The hand only forwards its pointer events. The board owns the whole play gesture, so a piece in
/// hand is selected, dragged and dropped by the same rules as a piece on the board.
@internal
abstract interface class HandGestureDelegate {
  /// A pointer touched the [piece], or an empty place of the hand if it is `null`.
  void onHandPointerDown(PointerDownEvent event, Piece? piece);

  /// The pointer moved.
  void onHandPointerMove(PointerMoveEvent event);

  /// The pointer was released, possibly over the place in hand it had touched ([isOverOrigin]).
  void onHandPointerUp(PointerUpEvent event, {required bool isOverOrigin});

  /// The pointer was canceled.
  void onHandPointerCancel(PointerCancelEvent event);

  /// The app selects the piece on the [square], or nothing if it is `null`.
  void onSelectSquare(Square? square);
}

/// Controls the board position, game state, and piece animations for a [Shogiboard].
///
/// ## Interactivity
///
/// A controller drives a [Shogiboard]. To make the board non-interactive (e.g.
/// at the end of a game), update it with game data whose `playerSide` is
/// [PlayerSide.none]. For a fully static board, use [StaticShogiboard] instead.
///
/// ## Updating the position
///
/// Call [updatePosition] after each move to advance the board. Pass
/// `animate: false` to switch positions without animation, and `resetPremove: true` to clear any
/// registered premove when jumping to an arbitrary position.
///
/// ## Premoves
///
/// Read [premove] or subscribe to [premoveNotifier] to detect a pending premove.
/// The parent is responsible for executing the premove at the right time (after
/// the opponent moves) and for clearing it with `premove = null` when needed.
///
/// ## Hands
///
/// Give the same controller to one or two [ShogiHand]s to let the user drop pieces. The piece
/// selected in hand is kept here, see [selectedHandPiece].
///
/// ## Drawn shapes
///
/// User-drawn shapes are managed internally by the board via gestures.
/// External shapes are supplied via [Shogiboard.shapes].
///
/// ## Zoom
///
/// The user can zoom in with two fingers, see [ShogiboardSettings.enableZoom]. The zoom is kept when
/// the position changes, until [resetZoom] is called or the [GameData.rule] changes.
///
/// The controller must be disposed when no longer needed.
class ShogiboardController extends ChangeNotifier {
  /// Creates a controller for an interactive [Shogiboard] driven by [game].
  ShogiboardController({required GameData game}) {
    _gameNotifier = ValueNotifier(game);
    _piecesNotifier = ValueNotifier(readBoardSfen(game.rule, game.sfen));
    _translatingPiecesNotifier = ValueNotifier({});
    _fadingPiecesNotifier = ValueNotifier({});
    _highlightNotifier = BoardHighlightNotifier();
    _drawnShapesNotifier = ValueNotifier({});
    _pendingPromotionNotifier = ValueNotifier(null);
    _premoveNotifier = ValueNotifier(null);
    _selectedHandPieceNotifier = ValueNotifier(null);
    _zoomNotifier = ValueNotifier(BoardZoom.none);
  }

  MoveOrDrop? _lastDropMove;

  late final ValueNotifier<GameData> _gameNotifier;
  late final ValueNotifier<Pieces> _piecesNotifier;
  late final ValueNotifier<TranslatingPieces> _translatingPiecesNotifier;
  late final ValueNotifier<FadingPieces> _fadingPiecesNotifier;
  late final BoardHighlightNotifier _highlightNotifier;
  late final ValueNotifier<Set<Shape>> _drawnShapesNotifier;
  late final ValueNotifier<MoveOrDrop?> _pendingPromotionNotifier;
  late final ValueNotifier<MoveOrDrop?> _premoveNotifier;
  late final ValueNotifier<Piece?> _selectedHandPieceNotifier;
  late final ValueNotifier<BoardZoom> _zoomNotifier;

  HandGestureDelegate? _handGestureDelegate;

  AnimationController? _animationController;
  CurvedAnimation? _translationAnimation;
  CurvedAnimation? _fadeAnimation;

  // --- Public API ---

  Rule get rule => _gameNotifier.value.rule;
  String get sfen => _gameNotifier.value.sfen;
  GameData get game => _gameNotifier.value;
  MoveOrDrop? get lastMove => _gameNotifier.value.lastMove;
  bool get interactive => _gameNotifier.value.playerSide != PlayerSide.none;
  Pieces get pieces => _piecesNotifier.value;

  /// The currently registered premove, or `null` if none is set.
  MoveOrDrop? get premove => _premoveNotifier.value;

  /// A notifier that fires whenever the premove is set or cleared.
  ///
  /// Useful for parents that need to react to premove changes outside the board
  /// (e.g. updating hand highlights, analytics, or haptic feedback).
  ValueNotifier<MoveOrDrop?> get premoveNotifier => _premoveNotifier;

  /// The piece in hand that the user has selected to drop it, or `null` if there is none.
  ///
  /// At most one piece is selected, either in hand or on the board.
  Piece? get selectedHandPiece => _selectedHandPieceNotifier.value;

  /// The premove, if it is still waiting for the opponent to move.
  @internal
  MoveOrDrop? get waitingPremove =>
      game.playerSide.name == game.sideToMove.opposite.name ? premove : null;

  @internal
  Iterable<Shape> get drawnShapes => _drawnShapesNotifier.value;

  // --- Notifiers consumed by board painters (internal use only) ---

  @internal
  ValueNotifier<GameData?> get gameNotifier => _gameNotifier;
  @internal
  ValueNotifier<Pieces> get piecesNotifier => _piecesNotifier;
  @internal
  ValueNotifier<TranslatingPieces> get translatingPiecesNotifier => _translatingPiecesNotifier;
  @internal
  ValueNotifier<FadingPieces> get fadingPiecesNotifier => _fadingPiecesNotifier;
  @internal
  BoardHighlightNotifier get highlightNotifier => _highlightNotifier;
  @internal
  ValueNotifier<Set<Shape>> get drawnShapesNotifier => _drawnShapesNotifier;
  @internal
  ValueNotifier<MoveOrDrop?> get pendingPromotionNotifier => _pendingPromotionNotifier;
  @internal
  ValueNotifier<Piece?> get selectedHandPieceNotifier => _selectedHandPieceNotifier;

  @internal
  ValueNotifier<BoardZoom> get zoomNotifier => _zoomNotifier;

  /// The board that handles the gestures made on the hands, if one is attached.
  @internal
  HandGestureDelegate? get handGestureDelegate => _handGestureDelegate;

  @internal
  CurvedAnimation get translationAnimation {
    assert(_translationAnimation != null, 'ShogiboardController is not attached to a board.');
    return _translationAnimation!;
  }

  @internal
  CurvedAnimation get fadeAnimation {
    assert(_fadeAnimation != null, 'ShogiboardController is not attached to a board.');
    return _fadeAnimation!;
  }

  // --- Lifecycle (called by _BoardState) ---

  @internal
  void attachTo(
    TickerProvider vsync,
    Duration animationDuration, {
    HandGestureDelegate? handGestureDelegate,
  }) {
    assert(_animationController == null, 'ShogiboardController is already attached.');
    _handGestureDelegate = handGestureDelegate;
    _animationController = AnimationController(
      animationBehavior: AnimationBehavior.preserve,
      duration: animationDuration,
      vsync: vsync,
    );
    _translationAnimation = CurvedAnimation(
      parent: _animationController!,
      curve: Curves.easeInOutCubic,
    );
    _fadeAnimation = CurvedAnimation(parent: _animationController!, curve: Curves.easeInQuad);
    _animationController!.addStatusListener(_onAnimationStatusChanged);
    // Re-attaching with animation pieces still pending means an animation was
    // interrupted by a detach/attach cycle (e.g. the board being reparented
    // during an Android predictive-back gesture). The fresh controller sits at
    // value 0.0, so the translating painter would otherwise draw those pieces
    // frozen at their origin. Commit them straight to the static position; the
    // destination is already reflected in [_piecesNotifier].
    _commitAnimationPieces();
  }

  void _onAnimationStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _commitAnimationPieces();
  }

  /// Drops the translating/fading pieces into the static position.
  ///
  /// The translating pieces have reached their destination (already present in
  /// [_piecesNotifier]) and the fading pieces are gone, so clearing the notifiers
  /// while attached lets the static painter — which skips translating squares —
  /// repaint them, leaving the board in a clean resting state with no lingering
  /// animation pieces that a later detach/attach could resurrect as ghosts.
  void _commitAnimationPieces() {
    if (_translatingPiecesNotifier.value.isNotEmpty) {
      _translatingPiecesNotifier.value = {};
    }
    if (_fadingPiecesNotifier.value.isNotEmpty) {
      _fadingPiecesNotifier.value = {};
    }
  }

  @internal
  void detach() {
    _handGestureDelegate = null;
    _animationController?.removeStatusListener(_onAnimationStatusChanged);
    _fadeAnimation?.dispose();
    _translationAnimation?.dispose();
    _animationController?.dispose();
    _fadeAnimation = null;
    _translationAnimation = null;
    _animationController = null;
    // Note: the translating/fading notifiers are intentionally left untouched
    // here. A completed animation is already committed to the static position by
    // [_onAnimationStatusChanged], and an interrupted one is committed on the next
    // [attachTo], so a detach/attach cycle (e.g. the board being reparented during
    // an Android predictive-back gesture) finds no stale animation state to
    // resurrect. Clearing them here instead would race with the static layer's
    // retained picture on reattach and make the destination pieces briefly
    // disappear.
  }

  @internal
  Duration get animationDuration => _animationController?.duration ?? Duration.zero;
  @internal
  set animationDuration(Duration value) {
    _animationController?.duration = value;
  }

  // --- Public mutation API ---

  /// Sets or clears the premove.
  ///
  /// Assign a non-null [MoveOrDrop] to register a premove, or `null` to clear it.
  /// The board updates its highlight display immediately.
  ///
  /// The parent is still responsible for executing the premove at the right time
  /// (typically after the opponent moves). Read [premove] or listen to [premoveNotifier]
  /// to know when a premove is pending.
  set premove(MoveOrDrop? move) {
    _premoveNotifier.value = move;
  }

  /// The move or drop waiting for the user to choose whether to promote, or `null` if there is
  /// none.
  MoveOrDrop? get pendingPromotion => _pendingPromotionNotifier.value;

  /// Sets or clears the pending promotion.
  ///
  /// Setting a non-null value causes the board to show the promotion selector.
  /// Typically set by the board itself, when the user makes a move that can but does not have to
  /// promote, or drops a piece that can be dropped on either side (in kyotoshogi). The
  /// [DropMove.role] of a pending drop is the role in hand.
  set pendingPromotion(MoveOrDrop? move) {
    _pendingPromotionNotifier.value = move;
  }

  /// Selects the piece on the [square] as if the user had touched it, or deselects everything if it
  /// is `null`.
  ///
  /// It can be called from [Shogiboard.onMove] after [updatePosition], for example to let the user
  /// continue with the second step of a lion. A piece that the user cannot move or premove is not
  /// selected. This does nothing if the controller is not attached to a board.
  void selectSquare(Square? square) => _handGestureDelegate?.onSelectSquare(square);

  @internal
  void toggleDrawnShape(Shape shape) {
    final current = _drawnShapesNotifier.value;
    _drawnShapesNotifier.value =
        current.contains(shape) ? current.difference({shape}) : {...current, shape};
  }

  /// Removes all user-drawn shapes from the board.
  ///
  /// This does not affect externally supplied shapes passed via [Shogiboard.shapes].
  void clearDrawnShapes() {
    _drawnShapesNotifier.value = {};
  }

  /// Shows the whole board again if the user has zoomed in.
  void resetZoom() {
    _zoomNotifier.value = BoardZoom.none;
  }

  /// Records that [move] was just performed via drag and drop.
  ///
  /// Called internally by the board when the user completes a move by dropping a
  /// piece (a board drag or an external hand drop). The next [updatePosition]
  /// uses this to suppress the redundant translation of the already-dragged
  /// piece, then clears it.
  @internal
  // ignore: use_setters_to_change_properties
  void recordDropMove(MoveOrDrop move) {
    _lastDropMove = move;
  }

  /// Updates the board to [game].
  ///
  /// By default, pieces are animated to their new positions. Pass
  /// `animate: false` to switch positions instantly (e.g. analysis seeking or
  /// history navigation).
  ///
  /// By default, any registered premove is preserved. Pass `resetPremove: true`
  /// to clear it — appropriate whenever the new position is not a direct
  /// continuation of the current one (e.g. jumping to an arbitrary position).
  ///
  /// If the triggering move was performed via drag and drop (recorded by the
  /// board through [recordDropMove]), the animation engine automatically
  /// suppresses the redundant translation of the dragged piece.
  ///
  /// Switching to another [GameData.rule] is never animated. It also clears the premove, the
  /// pending promotion and the drawn shapes, whose squares may not exist on the new board, and
  /// resets the zoom.
  void updatePosition(GameData game, {bool animate = true, bool resetPremove = false}) {
    final isRuleChange = game.rule != rule;
    if (isRuleChange) {
      _pendingPromotionNotifier.value = null;
      clearDrawnShapes();
      resetZoom();
    }
    if (!animate || isRuleChange) {
      _animationController?.stop();
      _translatingPiecesNotifier.value = {};
      _fadingPiecesNotifier.value = {};
      _lastDropMove = null;
      _piecesNotifier.value = readBoardSfen(game.rule, game.sfen);
      _gameNotifier.value = game;
      if (resetPremove || isRuleChange) _premoveNotifier.value = null;
      notifyListeners();
      return;
    }

    if (game.sfen != sfen) {
      final lastDrop = _lastDropMove;
      _lastDropMove = null;
      final oldPieces = _piecesNotifier.value;
      _translatingPiecesNotifier.value = {};
      _fadingPiecesNotifier.value = {};

      final newPieces = readBoardSfen(game.rule, game.sfen);

      if ((_animationController?.duration ?? Duration.zero) > Duration.zero) {
        final (tp, fp) = preparePieceAnimations(
          oldPieces,
          newPieces,
          rule: game.rule,
          lastDrop: lastDrop,
          droppedOn: switch (game.lastMove) {
            DropMove(:final to) => to,
            _ => null,
          },
        );
        _translatingPiecesNotifier.value = tp;
        _fadingPiecesNotifier.value = fp;
      }

      if (_translatingPiecesNotifier.value.isNotEmpty || _fadingPiecesNotifier.value.isNotEmpty) {
        _animationController?.forward(from: 0.0);
      } else {
        _animationController?.stop();
      }

      _piecesNotifier.value = newPieces;
    }

    _gameNotifier.value = game;
    if (resetPremove) _premoveNotifier.value = null;

    notifyListeners();
  }

  @override
  void dispose() {
    detach();
    _gameNotifier.dispose();
    _piecesNotifier.dispose();
    _translatingPiecesNotifier.dispose();
    _fadingPiecesNotifier.dispose();
    _highlightNotifier.dispose();
    _drawnShapesNotifier.dispose();
    _pendingPromotionNotifier.dispose();
    _premoveNotifier.dispose();
    _selectedHandPieceNotifier.dispose();
    _zoomNotifier.dispose();
    super.dispose();
  }
}
