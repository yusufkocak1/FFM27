import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final world = loadWorld();
  final picker = LineupPicker(world.weights);

  test('picks eleven different players with a goalkeeper in goal', () {
    final lineup = picker.pick(world.squad('galatasaray'), Formation.f433);
    expect(lineup.starters, hasLength(11));
    expect(lineup.players.toSet(), hasLength(11));
    final keeper = lineup.starters.firstWhere((s) => s.position == Position.gk).player;
    expect(keeper.isGoalkeeper, isTrue);
    expect(lineup.bench.where((p) => p.isGoalkeeper), hasLength(1));
    expect(lineup.bench.toSet().intersection(lineup.players.toSet()), isEmpty);
  });

  test('respects availability', () {
    final squad = world.squad('fenerbahce');
    final first = picker.pick(squad, Formation.f442);
    final missing = first.starters[5].player;
    final second = picker.pick(squad, Formation.f442, available: (p) => p != missing);
    expect(second.players, isNot(contains(missing)));
    expect(second.bench, isNot(contains(missing)));
  });

  test('formation changes line strengths', () {
    final squad = world.squad('trabzonspor');
    final defensive = TeamStrength.of(picker.pick(squad, Formation.f532).starters, world.weights);
    final attacking = TeamStrength.of(picker.pick(squad, Formation.f433).starters, world.weights);
    expect(defensive.defence, greaterThan(attacking.defence));
    expect(attacking.attack, greaterThan(defensive.attack));
  });

  test('stronger clubs have stronger teams', () {
    final big = TeamStrength.of(picker.pickBest(world.squad('real-madrid')).starters, world.weights);
    final small = TeamStrength.of(picker.pickBest(world.squad('bandirmaspor')).starters, world.weights);
    expect(big.overall, greaterThan(small.overall + 2));
  });
}
