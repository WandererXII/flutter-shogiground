import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../board_settings.dart';
import '../coordinates.dart';
import 'color_filter.dart';
import 'geometry.dart';
import 'board.dart';

const _coordStyle = TextStyle(
  inherit: false,
  fontWeight: FontWeight.bold,
  fontSize: 12.0,
  fontFamily: 'Roboto',
  height: 1.0,
  color: Color(0x99FFFFFF),
);

/// A bordered shogiboard widget.
///
/// This widget displays a shogiboard with a border around it.
///
/// In order to not display the coordinates twice, it is the responsibility of
/// the parent widget to remove coordinates in the wrapped [Shogiboard].
class BorderedShogiboard extends StatelessWidget {
  const BorderedShogiboard({
    required this.geometry,
    required this.border,
    required this.child,
    this.showCoordinates = true,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.numeric,
    this.borderRadius = BorderRadius.zero,
    this.boxShadow = const <BoxShadow>[],
    this.brightness = 1.0,
    this.contrast = 1.0,
    this.hue = 0.0,
    super.key,
  });

  /// The geometry of the board inside of the border.
  final ShogiboardGeometry geometry;

  /// The border of the board.
  final BoardBorder border;

  /// The board child widget. Typically a [Shogiboard].
  final Widget child;

  /// Whether to show coordinates on the border.
  final bool showCoordinates;

  /// Notation of the file coordinates.
  final CoordinateNotation fileNotation;

  /// Notation of the rank coordinates.
  final CoordinateNotation rankNotation;

  /// Radius of the outer corners of the border.
  final BorderRadiusGeometry borderRadius;

  /// Shadow cast by the border.
  final List<BoxShadow> boxShadow;

  /// Brightness filter applied to the border color, as for the board background.
  ///
  /// See [ColorAdjustFilter.brightness].
  final double brightness;

  /// Contrast filter applied to the border color, as for the board background.
  ///
  /// See [ColorAdjustFilter.contrast].
  final double contrast;

  /// Hue filter applied to the border color, as for the board background.
  ///
  /// See [ColorAdjustFilter.hue].
  final double hue;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: geometry.width + border.width * 2,
      height: geometry.height + border.width * 2,
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: boxShadow),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: borderRadius,
              child: ColorAdjustFilter(
                brightness: brightness,
                contrast: contrast,
                hue: hue,
                child: ColoredBox(color: border.color),
              ),
            ),
          ),
          child,
          if (showCoordinates) ...[
            Positioned(
              top: 0,
              left: border.width,
              width: geometry.width,
              height: border.width,
              child: _BorderCoordinates(
                axis: Axis.horizontal,
                labels: [
                  for (int column = 0; column < geometry.files; column++)
                    fileNotation.label(geometry.fileOfColumn(column)),
                ],
              ),
            ),
            Positioned(
              top: border.width,
              right: 0,
              width: border.width,
              height: geometry.height,
              child: _BorderCoordinates(
                axis: Axis.vertical,
                wrapWidth: math.max(border.width, _coordStyle.fontSize!),
                labels: [
                  for (int row = 0; row < geometry.ranks; row++)
                    rankNotation.label(geometry.rankOfRow(row)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Displays the coordinates along one edge of the board.
class _BorderCoordinates extends StatelessWidget {
  const _BorderCoordinates({required this.axis, required this.labels, this.wrapWidth});

  final Axis axis;
  final List<String> labels;

  /// The width at which a label wraps to stack its characters, or `null` to keep it on one line.
  final double? wrapWidth;

  Widget _label(String label) {
    final text = Text(
      label,
      style: _coordStyle,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
      softWrap: wrapWidth != null,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: wrapWidth == null ? text : SizedBox(width: wrapWidth, child: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Flex(
      direction: axis,
      textDirection: TextDirection.ltr,
      children: [for (final label in labels) Expanded(child: Center(child: _label(label)))],
    );
  }
}
