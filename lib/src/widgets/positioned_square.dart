import 'package:dartshogi/dartshogi.dart' show Square;
import 'package:flutter/widgets.dart';
import 'geometry.dart';
import 'highlight.dart';
import 'piece.dart';

/// Board aware [Positioned] widget.
///
/// Use to position things, such as a [PieceWidget] or [SquareHighlight] on the
/// board.
///
/// It must be a descendant of a [Stack] since it's a wrapper over [Positioned].
class PositionedSquare extends StatelessWidget {
  const PositionedSquare({
    super.key,
    required this.child,
    required this.geometry,
    required this.square,
  });

  final Widget child;

  /// The geometry of the board.
  final ShogiboardGeometry geometry;

  final Square square;

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(rect: geometry.squareRect(square), child: child);
  }
}
