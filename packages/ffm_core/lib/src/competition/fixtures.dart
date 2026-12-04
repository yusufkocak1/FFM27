import 'dart:math';

class Fixture {
  const Fixture({required this.round, required this.homeClubId, required this.awayClubId});

  final int round;
  final String homeClubId;
  final String awayClubId;

  @override
  String toString() => 'R$round $homeClubId - $awayClubId';
}

class FixtureGenerator {
  static List<Fixture> doubleRoundRobin(List<String> clubIds, Random random) {
    final teams = List<String?>.of(clubIds)..shuffle(random);
    if (teams.length.isOdd) teams.add(null);
    final n = teams.length;
    final rounds = n - 1;
    final firstHalf = <Fixture>[];
    final rotating = teams.sublist(1);
    for (var round = 0; round < rounds; round++) {
      final current = [teams.first, ...rotating];
      for (var i = 0; i < n ~/ 2; i++) {
        final a = current[i], b = current[n - 1 - i];
        if (a == null || b == null) continue;
        final swap = round.isOdd;
        firstHalf.add(Fixture(round: round + 1, homeClubId: swap ? b : a, awayClubId: swap ? a : b));
      }
      rotating.insert(0, rotating.removeLast());
    }
    return [
      ...firstHalf,
      for (final f in firstHalf) Fixture(round: f.round + rounds, homeClubId: f.awayClubId, awayClubId: f.homeClubId),
    ];
  }
}
