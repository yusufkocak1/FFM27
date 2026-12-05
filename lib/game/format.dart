import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart' show Color;

import '../theme/app_theme.dart';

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

double playerRating(World world, Player player, [Position? position, Flank? flank]) =>
    world.weights.rating(player, position ?? player.primaryPosition, flank);

String slotLabel(Position position, Flank? flank) => switch ((position, flank)) {
  (Position.fb, Flank.left) => 'SLB',
  (Position.fb, Flank.right) => 'SĞB',
  (Position.w, Flank.left) => 'SLK',
  (Position.w, Flank.right) => 'SĞK',
  _ => positionLabels[position]!,
};

String playerLabel(Player player, [Position? position]) =>
    slotLabel(position ?? player.primaryPosition, player.flanks.length == 1 ? player.flanks.first : null);

double bestRating(World world, Player player) =>
    Position.values.map((p) => world.weights.rating(player, p)).reduce(max);

Color conditionColor(double condition) {
  final value = condition.round();
  return value >= 85 ? AppColors.win : (value >= 65 ? AppColors.orange : AppColors.loss);
}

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

String clubName(World world, String id) => id == World.freeAgentsId ? 'Serbest' : world.clubs[id]?.name ?? id;

String signedMoney(int amount) => amount < 0 ? '-${money(-amount)}' : '+${money(amount)}';

const _months = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

String dateLabel(DateTime date) => '${date.day} ${_months[date.month - 1]} ${date.year}';

const attributeLabels = {
  'finishing': 'Bitiricilik',
  'longShots': 'Uzaktan şut',
  'passing': 'Pas',
  'crossing': 'Orta',
  'dribbling': 'Top sürme',
  'firstTouch': 'İlk kontrol',
  'heading': 'Kafa',
  'tackling': 'Top kapma',
  'marking': 'Markaj',
  'positioning': 'Pozisyon alma',
  'vision': 'Vizyon',
  'composure': 'Soğukkanlılık',
  'pace': 'Hız',
  'physical': 'Güç',
  'reflexes': 'Refleks',
  'handling': 'Elle kontrol',
  'oneOnOne': 'Bire bir',
  'aerial': 'Hava topu',
  'distribution': 'Ayakla oyun',
  'kicking': 'Degaj',
  'leadership': 'Liderlik',
};

double _noise(String id) {
  var hash = 7;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return (hash % 2001) / 1000 - 1;
}

(double, double) scoutedRating(Career career, Player player) {
  final rating = bestRating(career.world, player);
  if (player.clubId == career.userClubId) return (rating, rating);
  final error = DevelopmentRules.scoutingError(career.club);
  final center = rating + _noise(player.id) * error * 0.6;
  return (max(1, center - error / 2), min(20, center + error / 2));
}

String scoutedLabel(Career career, Player player) {
  final (low, high) = scoutedRating(career, player);
  if (high - low < 0.6) return ((low + high) / 2).toStringAsFixed(1);
  return '${low.round()}–${high.round()}';
}

bool contractEnding(Career career, Player player) => player.contractUntil.year <= career.world.seasonStart.year + 1;
