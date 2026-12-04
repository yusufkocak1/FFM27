import '../match/match_result.dart';

class TableRow {
  TableRow(this.clubId);

  final String clubId;
  int played = 0;
  int won = 0;
  int drawn = 0;
  int lost = 0;
  int goalsFor = 0;
  int goalsAgainst = 0;

  int get points => won * 3 + drawn;

  int get goalDifference => goalsFor - goalsAgainst;

  void _record(int scored, int conceded) {
    played++;
    goalsFor += scored;
    goalsAgainst += conceded;
    if (scored > conceded) {
      won++;
    } else if (scored == conceded) {
      drawn++;
    } else {
      lost++;
    }
  }
}

class LeagueTable {
  LeagueTable(Iterable<String> clubIds) : _rows = {for (final id in clubIds) id: TableRow(id)};

  final Map<String, TableRow> _rows;
  final List<MatchResult> _results = [];

  void record(MatchResult result) {
    _rows[result.homeClubId]!._record(result.homeGoals, result.awayGoals);
    _rows[result.awayClubId]!._record(result.awayGoals, result.homeGoals);
    _results.add(result);
  }

  TableRow row(String clubId) => _rows[clubId]!;

  List<TableRow> get standings {
    final rows = _rows.values.toList()..sort(_compare);
    return rows;
  }

  int positionOf(String clubId) => standings.indexWhere((r) => r.clubId == clubId) + 1;

  int _compare(TableRow a, TableRow b) {
    var c = b.points.compareTo(a.points);
    if (c != 0) return c;
    c = _headToHead(b.clubId, a.clubId).compareTo(_headToHead(a.clubId, b.clubId));
    if (c != 0) return c;
    c = b.goalDifference.compareTo(a.goalDifference);
    if (c != 0) return c;
    c = b.goalsFor.compareTo(a.goalsFor);
    if (c != 0) return c;
    return a.clubId.compareTo(b.clubId);
  }

  int _headToHead(String clubId, String opponentId) {
    var points = 0;
    for (final r in _results) {
      if (r.homeClubId == clubId && r.awayClubId == opponentId) {
        points += r.homeGoals > r.awayGoals ? 3 : (r.homeGoals == r.awayGoals ? 1 : 0);
      } else if (r.awayClubId == clubId && r.homeClubId == opponentId) {
        points += r.awayGoals > r.homeGoals ? 3 : (r.homeGoals == r.awayGoals ? 1 : 0);
      }
    }
    return points;
  }
}
