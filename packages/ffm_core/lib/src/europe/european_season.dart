import 'dart:math';

import '../competition/availability.dart';
import '../competition/league_season.dart';
import '../competition/league_table.dart';
import '../model/world.dart';
import '../team/lineup.dart';
import '../team/team_strength.dart';
import 'coefficients.dart';
import 'european_competition.dart';
import 'qualification.dart';
import 'uefa_rules.dart';

class DomesticRankings {
  static Map<String, List<String>> estimate(World world, Random random,
      {double noise = 0.35, Map<String, List<String>> known = const {}}) {
    final picker = LineupPicker(world.weights);
    final strength = <String, double>{};
    final byCountry = <String, List<String>>{};
    for (final club in world.clubs.values) {
      final country = club.country;
      final league = world.leagues[club.leagueId];
      if (country == null || league == null || !UefaRules.associationSeeds.containsKey(country)) continue;
      if (!league.pool && league.tier != 1) continue;
      final lineup = picker.pickBest(world.squad(club.id));
      strength[club.id] = TeamStrength.of(lineup.starters, world.weights).overall + noise * _gaussian(random);
      byCountry.putIfAbsent(country, () => []).add(club.id);
    }
    return {
      for (final entry in byCountry.entries)
        entry.key: known[entry.key] ?? (entry.value..sort((a, b) => strength[b]!.compareTo(strength[a]!))),
    };
  }

  static List<String> fromTable(LeagueTable table) => [for (final row in table.standings) row.clubId];

  static double _gaussian(Random random) => sqrt(-2 * log(1 - random.nextDouble())) * cos(2 * pi * random.nextDouble());
}

class EuropeanSeason {
  EuropeanSeason({
    required this.world,
    required this.coefficients,
    required Map<String, List<String>> domesticRankings,
    required Random random,
    Map<CompetitionType, String?> holders = const {},
    Injuries? injuries,
    MatchPlayer? play,
    LineupProvider? lineupFor,
  }) : injuries = injuries ?? Injuries() {
    final performance = coefficients.lastSeasonAssociation.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    performanceSpotCountries = [for (final e in performance.take(UefaRules.europeanPerformanceSpots)) e.key];
    qualification = Qualification.build(
      domesticRankings: domesticRankings,
      coefficients: coefficients,
      holders: holders,
      performanceSpotCountries: performanceSpotCountries,
    );
    competitions = {
      for (final type in CompetitionType.values)
        type: EuropeanCompetition(
          type: type,
          world: world,
          coefficients: coefficients,
          random: random,
          injuries: this.injuries,
          direct: qualification.direct[type]!,
          qualifying: qualification.qualifying[type]!,
          titleHolder: type == CompetitionType.championsLeague ? holders[type] : null,
          play: play,
          lineupFor: lineupFor,
        ),
    };
  }

  static const lastWeek = 47;

  final World world;
  final Coefficients coefficients;
  final Injuries injuries;
  late final List<String> performanceSpotCountries;
  late final Qualification qualification;
  late final Map<CompetitionType, EuropeanCompetition> competitions;
  int week = 1;

  EuropeanCompetition operator [](CompetitionType type) => competitions[type]!;

  bool get isFinished => competitions.values.every((c) => c.isFinished);

  List<EuropeanMatch> playWeek() {
    final played = [for (final c in competitions.values) ...c.playWeek(week)];
    if (week == UefaRules.qualifyingWeeks.last) {
      for (final competition in competitions.values) {
        competition.addLeaguePhaseEntrants(competition.qualifyingWinners);
        final lower = competition.type.lower;
        if (lower != null) competitions[lower]!.addLeaguePhaseEntrants(competition.qualifyingLosers);
      }
      for (final competition in competitions.values) {
        competition.drawLeaguePhase();
      }
    }
    week++;
    return played;
  }

  void playToEnd({bool advanceInjuries = true}) {
    while (week <= lastWeek) {
      playWeek();
      if (advanceInjuries) injuries.advanceWeek();
    }
  }

  Map<CompetitionType, String?> get winners => {for (final e in competitions.entries) e.key: e.value.winner};

  Map<CompetitionType, String?> close() {
    coefficients.closeSeason();
    return winners;
  }

  Map<String, int> get prizeMoney {
    final total = <String, int>{};
    for (final competition in competitions.values) {
      competition.prizeMoney.forEach((id, amount) => total[id] = (total[id] ?? 0) + amount);
    }
    return total;
  }
}
