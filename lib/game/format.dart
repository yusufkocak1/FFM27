import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

const positionLabels = {
  Position.gk: 'KL',
  Position.cb: 'STP',
  Position.fb: 'BEK',
  Position.dm: 'DOS',
  Position.cm: 'OS',
  Position.am: 'OOS',
  Position.w: 'KNT',
  Position.st: 'FV',
};

const tacticLabels = {Tactic.attacking: 'Hücum', Tactic.balanced: 'Dengeli', Tactic.defensive: 'Defans'};

String money(int amount) {
  if (amount >= 1000000) return '€${(amount / 1000000).toStringAsFixed(amount >= 10000000 ? 0 : 1)}M';
  if (amount >= 1000) return '€${(amount / 1000).round()}B';
  return '€$amount';
}

double playerRating(World world, Player player, [Position? position]) =>
    world.weights.rating(player, position ?? player.primaryPosition);

double bestRating(World world, Player player) =>
    Position.values.map((p) => world.weights.rating(player, p)).reduce(max);

int ageOf(World world, Player player) => player.ageOn(world.seasonStart);

double clubStrength(World world, String clubId) {
  final lineup = LineupPicker(world.weights).pickBest(world.squad(clubId));
  return lineup.starters.fold(0.0, (sum, s) => sum + world.weights.rating(s.player, s.position)) /
      lineup.starters.length;
}

String score(MatchResult result) {
  final base = '${result.homeGoals} - ${result.awayGoals}';
  if (result.wentToPenalties) return '$base (pen. ${result.homePenalties}-${result.awayPenalties})';
  if (result.extraTime) return '$base (uz.)';
  return base;
}

String clubName(World world, String id) => world.clubs[id]?.name ?? id;
