import 'dart:io';

import 'package:dartshogi/dartshogi.dart' hide File;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shogiground/src/piece_set.dart';

const _directories = {
  Rule.shogi: 'standard',
  Rule.chushogi: 'chushogi',
  Rule.kyotoshogi: 'kyotoshogi',
  Rule.dobutsu: 'dobutsu',
};

Set<String> _filesIn(String directory) => {
  for (final entity in Directory(directory).listSync(recursive: true))
    if (entity is File) entity.path,
};

void main() {
  for (final MapEntry(key: rule, value: directory) in _directories.entries) {
    group(directory, () {
      for (final set in pieceSetsFor(rule)) {
        test('${set.key} has exactly the images it needs', () {
          final names = <String>{};
          for (final role in allRoles(rule)) {
            for (final side in Side.values) {
              for (final facingUp in [true, false]) {
                final image = set.assets.assetFor(
                  Piece(side: side, role: role),
                  facingUp: facingUp,
                );
                expect(image.package, 'shogiground');
                expect(image.assetName, contains(facingUp ? 'up_' : 'down_'));
                names.add(image.assetName);
              }
            }
          }
          expect(names, _filesIn('assets/piece_sets/$directory/${set.key}'));
          expect(set.assets.values.map((image) => image.assetName).toSet(), names);
          expect(set.assets.values, hasLength(names.length));
        });
      }

      test('every directory is a piece set, declared in the pubspec', () {
        final directories = {
          for (final entity in Directory('assets/piece_sets/$directory').listSync())
            entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
        };
        expect(pieceSetsFor(rule).map((set) => set.key).toSet(), directories);

        final pubspec = File('pubspec.yaml').readAsLinesSync().map((line) => line.trim());
        expect(
          pubspec.where((line) => line.startsWith('- assets/piece_sets/$directory/')).toSet(),
          {for (final name in directories) '- assets/piece_sets/$directory/$name/'},
        );
      });
    });
  }

  test('there are no other variant directories', () {
    final directories = {
      for (final entity in Directory('assets/piece_sets').listSync())
        entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
    };
    expect(directories, _directories.values.toSet());
  });

  test('every rule has piece sets with images for all its roles', () {
    for (final rule in Rule.values) {
      final sets = pieceSetsFor(rule);
      expect(sets, isNotEmpty);
      for (final set in sets) {
        final images = set.assets.values.toSet();
        for (final role in allRoles(rule)) {
          for (final side in Side.values) {
            final piece = Piece(side: side, role: role);
            expect(images, contains(set.assets.assetFor(piece, facingUp: true)));
            expect(images, contains(set.assets.assetFor(piece, facingUp: false)));
          }
        }
      }
    }
  });

  test('the default assets are those of the first standard set', () {
    expect(kDefaultPieceAssets, pieceSetsFor(Rule.shogi).first.assets);
  });

  test('only the king differs between sides in a regular set', () {
    final assets = StandardPieceSet.ryoko1Kanji.assets;
    String name(Side side, Role role, {required bool facingUp}) =>
        assets
            .assetFor(Piece(side: side, role: role), facingUp: facingUp)
            .assetName
            .split('/')
            .last;

    expect(name(Side.sente, Role.king, facingUp: true), 'up_tama.webp');
    expect(name(Side.sente, Role.king, facingUp: false), 'down_tama.webp');
    expect(name(Side.gote, Role.king, facingUp: true), 'up_king.webp');
    expect(name(Side.gote, Role.king, facingUp: false), 'down_king.webp');
    expect(name(Side.sente, Role.pawn, facingUp: true), 'up_pawn.webp');
    expect(name(Side.gote, Role.pawn, facingUp: true), 'up_pawn.webp');
  });

  test('sides have their own images in a bidirectional set', () {
    final assets = StandardPieceSet.firi.assets;
    String name(Side side, {required bool facingUp}) =>
        assets
            .assetFor(Piece(side: side, role: Role.king), facingUp: facingUp)
            .assetName
            .split('/')
            .last;

    expect(name(Side.sente, facingUp: true), 'sente_up_king.webp');
    expect(name(Side.sente, facingUp: false), 'sente_down_king.webp');
    expect(name(Side.gote, facingUp: true), 'gote_up_king.webp');
    expect(name(Side.gote, facingUp: false), 'gote_down_king.webp');
  });

  group('custom assets', () {
    test('from a directory', () {
      PieceAssets create({Rule rule = Rule.dobutsu, bool bidirectional = false}) =>
          PieceAssets.directory(
            'images',
            rule: rule,
            bidirectional: bidirectional,
            extension: 'png',
          );
      final assets = create();
      expect(
        assets.assetFor(const Piece(side: Side.gote, role: Role.pawn), facingUp: false),
        const AssetImage('images/down_pawn.png'),
      );
      expect(assets.values, hasLength(12));
      expect(create(bidirectional: true).values, hasLength(20));
      expect(assets, create());
      expect(assets.hashCode, create().hashCode);
      expect(assets, isNot(create(bidirectional: true)));
      expect(assets, isNot(create(rule: Rule.shogi)));
    });

    test('from a map', () {
      PieceAssets create(String file) => PieceAssets.map({
        (side: Side.sente, role: Role.pawn, facingUp: true): AssetImage(file),
        (side: Side.gote, role: Role.pawn, facingUp: true): AssetImage(file),
      });
      const piece = Piece(side: Side.sente, role: Role.pawn);
      final assets = create('a.png');
      expect(assets.assetFor(piece, facingUp: true), const AssetImage('a.png'));
      expect(() => assets.assetFor(piece, facingUp: false), throwsArgumentError);
      expect(assets.values, hasLength(1));
      expect(assets, create('a.png'));
      expect(assets.hashCode, create('a.png').hashCode);
      expect(assets, isNot(create('b.png')));
    });
  });
}
