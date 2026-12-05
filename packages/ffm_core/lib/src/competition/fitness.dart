import '../match/match_event.dart';
import '../match/match_result.dart';
import '../model/player.dart';

class Fitness {
  static const fullCondition = 100.0;
  static const baseRecovery = 0.55;

  static void applyMatch(MatchRequest request, MatchResult result, DateTime today) {
    final starters = {...request.homeLineup.players, ...request.awayLineup.players};
    final enteredAt = <Player, int>{};
    final leftAt = <Player, int>{};
    for (final event in result.events) {
      if (event.type != MatchEventType.substitution) continue;
      if (event.player != null) enteredAt[event.player!] = event.minute;
      if (event.otherPlayer != null) leftAt[event.otherPlayer!] = event.minute;
    }
    for (final player in {...starters, ...result.appearances}) {
      final entered = enteredAt[player];
      final left = leftAt[player];
      final start = entered ?? 0;
      final end = left ?? 90;
      if (entered == null && !starters.contains(player)) continue;
      final fraction = ((end - start) / 90).clamp(0.1, 1.33);
      var drain = 30 - 0.7 * player.attribute('physical');
      if (player.isGoalkeeper) drain *= 0.4;
      if (player.ageOn(today) >= 31) drain += 3;
      player.condition = (player.condition - drain.clamp(6, 40) * fraction).clamp(0, 100);
    }
  }

  static void recover(Iterable<Player> players, double rate) {
    for (final player in players) {
      if (player.condition >= fullCondition) continue;
      player.condition = (player.condition + (fullCondition - player.condition) * rate).clamp(0, 100);
      if (player.condition > 99.5) player.condition = fullCondition;
    }
  }

  static void reset(Iterable<Player> players) {
    for (final player in players) {
      player.condition = fullCondition;
    }
  }
}
