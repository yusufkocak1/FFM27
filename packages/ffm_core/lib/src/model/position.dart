enum Flank {
  left('L'),
  right('R');

  const Flank(this.code);

  final String code;
}

enum Position {
  gk('GK'),
  cb('CB'),
  fb('FB'),
  dm('DM'),
  cm('CM'),
  am('AM'),
  w('W'),
  st('ST');

  const Position(this.code);

  final String code;

  static Position fromCode(String code) =>
      values.firstWhere((p) => p.code == code, orElse: () => throw ArgumentError('Unknown position $code'));

  bool get isGoalkeeper => this == gk;
}
