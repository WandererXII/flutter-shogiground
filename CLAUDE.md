# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Shogiground is a Flutter shogi board UI package developed for lishogi.org, forked from flutter-chessground. It contains no shogi logic: legal moves, checks and so on are computed by the app, usually with `dartshogi`, and passed in. The package itself only uses `dartshogi` for its types, the board dimensions, SFEN parsing, attacks (for premoves) and the promotion rules.

It supports all variants of `Rule`: shogi, minishogi, chushogi, annanshogi, kyotoshogi, checkshogi and dobutsu.

## Commands

```bash
flutter pub get          # Install dependencies
flutter test             # Run all tests
flutter test test/sfen_test.dart  # Run a single test file
flutter analyze          # Run static analysis (strict mode: strict-casts, strict-inference, strict-raw-types)
dart format lib/ test/   # Format all source files
```

CI uses Flutter **beta** channel.

`dartshogi` is a git dependency pinned to a commit. A local, uncommitted `pubspec_overrides.yaml` (in the root and in `example/`) can point it to a local checkout while a commit is not on GitHub yet.

## Architecture

### Public API

All public exports go through `lib/shogiground.dart`. Internal implementation lives in `lib/src/`.

### Widgets

All the boards take a `width`. The height is derived from it, see Geometry.

- **`Shogiboard`** (`src/widgets/board.dart`) — The interactive board. Always requires a `ShogiboardController`. To disable interaction (e.g. at game end) drive it with game data whose `playerSide` is `PlayerSide.none` (`controller.interactive` becomes `false`).
- **`ShogiHand`** (`src/widgets/hand.dart`) — The pieces in hand of one side. Shares the `ShogiboardController` of a `Shogiboard` and can be anywhere next to it, see Drops. Lays out nothing for variants without hands (chushogi).
- **`StaticShogiboard`** (`src/widgets/static_board.dart`) — The non-interactive board, optimized for scrollable contexts (deferred loading). Animates on SFEN change. Configured via `StaticShogiboardSettings` and supports `shapes`, `squareHighlights`, `onTouchedSquare`, and a border.
- **`ShogiboardEditor`** (`src/widgets/board_editor.dart`) — Position editor with drag and edit pointer modes.

### Core Data Flow

The board is driven by a controller and immutable data objects:
- **`ShogiboardController`** (`src/widgets/board_controller.dart`) — Owns board position, game state, and piece animations. Create once in `initState`, dispose in `dispose`.
  - `ShogiboardController(game: game)` — the only constructor; drives a `Shogiboard`. Use `game.playerSide == PlayerSide.none` for a non-interactive (but externally animated) board.
  - `updatePosition(GameData game, {bool animate = true, bool resetPremove = false})` — update the board position. Pass `animate: false` to switch without animation (e.g. history navigation). Pass `resetPremove: true` to clear any pending premove when jumping to an arbitrary position. Drag-and-drop suppression is automatic: the board records drops internally (`recordDropMove`) so the dropped piece is not re-animated. A change of `rule` is never animated and clears the premove, pending promotion and drawn shapes.
- **`GameData`** — Immutable snapshot of board and game state: `rule`, `sfen`, `playerSide`, `sideToMove`, `validMoves`, `validDrops` (by role), `lastMove`, `checks` (a set of squares). It is the single source of truth driving the controller.
- **`ShogiboardSettings`** — All visual and behavioral configuration (theme, animations, piece shift method, draw shapes, coordinates, etc.).
- **`Pieces`** (`Map<Square, Piece>`) — Board position, derived from SFEN with `readBoardSfen()` (`src/sfen.dart`). Invalid input gives an empty board. Hands are read with `readHandsSfen()`.

### Geometry

`ShogiboardGeometry` (`src/widgets/geometry.dart`) is the only place that converts between squares and offsets. It knows the width, dimensions (files x ranks) and orientation of the board. Squares are not square: they have a ratio of 11:12 (`kSquareAspectRatio`). In `dartshogi` the origin of the board is its top right corner as seen by sente (file 1, rank a). Never assume a 9x9 board.

With `enableBorder` the board surface extends beyond the grid by `geometry.borderWidth`, which is `kBorderRatio` of a square (the proportions of a real board). The `width` of a board includes the border, its `geometry` does not.

### Pieces and facing

Pieces are not rotated on the canvas, there are images for both directions: painters ask `PieceAssets.assetFor(piece, facingUp:)` (`src/piece_set.dart`). The pieces of the opponent are always upside down: a piece faces up when its side is the `orientation` of the board.

### Zoom

With `ShogiboardSettings.enableZoom` (the default) two fingers zoom and pan a `Shogiboard`. The state is a `BoardZoom` (`src/widgets/zoom.dart`, internal) in `controller.zoomNotifier`; `ZoomView` applies it as a transform around the whole board, border included. It is reset by `controller.resetZoom()` and by a change of `rule`.

- `_BoardState` converts positions with `_globalToBoard()` and `_squareAt()`, which know the zoom. Don't use `event.localPosition` of a move or up event, nor `geometry.offsetSquare()`: a square can be hidden outside of the view.
- `TwoFingerGestureRecognizer` starts with the second finger. The first one has already begun a play gesture, which is undone with `_stateBeforeGesture`. What cannot be undone must wait for the release of a touch: that is why a tapped move is played like with `moveOnRelease`.

### Drops

`ShogiHand` only displays the hand (counts come from the hands part of `GameData.sfen`) and forwards its pointer events to the board through `HandGestureDelegate` (`src/widgets/board_controller.dart`, internal), which `_BoardState` registers when it attaches to the controller. The board owns the whole gesture, so tap, drag, premove cancellation and multi-touch follow the same rules for a piece in hand and a piece on the board.

- `controller.selectedHandPiece` is the selected piece in hand. A square and a piece in hand are never selected together. Selection only repaints (`HandHighlightPainter`, `HighlightsPainter`), it rebuilds nothing.
- Destinations come from `GameData.validDrops`; there is no setting to enable drops.
- In kyotoshogi a piece can be dropped on either face: the board asks, and `onMove` gets a `DropMove` with the chosen role. `validDrops` can be keyed by the role in hand, the promoted role, or both.
- A tapped drop appears on its square (an entry of `TranslatingPieces` with a `null` origin); a dragged one is not animated.

### Moves

- `onMove` gets a `NormalMove` or a `DropMove`. The `promotion` of a normal move is a bool.
- A square listed among its own `validMoves` can be played by tapping the selected piece again (`from == to`). Together with a new `GameData` after the first step this gives the two-step moves of the chushogi lion, see the dartdoc of `Shogiboard`.
- A forced promotion is returned with `promotion: true` directly. If it is optional, the board sets `pendingPromotion` and shows a `PromotionSelector` with both pieces before calling `onMove`. For premoves and predrops the choice is made when the premove is set. `pendingPromotion` can also be a `DropMove` (kyotoshogi).
- Premove destinations come from `premovesOf()` and `predropsOf()` (`src/premove.dart`) for all variants. The app plays the premove after checking that it is legal.

### Painting

Highlights, pieces and animations are drawn by `CustomPainter`s (`src/widgets/board_painter.dart`) that repaint on notifiers, without rebuilding widgets. The background (`src/widgets/background.dart`) is a color or an image of the `ShogiboardColorScheme`, with grid lines on top.

### Shape System

`Shape` is a sealed class hierarchy with three variants: `Arrow`, `Circle`, and `PieceShape`. Shapes are drawn on the board via custom painters in `src/widgets/shape.dart`.

With `ShogiboardSettings.drawShape.enable` the user draws instead of playing: a tap draws a circle, a drag an arrow, and no piece on the board or in hand can be moved. Drawing works on a non-interactive board too.

### Key Types (from dartshogi)

`Rule`, `Square`, `Piece`, `Role`, `Side`, `MoveOrDrop`, `NormalMove`, `DropMove`, `Hands` and `Dimensions` come from the `dartshogi` package. `Square` has no named constants: use `Square.parse('5g')`; tests have constants like `Sq.s5g` in `test/test_utils.dart`.

### Image Caching

`ShogigroundImages` is a singleton that manages piece image caching to prevent blinking during rebuilds. It supports optional precaching at app startup.

## Code Conventions

- Immutable data classes with `@immutable`, `copyWith()`, manual `==`/`hashCode`
- Single quotes for strings (enforced by linter)
- Linting via `package:lint/package.yaml` with all strict modes enabled
- All files must be formatted with `dart format` before committing
