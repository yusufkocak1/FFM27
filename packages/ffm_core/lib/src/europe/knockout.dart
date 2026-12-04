import '../match/match_result.dart';

class Tie {
  Tie({required this.firstLegHome, required this.firstLegAway, this.singleMatch = false, this.label = ''});

  final String firstLegHome;
  final String firstLegAway;
  final bool singleMatch;
  final String label;
  MatchResult? firstLeg;
  MatchResult? secondLeg;

  bool get isDecided => singleMatch ? firstLeg != null : secondLeg != null;

  int get legs => singleMatch ? 1 : 2;

  int goalsFor(String clubId) {
    var goals = 0;
    for (final leg in [firstLeg, secondLeg]) {
      if (leg == null) continue;
      if (leg.homeClubId == clubId) goals += leg.homeGoals;
      if (leg.awayClubId == clubId) goals += leg.awayGoals;
    }
    return goals;
  }

  KnockoutContext secondLegContext() {
    final first = firstLeg!;
    return KnockoutContext(homeCarry: first.awayGoals, awayCarry: first.homeGoals);
  }

  String? get winner {
    if (!isDecided) return null;
    final last = singleMatch ? firstLeg! : secondLeg!;
    if (last.wentToPenalties) return last.penaltyWinnerClubId;
    final a = goalsFor(firstLegHome), b = goalsFor(firstLegAway);
    if (a == b) throw StateError('Tie $label level without a shoot-out');
    return a > b ? firstLegHome : firstLegAway;
  }

  String? get loser => winner == null ? null : (winner == firstLegHome ? firstLegAway : firstLegHome);

  @override
  String toString() {
    final first = firstLeg, second = secondLeg;
    if (first == null) return '$firstLegHome - $firstLegAway';
    if (singleMatch) return '$first';
    return second == null
        ? '$first'
        : '$firstLegHome ${goalsFor(firstLegHome)}-${goalsFor(firstLegAway)} $firstLegAway (toplam)';
  }
}
