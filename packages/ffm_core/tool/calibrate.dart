import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  final leagueId = args.isNotEmpty ? args.first : 'tr1';
  final seasons = args.length > 1 ? int.parse(args[1]) : 5;
  for (final mode in ['engine', 'quick']) {
    var matches = 0, goals = 0, homeWins = 0, draws = 0, yellows = 0, reds = 0, injuries = 0, shots = 0;
    final points = <String, List<int>>{};
    for (var s = 0; s < seasons; s++) {
      final random = Random(s);
      final season =
          LeagueSeason(world: world, league: world.leagues[leagueId]!, availability: Availability(), random: random);
      while (!season.isFinished) {
        season.playRound(
          play: mode == 'quick'
              ? null
              : (request) {
                  final sim = MatchSimulation(
                    homeClubId: request.homeClubId,
                    awayClubId: request.awayClubId,
                    homeLineup: request.homeLineup,
                    awayLineup: request.awayLineup,
                    weights: world.weights,
                    random: random,
                  )..playToEnd();
                  shots += sim.home.stats.shots + sim.away.stats.shots;
                  return sim.result();
                },
        );
        season.availability.advanceWeek();
      }
      for (final r in season.results) {
        matches++;
        goals += r.homeGoals + r.awayGoals;
        if (r.homeGoals > r.awayGoals) homeWins++;
        if (r.homeGoals == r.awayGoals) draws++;
        yellows += r.yellowCards.length;
        reds += r.redCards.length;
        injuries += r.injuries.length;
      }
      for (final row in season.table.standings) {
        points.putIfAbsent(row.clubId, () => []).add(row.points);
      }
    }
    String pct(int n) => '${(100 * n / matches).toStringAsFixed(1)}%';
    print('[$mode] $leagueId, $seasons seasons, $matches matches');
    print(
        '  goals/match ${(goals / matches).toStringAsFixed(2)}  home ${pct(homeWins)}  draw ${pct(draws)}  away ${pct(matches - homeWins - draws)}');
    print(
        '  yellow/match ${(yellows / matches).toStringAsFixed(2)}  red/match ${(reds / matches).toStringAsFixed(3)}  injuries/match ${(injuries / matches).toStringAsFixed(2)}${mode == 'engine' ? '  shots/match ${(shots / matches).toStringAsFixed(1)}' : ''}');
    final average = points.map((k, v) => MapEntry(k, v.reduce((a, b) => a + b) / v.length)).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    print(
        '  avg points: ${average.map((e) => '${world.clubs[e.key]!.name} ${e.value.toStringAsFixed(0)}').join(', ')}');
  }
}
