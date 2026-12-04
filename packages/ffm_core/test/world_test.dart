import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final world = loadWorld();

  test('loads playable and simulated leagues', () {
    expect(world.leagues['tr1']!.clubIds, hasLength(18));
    expect(world.leagues['tr2']!.clubIds, hasLength(20));
    expect(world.leagues['tr1']!.playable, isTrue);
    expect(world.leagues['en1']!.playable, isFalse);
    expect(world.leagues['other']!.pool, isTrue);
  });

  test('every club can field a team', () {
    for (final club in world.clubs.values) {
      final squad = world.squad(club.id);
      expect(squad.length, greaterThanOrEqualTo(18), reason: club.name);
      expect(squad.where((p) => p.isGoalkeeper).length, greaterThanOrEqualTo(2), reason: club.name);
    }
  });

  test('goalkeepers and outfield players carry their own attribute sets', () {
    final keeper = world.players.values.firstWhere((p) => p.isGoalkeeper);
    final outfield = world.players.values.firstWhere((p) => !p.isGoalkeeper);
    expect(keeper.attributes.keys, containsAll(['reflexes', 'handling', 'oneOnOne']));
    expect(outfield.attributes.keys, containsAll(['finishing', 'passing', 'tackling']));
  });

  test('position rating penalises unfamiliar positions', () {
    final striker = world.players.values.firstWhere((p) => p.positions.length == 1 && p.primaryPosition == Position.st);
    final raw = world.weights.raw(striker, Position.cm);
    expect(world.weights.rating(striker, Position.cm), closeTo(raw * PositionWeights.unfamiliarPenalty, 1e-9));
    expect(world.weights.rating(striker, Position.gk), lessThan(2));
  });

  test('moving a player updates both squads', () {
    final player = world.squad('bursaspor').first;
    world.movePlayer(player, 'bandirmaspor');
    expect(world.squad('bandirmaspor'), contains(player));
    expect(world.squad('bursaspor'), isNot(contains(player)));
    world.movePlayer(player, 'bursaspor');
  });
}
