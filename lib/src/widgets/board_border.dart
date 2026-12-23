import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../board_color_scheme.dart';
import '../coordinates.dart';
import 'background.dart';
import 'color_filter.dart';
import 'geometry.dart';
import 'board.dart';

const _coordStyle = TextStyle(
  inherit: false,
  fontWeight: FontWeight.bold,
  fontSize: 12.0,
  fontFamily: 'Roboto',
  height: 1.0,
);

/// A bordered shogiboard widget.
///
/// This widget draws the background of the board and of the border around it, which are a single
/// surface, below the [child]. The border has a width of [ShogiboardGeometry.borderWidth].
///
/// In order to not display them twice, it is the responsibility of
/// the parent widget to remove the coordinates and the background in the wrapped [Shogiboard].
class BorderedShogiboard extends StatelessWidget {
  const BorderedShogiboard({
    required this.geometry,
    required this.colorScheme,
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

  /// The colors of the board, its border and the coordinates.
  final ShogiboardColorScheme colorScheme;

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

  /// Brightness filter applied to the board and its border.
  ///
  /// See [ColorAdjustFilter.brightness].
  final double brightness;

  /// Contrast filter applied to the board and its border.
  ///
  /// See [ColorAdjustFilter.contrast].
  final double contrast;

  /// Hue filter applied to the board and its border.
  ///
  /// See [ColorAdjustFilter.hue].
  final double hue;

  @override
  Widget build(BuildContext context) {
    final borderWidth = geometry.borderWidth;
    // The labels touch neither the grid nor the edge of the board.
    final labelMargin = borderWidth * 0.08;
    final labelWidth = borderWidth - labelMargin * 2;
    final coordinatesColor = colorScheme.coordinates ?? colorScheme.grid;
    return Container(
      width: geometry.width + borderWidth * 2,
      height: geometry.height + borderWidth * 2,
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: boxShadow),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Not stretched with the parent, for the grid to stay below the pieces.
          ClipRRect(
            borderRadius: borderRadius,
            child: ColorAdjustFilter(
              brightness: brightness,
              contrast: contrast,
              hue: hue,
              child: ShogiboardBackground(
                geometry: geometry,
                colorScheme: colorScheme,
                border: true,
              ),
            ),
          ),
          child,
          if (showCoordinates) ...[
            Positioned(
              top: labelMargin,
              left: borderWidth,
              width: geometry.width,
              height: labelWidth,
              child: _BorderCoordinates(
                color: coordinatesColor,
                axis: Axis.horizontal,
                labels: [
                  for (int column = 0; column < geometry.files; column++)
                    fileNotation.label(geometry.fileOfColumn(column)),
                ],
              ),
            ),
            Positioned(
              top: borderWidth,
              right: labelMargin,
              width: labelWidth,
              height: geometry.height,
              child: _BorderCoordinates(
                color: coordinatesColor,
                axis: Axis.vertical,
                wrapWidth: math.max(labelWidth, _coordStyle.fontSize!),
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
  const _BorderCoordinates({
    required this.color,
    required this.axis,
    required this.labels,
    this.wrapWidth,
  });

  final Color color;
  final Axis axis;
  final List<String> labels;

  /// The width at which a label wraps to stack its characters, or `null` to keep it on one line.
  final double? wrapWidth;

  Widget _label(String label) {
    final text = Text(
      label,
      style: _coordStyle.copyWith(color: color),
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
