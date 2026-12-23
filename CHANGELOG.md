## 0.1.0

First version of Shogiground, a fork of
[flutter-chessground](https://github.com/lichess-org/flutter-chessground) 11.1.2 rewritten for
shogi.

- `Shogiboard`, `StaticShogiboard` and `ShogiboardEditor` for standard shogi, minishogi, chushogi,
  annanshogi, kyotoshogi, checkshogi and dobutsu shogi.
- Hands (`ShogiHand`), drops, promotion, premoves and predrops.
- `StaticShogiHand` for hands without interaction, also in a compact form for thumbnails.
- Board themes and piece sets from lishogi.
- Optional border (`enableBorder`), which is a part of the board and has traditional proportions.
- Zoom and pan with two fingers (`enableZoom`).
- Positions are SFEN strings and the rules library is dartshogi.
