import 'dart:convert';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('players tire after matches, recover over time and survive a save', () {
    final world = loadWorld();
    final career = Career(world: world, userClubId: 'fenerbahce', random: Random(5));
    expect(world.players.values.every((p) => p.condition == 100), isTrue);
    for (var i = 0; i < 6; i++) {
      final match = career.nextUserMatch()!;
      career.completeUserMatch(career.quickPlay(match));
    }
    career.nextUserMatch();
    final squad = world.squad('fenerbahce');
    final tired = squad.where((p) => p.condition < 95).toList();
    expect(tired, isNotEmpty);
    expect(squad.every((p) => p.condition >= 20), isTrue);
    final restored = Career.restore(jsonDecode(jsonEncode(career.toSave())) as Map<String, dynamic>, random: Random(1));
    for (final player in tired) {
      expect(restored.world.players[player.id]!.condition, closeTo(player.condition, 0.6));
    }
  });

  test('a tired player is rated lower in the match', () {
    final world = loadWorld();
    final player = world.squad('galatasaray').first;
    final fresh = world.weights.matchRating(player, player.primaryPosition);
    player.condition = 40;
    expect(world.weights.matchRating(player, player.primaryPosition), lessThan(fresh * 0.95));
  });
  test('a tired side scores less than a fresh one in simulated matches', () {
    final world = loadWorld();
    final picker = LineupPicker(world.weights);
    final home = picker.pickBest(world.squad('galatasaray'));
    final away = picker.pickBest(world.squad('kasimpasa'));
    double goalDifference() {
      final random = Random(7);
      var total = 0;
      for (var i = 0; i < 400; i++) {
        final result = MatchSimulation(
          homeClubId: 'galatasaray',
          awayClubId: 'kasimpasa',
          homeLineup: home,
          awayLineup: away,
          weights: world.weights,
          random: random,
        )..playToEnd();
        total += result.result().homeGoals - result.result().awayGoals;
      }
      return total / 400;
    }

    final fresh = goalDifference();
    for (final player in home.players) {
      player.condition = 35;
    }
    expect(goalDifference(), lessThan(fresh - 0.3));
  });
}
