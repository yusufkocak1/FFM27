import '../model/player.dart';
import '../model/position.dart';
import '../model/ratings.dart';
import 'lineup.dart';

class TeamStrength {
  const TeamStrength({required this.defence, required this.midfield, required this.attack, required this.goalkeeping});

  factory TeamStrength.of(Iterable<LineupSlot> slots, PositionWeights weights,
      {int minute = 0, Map<Player, int>? enteredAt}) {
    var defence = 0.0, midfield = 0.0, attack = 0.0, goalkeeping = 1.0;
    for (final slot in slots) {
      final rating = weights.matchRating(
          slot.player, slot.position, slot.flank, (minute - (enteredAt?[slot.player] ?? 0)).clamp(0, 200));
      if (slot.position == Position.gk) {
        goalkeeping = rating;
        continue;
      }
      final (d, m, a) = _lineWeights[slot.position]!;
      defence += rating * d;
      midfield += rating * m;
      attack += rating * a;
    }
    return TeamStrength(
      defence: defence / _reference.$1,
      midfield: midfield / _reference.$2,
      attack: attack / _reference.$3,
      goalkeeping: goalkeeping,
    );
  }

  static const Map<Position, (double, double, double)> _lineWeights = {
    Position.cb: (1.0, 0.1, 0.0),
    Position.fb: (0.7, 0.3, 0.2),
    Position.dm: (0.5, 0.7, 0.1),
    Position.cm: (0.2, 1.0, 0.3),
    Position.am: (0.0, 0.6, 0.8),
    Position.w: (0.1, 0.4, 0.9),
    Position.st: (0.0, 0.2, 1.0),
  };

  static const (double, double, double) _reference = (4.0, 4.0, 4.8);

  final double defence;
  final double midfield;
  final double attack;
  final double goalkeeping;

  double get overall => (defence + midfield + attack) / 3;

  @override
  String toString() =>
      'D ${defence.toStringAsFixed(1)} M ${midfield.toStringAsFixed(1)} A ${attack.toStringAsFixed(1)} GK ${goalkeeping.toStringAsFixed(1)}';
}
