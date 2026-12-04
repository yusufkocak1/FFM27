import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

MatchResult result(String home, int hg, String away, int ag) => MatchResult(
      homeClubId: home,
      awayClubId: away,
      homeGoals: hg,
      awayGoals: ag,
      goals: const [],
      redCards: const [],
      yellowCards: const [],
      injuries: const [],
      appearances: const {},
    );

void main() {
  test('counts points and goals', () {
    final table = LeagueTable(['a', 'b', 'c'])
      ..record(result('a', 2, 'b', 0))
      ..record(result('b', 1, 'c', 1))
      ..record(result('c', 0, 'a', 3));
    final a = table.row('a');
    expect([a.played, a.won, a.points, a.goalsFor, a.goalsAgainst], [2, 2, 6, 5, 0]);
    expect(table.standings.map((r) => r.clubId), ['a', 'b', 'c']);
  });

  test('head to head breaks ties before goal difference', () {
    final table = LeagueTable(['a', 'b', 'c'])
      ..record(result('a', 1, 'b', 0))
      ..record(result('b', 5, 'c', 0))
      ..record(result('c', 1, 'a', 0));
    expect(table.row('a').points, table.row('b').points);
    expect(table.row('b').goalDifference, greaterThan(table.row('a').goalDifference));
    expect(table.positionOf('a'), lessThan(table.positionOf('b')));
  });
}
