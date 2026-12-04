import '../model/position.dart';

enum Tactic { attacking, balanced, defensive }

class Formation {
  const Formation(this.name, this.slots);

  final String name;
  final List<Position> slots;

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
  ]);

  static const all = [f442, f433, f4231, f352, f532];

  static Formation byName(String name) => all.firstWhere((f) => f.name == name);

  @override
  String toString() => name;
}
