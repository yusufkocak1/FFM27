import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  const nations = [
    'ENG',
    'ENG',
    'ENG',
    'ENG',
    'ENG',
    'ESP',
    'ESP',
    'ESP',
    'ESP',
    'ITA',
    'ITA',
    'ITA',
    'ITA',
    'GER',
    'GER',
    'GER',
    'GER',
    'FRA',
    'FRA',
    'FRA',
    'NED',
    'NED',
    'POR',
    'POR',
    'BEL',
    'TUR',
    'CZE',
    'GRE',
    'SCO',
    'AUT',
    'SUI',
    'POL',
    'NOR',
    'CRO',
    'UKR',
    'CYP',
  ];

  for (final type in CompetitionType.values) {
    test('${type.id} league phase draw keeps UEFA restrictions', () {
      for (var seed = 0; seed < 20; seed++) {
        final random = Random(seed);
        final clubs = [for (var i = 0; i < 36; i++) 'c$i'];
        final country = {for (var i = 0; i < 36; i++) clubs[i]: nations[i]};
        final pots = [
          for (var p = 0; p < type.pots; p++) [for (var i = p; i < 36; i += type.pots) clubs[i]]..shuffle(random)
        ];
        final matches = LeaguePhaseDraw(pots, (c) => country[c]!, random).draw();
        expect(matches, hasLength(36 * type.leaguePhaseMatchdays ~/ 2));
        for (final club in clubs) {
          final own = matches.where((m) => m.involves(club)).toList()..sort((a, b) => a.matchday.compareTo(b.matchday));
          expect(own, hasLength(type.leaguePhaseMatchdays));
          expect(own.map((m) => m.matchday).toSet(), hasLength(type.leaguePhaseMatchdays));
          expect(own.where((m) => m.homeClubId == club), hasLength(type.leaguePhaseMatchdays ~/ 2));
          final opponents = own.map((m) => m.opponentOf(club)).toList();
          expect(opponents.toSet(), hasLength(opponents.length));
          for (final pot in pots) {
            expect(opponents.where(pot.contains), hasLength(type.opponentsPerPot));
          }
          final countries = opponents.map((o) => country[o]!).toList();
          expect(countries, isNot(contains(country[club])));
          for (final c in countries.toSet()) {
            expect(countries.where((x) => x == c).length, lessThanOrEqualTo(2));
          }
          final venues = own.map((m) => m.homeClubId == club).toList();
          for (var i = 2; i < venues.length; i++) {
            expect(venues[i] == venues[i - 1] && venues[i] == venues[i - 2], isFalse, reason: '$club three in a row');
          }
        }
      }
    });
  }

  test('club coefficient seeds refer to existing clubs', () {
    final world = loadWorld();
    expect(UefaRules.clubSeeds.keys.where((id) => !world.clubs.containsKey(id)), isEmpty);
  });

  test('league phase table applies UEFA tie-breakers', () {
    final table = LeaguePhaseTable(['a', 'b', 'c'], (id) => id == 'c' ? 50 : 10);
    MatchResult result(String h, String a, int hg, int ag) => MatchResult(
          homeClubId: h,
          awayClubId: a,
          homeGoals: hg,
          awayGoals: ag,
          goals: const [],
          redCards: const [],
          yellowCards: const [],
          injuries: const [],
          appearances: const {},
        );
    table.record(result('a', 'b', 2, 0), homeDisciplinary: 0, awayDisciplinary: 0);
    table.record(result('c', 'a', 2, 0), homeDisciplinary: 0, awayDisciplinary: 0);
    table.record(result('b', 'c', 0, 0), homeDisciplinary: 0, awayDisciplinary: 0);
    expect(table.standings.map((r) => r.clubId), ['c', 'a', 'b']);
    final away = LeaguePhaseTable(['x', 'y'], (_) => 0);
    away.record(result('x', 'y', 1, 1), homeDisciplinary: 0, awayDisciplinary: 0);
    expect(away.standings.first.clubId, 'y');
  });

  test('two-legged tie uses aggregate, then penalties', () {
    MatchResult result(String h, String a, int hg, int ag, {int? hp, int? ap}) => MatchResult(
          homeClubId: h,
          awayClubId: a,
          homeGoals: hg,
          awayGoals: ag,
          homePenalties: hp,
          awayPenalties: ap,
          goals: const [],
          redCards: const [],
          yellowCards: const [],
          injuries: const [],
          appearances: const {},
        );
    final tie = Tie(firstLegHome: 'a', firstLegAway: 'b')..firstLeg = result('a', 'b', 2, 1);
    expect(tie.secondLegContext().homeCarry, 1);
    expect(tie.secondLegContext().awayCarry, 2);
    tie.secondLeg = result('b', 'a', 2, 0);
    expect(tie.winner, 'b');
    final shootout = Tie(firstLegHome: 'a', firstLegAway: 'b')
      ..firstLeg = result('a', 'b', 1, 0)
      ..secondLeg = result('b', 'a', 1, 0, hp: 3, ap: 4);
    expect(shootout.winner, 'a');
  });

  test('knockout matches go to extra time and penalties when level', () {
    final world = loadWorld();
    final picker = LineupPicker(world.weights);
    final home = picker.pickBest(world.squad(world.clubsOf('tr1').first.id));
    final away = picker.pickBest(world.squad(world.clubsOf('tr1').last.id));
    var shootouts = 0;
    for (var i = 0; i < 60; i++) {
      final request = MatchRequest(
          homeClubId: 'h',
          awayClubId: 'a',
          homeLineup: home,
          awayLineup: away,
          knockout: const KnockoutContext(),
          neutralVenue: true);
      for (final r in [quickMatch(request, world.weights, Random(i)), fullMatch(request, world.weights, Random(i))]) {
        if (r.homeGoals == r.awayGoals) {
          expect(r.extraTime, isTrue);
          expect(r.wentToPenalties, isTrue);
          expect(r.homePenalties, isNot(r.awayPenalties));
          shootouts++;
        }
      }
    }
    expect(shootouts, greaterThan(0));
  });

  test('a full European season follows the 2024 format', () {
    final world = loadWorld();
    final random = Random(7);
    final coefficients = Coefficients.initial(world);
    var holders = <CompetitionType, String?>{};
    for (var year = 0; year < 2; year++) {
      final season = EuropeanSeason(
        world: world,
        coefficients: coefficients,
        domesticRankings: DomesticRankings.estimate(world, random),
        random: random,
        holders: holders,
      );
      final all = [
        for (final c in CompetitionType.values) ...[
          ...season.qualification.direct[c]!,
          ...season.qualification.qualifying[c]!
        ]
      ];
      expect(all.toSet(), hasLength(all.length));
      for (final holder in holders.entries) {
        expect(season.qualification.allClubs, contains(holder.value));
      }
      if (holders[CompetitionType.championsLeague] != null) {
        expect(season.qualification.direct[CompetitionType.championsLeague],
            contains(holders[CompetitionType.championsLeague]));
      }
      season.playToEnd();
      for (final competition in season.competitions.values) {
        expect(competition.leaguePhaseEntrants, hasLength(36));
        expect(competition.table!.standings.every((r) => r.played == competition.type.leaguePhaseMatchdays), isTrue);
        expect(competition.knockoutTies[Stage.knockoutPlayoff], hasLength(8));
        expect(competition.knockoutTies[Stage.roundOf16], hasLength(8));
        expect(competition.knockoutTies[Stage.quarterFinal], hasLength(4));
        expect(competition.knockoutTies[Stage.semiFinal], hasLength(2));
        expect(competition.winner, isNotNull);
        final ranking = competition.table!.standings.map((r) => r.clubId).toList();
        final r16 = competition.knockoutTies[Stage.roundOf16]!;
        final topEight = ranking.take(8).toSet();
        expect({for (final t in r16) t.firstLegAway}, topEight);
        int half(String club) => r16.indexWhere((t) => t.firstLegAway == club) ~/ 4;
        for (var i = 0; i < 8; i += 2) {
          expect(half(ranking[i]), isNot(half(ranking[i + 1])));
        }
      }
      holders = season.close();
    }
  });
}
