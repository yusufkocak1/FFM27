import '../model/player.dart';
import 'match_event.dart';

class SideStats {
  int goals = 0;
  int shots = 0;
  int shotsOnTarget = 0;
  int possessionMinutes = 0;
  int yellowCards = 0;
  int redCards = 0;
}

class Injury {
  const Injury(this.player, this.weeks);

  final Player player;
  final int weeks;
}

class MatchResult {
  MatchResult({
    required this.homeClubId,
    required this.awayClubId,
    required this.homeGoals,
    required this.awayGoals,
    required this.goals,
    required this.redCards,
    required this.yellowCards,
    required this.injuries,
    required this.appearances,
    this.events = const [],
    this.home,
    this.away,
  });

  final String homeClubId;
  final String awayClubId;
  final int homeGoals;
  final int awayGoals;
  final List<MatchEvent> goals;
  final List<Player> redCards;
  final List<Player> yellowCards;
  final List<Injury> injuries;
  final Set<Player> appearances;
  final List<MatchEvent> events;
  final SideStats? home;
  final SideStats? away;

  @override
  String toString() => '$homeClubId $homeGoals-$awayGoals $awayClubId';
}
