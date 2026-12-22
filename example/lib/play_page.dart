import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

import 'board_layout.dart';
import 'game.dart';
import 'settings.dart';

/// A game where the user moves both sides.
class PlayPage extends StatefulWidget {
  const PlayPage({super.key});

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  Rule _rule = Rule.shogi;
  Side _orientation = Side.sente;

  /// The positions of the game, each with the move that led to it.
  final List<(Position, MoveOrDrop?)> _history = [
    (initialPosition(Rule.shogi), null)
  ];

  /// The first step of a chushogi piece that can move twice.
  NormalMove? _firstStep;

  late final ShogiboardController _controller =
      ShogiboardController(game: _gameData());

  Position get _position => _history.last.$1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  GameData _gameData() => gameData(_position, lastMove: _history.last.$2);

  void _onMove(MoveOrDrop move, {bool? viaDragAndDrop}) {
    final first = _firstStep;
    final position = _position;
    if (position is! Chushogi || move is! NormalMove) {
      _play(move);
      return;
    }
    if (first == null) {
      // Empty if the piece cannot move twice.
      final dests = position.secondLionStepDests(move.from, move.to);
      if (dests.isEmpty) {
        _play(move);
        return;
      }
      setState(() => _firstStep = move);
      final pieces = readBoardSfen(_rule, makeSfen(position));
      pieces[move.to] = pieces.remove(move.from)!;
      _controller.updatePosition(
        GameData(
          rule: _rule,
          sfen: writeBoardSfen(_rule, pieces),
          playerSide: PlayerSide.both,
          sideToMove: position.turn,
          validMoves: {
            move.to: {...dests.squares, move.to},
          },
          lastMove: move,
        ),
      );
      _controller.selectSquare(move.to);
    } else {
      // Tapping the piece again ends the turn after the first step.
      _play(
        move.to == first.to
            ? first
            : NormalMove(from: first.from, midStep: first.to, to: move.to),
      );
    }
  }

  void _play(MoveOrDrop move) {
    setState(() {
      _firstStep = null;
      _history.add((_position.playUnchecked(move), move));
    });
    _controller.updatePosition(_gameData());
  }

  /// Takes back the first step of a two-step move, or else the last move.
  void _undo() {
    setState(() {
      if (_firstStep != null) {
        _firstStep = null;
      } else if (_history.length > 1) {
        _history.removeLast();
      }
    });
    _controller.updatePosition(_gameData(), resetPremove: true);
  }

  void _reset(Rule rule) {
    setState(() {
      _rule = rule;
      _firstStep = null;
      _history
        ..clear()
        ..add((initialPosition(rule), null));
    });
    _controller.updatePosition(_gameData(), animate: false, resetPremove: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Play'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Flip the board',
            onPressed: () =>
                setState(() => _orientation = _orientation.opposite),
          ),
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: 'Undo',
            onPressed: _history.length > 1 || _firstStep != null ? _undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset',
            onPressed: () => _reset(_rule),
          ),
          SettingsButton(rule: _rule),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RulePicker(rule: _rule, onChanged: _reset),
                const SizedBox(width: 16),
                Flexible(
                  child: Text(
                    _firstStep == null
                        ? statusText(_position)
                        : 'Second step, or tap the piece again',
                  ),
                ),
              ],
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: appSettings,
                builder: (context, settings, _) => BoardWithHands(
                  controller: _controller,
                  orientation: _orientation,
                  settings: settings.boardSettings(_rule),
                  onMove: _onMove,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
