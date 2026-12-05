import '../model/position.dart';

enum Tactic { attacking, balanced, defensive }

class Formation {
  const Formation(this.name, this.slots, this.flanks);

  final String name;
  final List<Position> slots;
  final List<Flank?> flanks;

  static const f442 = Formation('4-4-2', [
    Position.gk,
    Position.fb,
    Position.cb,
    Position.cb,
    Position.fb,
    Position.w,
    Position.cm,
    Position.cm,
    Position.w,
    Position.st,
    Position.st
  ], [
    null,
    Flank.left,
    null,
    null,
    Flank.right,
    Flank.left,
    null,
    null,
    Flank.right,
    null,
    null
  ]);
  static const f433 = Formation('4-3-3', [
    Position.gk,
    Position.fb,
    Position.cb,
    Position.cb,
    Position.fb,
    Position.dm,
    Position.cm,
    Position.cm,
    Position.w,
    Position.w,
    Position.st
  ], [
    null,
    Flank.left,
    null,
    null,
    Flank.right,
    null,
    null,
    null,
    Flank.left,
    Flank.right,
    null
  ]);
  static const f4231 = Formation('4-2-3-1', [
    Position.gk,
    Position.fb,
    Position.cb,
    Position.cb,
    Position.fb,
    Position.dm,
    Position.dm,
    Position.w,
    Position.am,
    Position.w,
    Position.st
  ], [
    null,
    Flank.left,
    null,
    null,
    Flank.right,
    null,
    null,
    Flank.left,
    null,
    Flank.right,
    null
  ]);
  static const f352 = Formation('3-5-2', [
    Position.gk,
    Position.cb,
    Position.cb,
    Position.cb,
    Position.fb,
    Position.dm,
    Position.cm,
    Position.cm,
    Position.fb,
    Position.st,
    Position.st
  ], [
    null,
    null,
    null,
    null,
    Flank.left,
    null,
    null,
    null,
    Flank.right,
    null,
    null
  ]);
  static const f532 = Formation('5-3-2', [
    Position.gk,
    Position.fb,
    Position.cb,
    Position.cb,
    Position.cb,
    Position.fb,
    Position.cm,
    Position.cm,
    Position.cm,
    Position.st,
    Position.st
  ], [
    null,
    Flank.left,
    null,
    null,
    null,
    Flank.right,
    null,
    null,
    null,
    null,
    null
  ]);

  static const all = [f442, f433, f4231, f352, f532];

  static Formation byName(String name) => all.firstWhere((f) => f.name == name);

  @override
  String toString() => name;
}
