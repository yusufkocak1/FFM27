import '../model/player.dart';
import '../team/lineup.dart';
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

class KnockoutContext {
  const KnockoutContext({this.homeCarry = 0, this.awayCarry = 0});

  final int homeCarry;
  final int awayCarry;

  bool isLevel(int homeGoals, int awayGoals) => homeGoals + homeCarry == awayGoals + awayCarry;
}

class MatchRequest {
  const MatchRequest({
    required this.homeClubId,
    required this.awayClubId,
    required this.homeLineup,
    required this.awayLineup,
    this.knockout,
    this.neutralVenue = false,
    this.competition,
  });

  final String homeClubId;
  final String awayClubId;
  final Lineup homeLineup;
  final Lineup awayLineup;
  final KnockoutContext? knockout;
  final bool neutralVenue;
  final String? competition;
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
    this.extraTime = false,
    this.homePenalties,
    this.awayPenalties,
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
  final bool extraTime;
  final int? homePenalties;
  final int? awayPenalties;

  bool get wentToPenalties => homePenalties != null;

  String? get penaltyWinnerClubId =>
      homePenalties == null ? null : (homePenalties! > awayPenalties! ? homeClubId : awayClubId);

  @override
  String toString() =>
      '$homeClubId $homeGoals-$awayGoals $awayClubId${extraTime ? ' (uz.)' : ''}${wentToPenalties ? ' (pen. $homePenalties-$awayPenalties)' : ''}';
}
