import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'geometry.dart';

/// Number of files that remain visible at the largest scale.
const _minVisibleFiles = 4;

/// The largest scale is never less than this, for the small boards.
const _minMaxScale = 2.0;

/// At the end of a gesture, a smaller scale than this is reset to the whole board.
const _snapScale = 1.05;

/// The part of a board that is visible, when the user has zoomed in.
///
/// Positions are relative to the top left corner of the board, including its border. They are
/// either in the view, which has the size of the board and is what the user sees, or on the board
/// itself, as if it was not zoomed.
@immutable
class BoardZoom {
  const BoardZoom._(this.scale, this.offset);

  /// Keeps the view filled by the board.
  BoardZoom._clamped(this.scale, Offset offset)
    : offset = Offset(offset.dx.clamp(1 - scale, 0.0), offset.dy.clamp(1 - scale, 0.0));

  /// The whole board is visible.
  static const none = BoardZoom._(1.0, Offset.zero);

  /// Magnification of the board, at least 1.
  final double scale;

  /// Position of the board in the view, as a fraction of the size of the board.
  ///
  /// It does not depend on the size, so the same squares stay visible if the board is resized.
  final Offset offset;

  bool get isZoomed => scale > 1.0;

  /// The largest scale for a board.
  ///
  /// The larger the board is, the smaller are its squares, and the more it can be magnified.
  static double maxScale(ShogiboardGeometry geometry) =>
      math.max(_minMaxScale, geometry.files / _minVisibleFiles);

  /// The transformation from the board to the view.
  Matrix4 transform(Size size) =>
      Matrix4.translationValues(offset.dx * size.width, offset.dy * size.height, 0.0)
        ..scaleByDouble(scale, scale, 1.0, 1.0);

  /// Converts a position on the board to a position in the view.
  Offset boardToView(Offset position, Size size) =>
      position * scale + offset.scale(size.width, size.height);

  /// Converts a position in the view to a position on the board.
  Offset viewToBoard(Offset position, Size size) =>
      (position - offset.scale(size.width, size.height)) / scale;

  /// Changes the scale and moves what is at [from] in the view to [to], as far as the board still
  /// fills the view.
  BoardZoom moved({
    required Offset from,
    required Offset to,
    required double scale,
    required Size size,
  }) {
    final position = to - viewToBoard(from, size) * scale;
    return BoardZoom._clamped(scale, Offset(position.dx / size.width, position.dy / size.height));
  }

  /// Moves the view as little as possible to make the [rect] of the board visible.
  BoardZoom revealing(Rect rect, Size size) {
    double shift(double start, double end, double extent) {
      if (start < 0) return -start;
      if (end > extent) return extent - end;
      return 0;
    }

    final topLeft = boardToView(rect.topLeft, size);
    final bottomRight = boardToView(rect.bottomRight, size);
    return BoardZoom._clamped(
      scale,
      offset +
          Offset(
            shift(topLeft.dx, bottomRight.dx, size.width) / size.width,
            shift(topLeft.dy, bottomRight.dy, size.height) / size.height,
          ),
    );
  }

  /// The same part of the board, seen from the other side.
  BoardZoom get flipped => BoardZoom._clamped(scale, Offset(1 - scale, 1 - scale) - offset);

  /// The zoom to keep when the user ends the gesture.
  BoardZoom get settled => scale < _snapScale ? none : this;

  @override
  bool operator ==(Object other) =>
      other is BoardZoom && other.scale == scale && other.offset == offset;

  @override
  int get hashCode => Object.hash(scale, offset);
}

/// Shows the part of the [child] given by the [zoom].
///
/// The child is a board of the given [size], border included.
class ZoomView extends StatelessWidget {
  const ZoomView({
    super.key,
    required this.zoom,
    required this.size,
    required this.borderRadius,
    required this.boxShadow,
    required this.child,
  });

  final BoardZoom zoom;
  final Size size;

  /// Border radius of the board, which the view keeps when zoomed.
  final BorderRadiusGeometry borderRadius;

  /// Shadow of the board, which the view keeps when zoomed.
  final List<BoxShadow> boxShadow;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // When the whole board is visible it has its own shadow, and what it displays can overflow.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: zoom.isZoomed ? boxShadow : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: zoom.isZoomed ? Clip.antiAlias : Clip.none,
        child: Transform(transform: zoom.transform(size), child: child),
      ),
    );
  }
}

/// Recognizes a gesture made with two fingers, to zoom and pan.
///
/// It takes no part in the gestures made with a single finger. It wins as soon as there is a second
/// one, so a scrollable parent does not move at the same time.
class TwoFingerGestureRecognizer extends OneSequenceGestureRecognizer {
  TwoFingerGestureRecognizer({super.debugOwner, super.supportedDevices});

  /// Called when there are two fingers, and again when one of them is replaced.
  VoidCallback? onStart;

  /// Called when a finger moves.
  ///
  /// The middle of the fingers has moved between the two global positions, and the distance between
  /// them has been multiplied by `scale` since [onStart].
  void Function(Offset from, Offset to, double scale)? onUpdate;

  /// Called when less than two fingers remain.
  VoidCallback? onEnd;

  /// Positions of the fingers, the oldest first. Only the first two count.
  final Map<int, Offset> _positions = {};

  double _startSpan = 1.0;

  Offset get _center => (_positions.values.first + _positions.values.elementAt(1)) / 2;

  double get _span =>
      math.max(1.0, (_positions.values.first - _positions.values.elementAt(1)).distance);

  void _start() {
    _startSpan = _span;
    onStart?.call();
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _positions[event.pointer] = event.position;
    if (_positions.length < 2) return;
    resolve(GestureDisposition.accepted);
    if (_positions.length == 2) _start();
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && _positions.containsKey(event.pointer)) {
      if (_positions.length < 2) {
        _positions[event.pointer] = event.position;
      } else {
        final from = _center;
        _positions[event.pointer] = event.position;
        onUpdate?.call(from, _center, _span / _startSpan);
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _remove(event.pointer);
      stopTrackingPointer(event.pointer);
    }
  }

  void _remove(int pointer) {
    final index = _positions.keys.toList().indexOf(pointer);
    if (index < 0) return;
    _positions.remove(pointer);
    if (_positions.length == 1) {
      onEnd?.call();
    } else if (_positions.length > 1 && index < 2) {
      _start();
    }
  }

  @override
  void rejectGesture(int pointer) {
    if (!_positions.containsKey(pointer)) return;
    _remove(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => resolve(GestureDisposition.rejected);

  @override
  String get debugDescription => 'two fingers';
}
