import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final world = loadWorld();
  final picker = LineupPicker(world.weights);
  final home = picker.pickBest(world.squad('galatasaray'));
  final away = picker.pickBest(world.squad('fenerbahce'));

  MatchSimulation simulation(int seed, {bool homeAi = true}) => MatchSimulation(
        homeClubId: 'galatasaray',
        awayClubId: 'fenerbahce',
        homeLineup: home,
        awayLineup: away,
        weights: world.weights,
        random: Random(seed),
        homeAiControlled: homeAi,
      );

  test('is deterministic for a seed', () {
    final a = simulation(7)..playToEnd();
    final b = simulation(7)..playToEnd();
    expect(a.events.map((e) => '${e.clock}${e.type}${e.player?.id}'),
        b.events.map((e) => '${e.clock}${e.type}${e.player?.id}'));
  });

  test('score matches goal events and the match ends after 90 minutes', () {
    for (var seed = 0; seed < 50; seed++) {
      final sim = simulation(seed)..playToEnd();
      final result = sim.result();
      expect(result.goals.where((g) => g.side == Side.home), hasLength(result.homeGoals));
      expect(result.goals.where((g) => g.side == Side.away), hasLength(result.awayGoals));
      expect(sim.events.first.type, MatchEventType.kickOff);
      expect(sim.events.last.type, MatchEventType.fullTime);
      expect(sim.events.last.minute, 90);
      for (final side in [sim.home, sim.away]) {
        expect(side.substitutionsUsed, lessThanOrEqualTo(MatchSideState.maxSubstitutions));
        expect(
            side.slots.length,
            11 -
                side.sentOff.length -
                side.injuries.where((i) => side.substitutedOff.contains(i.player) == false).length);
      }
    }
  });

  test('step stops at half time so the user can make changes', () {
    final sim = simulation(3, homeAi: false);
    while (!sim.step().any((e) => e.type == MatchEventType.halfTime)) {}
    final out = sim.home.slots.last.player;
    final incoming = sim.home.availableBench.firstWhere((p) => !p.isGoalkeeper);
    sim.substitute(Side.home, out, incoming);
    sim.setTactic(Side.home, Tactic.attacking);
    expect(sim.home.lineup.players, contains(incoming));
    expect(sim.home.lineup.players, isNot(contains(out)));
    expect(() => sim.substitute(Side.home, out, incoming), throwsStateError);
    sim.playToEnd();
    expect(sim.home.tactic, Tactic.attacking);
  });

  test('quick result and full engine agree on average goals', () {
    var engineGoals = 0, quickGoals = 0;
    for (var seed = 0; seed < 300; seed++) {
      final sim = simulation(seed)..playToEnd();
      engineGoals += sim.homeGoals + sim.awayGoals;
      final quick = QuickMatch.simulate(
        homeClubId: 'galatasaray',
        awayClubId: 'fenerbahce',
        homeLineup: home,
        awayLineup: away,
        weights: world.weights,
        random: Random(seed),
      );
      quickGoals += quick.homeGoals + quick.awayGoals;
    }
    expect(quickGoals / engineGoals, closeTo(1, 0.12));
  });

  test('a much stronger side usually wins', () {
    final strong = picker.pickBest(world.squad('real-madrid'));
    final weak = picker.pickBest(world.squad('bandirmaspor'));
    var wins = 0;
    for (var seed = 0; seed < 200; seed++) {
      final r = QuickMatch.simulate(
        homeClubId: 'bandirmaspor',
        awayClubId: 'real-madrid',
        homeLineup: weak,
        awayLineup: strong,
        weights: world.weights,
        random: Random(seed),
      );
      if (r.awayGoals > r.homeGoals) wins++;
    }
    expect(wins, greaterThan(150));
  });

  test('commentary describes every event in Turkish', () {
    final sim = simulation(11)..playToEnd();
    final commentary = Commentary(homeName: 'Galatasaray', awayName: 'Fenerbahçe', random: Random(0));
    final lines = sim.events.map(commentary.describe).toList();
    expect(lines.first, contains('maç başladı'));
    expect(lines.every((l) => l.isNotEmpty), isTrue);
  });
}
