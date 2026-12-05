import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('a career season stops at every user match and finishes every competition', () {
    final world = loadWorld();
    final career = Career(world: world, userClubId: 'galatasaray', random: Random(5));
    final europeanClub = career.europeanCompetitionOf('galatasaray');
    var lastWeek = 0;
    while (true) {
      final match = career.nextUserMatch();
      if (match == null) break;
      expect(match.request.homeClubId == 'galatasaray' || match.request.awayClubId == 'galatasaray', isTrue);
      expect(match.week, greaterThanOrEqualTo(lastWeek));
      lastWeek = match.week;
      expect(match.request.homeLineup.starters, hasLength(11));
      expect(match.request.awayLineup.starters, hasLength(11));
      career.completeUserMatch(career.quickPlay(match));
    }
    expect(career.isFinished, isTrue);
    for (final season in career.leagues.values) {
      expect(season.isFinished, isTrue, reason: season.league.id);
    }
    final leagueMatches = career.userMatches.where((m) => m.match.competitionId == 'tr1').toList();
    expect(leagueMatches, hasLength(34));
    expect(career.league.table.row('galatasaray').played, 34);
    for (final played in leagueMatches) {
      expect(career.league.results, contains(same(played.result)));
    }
    expect(career.europe.winners.values.every((w) => w != null), isTrue);
    if (europeanClub != null) {
      final european = career.userMatches.where((m) => m.match.stage != null).toList();
      expect(european, isNotEmpty);
      expect(career.europe.competitions.values.expand((c) => c.matches).map((m) => m.result),
          containsAll(european.map((m) => m.result)));
    }
  });

  test('a manual selection keeps chosen players and replaces unavailable ones', () {
    final world = loadWorld();
    final career = Career(world: world, userClubId: 'fenerbahce', random: Random(2));
    final squad = world.squad('fenerbahce');
    final auto = career.userLineup((_) => true);
    career.selection
      ..automatic = false
      ..formation = auto.formation
      ..starters = [for (final s in auto.starters) s.player];
    final injured = auto.starters[5].player;
    final lineup = career.userLineup((p) => p != injured);
    expect(lineup.players, isNot(contains(injured)));
    expect(lineup.starters, hasLength(11));
    expect(lineup.players.toSet(), hasLength(11));
    expect(lineup.bench.every(squad.contains), isTrue);
    for (var i = 0; i < 11; i++) {
      if (i != 5) expect(lineup.starters[i].player, auto.starters[i].player);
    }
  });
}
