import 'dart:async';
import 'geometry.dart';
import 'package:dartshogi/dartshogi.dart' show Square;
import 'package:flutter/widgets.dart';
import '../models.dart';

/// A widget that displays an annotation of a square on the board.
///
/// This is typically used to display move annotations, such as "!!" or "??".
class BoardAnnotation extends StatefulWidget {
  const BoardAnnotation({
    required this.annotation,
    required this.geometry,
    required this.square,
    super.key,
  });

  final Annotation annotation;

  /// The geometry of the board.
  final ShogiboardGeometry geometry;

  final Square square;

  @override
  State<BoardAnnotation> createState() => _BoardAnnotationState();
}

class _BoardAnnotationState extends State<BoardAnnotation> {
  bool show = true;
  double scale = 0.1;

  Timer? timer;

  @override
  void initState() {
    super.initState();
    if (widget.annotation.duration != null) {
      timer = Timer(widget.annotation.duration!, () {
        setState(() {
          show = false;
        });
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        scale = 1.0;
      });
    });
  }

  @override
  void dispose() {
    super.dispose();
    timer?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final geometry = widget.geometry;
    final squareRect = geometry.squareRect(widget.square);
    final size = geometry.squareSize.shortestSide * 0.48;
    final onRightEdge = geometry.columnOf(widget.square) == geometry.files - 1;
    final offset = squareRect.topRight.translate(
      onRightEdge ? -(size * 0.9) : -(size * 0.7),
      -(size * 0.3),
    );
    return Positioned(
      width: size,
      height: size,
      left: offset.dx,
      top: offset.dy,
      child: Opacity(
        opacity: show ? 1.0 : 0.0,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 150),
          scale: scale,
          child: Container(
            padding: const EdgeInsets.all(2.0),
            decoration: BoxDecoration(
              color: widget.annotation.color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF000000).withValues(alpha: 0.5),
                  blurRadius: 1,
                  offset: const Offset(1, 1),
                ),
              ],
            ),
            child: FittedBox(
              child: Center(
                child: Text(
                  widget.annotation.symbol,
                  style: const TextStyle(color: Color(0xFFFFFFFF), fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
