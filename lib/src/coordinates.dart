/// Notation of the coordinates displayed along the edges of the board.
enum CoordinateNotation {
  /// 1, 2, 3...
  numeric('Numeric'),

  /// 一, 二, 三...
  japanese('Japanese'),

  /// a, b, c...
  engine('Engine'),

  /// 1 to 9, then a to f, and 10 for the sixteenth.
  hex('Hexadecimal'),

  /// The twelve earthly branches: 子, 丑, 寅... Empty from the thirteenth on.
  dizhi('Dizhi');

  const CoordinateNotation(this.displayName);

  /// Human readable name of the notation.
  final String displayName;

  static const _japanese = [
    ...['一', '二', '三', '四', '五', '六', '七', '八'],
    ...['九', '十', '十一', '十二', '十三', '十四', '十五', '十六'],
  ];
  static const _dizhi = ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];

  /// The coordinate of the file or rank with the given zero-based [index].
  String label(int index) => switch (this) {
    numeric => '${index + 1}',
    japanese => _japanese[index],
    engine => String.fromCharCode(0x61 + index),
    hex => (index + 1).toRadixString(16),
    dizhi => index < _dizhi.length ? _dizhi[index] : '',
  };
}
