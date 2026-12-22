import 'dart:async';
import 'dart:math';

import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

import 'board_layout.dart';
import 'game.dart';
import 'settings.dart';

/// Standard shogi against a random mover that takes its time, to try premoves and predrops.
class PremovesPage extends StatefulWidget {
  const PremovesPage({super.key});

  @override
  State<PremovesPage> createState() => _PremovesPageState();
}

class _PremovesPageState extends State<PremovesPage> {
  static const _delay = Duration(seconds: 2);

  final _random = Random();
  Side _userSide = Side.sente;
  Position _position = initialPosition(Rule.shogi);
  MoveOrDrop? _lastMove;
  Timer? _timer;

  late final ShogiboardController _controller =
      ShogiboardController(game: _gameData());

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  GameData _gameData() => gameData(
        _position,
        lastMove: _lastMove,
        playerSide:
            _userSide == Side.sente ? PlayerSide.sente : PlayerSide.gote,
      );

  void _onMove(MoveOrDrop move, {bool? viaDragAndDrop}) {
    // The board calls this for a move on the turn of the user only, premoves are kept in the
    // controller.
    _play(move);
  }

  void _play(MoveOrDrop move) {
    setState(() {
      _position = _position.playUnchecked(move);
      _lastMove = move;
    });
    _controller.updatePosition(_gameData());
    _scheduleOpponent();
  }

  void _scheduleOpponent() {
    _timer?.cancel();
    if (_position.turn == _userSide || _position.isEnd()) return;
    _timer = Timer(_delay, () {
      final move = randomMove(_position, _random);
      if (move == null) return;
      _play(move);
      _playPremove();
    });
  }

  /// Plays the premove if it is legal in the new position, and clears it in any case.
  void _playPremove() {
    final premove = _controller.premove;
    if (premove == null) return;
    _controller.premove = null;
    if (!_position.isEnd() && _position.isLegal(premove)) _play(premove);
  }

  void _reset(Side userSide) {
    _timer?.cancel();
    setState(() {
      _userSide = userSide;
      _position = initialPosition(Rule.shogi);
      _lastMove = null;
    });
    _controller.updatePosition(_gameData(), animate: false, resetPremove: true);
    _scheduleOpponent();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Premoves'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Restart with the other side',
            onPressed: () => _reset(_userSide.opposite),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset',
            onPressed: () => _reset(_userSide),
          ),
          const SettingsButton(),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(statusText(_position)),
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: appSettings,
                builder: (context, settings, _) => BoardWithHands(
                  controller: _controller,
                  orientation: _userSide,
                  settings: settings.boardSettings(Rule.shogi),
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
