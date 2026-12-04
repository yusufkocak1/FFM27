import 'dart:math';

import '../match/match_result.dart';
import '../match/match_simulation.dart';
import '../match/quick_match.dart';
import '../model/ratings.dart';
import '../model/club.dart';
import '../model/league.dart';
import '../model/player.dart';
import '../model/world.dart';
import '../team/lineup.dart';
import 'availability.dart';
import 'fixtures.dart';
import 'league_table.dart';

class PlayerSeasonStats {
  int appearances = 0;
  int goals = 0;
  int assists = 0;
  int yellowCards = 0;
  int redCards = 0;
}

typedef MatchPlayer = MatchResult Function(MatchRequest request);
typedef LineupProvider = Lineup? Function(Club club);

MatchResult quickMatch(MatchRequest request, PositionWeights weights, Random random) => QuickMatch.simulate(
      homeClubId: request.homeClubId,
      awayClubId: request.awayClubId,
      homeLineup: request.homeLineup,
      awayLineup: request.awayLineup,
      weights: weights,
      random: random,
      neutralVenue: request.neutralVenue,
      knockout: request.knockout,
    );

MatchResult fullMatch(MatchRequest request, PositionWeights weights, Random random) => (MatchSimulation(
      homeClubId: request.homeClubId,
      awayClubId: request.awayClubId,
      homeLineup: request.homeLineup,
      awayLineup: request.awayLineup,
      weights: weights,
      random: random,
      neutralVenue: request.neutralVenue,
      knockout: request.knockout,
    )..playToEnd())
        .result();

class LeagueSeason {
  LeagueSeason({required this.world, required this.league, required this.availability, required Random random})
      : _random = random,
        _lineups = LineupCache(LineupPicker(world.weights)),
        fixtures = FixtureGenerator.doubleRoundRobin(league.clubIds, random),
        table = LeagueTable(league.clubIds);

  LeagueSeason.restore({
    required this.world,
    required this.league,
    required this.availability,
    required Random random,
    required List<String> clubIds,
    required this.fixtures,
    required List<MatchResult> results,
    required int nextRound,
    required Map<Player, PlayerSeasonStats> stats,
  })  : _random = random,
        _lineups = LineupCache(LineupPicker(world.weights)),
        table = LeagueTable(clubIds),
        _nextRound = nextRound {
    for (final result in results) {
      table.record(result);
      this.results.add(result);
    }
    playerStats.addAll(stats);
  }

  final World world;
  final League league;
  final Availability availability;
  final Random _random;
  final LineupCache _lineups;
  final List<Fixture> fixtures;
  final LeagueTable table;
  final List<MatchResult> results = [];
  final Map<Player, PlayerSeasonStats> playerStats = {};
  int _nextRound = 1;

  int get rounds => fixtures.isEmpty ? 0 : fixtures.map((f) => f.round).reduce(max);

  int get nextRound => _nextRound;

  bool get isFinished => _nextRound > rounds;

  List<Fixture> fixturesOf(int round) => [
        for (final f in fixtures)
          if (f.round == round) f
      ];

  Lineup aiLineup(Club club) => _lineups.lineupFor(club.id, world.squad(club.id), availability.isAvailable);

  List<MatchResult> playRound({MatchPlayer? play, LineupProvider? lineupFor}) {
    if (isFinished) throw StateError('Season finished');
    final played = <MatchResult>[];
    for (final fixture in fixturesOf(_nextRound)) {
      final homeClub = world.clubs[fixture.homeClubId]!;
      final awayClub = world.clubs[fixture.awayClubId]!;
      final home = lineupFor?.call(homeClub) ?? aiLineup(homeClub);
      final away = lineupFor?.call(awayClub) ?? aiLineup(awayClub);
      final request = MatchRequest(
          homeClubId: homeClub.id, awayClubId: awayClub.id, homeLineup: home, awayLineup: away, competition: league.id);
      final result = play?.call(request) ?? quickMatch(request, world.weights, _random);
      availability.serveBans(world.squad(homeClub.id));
      availability.serveBans(world.squad(awayClub.id));
      availability.applyMatch(result);
      table.record(result);
      _recordStats(result);
      results.add(result);
      played.add(result);
    }
    _nextRound++;
    return played;
  }

  void playToEnd() {
    while (!isFinished) {
      playRound();
      availability.advanceWeek();
    }
  }

  void _recordStats(MatchResult result) {
    PlayerSeasonStats stats(Player p) => playerStats.putIfAbsent(p, PlayerSeasonStats.new);
    for (final player in result.appearances) {
      stats(player).appearances++;
    }
    for (final goal in result.goals) {
      stats(goal.player!).goals++;
      if (goal.otherPlayer != null) stats(goal.otherPlayer!).assists++;
    }
    for (final player in result.yellowCards) {
      stats(player).yellowCards++;
    }
    for (final player in result.redCards) {
      stats(player).redCards++;
    }
  }

  List<MapEntry<Player, PlayerSeasonStats>> topScorers({int limit = 10}) {
    final entries = playerStats.entries.where((e) => e.value.goals > 0).toList()
      ..sort((a, b) {
        final c = b.value.goals.compareTo(a.value.goals);
        return c != 0 ? c : b.value.assists.compareTo(a.value.assists);
      });
    return entries.take(limit).toList();
  }
}
