import '../match/match_result.dart';
import '../model/player.dart';

class Injuries {
  final Map<Player, int> _weeks = {};

  double Function(Player player)? durationFactor;

  void clear() => _weeks.clear();

  bool isInjured(Player player) => _weeks.containsKey(player);

  int? weeksLeft(Player player) => _weeks[player];

  void apply(MatchResult result) {
    for (final injury in result.injuries) {
      final factor = durationFactor?.call(injury.player) ?? 1.0;
      _weeks[injury.player] = (injury.weeks * factor).round().clamp(1, 52);
    }
  }

  void advanceWeek() {
    for (final player in _weeks.keys.toList()) {
      final left = _weeks[player]!;
      if (left <= 1) {
        _weeks.remove(player);
      } else {
        _weeks[player] = left - 1;
      }
    }
  }
}

class Suspensions {
  Suspensions({required this.yellowCardsForBan});

  static const domesticYellowCards = 4;
  static const europeanYellowCards = 3;

  final int yellowCardsForBan;
  final Map<Player, int> _bans = {};
  final Map<Player, int> _yellowCards = {};

  bool isSuspended(Player player) => _bans.containsKey(player);

  int? bannedMatches(Player player) => _bans[player];

  int yellowCards(Player player) => _yellowCards[player] ?? 0;

  void serve(Iterable<Player> squad) {
    for (final player in squad) {
      final ban = _bans[player];
      if (ban == null) continue;
      if (ban <= 1) {
        _bans.remove(player);
      } else {
        _bans[player] = ban - 1;
      }
    }
  }

  void apply(MatchResult result) {
    for (final player in result.yellowCards) {
      if (result.redCards.contains(player)) continue;
      final count = (_yellowCards[player] ?? 0) + 1;
      if (count >= yellowCardsForBan) {
        _yellowCards.remove(player);
        _bans[player] = (_bans[player] ?? 0) + 1;
      } else {
        _yellowCards[player] = count;
      }
    }
    for (final player in result.redCards) {
      _bans[player] = (_bans[player] ?? 0) + 1;
    }
  }

  void clearYellowCards() => _yellowCards.clear();
}

class Availability {
  Availability({Injuries? injuries, Suspensions? suspensions})
      : injuries = injuries ?? Injuries(),
        suspensions = suspensions ?? Suspensions(yellowCardsForBan: Suspensions.domesticYellowCards);

  static const yellowCardsForBan = Suspensions.domesticYellowCards;

  final Injuries injuries;
  final Suspensions suspensions;

  bool isAvailable(Player player) => !injuries.isInjured(player) && !suspensions.isSuspended(player);

  int? injuryWeeks(Player player) => injuries.weeksLeft(player);

  int? bannedMatches(Player player) => suspensions.bannedMatches(player);

  void serveBans(Iterable<Player> squad) => suspensions.serve(squad);

  void applyMatch(MatchResult result) {
    injuries.apply(result);
    suspensions.apply(result);
  }

  void advanceWeek() => injuries.advanceWeek();
}
