import 'dart:convert';

import 'club.dart';
import 'league.dart';
import 'player.dart';
import 'ratings.dart';

class World {
  World({
    required this.season,
    required this.seasonStart,
    required this.weights,
    required this.leagues,
    required this.clubs,
    required this.players,
  }) {
    _reindex();
  }

  factory World.fromJson(Map<String, dynamic> json) => World(
        season: json['season'] as String,
        seasonStart: DateTime.parse(json['seasonStart'] as String),
        weights: PositionWeights.fromJson(json['positionWeights'] as Map<String, dynamic>),
        leagues: {
          for (final l in json['leagues'] as List) (l['id'] as String): League.fromJson(l as Map<String, dynamic>)
        },
        clubs: {for (final c in json['clubs'] as List) (c['id'] as String): Club.fromJson(c as Map<String, dynamic>)},
        players: {
          for (final p in json['players'] as List) (p['id'] as String): Player.fromJson(p as Map<String, dynamic>)
        },
      );

  Map<String, dynamic> toJson() => {
        'season': season,
        'seasonStart': seasonStart.toIso8601String().substring(0, 10),
        'positionWeights': weights.toJson(),
        'leagues': [for (final l in leagues.values) l.toJson()],
        'clubs': [for (final c in clubs.values) c.toJson()],
        'players': [for (final p in players.values) p.toJson()],
      };

  factory World.parse(String source) => World.fromJson(jsonDecode(source) as Map<String, dynamic>);

  static const freeAgentsId = 'free';

  String season;
  DateTime seasonStart;
  final PositionWeights weights;
  final Map<String, League> leagues;
  final Map<String, Club> clubs;
  final Map<String, Player> players;
  final Map<String, List<Player>> _squads = {};

  void _reindex() {
    _squads.clear();
    for (final player in players.values) {
      _squads.putIfAbsent(player.clubId, () => []).add(player);
    }
  }

  List<Player> squad(String clubId) => List.unmodifiable(_squads[clubId] ?? const []);

  List<Club> clubsOf(String leagueId) => [for (final id in leagues[leagueId]!.clubIds) clubs[id]!];

  List<Player> get freeAgents => squad(freeAgentsId);

  void addPlayer(Player player) {
    players[player.id] = player;
    _squads.putIfAbsent(player.clubId, () => []).add(player);
  }

  void removePlayer(Player player) {
    players.remove(player.id);
    _squads[player.clubId]?.remove(player);
  }

  void advanceSeason() {
    seasonStart = DateTime(seasonStart.year + 1, seasonStart.month, seasonStart.day);
    final start = seasonStart.year;
    season = '$start-${((start + 1) % 100).toString().padLeft(2, '0')}';
  }

  void movePlayer(Player player, String toClubId) {
    _squads[player.clubId]?.remove(player);
    player.clubId = toClubId;
    _squads.putIfAbsent(toClubId, () => []).add(player);
  }
}
