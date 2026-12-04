import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

void main() {
  for (final size in [18, 20, 7]) {
    group('$size teams', () {
      final clubs = [for (var i = 0; i < size; i++) 'c$i'];
      final fixtures = FixtureGenerator.doubleRoundRobin(clubs, Random(1));
      final rounds = (size.isOdd ? size : size - 1) * 2;

      test('every pair meets twice with swapped venues', () {
        for (final a in clubs) {
          for (final b in clubs) {
            if (a == b) continue;
            expect(fixtures.where((f) => f.homeClubId == a && f.awayClubId == b), hasLength(1), reason: '$a v $b');
          }
        }
      });

      test('nobody plays twice in a round', () {
        for (var round = 1; round <= rounds; round++) {
          final teams = [
            for (final f in fixtures.where((f) => f.round == round)) ...[f.homeClubId, f.awayClubId]
          ];
          expect(teams.toSet(), hasLength(teams.length));
          expect(teams.length, size.isOdd ? size - 1 : size);
        }
      });

      test('no club plays more than two home or away games in a row',
          skip: size.isOdd ? 'byes break the alternation' : null, () {
        for (final club in clubs) {
          final venues = [
            for (var round = 1; round <= rounds; round++)
              ...fixtures
                  .where((f) => f.round == round && (f.homeClubId == club || f.awayClubId == club))
                  .map((f) => f.homeClubId == club),
          ];
          var streak = 1;
          for (var i = 1; i < venues.length; i++) {
            streak = venues[i] == venues[i - 1] ? streak + 1 : 1;
            expect(streak, lessThanOrEqualTo(2), reason: club);
          }
        }
      });
    });
  }
}
