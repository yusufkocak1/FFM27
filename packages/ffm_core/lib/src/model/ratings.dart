import 'player.dart';
import 'position.dart';

class PositionWeights {
  PositionWeights(this._weights)
      : _totals = {for (final e in _weights.entries) e.key: e.value.values.fold(0.0, (a, b) => a + b)};

  factory PositionWeights.fromJson(Map<String, dynamic> json) => PositionWeights({
        for (final entry in json.entries)
          Position.fromCode(entry.key): {
            for (final w in (entry.value as Map<String, dynamic>).entries) w.key: (w.value as num).toDouble(),
          },
      });

  static const double unfamiliarPenalty = 0.85;
  static const double wrongFlankPenalty = 0.93;

  Map<String, dynamic> toJson() => {for (final e in _weights.entries) e.key.code: e.value};

  final Map<Position, Map<String, double>> _weights;
  final Map<Position, double> _totals;

  double raw(Player player, Position position) {
    if (player.isGoalkeeper != position.isGoalkeeper) return 1;
    var sum = 0.0;
    for (final entry in _weights[position]!.entries) {
      sum += player.attribute(entry.key) * entry.value;
    }
    return sum / _totals[position]!;
  }

  double rating(Player player, Position position, [Flank? flank]) {
    var value = raw(player, position);
    if (!player.positions.contains(position)) value *= unfamiliarPenalty;
    if (flank != null && player.flanks.isNotEmpty && !player.flanks.contains(flank)) value *= wrongFlankPenalty;
    return value;
  }

  static double conditionFactor(Player player) => 0.85 + 0.15 * (player.condition / 100).clamp(0.0, 1.0);

  double matchRating(Player player, Position position, [Flank? flank]) =>
      rating(player, position, flank) * conditionFactor(player);

  double pickRating(Player player, Position position, [Flank? flank]) =>
      rating(player, position, flank) * (0.6 + 0.4 * (player.condition / 100).clamp(0.0, 1.0));

  Set<String> keysFor(Position position) => _weights[position]!.keys.toSet();

  double best(Player player) => player.positions.map((p) => raw(player, p)).reduce((a, b) => a > b ? a : b);
}
