# Shogiground

A shogi board package for Flutter, developed for [lishogi.org](https://lishogi.org). It is a fork of
[flutter-chessground](https://github.com/lichess-org/flutter-chessground), the board of the
[lichess](https://lichess.org) mobile app, rewritten for shogi.

It contains no shogi logic: it renders boards and hands and reports the user's moves. Positions,
moves and legality come from your app, for example with
[dartshogi](https://github.com/WandererXII/dartshogi).

## Features

- Fast: the board is drawn with `CustomPainter`s driven by a controller, without rebuilding the widget tree
- Standard shogi, minishogi, chushogi, annanshogi, kyotoshogi, checkshogi and dobutsu shogi
- Hands, drops, promotion choice, premoves and predrops
- Moves by tap or drag and drop
- Piece animations, last move, check and destination highlights
- Board themes, piece sets from lishogi, coordinates in several notations, an optional border
- A mode to draw arrows and circles instead of moving pieces, move annotations
- Static boards for lists and a board editor

## Installation

The package is not published on pub.dev, as it depends on a git repository:

```yaml
dependencies:
  shogiground:
    git:
      url: https://github.com/WandererXII/flutter-shogiground.git
```

## Usage

### Interactive board

`Shogiboard` is driven by a `ShogiboardController`, which holds the position, the game state and the
animations. `GameData` is an immutable snapshot of them: create the controller with the first one,
and call `updatePosition` after each move. All the pieces the user can move are in `validMoves`, and
the pieces they can drop in `validDrops`.

```dart
import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:shogiground/shogiground.dart';

class Game extends StatefulWidget {
  const Game({super.key});

  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  Position position = parseSfen(Rule.shogi, initialSfen(Rule.shogi)).getOrThrow();
  MoveOrDrop? lastMove;
  late final ShogiboardController controller;

  @override
  void initState() {
    super.initState();
    controller = ShogiboardController(game: _gameData());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  GameData _gameData() => GameData(
    rule: position.rule,
    sfen: makeSfen(position),
    playerSide: position.isEnd() ? PlayerSide.none : PlayerSide.both,
    sideToMove: position.turn,
    validMoves: {
      for (final MapEntry(:key, :value) in position.allMoveDests().entries)
        key: value.squares.toSet(),
    },
    validDrops: {
      for (final MapEntry(:key, :value) in position.allDropDests().entries)
        key.role: value.squares.toSet(),
    },
    lastMove: lastMove,
    checks: position.checks().squares.toSet(),
  );

  void _onMove(MoveOrDrop move, {bool? viaDragAndDrop}) {
    position = position.playUnchecked(move);
    lastMove = move;
    controller.updatePosition(_gameData());
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    Widget hand(Side side) => ShogiHand(
      controller: controller,
      side: side,
      orientation: Side.sente,
      squareWidth: width / dimensions(position.rule).files,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        hand(Side.gote),
        Shogiboard(
          controller: controller,
          width: width,
          orientation: Side.sente,
          onMove: _onMove,
        ),
        hand(Side.sente),
      ],
    );
  }
}
```

The `width` is that of the board. Its height follows from the dimensions of the variant and the
shape of a square, which is 11:12. `ShogiboardGeometry` gives all the sizes.

Sente is at the bottom when `orientation` is `Side.sente`, and moves first.

### Controller

- `updatePosition(game)` animates to the new position. Pass `animate: false` to switch at once, for
  example to browse a history, and `resetPremove: true` if the position does not follow from the
  current one.
- To disable interaction, give game data whose `playerSide` is `PlayerSide.none`.
- `selectSquare(square)` selects a piece on behalf of the user.
- `premove` and `premoveNotifier` give the pending premove.

### Hands

`ShogiHand` shows the pieces in hand of one side, read from the SFEN of the controller. Give it the
controller of the board, and put it anywhere in the same overlay as the board. The user then drops a
piece by tapping it and a square, or by dragging it. `onMove` receives a `DropMove`. A hand can also
be vertical, with `axis`. Chushogi has no hands.

### Promotion

If a move can promote but does not have to, the board shows a selector, and calls `onMove` once the
user has chosen, with `NormalMove.promotion` set. In kyotoshogi the user also chooses which face to
drop.

### Premoves

When `playerSide` is the side that is not to move, the user can make a premove or a predrop, unless
`ShogiboardSettings.enablePremoves` is false. The board keeps it in the controller, and your app plays
it after the move of the opponent:

```dart
controller.updatePosition(gameDataAfterOpponentMove);
final premove = controller.premove;
if (premove != null) {
  controller.premove = null;
  if (position.isLegal(premove)) play(premove);
}
```

### Variants

Set `GameData.rule` (or `rule` of `StaticShogiboard` and `ShogiboardEditor`). It decides the board
dimensions and the roles. Use a piece set of that variant, see below.

In chushogi some pieces can move twice in a turn. The board reports each step as a move; see the
documentation of `Shogiboard` for how to handle them.

### Zoom

The user can zoom in and out with two fingers, and move around the zoomed board by moving both of them.
This helps on large boards like the one of chushogi. Playing works as usual on a zoomed board.
`controller.resetZoom()` shows the whole board again, for example at the start of a new game.

Since the first finger of a zoom can touch the destination of the selected piece, a touch only plays the
move when it is released. Set `ShogiboardSettings.enableZoom` to false to disable zooming, and to play
the move as soon as its destination is touched (unless `moveOnRelease` is set).

### Settings and themes

`ShogiboardSettings` configures the look and the behaviour of a board and its hands:

```dart
ShogiboardSettings(
  colorScheme: ShogiboardTheme.kaya1.colorScheme,
  pieceAssets: StandardPieceSet.kanjiLight.assets,
  fileNotation: CoordinateNotation.numeric,
  rankNotation: CoordinateNotation.japanese,
  enableBorder: true,
)
```

`enableBorder` extends the board beyond the grid, with the margin of a traditional board: 2.5 bu for a
board of 11 by 12 sun. It has the color or image of the theme, and the coordinates are displayed on
it. The `width` of a board includes it.

`ShogiboardTheme.values` lists the bundled themes, and `ShogiboardColorScheme` can be used to make
others.

### Piece sets

`pieceSetsFor(rule)` lists the bundled sets of a variant, the default one first: they are
`StandardPieceSet` (shogi, minishogi, annanshogi, checkshogi), `ChushogiPieceSet`,
`KyotoshogiPieceSet` and `DobutsuPieceSet`. The default of the settings, `kDefaultPieceAssets`, only
has the pieces of standard shogi. Your own images can be used with `PieceAssets.directory` or
`PieceAssets.map`.

Images are cached by `ShogigroundImages`. Boards load them when needed, so pieces can be invisible
for a frame. To avoid it, load them beforehand:

```dart
await ShogigroundImages.instance.loadAll(
  StandardPieceSet.ryoko1Kanji.assets,
  devicePixelRatio: WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio,
);
```

`ShogigroundImages.instance.clear()` empties the cache, and `evict` removes a single image.

### Static board and editor

`StaticShogiboard` shows an SFEN, and animates when it changes. It suits scrollable lists.

```dart
StaticShogiboard(
  width: 200,
  rule: Rule.minishogi,
  orientation: Side.sente,
  sfen: initialSfen(Rule.minishogi),
)
```

`StaticShogiHand` shows the hand of one side of an SFEN. With `compact`, it only has the pieces in hand,
for use next to a thumbnail.

`ShogiboardEditor` shows `Pieces` that the user can drag around or paint. Your app keeps them, using
the `onDroppedPiece`, `onDiscardedPiece` and `onEditedSquare` callbacks. `readBoardSfen`,
`writeBoardSfen`, `readHandsSfen` and `writeHandsSfen` convert from and to SFEN.

## Example

The [example app](example) has a full game of each variant, premoves against a random mover, an
editor, a grid of thumbnails and the settings.

## Swift package (iOS/macOS)

The repository is also a Swift package, `ShogigroundAssets`, which gives native targets such as
WidgetKit extensions the same board and piece images and theme colours.

```swift
.package(url: "https://github.com/WandererXII/flutter-shogiground", branch: "main")
```

```swift
import ShogigroundAssets

Image("board_kaya1", bundle: ShogigroundAssets.bundle)
Image("piece_standard_ryoko_1kanji_up_pawn", bundle: ShogigroundAssets.bundle)

let theme = ShogiboardTheme.from(themeName: "kaya1")
```

Board images are named `board_<file name>`, and piece images `piece_<variant>_<set>_<file name>`,
after the files of `assets/`, with `-` replaced by `_`. Theme names are those of the Dart
`ShogiboardTheme` enum.

The asset catalog is generated. After changing the assets, run and commit:

```sh
./scripts/gen-swift-xcassets.sh
```

## Credits

This package is a fork of [flutter-chessground](https://github.com/lichess-org/flutter-chessground)
by the lichess.org developers.

The piece sets and boards come from lishogi and have their own authors and licences, some of which
forbid commercial use. See [assets/CREDITS.md](assets/CREDITS.md) before shipping them.

The code is licensed as described in [LICENSE](LICENSE).
