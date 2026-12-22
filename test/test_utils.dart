import 'dart:ui' as ui;

import 'package:dartshogi/dartshogi.dart';
import 'package:flutter/widgets.dart';
import 'package:shogiground/shogiground.dart';

/// The initial position of standard shogi.
const kInitialSfen = 'lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1';

/// The squares of a 9x9 board as constants, named after their USI name.
abstract final class Sq {
  static const s1a = Square(0);
  static const s1b = Square(16);
  static const s1c = Square(32);
  static const s1d = Square(48);
  static const s1e = Square(64);
  static const s1f = Square(80);
  static const s1g = Square(96);
  static const s1h = Square(112);
  static const s1i = Square(128);
  static const s2a = Square(1);
  static const s2b = Square(17);
  static const s2c = Square(33);
  static const s2d = Square(49);
  static const s2e = Square(65);
  static const s2f = Square(81);
  static const s2g = Square(97);
  static const s2h = Square(113);
  static const s2i = Square(129);
  static const s3a = Square(2);
  static const s3b = Square(18);
  static const s3c = Square(34);
  static const s3d = Square(50);
  static const s3e = Square(66);
  static const s3f = Square(82);
  static const s3g = Square(98);
  static const s3h = Square(114);
  static const s3i = Square(130);
  static const s4a = Square(3);
  static const s4b = Square(19);
  static const s4c = Square(35);
  static const s4d = Square(51);
  static const s4e = Square(67);
  static const s4f = Square(83);
  static const s4g = Square(99);
  static const s4h = Square(115);
  static const s4i = Square(131);
  static const s5a = Square(4);
  static const s5b = Square(20);
  static const s5c = Square(36);
  static const s5d = Square(52);
  static const s5e = Square(68);
  static const s5f = Square(84);
  static const s5g = Square(100);
  static const s5h = Square(116);
  static const s5i = Square(132);
  static const s6a = Square(5);
  static const s6b = Square(21);
  static const s6c = Square(37);
  static const s6d = Square(53);
  static const s6e = Square(69);
  static const s6f = Square(85);
  static const s6g = Square(101);
  static const s6h = Square(117);
  static const s6i = Square(133);
  static const s7a = Square(6);
  static const s7b = Square(22);
  static const s7c = Square(38);
  static const s7d = Square(54);
  static const s7e = Square(70);
  static const s7f = Square(86);
  static const s7g = Square(102);
  static const s7h = Square(118);
  static const s7i = Square(134);
  static const s8a = Square(7);
  static const s8b = Square(23);
  static const s8c = Square(39);
  static const s8d = Square(55);
  static const s8e = Square(71);
  static const s8f = Square(87);
  static const s8g = Square(103);
  static const s8h = Square(119);
  static const s8i = Square(135);
  static const s9a = Square(8);
  static const s9b = Square(24);
  static const s9c = Square(40);
  static const s9d = Square(56);
  static const s9e = Square(72);
  static const s9f = Square(88);
  static const s9g = Square(104);
  static const s9h = Square(120);
  static const s9i = Square(136);
}

const sentePawn = Piece(side: Side.sente, role: Role.pawn);
const senteLance = Piece(side: Side.sente, role: Role.lance);
const senteKnight = Piece(side: Side.sente, role: Role.knight);
const senteSilver = Piece(side: Side.sente, role: Role.silver);
const senteGold = Piece(side: Side.sente, role: Role.gold);
const senteBishop = Piece(side: Side.sente, role: Role.bishop);
const senteRook = Piece(side: Side.sente, role: Role.rook);
const senteKing = Piece(side: Side.sente, role: Role.king);
const senteTokin = Piece(side: Side.sente, role: Role.tokin);
const sentePromotedSilver = Piece(side: Side.sente, role: Role.promotedsilver);
const gotePawn = Piece(side: Side.gote, role: Role.pawn);
const goteKnight = Piece(side: Side.gote, role: Role.knight);
const goteSilver = Piece(side: Side.gote, role: Role.silver);
const goteRook = Piece(side: Side.gote, role: Role.rook);
const goteKing = Piece(side: Side.gote, role: Role.king);
const gotePromotedSilver = Piece(side: Side.gote, role: Role.promotedsilver);

/// All legal moves of the [position], in the form the board needs.
ValidMoves validMovesOf(Position position) => {
  for (final MapEntry(key: from, value: dests) in position.allMoveDests().entries)
    from: dests.squares.toSet(),
};

/// All legal drops of the [position], in the form the board needs.
ValidDrops validDropsOf(Position position) => {
  for (final MapEntry(key: piece, value: dests) in position.allDropDests().entries)
    piece.role: dests.squares.toSet(),
};

/// Creates a minimal in-memory [ui.Image] for tests that need a cached piece image.
Future<ui.Image> createSolidImage() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawPaint(Paint()..color = const Color(0xFF0000FF));
  return recorder.endRecording().toImage(45, 45);
}
