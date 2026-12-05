import 'dart:convert';

import '../competition/fixtures.dart';
import '../competition/league_season.dart';
import '../match/match_event.dart';
import '../match/match_result.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/world.dart';
import '../team/formation.dart';
import '../team/lineup.dart';

Map<String, dynamic> jsonCopy(Map<String, dynamic> json) => jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

class PlayerRefs {
  PlayerRefs(this.world);

  final World world;
  final Map<String, Player> _ghosts = {};

  String encode(Player player) {
    if (!world.players.containsKey(player.id)) _ghosts[player.id] = player;
    return player.id;
  }

  Player decode(String id) => world.players[id] ?? _ghosts[id] ?? _placeholder(id);

  Player? find(String id) => world.players[id] ?? _ghosts[id];

  Player _placeholder(String id) => _ghosts[id] = Player(
        id: id,
        name: '?',
        birthDate: DateTime(2000),
        nationality: null,
        clubId: World.freeAgentsId,
        positions: const [Position.cm],
        foot: Foot.right,
        value: 0,
        wage: 0,
        contractUntil: DateTime(2000),
        attributes: const {},
      );

  Map<String, dynamic> ghostsToJson() => {for (final p in _ghosts.values) p.id: p.toJson()};

  void loadGhosts(Map<String, dynamic> json) {
    for (final e in json.entries) {
      _ghosts[e.key] = Player.fromJson(e.value as Map<String, dynamic>);
    }
  }
}

class SaveCodec {
  SaveCodec(this.refs);

  final PlayerRefs refs;

  List<String> _ids(Iterable<Player> players) => [for (final p in players) refs.encode(p)];

  List<Player> _players(Object? ids) => [for (final id in (ids as List? ?? const [])) refs.decode(id as String)];

  Map<String, dynamic> event(MatchEvent e) => {
        'm': e.minute,
        if (e.addedTime != 0) 'a': e.addedTime,
        't': e.type.index,
        if (e.side != null) 's': e.side!.index,
        if (e.player != null) 'p': refs.encode(e.player!),
        if (e.otherPlayer != null) 'o': refs.encode(e.otherPlayer!),
        if (e.shotKind != null) 'k': e.shotKind!.index,
        if (e.injuryWeeks != null) 'w': e.injuryWeeks,
        if (e.secondYellow) 'y': true,
      };

  MatchEvent eventFrom(Map<String, dynamic> j) => MatchEvent(
        minute: j['m'] as int,
        addedTime: j['a'] as int? ?? 0,
        type: MatchEventType.values[j['t'] as int],
        side: j['s'] == null ? null : Side.values[j['s'] as int],
        player: j['p'] == null ? null : refs.decode(j['p'] as String),
        otherPlayer: j['o'] == null ? null : refs.decode(j['o'] as String),
        shotKind: j['k'] == null ? null : ShotKind.values[j['k'] as int],
        injuryWeeks: j['w'] as int?,
        secondYellow: j['y'] as bool? ?? false,
      );

  Map<String, dynamic> _side(SideStats s) => {
        'g': s.goals,
        's': s.shots,
        'o': s.shotsOnTarget,
        'p': s.possessionMinutes,
        'y': s.yellowCards,
        'r': s.redCards,
      };

  SideStats _sideFrom(Map<String, dynamic> j) => SideStats()
    ..goals = j['g'] as int
    ..shots = j['s'] as int
    ..shotsOnTarget = j['o'] as int
    ..possessionMinutes = j['p'] as int
    ..yellowCards = j['y'] as int
    ..redCards = j['r'] as int;

  List<Object> compactResult(MatchResult r) => [r.homeClubId, r.awayClubId, r.homeGoals, r.awayGoals];

  MatchResult compactResultFrom(List<dynamic> j) => MatchResult(
        homeClubId: j[0] as String,
        awayClubId: j[1] as String,
        homeGoals: j[2] as int,
        awayGoals: j[3] as int,
        goals: const [],
        redCards: const [],
        yellowCards: const [],
        injuries: const [],
        appearances: const {},
      );

  Map<String, dynamic> result(MatchResult r) => {
        'h': r.homeClubId,
        'a': r.awayClubId,
        'hg': r.homeGoals,
        'ag': r.awayGoals,
        'goals': [for (final g in r.goals) event(g)],
        'red': _ids(r.redCards),
        'yellow': _ids(r.yellowCards),
        'inj': [
          for (final i in r.injuries) [refs.encode(i.player), i.weeks],
        ],
        if (r.home != null) 'hs': _side(r.home!),
        if (r.away != null) 'as': _side(r.away!),
        if (r.extraTime) 'et': true,
        if (r.homePenalties != null) 'hp': r.homePenalties,
        if (r.awayPenalties != null) 'ap': r.awayPenalties,
      };

  MatchResult resultFrom(Map<String, dynamic> j) => MatchResult(
        homeClubId: j['h'] as String,
        awayClubId: j['a'] as String,
        homeGoals: j['hg'] as int,
        awayGoals: j['ag'] as int,
        goals: [for (final g in j['goals'] as List) eventFrom(g as Map<String, dynamic>)],
        redCards: _players(j['red']),
        yellowCards: _players(j['yellow']),
        injuries: [
          for (final i in j['inj'] as List) Injury(refs.decode((i as List)[0] as String), i[1] as int),
        ],
        appearances: const {},
        home: j['hs'] == null ? null : _sideFrom(j['hs'] as Map<String, dynamic>),
        away: j['as'] == null ? null : _sideFrom(j['as'] as Map<String, dynamic>),
        extraTime: j['et'] as bool? ?? false,
        homePenalties: j['hp'] as int?,
        awayPenalties: j['ap'] as int?,
      );

  Map<String, dynamic> lineup(Lineup l) => {
        'f': l.formation.name,
        't': l.tactic.index,
        's': [
          for (final s in l.starters) [s.position.code, refs.encode(s.player), s.flank?.code],
        ],
        'b': _ids(l.bench),
      };

  Lineup lineupFrom(Map<String, dynamic> j) => Lineup(
        formation: Formation.byName(j['f'] as String),
        tactic: Tactic.values[j['t'] as int],
        starters: [
          for (final s in j['s'] as List)
            LineupSlot(
              Position.fromCode((s as List)[0] as String),
              refs.decode(s[1] as String),
              flank: s.length > 2 ? _flank(s[2] as String?) : null,
            ),
        ],
        bench: _players(j['b']),
      );

  Flank? _flank(String? code) => code == null ? null : Flank.values.firstWhere((f) => f.code == code);

  List<Object> fixture(Fixture f) => [f.round, f.homeClubId, f.awayClubId];

  Fixture fixtureFrom(List<dynamic> j) =>
      Fixture(round: j[0] as int, homeClubId: j[1] as String, awayClubId: j[2] as String);

  Map<String, List<int>> stats(Map<Player, PlayerSeasonStats> stats) => {
        for (final e in stats.entries)
          refs.encode(e.key): [
            e.value.appearances,
            e.value.goals,
            e.value.assists,
            e.value.yellowCards,
            e.value.redCards,
          ],
      };

  Map<Player, PlayerSeasonStats> statsFrom(Map<String, dynamic> j) => {
        for (final e in j.entries)
          refs.decode(e.key): PlayerSeasonStats()
            ..appearances = (e.value as List)[0] as int
            ..goals = e.value[1] as int
            ..assists = e.value[2] as int
            ..yellowCards = e.value[3] as int
            ..redCards = e.value[4] as int,
      };
}
