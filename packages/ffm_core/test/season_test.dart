import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final world = loadWorld();

  test('a full Süper Lig season produces realistic numbers', () {
    var matches = 0, goals = 0, homeWins = 0, draws = 0, topGoals = 0;
    final positions = <String, List<int>>{};
    for (var seed = 0; seed < 4; seed++) {
      final season =
          LeagueSeason(world: world, league: world.leagues['tr1']!, availability: Availability(), random: Random(seed))
            ..playToEnd();
      expect(season.results, hasLength(18 * 17));
      for (final row in season.table.standings) {
        expect(row.played, 34);
      }
      for (final r in season.results) {
        matches++;
        goals += r.homeGoals + r.awayGoals;
        if (r.homeGoals > r.awayGoals) homeWins++;
        if (r.homeGoals == r.awayGoals) draws++;
      }
      for (final club in world.leagues['tr1']!.clubIds) {
        positions.putIfAbsent(club, () => []).add(season.table.positionOf(club));
      }
      topGoals += season.topScorers().first.value.goals;
    }
    expect(topGoals / 4, inInclusiveRange(18, 38));
    expect(goals / matches, inInclusiveRange(2.3, 3.2));
    expect(homeWins / matches, inInclusiveRange(0.36, 0.52));
    expect(draws / matches, inInclusiveRange(0.18, 0.32));
    double average(String club) => positions[club]!.reduce((a, b) => a + b) / positions[club]!.length;
    expect(average('fenerbahce'), lessThan(average('erzurumspor')));
    expect(average('galatasaray'), lessThan(average('eyupspor')));
  });

  test('suspended and injured players miss matches', () {
    final squad = world.squad('goztepe');
    final availability = Availability();
    final sentOff = squad[3], injured = squad[4];
    availability.applyMatch(MatchResult(
      homeClubId: 'goztepe',
      awayClubId: 'samsunspor',
      homeGoals: 0,
      awayGoals: 0,
      goals: const [],
      redCards: [sentOff],
      yellowCards: const [],
      injuries: [Injury(injured, 2)],
      appearances: {sentOff, injured},
    ));
    expect(availability.isAvailable(sentOff), isFalse);
    expect(availability.isAvailable(injured), isFalse);
    availability.serveBans(squad);
    availability.advanceWeek();
    expect(availability.isAvailable(sentOff), isTrue);
    expect(availability.isAvailable(injured), isFalse);
    availability.advanceWeek();
    expect(availability.isAvailable(injured), isTrue);
  });

  test('fourth yellow card brings a one match ban', () {
    final player = world.squad('rizespor').first;
    final availability = Availability();
    for (var i = 0; i < Availability.yellowCardsForBan; i++) {
      expect(availability.isAvailable(player), isTrue);
      availability.applyMatch(MatchResult(
        homeClubId: 'rizespor',
        awayClubId: 'goztepe',
        homeGoals: 0,
        awayGoals: 0,
        goals: const [],
        redCards: const [],
        yellowCards: [player],
        injuries: const [],
        appearances: {player},
      ));
    }
    expect(availability.bannedMatches(player), 1);
  });
}
