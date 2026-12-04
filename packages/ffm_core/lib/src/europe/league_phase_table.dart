import '../match/match_result.dart';

class LeaguePhaseRow {
  LeaguePhaseRow(this.clubId);

  final String clubId;
  int played = 0;
  int won = 0;
  int drawn = 0;
  int lost = 0;
  int goalsFor = 0;
  int goalsAgainst = 0;
  int awayGoals = 0;
  int awayWins = 0;
  int disciplinaryPoints = 0;
  final List<String> opponents = [];

  int get points => won * 3 + drawn;

  int get goalDifference => goalsFor - goalsAgainst;
}

class LeaguePhaseTable {
  LeaguePhaseTable(Iterable<String> clubIds, this.clubCoefficient)
      : _rows = {for (final id in clubIds) id: LeaguePhaseRow(id)};

  final Map<String, LeaguePhaseRow> _rows;
  final double Function(String clubId) clubCoefficient;

  LeaguePhaseRow row(String clubId) => _rows[clubId]!;

  void record(MatchResult result, {required int homeDisciplinary, required int awayDisciplinary}) {
    final home = _rows[result.homeClubId]!, away = _rows[result.awayClubId]!;
    home
      ..played += 1
      ..goalsFor += result.homeGoals
      ..goalsAgainst += result.awayGoals
      ..disciplinaryPoints += homeDisciplinary
      ..opponents.add(away.clubId);
    away
      ..played += 1
      ..goalsFor += result.awayGoals
      ..goalsAgainst += result.homeGoals
      ..awayGoals += result.awayGoals
      ..disciplinaryPoints += awayDisciplinary
      ..opponents.add(home.clubId);
    if (result.homeGoals > result.awayGoals) {
      home.won++;
      away.lost++;
    } else if (result.homeGoals < result.awayGoals) {
      away
        ..won += 1
        ..awayWins += 1;
      home.lost++;
    } else {
      home.drawn++;
      away.drawn++;
    }
  }

  List<LeaguePhaseRow> get standings {
    final opponentPoints = <String, int>{}, opponentDifference = <String, int>{}, opponentGoals = <String, int>{};
    for (final row in _rows.values) {
      opponentPoints[row.clubId] = row.opponents.fold(0, (s, id) => s + _rows[id]!.points);
      opponentDifference[row.clubId] = row.opponents.fold(0, (s, id) => s + _rows[id]!.goalDifference);
      opponentGoals[row.clubId] = row.opponents.fold(0, (s, id) => s + _rows[id]!.goalsFor);
    }
    int compare(LeaguePhaseRow a, LeaguePhaseRow b) {
      final keys = <int Function(LeaguePhaseRow)>[
        (r) => r.points,
        (r) => r.goalDifference,
        (r) => r.goalsFor,
        (r) => r.awayGoals,
        (r) => r.won,
        (r) => r.awayWins,
        (r) => opponentPoints[r.clubId]!,
        (r) => opponentDifference[r.clubId]!,
        (r) => opponentGoals[r.clubId]!,
        (r) => -r.disciplinaryPoints,
      ];
      for (final key in keys) {
        final c = key(b).compareTo(key(a));
        if (c != 0) return c;
      }
      final c = clubCoefficient(b.clubId).compareTo(clubCoefficient(a.clubId));
      return c != 0 ? c : a.clubId.compareTo(b.clubId);
    }

    return _rows.values.toList()..sort(compare);
  }

  int positionOf(String clubId) => standings.indexWhere((r) => r.clubId == clubId) + 1;
}
