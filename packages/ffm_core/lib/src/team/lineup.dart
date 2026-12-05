import '../model/player.dart';
import '../model/position.dart';
import '../model/ratings.dart';
import 'formation.dart';

class LineupSlot {
  LineupSlot(this.position, this.player, {this.flank});

  final Position position;
  final Flank? flank;
  Player player;
}

class Lineup {
  Lineup({required this.formation, required this.starters, required this.bench, this.tactic = Tactic.balanced});

  final Formation formation;
  final List<LineupSlot> starters;
  final List<Player> bench;
  Tactic tactic;

  Iterable<Player> get players => starters.map((s) => s.player);

  LineupSlot? slotOf(Player player) {
    for (final slot in starters) {
      if (identical(slot.player, player)) return slot;
    }
    return null;
  }

  Lineup copy() => Lineup(
        formation: formation,
        starters: [for (final s in starters) LineupSlot(s.position, s.player, flank: s.flank)],
        bench: List.of(bench),
        tactic: tactic,
      );
}

class LineupPicker {
  LineupPicker(this.weights, {this.benchSize = 9});

  final PositionWeights weights;
  final int benchSize;

  Lineup pick(List<Player> squad, Formation formation,
      {bool Function(Player)? available, Tactic tactic = Tactic.balanced}) {
    final pool = [
      for (final p in squad)
        if (available == null || available(p)) p
    ];
    final candidates = <(int, Player, double)>[];
    for (var slot = 0; slot < formation.slots.length; slot++) {
      for (final player in pool) {
        candidates.add((slot, player, weights.matchRating(player, formation.slots[slot], formation.flanks[slot])));
      }
    }
    candidates.sort((a, b) => b.$3.compareTo(a.$3));
    final chosen = <int, Player>{};
    final used = <Player>{};
    for (final (slot, player, _) in candidates) {
      if (chosen.containsKey(slot) || used.contains(player)) continue;
      chosen[slot] = player;
      used.add(player);
      if (chosen.length == formation.slots.length) break;
    }
    final starters = [
      for (var slot = 0; slot < formation.slots.length; slot++)
        if (chosen[slot] != null) LineupSlot(formation.slots[slot], chosen[slot]!, flank: formation.flanks[slot]),
    ];
    final rest = [
      for (final p in pool)
        if (!used.contains(p)) p
    ]..sort((a, b) => weights.best(b).compareTo(weights.best(a)));
    final bench = <Player>[];
    final keeper = rest.where((p) => p.isGoalkeeper).firstOrNull;
    if (keeper != null) bench.add(keeper);
    for (final player in rest) {
      if (bench.length >= benchSize) break;
      if (!player.isGoalkeeper) bench.add(player);
    }
    return Lineup(formation: formation, starters: starters, bench: bench, tactic: tactic);
  }

  Lineup pickBest(List<Player> squad, {bool Function(Player)? available, Tactic tactic = Tactic.balanced}) {
    Lineup? best;
    var bestScore = double.negativeInfinity;
    for (final formation in Formation.all) {
      final lineup = pick(squad, formation, available: available, tactic: tactic);
      final score = lineup.starters.fold(0.0, (sum, s) => sum + weights.matchRating(s.player, s.position, s.flank));
      if (score > bestScore) {
        best = lineup;
        bestScore = score;
      }
    }
    return best!;
  }
}

class LineupCache {
  LineupCache(this.picker, {this.reuse = 4});

  final LineupPicker picker;
  final int reuse;
  final Map<String, (Lineup, int)> _entries = {};

  void invalidate(String clubId) => _entries.remove(clubId);

  Lineup lineupFor(String clubId, List<Player> squad, bool Function(Player) available) {
    final entry = _entries[clubId];
    bool usable(Player p) => p.clubId == clubId && available(p);
    if (entry != null &&
        entry.$2 < reuse &&
        entry.$1.players.every((p) => usable(p) && p.condition >= 70) &&
        entry.$1.bench.every(usable)) {
      _entries[clubId] = (entry.$1, entry.$2 + 1);
      return entry.$1;
    }
    final lineup = picker.pickBest(squad, available: available);
    _entries[clubId] = (lineup, 1);
    return lineup;
  }
}
