import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';

import '../board_settings.dart';
import '../images.dart';
import '../models.dart';
import '../piece_set.dart';
import '../sfen.dart';
import 'background.dart';
import 'board_border.dart';
import 'color_filter.dart';
import 'geometry.dart';
import 'highlight.dart';
import 'piece.dart';
import 'positioned_square.dart';

/// Controls the behavior of pointer events on the board editor.
enum EditorPointerMode {
  /// The default mode where pieces can be dragged around the board.
  drag,

  /// The mode where pieces can be put/removed from the board when the pointer
  /// is over a square.
  edit,
}

/// A shogiboard widget where pieces can be dragged around freely
/// (including dragging piece off and onto the board).
///
/// This widget can be used as the basis for a fully fledged board editor,
/// similar to https://lishogi.org/editor.
///
/// This widget only provides the visual representation of the board and the
/// pieces on it, and responds to pointer events through the [onEditedSquare],
/// [onDroppedPiece], and [onDiscardedPiece] callbacks.
/// The logic for creating a board editor should be implemented by the consumer.
///
/// Use the [pointerMode] property to switch between dragging pieces and
/// adding/removing pieces from the board using pan gestures.
///
/// ## Hands and spare pieces
///
/// The editor has no widget for the pieces in hand or the spare pieces, as their look depends on
/// the app. Put [Draggable]s with a [Piece] as data next to the board to let the user drag new
/// pieces onto it, using [PieceDragFeedback] and the square size of [geometry] so that they look
/// like the pieces of the board. A [DragTarget] next to the board can accept the pieces of the
/// board, for example to put them in hand.
///
/// The [writeBoardSfen] and [writeHandsSfen] functions convert the current state of the editor to
/// the parts of an SFEN string.
class ShogiboardEditor extends StatefulWidget {
  const ShogiboardEditor({
    super.key,
    required this.width,
    this.rule = Rule.shogi,
    required this.orientation,
    required this.pieces,
    this.pointerMode = EditorPointerMode.drag,
    this.settings = const ShogiboardSettings(),
    this.squareHighlights = const {},
    this.onEditedSquare,
    this.onDroppedPiece,
    this.onDiscardedPiece,
  });

  /// Visual width of the board, including the optional border.
  final double width;

  /// The shogi variant, which decides the board dimensions.
  final Rule rule;

  /// Geometry of the board, excluding the optional border.
  ShogiboardGeometry get geometry => ShogiboardGeometry.fromRule(
    rule,
    width: width - (settings.border?.width ?? 0) * 2,
    orientation: orientation,
  );

  /// Side by which the board is oriented.
  final Side orientation;

  /// The pieces to display on the board.
  ///
  /// This is read-only, it will never be modified by the board editor.
  ///
  /// See [readBoardSfen] and [writeBoardSfen] for converting between [Pieces] and SFEN strings.
  final Pieces pieces;

  /// Settings that control the appearance of the board editor.
  final ShogiboardSettings settings;

  /// The current mode of the pointer tool.
  final EditorPointerMode pointerMode;

  final Map<Square, SquareHighlight> squareHighlights;

  /// Called when the given square was edited by the user.
  ///
  /// This is called when the user touches or hover over a square while in edit
  /// mode (i.e. [pointerMode] is [EditorPointerMode.edit]).
  final void Function(Square square)? onEditedSquare;

  /// Called when a piece has been dragged to a new destination square.
  ///
  /// This is active only when [pointerMode] is [EditorPointerMode.drag].
  ///
  /// If `origin` is not `null`, the piece was dragged from that square of the
  /// board editor.
  /// Otherwise, it was dragged from outside the board editor.
  ///
  /// Each square of the board is a [DragTarget<Piece>], so to drop your own
  /// piece widgets onto the board, put them in a [Draggable<Piece>] and set the
  /// data to the piece you want to drop.
  final void Function(Square? origin, Square destination, Piece piece)? onDroppedPiece;

  /// Called when a piece that was originally at the given `square` was dragged
  /// off the board.
  ///
  /// It is also called if the piece is accepted by a [DragTarget] outside of the board, after the
  /// target has received it.
  ///
  /// This is active only when [pointerMode] is [EditorPointerMode.drag].
  final void Function(Square square)? onDiscardedPiece;

  @override
  State<ShogiboardEditor> createState() => _BoardEditorState();
}

class _BoardEditorState extends State<ShogiboardEditor> {
  Square? draggedPieceOrigin;
  bool _isPanning = false;
  Square? _lastEditedSquare;

  @override
  void initState() {
    super.initState();
    if (!ShogigroundImages.instance.isAllLoaded(widget.settings.pieceAssets)) {
      _loadImages(widget.settings.pieceAssets);
    }
  }

  @override
  void didUpdateWidget(covariant ShogiboardEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.pieceAssets != widget.settings.pieceAssets &&
        !ShogigroundImages.instance.isAllLoaded(widget.settings.pieceAssets)) {
      _loadImages(widget.settings.pieceAssets);
    }
  }

  Future<void> _loadImages(PieceAssets assets) async {
    final dpr = WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio;
    await ShogigroundImages.instance.loadAll(assets, devicePixelRatio: dpr);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final geometry = widget.geometry;
    final List<Widget> squareWidgets =
        geometry.squares.map((square) {
          final piece = widget.pieces[square];
          final facingUp =
              piece == null ||
              widget.settings.pieceOrientationBehavior.isFacingUp(
                piece.side,
                orientation: widget.orientation,
              );

          return PositionedSquare(
            key: ValueKey('${square.name}-${piece ?? 'empty'}'),
            geometry: geometry,
            square: square,
            child: DragTarget<Piece>(
              hitTestBehavior: HitTestBehavior.opaque,
              builder: (context, candidateData, rejectedData) {
                return Stack(
                  alignment: Alignment.topLeft,
                  children: [
                    // Show a drop target if a piece is dragged over the square
                    if (candidateData.isNotEmpty)
                      Transform.scale(
                        scale: 2,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Color(0x33000000),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    if (widget.pointerMode == EditorPointerMode.drag && piece != null)
                      Draggable(
                        hitTestBehavior: HitTestBehavior.translucent,
                        dragAnchorStrategy: pointerDragAnchorStrategy,
                        data: piece,
                        feedback: PieceDragFeedback(
                          squareSize: geometry.squareSize,
                          scale: widget.settings.dragFeedbackScale,
                          offset: widget.settings.dragFeedbackOffset,
                          piece: piece,
                          pieceAssets: widget.settings.pieceAssets,
                          facingUp: facingUp,
                        ),
                        childWhenDragging: const SizedBox.shrink(),
                        onDragStarted: () => draggedPieceOrigin = square,
                        onDraggableCanceled: (_, _) => _discardPiece(square),
                        // A square of the board has already reset the origin if it has accepted the
                        // piece, so otherwise a target outside of the board did.
                        onDragCompleted: () {
                          if (draggedPieceOrigin == square) _discardPiece(square);
                        },
                        child: PieceWidget(
                          piece: piece,
                          size: geometry.squareSize,
                          pieceAssets: widget.settings.pieceAssets,
                          facingUp: facingUp,
                        ),
                      )
                    else if (piece != null)
                      PieceWidget(
                        piece: piece,
                        size: geometry.squareSize,
                        pieceAssets: widget.settings.pieceAssets,
                        facingUp: facingUp,
                      ),
                  ],
                );
              },
              onAcceptWithDetails: (details) {
                widget.onDroppedPiece?.call(draggedPieceOrigin, square, details.data);
                draggedPieceOrigin = null;
              },
            ),
          );
        }).toList();

    final background = ColorAdjustFilter(
      brightness: widget.settings.brightness,
      contrast: widget.settings.contrast,
      hue: widget.settings.hue,
      child: ShogiboardBackground(
        geometry: geometry,
        colorScheme: widget.settings.colorScheme,
        coordinates: widget.settings.border == null && widget.settings.enableCoordinates,
        fileNotation: widget.settings.fileNotation,
        rankNotation: widget.settings.rankNotation,
      ),
    );

    final List<Widget> highlightedBackground = [
      background,
      for (final MapEntry(key: square, value: highlight) in widget.squareHighlights.entries)
        PositionedSquare(
          key: ValueKey('${square.name}-highlight'),
          geometry: geometry,
          square: square,
          child: highlight,
        ),
    ];

    final board = SizedBox.fromSize(
      size: geometry.size,
      child: GestureDetector(
        onTapDown: (details) => _onTapEvent(details.localPosition),
        onPanStart: (details) => _onPanStart(details.localPosition),
        onPanUpdate: (details) => _onPanUpdate(details.localPosition),
        onPanEnd: (details) => _onPanEndOrCancel(),
        onPanCancel: _onPanEndOrCancel,
        child: Stack(
          alignment: Alignment.topLeft,
          clipBehavior: Clip.none,
          children: [
            if (widget.settings.border == null &&
                (widget.settings.boxShadow.isNotEmpty ||
                    widget.settings.borderRadius != BorderRadius.zero))
              Container(
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(
                  borderRadius: widget.settings.borderRadius,
                  boxShadow: widget.settings.boxShadow,
                ),
                child: Stack(alignment: Alignment.topLeft, children: highlightedBackground),
              )
            else
              ...highlightedBackground,
            ...squareWidgets,
          ],
        ),
      ),
    );

    final borderedShogiboard =
        widget.settings.border != null
            ? BorderedShogiboard(
              geometry: geometry,
              border: widget.settings.border!,
              showCoordinates: widget.settings.enableCoordinates,
              fileNotation: widget.settings.fileNotation,
              rankNotation: widget.settings.rankNotation,
              borderRadius: widget.settings.borderRadius,
              boxShadow: widget.settings.boxShadow,
              brightness: widget.settings.brightness,
              contrast: widget.settings.contrast,
              hue: widget.settings.hue,
              child: board,
            )
            : board;

    return borderedShogiboard;
  }

  void _discardPiece(Square square) {
    draggedPieceOrigin = null;
    widget.onDiscardedPiece?.call(square);
  }

  void _onTapEvent(Offset localPosition) {
    if (widget.pointerMode == EditorPointerMode.drag) {
      return;
    }
    final square = widget.geometry.offsetSquare(localPosition);
    if (square != null) {
      widget.onEditedSquare?.call(square);
    }
  }

  void _onPanStart(Offset localPosition) {
    if (widget.pointerMode == EditorPointerMode.drag) {
      return;
    }
    _isPanning = true;
    _lastEditedSquare = null;
    _onPanUpdate(localPosition);
  }

  void _onPanUpdate(Offset localPosition) {
    if (widget.pointerMode == EditorPointerMode.drag || !_isPanning) {
      return;
    }
    final square = widget.geometry.offsetSquare(localPosition);
    if (square != null && square != _lastEditedSquare) {
      widget.onEditedSquare?.call(square);
      _lastEditedSquare = square;
    }
  }

  void _onPanEndOrCancel() {
    _isPanning = false;
    _lastEditedSquare = null;
  }
}

/// The [Piece] to show under the pointer when a drag is under way.
///
/// You can use this to drag pieces onto a [ShogiboardEditor] with the same
/// appearance as when the pieces on the board are dragged.
class PieceDragFeedback extends StatelessWidget {
  const PieceDragFeedback({
    super.key,
    required this.piece,
    required this.squareSize,
    required this.pieceAssets,
    this.scale = 2.0,
    this.offset = const Offset(0.0, -1.0),
    this.facingUp = true,
  });

  /// The piece that is being dragged.
  final Piece piece;

  /// Size of a square on the board.
  final Size squareSize;

  /// Scale factor for the feedback widget.
  final double scale;

  /// Offset the feedback widget from the pointer position.
  final Offset offset;

  /// Piece set
  final PieceAssets pieceAssets;

  /// Whether the piece points to the top of the screen.
  final bool facingUp;

  @override
  Widget build(BuildContext context) {
    final feedbackSize = squareSize * scale;
    return Transform.translate(
      offset: Offset(
        (offset.dx - 1) * feedbackSize.width / 2,
        (offset.dy - 1) * feedbackSize.height / 2,
      ),
      child: PieceWidget(
        piece: piece,
        size: feedbackSize,
        pieceAssets: pieceAssets,
        facingUp: facingUp,
      ),
    );
  }
}
