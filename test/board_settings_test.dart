import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/shogiground.dart';

void main() {
  group('ShogiboardSettings', () {
    test('implements hashCode/==', () {
      expect(const ShogiboardSettings(), const ShogiboardSettings());
      expect(const ShogiboardSettings().hashCode, const ShogiboardSettings().hashCode);

      expect(
        const ShogiboardSettings(),
        isNot(const ShogiboardSettings(colorScheme: ShogiboardColorScheme.blue)),
      );
    });

    test('copyWith', () {
      expect(const ShogiboardSettings().copyWith(), const ShogiboardSettings());

      expect(
        const ShogiboardSettings().copyWith(colorScheme: ShogiboardColorScheme.blue).colorScheme,
        ShogiboardColorScheme.blue,
      );

      expect(
        const ShogiboardSettings(enableBorder: true).copyWith(),
        const ShogiboardSettings(enableBorder: true),
      );

      expect(const ShogiboardSettings().enableZoom, isTrue);
      expect(
        const ShogiboardSettings().copyWith(enableZoom: false),
        const ShogiboardSettings(enableZoom: false),
      );
      expect(const ShogiboardSettings(enableZoom: false), isNot(const ShogiboardSettings()));
    });
  });
}
