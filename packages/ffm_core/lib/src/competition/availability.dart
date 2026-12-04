import '../match/match_result.dart';
import '../model/player.dart';

class Availability {
  static const yellowCardsForBan = 4;

  final Map<Player, int> _injuryWeeks = {};
  final Map<Player, int> _bannedMatches = {};
  final Map<Player, int> _yellowCards = {};

  bool isAvailable(Player player) => !_injuryWeeks.containsKey(player) && !_bannedMatches.containsKey(player);

  int? injuryWeeks(Player player) => _injuryWeeks[player];

  int? bannedMatches(Player player) => _bannedMatches[player];

  void serveBans(Iterable<Player> squad) {
    for (final player in squad) {
      _decrement(_bannedMatches, player);
    }
  }

  void applyMatch(MatchResult result) {
    for (final player in result.yellowCards) {
      final count = (_yellowCards[player] ?? 0) + 1;
      if (count >= yellowCardsForBan) {
        _yellowCards.remove(player);
        _bannedMatches[player] = (_bannedMatches[player] ?? 0) + 1;
      } else {
        _yellowCards[player] = count;
      }
    }
    for (final player in result.redCards) {
      _bannedMatches[player] = (_bannedMatches[player] ?? 0) + 1;
    }
    for (final injury in result.injuries) {
      _injuryWeeks[injury.player] = injury.weeks;
    }
  }

  void advanceWeek() {
    for (final player in _injuryWeeks.keys.toList()) {
      _decrement(_injuryWeeks, player);
    }
  }

  static void _decrement(Map<Player, int> map, Player player) {
    final value = map[player];
    if (value == null) return;
    if (value <= 1) {
      map.remove(player);
    } else {
      map[player] = value - 1;
    }
  }
}
