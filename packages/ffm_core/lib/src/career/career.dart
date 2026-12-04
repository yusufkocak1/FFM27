import 'dart:math';

import '../competition/availability.dart';
import '../competition/league_season.dart';
import '../europe/coefficients.dart';
import '../europe/european_competition.dart';
import '../europe/european_season.dart';
import '../europe/uefa_rules.dart';
import '../match/match_result.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/world.dart';
import '../team/formation.dart';
import '../team/lineup.dart';

class TeamSelection {
  TeamSelection({required this.formation, required this.starters, this.tactic = Tactic.balanced, this.automatic = true});

  Formation formation;
  Tactic tactic;
  List<Player> starters;
  bool automatic;
}

class UserMatch {
  UserMatch({
    required this.week,
    required this.competitionId,
    required this.competitionName,
    required this.request,
    required this.userIsHome,
    this.stage,
    this.round,
  });

  final int week;
  final String competitionId;
  final String competitionName;
  final MatchRequest request;
  final bool userIsHome;
  final Stage? stage;
  final int? round;

  String get opponentId => userIsHome ? request.awayClubId : request.homeClubId;

  String get label => stage == null ? '$competitionName, $round. hafta' : '$competitionName, ${stage!.displayName}';
}

class PlayedUserMatch {
  PlayedUserMatch(this.match, this.result);

  final UserMatch match;
  final MatchResult result;
}

class Career {
  Career({required this.world, required this.userClubId, required this.random}) {
    for (final league in world.leagues.values.where((l) => !l.pool)) {
      leagues[league.id] = LeagueSeason(world: world, league: league, availability: Availability(injuries: injuries), random: random);
    }
    for (final entry in leagues.entries) {
      final rounds = entry.value.rounds;
      leagueWeeks[entry.key] = [for (var r = 0; r < rounds; r++) firstLeagueWeek + r * (lastLeagueWeek - firstLeagueWeek + 1) ~/ rounds];
    }
    coefficients = Coefficients.initial(world);
    europe = EuropeanSeason(
      world: world,
      coefficients: coefficients,
      domesticRankings: DomesticRankings.estimate(world, random),
      random: random,
      injuries: injuries,
      play: _play,
      lineupFor: _lineupFor,
    );
    selection = _automaticSelection(world.squad(userClubId));
  }

  static const firstLeagueWeek = 5;
  static const lastLeagueWeek = 46;
  static const lastWeek = EuropeanSeason.lastWeek;

  final World world;
  final String userClubId;
  final Random random;
  final Injuries injuries = Injuries();
  final Map<String, LeagueSeason> leagues = {};
  final Map<String, List<int>> leagueWeeks = {};
  late final Coefficients coefficients;
  late final EuropeanSeason europe;
  late TeamSelection selection;
  final List<PlayedUserMatch> userMatches = [];

  int week = 1;
  bool _europeDone = false;
  UserMatch? _pending;
  MatchResult? _userResult;

  Club get club => world.clubs[userClubId]!;

  LeagueSeason get league => leagues[club.leagueId]!;

  bool get isFinished => week > lastWeek;

  UserMatch? get pending => _pending;

  bool isAvailableDomestic(Player player) => league.availability.isAvailable(player);

  UserMatch? nextUserMatch() {
    if (_pending != null) return _pending;
    while (!isFinished) {
      if (!_europeDone) {
        final match = _europeanUserMatch();
        if (match != null && _userResult == null) return _pending = match;
        europe.playWeek();
        _userResult = null;
        _europeDone = true;
      }
      final due = [
        for (final entry in leagues.entries)
          if (_roundDue(entry.key)) entry.key
      ];
      if (due.isEmpty) {
        injuries.advanceWeek();
        week++;
        _europeDone = false;
        continue;
      }
      if (due.contains(club.leagueId) && _userResult == null) {
        final match = _leagueUserMatch();
        if (match != null) return _pending = match;
      }
      for (final id in due) {
        leagues[id]!.playRound(play: _play, lineupFor: _lineupFor);
      }
      _userResult = null;
    }
    return null;
  }

  void completeUserMatch(MatchResult result) {
    final match = _pending;
    if (match == null) throw StateError('No pending match');
    _userResult = result;
    userMatches.add(PlayedUserMatch(match, result));
    _pending = null;
  }

  MatchResult quickPlay(UserMatch match) => quickMatch(match.request, world.weights, random);

  bool _roundDue(String leagueId) {
    final season = leagues[leagueId]!;
    return !season.isFinished && leagueWeeks[leagueId]![season.nextRound - 1] <= week;
  }

  UserMatch? _leagueUserMatch() {
    final season = league;
    for (final fixture in season.fixturesOf(season.nextRound)) {
      if (fixture.homeClubId != userClubId && fixture.awayClubId != userClubId) continue;
      final userIsHome = fixture.homeClubId == userClubId;
      final opponent = world.clubs[userIsHome ? fixture.awayClubId : fixture.homeClubId]!;
      final mine = userLineup(season.availability.isAvailable);
      final theirs = season.aiLineup(opponent);
      return UserMatch(
        week: week,
        competitionId: season.league.id,
        competitionName: season.league.name,
        round: season.nextRound,
        userIsHome: userIsHome,
        request: MatchRequest(
          homeClubId: fixture.homeClubId,
          awayClubId: fixture.awayClubId,
          homeLineup: userIsHome ? mine : theirs,
          awayLineup: userIsHome ? theirs : mine,
          competition: season.league.id,
        ),
      );
    }
    return null;
  }

  UserMatch? _europeanUserMatch() {
    for (final competition in europe.competitions.values) {
      for (final scheduled in competition.scheduledFor(europe.week)) {
        if (!scheduled.involves(userClubId)) continue;
        final userIsHome = scheduled.homeClubId == userClubId;
        final opponentId = userIsHome ? scheduled.awayClubId : scheduled.homeClubId;
        final mine = userLineup(competition.isAvailable);
        final theirs = LineupPicker(world.weights).pickBest(world.squad(opponentId), available: competition.isAvailable);
        return UserMatch(
          week: week,
          competitionId: competition.type.id,
          competitionName: competition.type.displayName,
          stage: scheduled.stage,
          userIsHome: userIsHome,
          request: MatchRequest(
            homeClubId: scheduled.homeClubId,
            awayClubId: scheduled.awayClubId,
            homeLineup: userIsHome ? mine : theirs,
            awayLineup: userIsHome ? theirs : mine,
            knockout: scheduled.knockout,
            neutralVenue: scheduled.neutralVenue,
            competition: competition.type.id,
          ),
        );
      }
    }
    return null;
  }

  MatchResult _play(MatchRequest request) {
    final result = _userResult;
    if (result != null && result.homeClubId == request.homeClubId && result.awayClubId == request.awayClubId) return result;
    return quickMatch(request, world.weights, random);
  }

  Lineup? _lineupFor(Club club) {
    if (club.id != userClubId) return null;
    final result = _userResult;
    if (result == null) return null;
    return userMatches.last.match.userIsHome ? userMatches.last.match.request.homeLineup : userMatches.last.match.request.awayLineup;
  }

  TeamSelection _automaticSelection(List<Player> squad, {bool Function(Player)? available}) {
    final best = LineupPicker(world.weights).pickBest(squad, available: available);
    return TeamSelection(formation: best.formation, starters: [for (final s in best.starters) s.player]);
  }

  Lineup userLineup(bool Function(Player) available) {
    final squad = world.squad(userClubId);
    final picker = LineupPicker(world.weights);
    if (selection.automatic) {
      final best = picker.pickBest(squad, available: available, tactic: selection.tactic);
      selection
        ..formation = best.formation
        ..starters = [for (final s in best.starters) s.player];
      return best;
    }
    final positions = selection.formation.slots;
    final seen = <Player>{};
    final kept = List<Player?>.generate(positions.length, (i) {
      final chosen = i < selection.starters.length ? selection.starters[i] : null;
      return chosen != null && available(chosen) && seen.add(chosen) ? chosen : null;
    });
    final used = <Player>{...kept.whereType<Player>()};
    final starters = <LineupSlot>[];
    for (final (i, position) in positions.indexed) {
      final player = kept[i] ?? _bestFor(position, squad.where((p) => available(p) && !used.contains(p)));
      if (player == null) continue;
      used.add(player);
      starters.add(LineupSlot(position, player));
    }
    final rest = squad.where((p) => available(p) && !used.contains(p)).toList()..sort((a, b) => _bestRating(b).compareTo(_bestRating(a)));
    final bench = <Player>[
      ...rest.where((p) => p.isGoalkeeper).take(1),
      ...rest.where((p) => !p.isGoalkeeper).take(picker.benchSize - 1),
    ];
    return Lineup(formation: selection.formation, starters: starters, bench: bench, tactic: selection.tactic);
  }

  Player? _bestFor(Position position, Iterable<Player> candidates) {
    Player? best;
    var bestRating = double.negativeInfinity;
    for (final player in candidates) {
      final rating = world.weights.rating(player, position);
      if (rating > bestRating) {
        best = player;
        bestRating = rating;
      }
    }
    return best;
  }

  double _bestRating(Player player) => Position.values.map((p) => world.weights.rating(player, p)).reduce(max);

  List<String> europeanCompetitionsOf(String clubId) => [
        for (final competition in europe.competitions.values)
          if (competition.qualifyingEntrants.contains(clubId) || competition.leaguePhaseEntrants.contains(clubId)) competition.type.displayName,
      ];

  EuropeanCompetition? europeanCompetitionOf(String clubId) {
    for (final competition in europe.competitions.values) {
      if (competition.leaguePhaseEntrants.contains(clubId)) return competition;
    }
    for (final competition in europe.competitions.values) {
      if (competition.qualifyingEntrants.contains(clubId)) return competition;
    }
    return null;
  }
}
