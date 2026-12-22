import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

import 'board_layout.dart';
import 'game.dart';
import 'settings.dart';

/// The height of the rows of spare pieces and of pieces in hand.
const _rowHeight = 44.0;
const _spareWidth = _rowHeight * kSquareAspectRatio;

/// A position editor.
///
/// Pieces are dragged around the board, onto it from the rows of spare pieces, and off it to delete
/// them or to put them in a hand. Tapping a spare piece or the eraser switches to painting squares.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  Rule _rule = Rule.shogi;
  Side _orientation = Side.sente;
  Side _turn = Side.sente;
  Pieces _pieces = {};
  Hands _hands = Hands.empty;

  /// The piece that is painted, or `null` for the eraser.
  Piece? _brush;
  EditorPointerMode _mode = EditorPointerMode.drag;

  @override
  void initState() {
    super.initState();
    _setInitialPosition();
  }

  void _setInitialPosition() {
    final position = initialPosition(_rule);
    _pieces = readBoardSfen(_rule, makeSfen(position));
    _hands = position.hands;
    _turn = position.turn;
  }

  String get _sfen =>
      '${writeBoardSfen(_rule, _pieces)} ${_turn == Side.sente ? 'b' : 'w'} '
      '${writeHandsSfen(_rule, _hands)} 1';

  void _editSquare(Square square) {
    setState(() {
      final brush = _brush;
      _pieces = {..._pieces};
      if (brush == null) {
        _pieces.remove(square);
      } else {
        _pieces[square] = brush;
      }
    });
  }

  void _dropPiece(Square? origin, Square destination, Piece piece) {
    setState(() {
      _pieces = {..._pieces};
      if (origin != null) _pieces.remove(origin);
      _pieces[destination] = piece;
    });
  }

  void _discardPiece(Square square) {
    setState(() => _pieces = {..._pieces}..remove(square));
  }

  /// Adds the piece that becomes [role] in the hand of the [side], if there is one.
  void _addToHand(Side side, Role role) {
    final handRole = unpromoteForHand(_rule, role) ?? role;
    if (!handRoles(_rule).contains(handRole)) return;
    setState(() => _hands = _hands.store(Piece(side: side, role: handRole)));
  }

  void _removeFromHand(Side side, Role role) {
    if (_hands.side(side).countOf(role) == 0) return;
    setState(() => _hands = _hands.remove(Piece(side: side, role: role)));
  }

  /// The spare pieces: a scrolling row, or all of them if they are [beside] the board.
  Widget _spares(Side side, ShogiboardSettings settings, Size squareSize,
      {required bool beside}) {
    final facingUp = side == _orientation;
    final spares = [
      for (final role in allRoles(_rule))
        _spare(
          Piece(side: side, role: role),
          settings,
          squareSize,
          facingUp,
          // Drags towards the board, and the others scroll.
          affinity: beside ? Axis.horizontal : Axis.vertical,
        ),
    ];
    if (beside) {
      return Wrap(alignment: WrapAlignment.center, children: spares);
    }
    return SizedBox(
      height: _rowHeight,
      child: ListView(scrollDirection: Axis.horizontal, children: spares),
    );
  }

  Widget _spare(
      Piece piece, ShogiboardSettings settings, Size squareSize, bool facingUp,
      {required Axis affinity}) {
    final selected = _mode == EditorPointerMode.edit && _brush == piece;
    return Draggable<Piece>(
      key: ValueKey('spare-${piece.side.name}-${piece.role.name}'),
      data: piece,
      affinity: affinity,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: PieceDragFeedback(
        piece: piece,
        squareSize: squareSize,
        pieceAssets: settings.pieceAssets,
        facingUp: facingUp,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _mode = selected ? EditorPointerMode.drag : EditorPointerMode.edit;
          _brush = piece;
        }),
        child: ColoredBox(
          color: selected
              ? Theme.of(context).colorScheme.primaryContainer
              : Colors.transparent,
          child: PieceWidget(
            piece: piece,
            size: const Size(_spareWidth, _rowHeight),
            pieceAssets: settings.pieceAssets,
            facingUp: facingUp,
          ),
        ),
      ),
    );
  }

  /// The pieces in hand: tap to add one, long press to remove one.
  Widget _hand(Side side, ShogiboardSettings settings) {
    return DragTarget<Piece>(
      onAcceptWithDetails: (details) => _addToHand(side, details.data.role),
      builder: (context, candidates, _) => Container(
        height: _rowHeight,
        color: candidates.isEmpty ? Colors.white10 : Colors.white24,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final role in handRoles(_rule))
              GestureDetector(
                key: ValueKey('hand-${side.name}-${role.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _addToHand(side, role),
                onLongPress: () => _removeFromHand(side, role),
                child: Row(
                  children: [
                    PieceWidget(
                      piece: Piece(side: side, role: role),
                      size: const Size(_spareWidth * 0.8, _rowHeight * 0.8),
                      pieceAssets: settings.pieceAssets,
                      facingUp: side == _orientation,
                    ),
                    SizedBox(
                        width: 14,
                        child: Text('${_hands.side(side).countOf(role)}')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The board with the rows of pieces around it, or [beside] it with the [header] and [footer].
  Widget _editor(
    ShogiboardSettings settings, {
    required bool beside,
    required Widget header,
    required Widget footer,
  }) {
    final hasHands = handRoles(_rule).isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = fitBoardWidth(
          _rule,
          settings,
          maxWidth: beside ? constraints.maxWidth / 2 : constraints.maxWidth,
          maxHeight: constraints.maxHeight -
              (beside ? 0 : _rowHeight * (hasHands ? 4 : 2)),
        );
        final editor = ShogiboardEditor(
          width: width,
          rule: _rule,
          orientation: _orientation,
          pieces: _pieces,
          settings: settings,
          pointerMode: _mode,
          onEditedSquare: _editSquare,
          onDroppedPiece: _dropPiece,
          onDiscardedPiece: _discardPiece,
        );
        final squareSize = editor.geometry.squareSize;
        Widget spares(Side side) =>
            _spares(side, settings, squareSize, beside: beside);
        final top = [
          spares(_orientation.opposite),
          if (hasHands) _hand(_orientation.opposite, settings),
        ];
        final bottom = [
          if (hasHands) _hand(_orientation, settings),
          spares(_orientation),
        ];
        if (!beside) return Column(children: [...top, editor, ...bottom]);
        return Row(
          children: [
            editor,
            Expanded(
              child: Column(
                children: [
                  header,
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(children: [...top, ...bottom]),
                    ),
                  ),
                  footer,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sfen = _sfen;
    final Widget header = Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        RulePicker(
          rule: _rule,
          onChanged: (rule) => setState(() {
            _rule = rule;
            _brush = null;
            _mode = EditorPointerMode.drag;
            _setInitialPosition();
          }),
        ),
        Flexible(
          child: TextButton(
            onPressed: () => setState(() => _turn = _turn.opposite),
            child: Text(_turn == Side.sente ? 'Sente' : 'Gote'),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.backspace),
          tooltip: 'Eraser',
          isSelected: _mode == EditorPointerMode.edit && _brush == null,
          color: _mode == EditorPointerMode.edit && _brush == null
              ? Theme.of(context).colorScheme.primary
              : null,
          onPressed: () => setState(() {
            final erasing = _mode == EditorPointerMode.edit && _brush == null;
            _mode = erasing ? EditorPointerMode.drag : EditorPointerMode.edit;
            _brush = null;
          }),
        ),
      ],
    );
    final Widget footer = Row(
      children: [
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            sfen,
            key: const ValueKey('sfen'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.copy),
          tooltip: 'Copy the SFEN',
          onPressed: () => Clipboard.setData(ClipboardData(text: sfen)),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Editor'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Flip the board',
            onPressed: () =>
                setState(() => _orientation = _orientation.opposite),
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Clear',
            onPressed: () => setState(() {
              _pieces = {};
              _hands = Hands.empty;
            }),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Initial position',
            onPressed: () => setState(_setInitialPosition),
          ),
          SettingsButton(rule: _rule),
        ],
      ),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: appSettings,
          builder: (context, settings, _) => LayoutBuilder(
            builder: (context, constraints) {
              final beside = constraints.maxWidth > constraints.maxHeight;
              final editor = _editor(
                settings.boardSettings(_rule),
                beside: beside,
                header: header,
                footer: footer,
              );
              if (beside) return editor;
              return Column(
                children: [header, Expanded(child: editor), footer],
              );
            },
          ),
        ),
      ),
    );
  }
}
