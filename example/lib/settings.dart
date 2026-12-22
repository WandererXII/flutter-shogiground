import 'package:dartshogi/dartshogi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shogiground/shogiground.dart';

/// The settings shared by all pages.
final appSettings = ValueNotifier(const AppSettings());

@immutable
class AppSettings {
  const AppSettings({
    this.theme,
    this.pieceSets = const {},
    this.coordinates = true,
    this.fileNotation = CoordinateNotation.numeric,
    this.rankNotation = CoordinateNotation.japanese,
    this.border = false,
    this.pieceShiftMethod = PieceShiftMethod.either,
    this.orientationBehavior = PieceOrientationBehavior.opponentUpsideDown,
    this.animation = true,
  });

  /// The board theme, or `null` to choose one that fits the variant.
  final ShogiboardTheme? theme;

  /// The key of the chosen piece set, for each variant.
  final Map<Rule, String> pieceSets;

  final bool coordinates;
  final CoordinateNotation fileNotation;
  final CoordinateNotation rankNotation;
  final bool border;
  final PieceShiftMethod pieceShiftMethod;
  final PieceOrientationBehavior orientationBehavior;
  final bool animation;

  PieceSet pieceSet(Rule rule) {
    final sets = pieceSetsFor(rule);
    for (final set in sets) {
      if (set.key == pieceSets[rule]) return set;
    }
    return sets.first;
  }

  ShogiboardSettings boardSettings(Rule rule) {
    final colorScheme = (theme ??
            (rule == Rule.dobutsu
                ? ShogiboardTheme.dobutsuVariant
                : ShogiboardTheme.natural))
        .colorScheme;
    return ShogiboardSettings(
      colorScheme: colorScheme,
      pieceAssets: pieceSet(rule).assets,
      enableCoordinates: coordinates,
      fileNotation: fileNotation,
      rankNotation: rankNotation,
      border: border
          ? const BoardBorder(color: Color(0xFF6D4C2F), width: 12)
          : null,
      pieceShiftMethod: pieceShiftMethod,
      pieceOrientationBehavior: orientationBehavior,
      animationDuration:
          animation ? const Duration(milliseconds: 250) : Duration.zero,
    );
  }

  AppSettings copyWith({
    ShogiboardTheme? Function()? theme,
    Map<Rule, String>? pieceSets,
    bool? coordinates,
    CoordinateNotation? fileNotation,
    CoordinateNotation? rankNotation,
    bool? border,
    PieceShiftMethod? pieceShiftMethod,
    PieceOrientationBehavior? orientationBehavior,
    bool? animation,
  }) {
    return AppSettings(
      theme: theme != null ? theme() : this.theme,
      pieceSets: pieceSets ?? this.pieceSets,
      coordinates: coordinates ?? this.coordinates,
      fileNotation: fileNotation ?? this.fileNotation,
      rankNotation: rankNotation ?? this.rankNotation,
      border: border ?? this.border,
      pieceShiftMethod: pieceShiftMethod ?? this.pieceShiftMethod,
      orientationBehavior: orientationBehavior ?? this.orientationBehavior,
      animation: animation ?? this.animation,
    );
  }
}

/// A dropdown to choose a variant.
class RulePicker extends StatelessWidget {
  const RulePicker({super.key, required this.rule, required this.onChanged});

  final Rule rule;
  final ValueChanged<Rule> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<Rule>(
      value: rule,
      underline: const SizedBox.shrink(),
      items: [
        for (final rule in Rule.values)
          DropdownMenuItem(value: rule, child: Text(rule.name))
      ],
      onChanged: (rule) => onChanged(rule!),
    );
  }
}

/// A button that opens the settings.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, this.rule = Rule.shogi});

  final Rule rule;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.settings),
      tooltip: 'Settings',
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => SettingsPage(rule: rule))),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.rule = Rule.shogi});

  /// The variant whose piece set is shown first.
  final Rule rule;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Rule _rule = widget.rule;

  Widget _choice<T>(
    String title,
    T value,
    List<T> values,
    String Function(T) label,
    ValueChanged<T> onChanged,
  ) {
    return ListTile(
      title: Text(title),
      subtitle: DropdownButton<T>(
        value: value,
        isExpanded: true,
        items: [
          for (final v in values)
            DropdownMenuItem(value: v, child: Text(label(v)))
        ],
        onChanged: (v) => onChanged(v as T),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ValueListenableBuilder(
        valueListenable: appSettings,
        builder: (context, settings, _) {
          void set(AppSettings value) => appSettings.value = value;
          return ListView(
            children: [
              _choice<ShogiboardTheme?>(
                'Board theme',
                settings.theme,
                [null, ...ShogiboardTheme.values],
                (theme) => theme?.label ?? 'Automatic',
                (theme) => set(settings.copyWith(theme: () => theme)),
              ),
              _choice<Rule>(
                'Variant of the piece set',
                _rule,
                Rule.values,
                (rule) => rule.name,
                (rule) => setState(() => _rule = rule),
              ),
              _choice<PieceSet>(
                'Piece set',
                settings.pieceSet(_rule),
                pieceSetsFor(_rule),
                (set) => set.label,
                (pieceSet) => set(
                  settings.copyWith(
                      pieceSets: {...settings.pieceSets, _rule: pieceSet.key}),
                ),
              ),
              SwitchListTile(
                title: const Text('Coordinates'),
                value: settings.coordinates,
                onChanged: (value) =>
                    set(settings.copyWith(coordinates: value)),
              ),
              _choice<CoordinateNotation>(
                'File notation',
                settings.fileNotation,
                CoordinateNotation.values,
                (notation) => notation.displayName,
                (notation) => set(settings.copyWith(fileNotation: notation)),
              ),
              _choice<CoordinateNotation>(
                'Rank notation',
                settings.rankNotation,
                CoordinateNotation.values,
                (notation) => notation.displayName,
                (notation) => set(settings.copyWith(rankNotation: notation)),
              ),
              SwitchListTile(
                title: const Text('Border'),
                value: settings.border,
                onChanged: (value) => set(settings.copyWith(border: value)),
              ),
              _choice<PieceShiftMethod>(
                'Piece shift method',
                settings.pieceShiftMethod,
                PieceShiftMethod.values,
                (method) => method.name,
                (method) => set(settings.copyWith(pieceShiftMethod: method)),
              ),
              _choice<PieceOrientationBehavior>(
                'Piece orientation',
                settings.orientationBehavior,
                PieceOrientationBehavior.values,
                (behavior) => behavior.name,
                (behavior) =>
                    set(settings.copyWith(orientationBehavior: behavior)),
              ),
              SwitchListTile(
                title: const Text('Animation'),
                value: settings.animation,
                onChanged: (value) => set(settings.copyWith(animation: value)),
              ),
            ],
          );
        },
      ),
    );
  }
}
