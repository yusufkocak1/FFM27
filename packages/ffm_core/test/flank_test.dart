import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('every formation has a flank for each slot and wide slots are paired', () {
    for (final formation in Formation.all) {
      expect(formation.flanks, hasLength(formation.slots.length), reason: formation.name);
      final left = formation.flanks.where((f) => f == Flank.left).length;
      final right = formation.flanks.where((f) => f == Flank.right).length;
      expect(left, right, reason: formation.name);
    }
  });

  test('a player on the wrong flank is rated lower than on his own', () {
    final world = loadWorld();
    final leftBack = world.players.values.firstWhere((p) => p.primaryPosition == Position.fb && p.flanks.length == 1);
    final own = leftBack.flanks.first;
    final other = own == Flank.left ? Flank.right : Flank.left;
    final weights = world.weights;
    final good = weights.rating(leftBack, Position.fb, own);
    final bad = weights.rating(leftBack, Position.fb, other);
    expect(bad, closeTo(good * PositionWeights.wrongFlankPenalty, 1e-9));
    expect(weights.rating(leftBack, Position.fb), closeTo(good, 1e-9));
  });

  test('flank data is present for most full backs and wingers', () {
    final world = loadWorld();
    final wide = world.players.values.where((p) => p.primaryPosition == Position.fb || p.primaryPosition == Position.w);
    expect(wide.where((p) => p.flanks.isNotEmpty).length / wide.length, greaterThan(0.95));
    expect(wide.where((p) => p.flanks.length == 1).length, greaterThan(1000));
  });

  test('picker puts left and right backs on their own side', () {
    final world = loadWorld();
    final lineup = LineupPicker(world.weights).pickBest(world.squad('fenerbahce'));
    for (final slot in lineup.starters.where((s) => s.flank != null)) {
      final flanks = slot.player.flanks;
      if (flanks.length == 1) expect(flanks.first, slot.flank, reason: slot.player.name);
    }
  });
}
