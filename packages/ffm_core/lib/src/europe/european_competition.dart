import 'dart:math';

import '../competition/availability.dart';
import '../competition/league_season.dart';
import '../match/match_result.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../model/world.dart';
import '../team/lineup.dart';
import 'coefficients.dart';
import 'knockout.dart';
import 'league_phase_draw.dart';
import 'league_phase_table.dart';
import 'uefa_rules.dart';

class EuropeanMatch {
  EuropeanMatch(this.competition, this.stage, this.result, {this.matchday, this.tie});

  final CompetitionType competition;
  final Stage stage;
  final MatchResult result;
  final int? matchday;
  final Tie? tie;
}

class ScheduledMatch {
  const ScheduledMatch({
    required this.homeClubId,
    required this.awayClubId,
    required this.stage,
    this.knockout,
    this.neutralVenue = false,
    this.matchday,
  });

  final String homeClubId;
  final String awayClubId;
  final Stage stage;
  final KnockoutContext? knockout;
  final bool neutralVenue;
  final int? matchday;

  bool involves(String clubId) => homeClubId == clubId || awayClubId == clubId;
}

class EuropeanCompetition {
  EuropeanCompetition({
    required this.type,
    required this.world,
    required this.coefficients,
    required Random random,
    required this.injuries,
    required List<String> direct,
    required List<String> qualifying,
    this.titleHolder,
    this.play,
    this.lineupFor,
  })  : _random = random,
        _lineups = LineupCache(LineupPicker(world.weights)),
        leaguePhaseEntrants = List.of(direct),
        qualifyingEntrants = List.of(qualifying),
        suspensions = Suspensions(yellowCardsForBan: UefaRules.yellowCardsForBan) {
    for (final clubId in [...direct, ...qualifying]) {
      coefficients.registerEntrant(clubId);
    }
    _drawQualifying();
  }

  final CompetitionType type;
  final World world;
  final Coefficients coefficients;
  final Injuries injuries;
  final Suspensions suspensions;
  final String? titleHolder;
  MatchPlayer? play;
  LineupProvider? lineupFor;
  final Random _random;
  final LineupCache _lineups;

  final List<String> qualifyingEntrants;
  final List<String> leaguePhaseEntrants;
  final List<Tie> qualifyingTies = [];
  List<List<String>> pots = [];
  List<LeaguePhaseMatch> leaguePhaseFixtures = [];
  LeaguePhaseTable? table;
  final Map<Stage, List<Tie>> knockoutTies = {};
  final List<EuropeanMatch> matches = [];
  final Map<String, int> prizeMoney = {};
  final Map<String, Stage> furthestStage = {};
  final Map<String, String> eliminatedBy = {};
  String? winner;

  Stage stage = Stage.qualifying;

  List<String> get qualifyingWinners => [
        for (final t in qualifyingTies)
          if (t.isDecided) t.winner!
      ];

  List<String> get qualifyingLosers => [
        for (final t in qualifyingTies)
          if (t.isDecided) t.loser!
      ];

  bool get isFinished => winner != null;

  String clubName(String id) => world.clubs[id]?.name ?? id;

  void addLeaguePhaseEntrants(Iterable<String> clubIds) {
    if (stage != Stage.qualifying) throw StateError('League phase already drawn');
    leaguePhaseEntrants.addAll(clubIds);
  }

  void _drawQualifying() {
    if (qualifyingEntrants.isEmpty) return;
    final ordered = coefficients.byClubCoefficient(qualifyingEntrants);
    final half = ordered.length ~/ 2;
    final seeded = ordered.sublist(0, half), unseeded = ordered.sublist(half);
    for (var attempt = 0; attempt < 200; attempt++) {
      final shuffled = List.of(unseeded)..shuffle(_random);
      final pairs = [for (var i = 0; i < half; i++) (seeded[i], shuffled[i])];
      if (attempt < 199 && pairs.any((p) => _country(p.$1) == _country(p.$2))) continue;
      for (final (a, b) in pairs) {
        final aHome = _random.nextBool();
        qualifyingTies
            .add(Tie(firstLegHome: aHome ? a : b, firstLegAway: aHome ? b : a, label: Stage.qualifying.displayName));
      }
      return;
    }
  }

  String _country(String clubId) => coefficients.clubCountry[clubId] ?? clubId;

  void drawLeaguePhase() {
    if (leaguePhaseEntrants.length != CompetitionType.leaguePhaseClubs) {
      throw StateError('${type.displayName}: ${leaguePhaseEntrants.length} clubs in league phase');
    }
    final ordered = coefficients.byClubCoefficient(leaguePhaseEntrants);
    final holder = titleHolder;
    if (holder != null && ordered.remove(holder)) ordered.insert(0, holder);
    final size = CompetitionType.leaguePhaseClubs ~/ type.pots;
    pots = [for (var p = 0; p < type.pots; p++) ordered.sublist(p * size, (p + 1) * size)];
    leaguePhaseFixtures = LeaguePhaseDraw.relaxed(pots, _country, _random)
      ..sort((a, b) => a.matchday.compareTo(b.matchday));
    table = LeaguePhaseTable(leaguePhaseEntrants, coefficients.club);
    final prizes = UefaRules.prizes[type]!;
    final points = UefaRules.coefficientPoints[type]!;
    for (final clubId in leaguePhaseEntrants) {
      _award(clubId, prizes.participation);
      coefficients.addPoints(clubId, points.leaguePhaseBonus);
      furthestStage[clubId] = Stage.leaguePhase;
    }
    stage = Stage.leaguePhase;
  }

  List<ScheduledMatch> scheduledFor(int week) {
    ScheduledMatch leg(Tie tie, Stage stage, int leg) {
      if (tie.singleMatch) {
        return ScheduledMatch(
            homeClubId: tie.firstLegHome,
            awayClubId: tie.firstLegAway,
            stage: stage,
            knockout: const KnockoutContext(),
            neutralVenue: true);
      }
      return leg == 0
          ? ScheduledMatch(homeClubId: tie.firstLegHome, awayClubId: tie.firstLegAway, stage: stage)
          : ScheduledMatch(
              homeClubId: tie.firstLegAway,
              awayClubId: tie.firstLegHome,
              stage: stage,
              knockout: tie.secondLegContext());
    }

    final qualifyingLeg = UefaRules.qualifyingWeeks.indexOf(week);
    if (stage == Stage.qualifying && qualifyingLeg >= 0) {
      return [for (final t in qualifyingTies) leg(t, Stage.qualifying, qualifyingLeg)];
    }
    final matchday = UefaRules.leaguePhaseWeeks[type]!.indexOf(week) + 1;
    if (stage == Stage.leaguePhase && matchday > 0) {
      return [
        for (final f in leaguePhaseFixtures.where((f) => f.matchday == matchday))
          ScheduledMatch(
              homeClubId: f.homeClubId, awayClubId: f.awayClubId, stage: Stage.leaguePhase, matchday: matchday),
      ];
    }
    if (stage.isKnockout && stage != Stage.finalMatch) {
      final index = UefaRules.knockoutWeeks[stage]!.indexOf(week);
      if (index >= 0) return [for (final t in knockoutTies[stage]!) leg(t, stage, index)];
    }
    if (stage == Stage.finalMatch && week == UefaRules.finalWeek[type]) {
      return [leg(knockoutTies[Stage.finalMatch]!.single, stage, 0)];
    }
    return const [];
  }

  List<EuropeanMatch> playWeek(int week) {
    final played = <EuropeanMatch>[];
    final qualifyingLeg = UefaRules.qualifyingWeeks.indexOf(week);
    if (stage == Stage.qualifying && qualifyingLeg >= 0) {
      for (final tie in qualifyingTies) {
        played.add(_playTieLeg(tie, Stage.qualifying, qualifyingLeg));
      }
      if (qualifyingLeg == 1) {
        for (final tie in qualifyingTies) {
          furthestStage[tie.loser!] = Stage.qualifying;
          eliminatedBy[tie.loser!] = tie.winner!;
        }
        suspensions.clearYellowCards();
      }
    }
    final matchday = UefaRules.leaguePhaseWeeks[type]!.indexOf(week) + 1;
    if (stage == Stage.leaguePhase && matchday > 0) {
      for (final fixture in leaguePhaseFixtures.where((f) => f.matchday == matchday)) {
        played.add(_playLeaguePhase(fixture));
      }
      if (matchday == type.leaguePhaseMatchdays) _drawKnockoutPlayoff();
    }
    if (stage.isKnockout && stage != Stage.finalMatch) {
      final leg = UefaRules.knockoutWeeks[stage]!.indexOf(week);
      if (leg >= 0) {
        final current = stage;
        for (final tie in knockoutTies[current]!) {
          played.add(_playTieLeg(tie, current, leg));
        }
        if (leg == 1) _advance(current);
      }
    }
    if (stage == Stage.finalMatch && week == UefaRules.finalWeek[type]) {
      final tie = knockoutTies[Stage.finalMatch]!.single;
      played.add(_playTieLeg(tie, Stage.finalMatch, 0));
      winner = tie.winner;
      _award(winner!, UefaRules.prizes[type]!.winner);
      eliminatedBy[tie.loser!] = winner!;
    }
    matches.addAll(played);
    return played;
  }

  Lineup _lineup(String clubId) {
    final club = world.clubs[clubId]!;
    return lineupFor?.call(club) ?? _lineups.lineupFor(clubId, world.squad(clubId), isAvailable);
  }

  bool isAvailable(Player player) => !injuries.isInjured(player) && !suspensions.isSuspended(player);

  MatchResult _play(String home, String away, {KnockoutContext? knockout, bool neutral = false}) {
    final homeLineup = _lineup(home), awayLineup = _lineup(away);
    final request = MatchRequest(
      homeClubId: home,
      awayClubId: away,
      homeLineup: homeLineup,
      awayLineup: awayLineup,
      knockout: knockout,
      neutralVenue: neutral,
      competition: type.id,
    );
    final result = play?.call(request) ?? quickMatch(request, world.weights, _random);
    suspensions.serve(world.squad(home));
    suspensions.serve(world.squad(away));
    suspensions.apply(result);
    injuries.apply(result);
    return result;
  }

  EuropeanMatch _playLeaguePhase(LeaguePhaseMatch fixture) {
    final result = _play(fixture.homeClubId, fixture.awayClubId);
    final homeSquad = world.squad(fixture.homeClubId).toSet();
    int discipline(bool home) {
      bool mine(Player p) => homeSquad.contains(p) == home;
      return result.yellowCards.where(mine).length + 3 * result.redCards.where(mine).length;
    }

    table!.record(result, homeDisciplinary: discipline(true), awayDisciplinary: discipline(false));
    final prizes = UefaRules.prizes[type]!;
    _scoreCoefficients(result, qualifying: false);
    if (result.homeGoals != result.awayGoals) {
      _award(result.homeGoals > result.awayGoals ? result.homeClubId : result.awayClubId, prizes.win);
    } else {
      _award(result.homeClubId, prizes.draw);
      _award(result.awayClubId, prizes.draw);
    }
    return EuropeanMatch(type, Stage.leaguePhase, result, matchday: fixture.matchday);
  }

  EuropeanMatch _playTieLeg(Tie tie, Stage stage, int leg) {
    final MatchResult result;
    if (tie.singleMatch) {
      result = _play(tie.firstLegHome, tie.firstLegAway, knockout: const KnockoutContext(), neutral: true);
      tie.firstLeg = result;
    } else if (leg == 0) {
      result = _play(tie.firstLegHome, tie.firstLegAway);
      tie.firstLeg = result;
    } else {
      result = _play(tie.firstLegAway, tie.firstLegHome, knockout: tie.secondLegContext());
      tie.secondLeg = result;
    }
    _scoreCoefficients(result, qualifying: stage == Stage.qualifying);
    return EuropeanMatch(type, stage, result, tie: tie);
  }

  void _scoreCoefficients(MatchResult result, {required bool qualifying}) {
    final win = qualifying ? CoefficientPoints.qualifyingWin : CoefficientPoints.win;
    final draw = qualifying ? CoefficientPoints.qualifyingDraw : CoefficientPoints.draw;
    if (result.homeGoals > result.awayGoals) {
      coefficients.addPoints(result.homeClubId, win);
    } else if (result.homeGoals < result.awayGoals) {
      coefficients.addPoints(result.awayClubId, win);
    } else {
      coefficients.addPoints(result.homeClubId, draw);
      coefficients.addPoints(result.awayClubId, draw);
    }
  }

  void _award(String clubId, int amount) => prizeMoney[clubId] = (prizeMoney[clubId] ?? 0) + amount;

  late List<String> _ranking;
  late List<(int, int)> _playoffGroupOf;
  late List<String> _bracketSeeds;

  Tie _seededTie(String higher, String lower, Stage stage) =>
      Tie(firstLegHome: lower, firstLegAway: higher, label: stage.displayName);

  void _drawKnockoutPlayoff() {
    _ranking = [for (final row in table!.standings) row.clubId];
    for (var i = 24; i < _ranking.length; i++) {
      furthestStage[_ranking[i]] = Stage.leaguePhase;
    }
    final ties = <Tie>[];
    _playoffGroupOf = [];
    for (var group = 0; group < 4; group++) {
      final seeds = [_ranking[8 + 2 * group], _ranking[9 + 2 * group]]..shuffle(_random);
      final opponents = [_ranking[22 - 2 * group], _ranking[23 - 2 * group]];
      for (var i = 0; i < 2; i++) {
        ties.add(_seededTie(seeds[i], opponents[i], Stage.knockoutPlayoff));
        _playoffGroupOf.add((group, i));
      }
    }
    _reach(ties, Stage.knockoutPlayoff);
    knockoutTies[Stage.knockoutPlayoff] = ties;
    for (final clubId in _ranking.take(8)) {
      _reach([], Stage.roundOf16, clubId: clubId);
    }
    final halves = [<int>[], <int>[]];
    for (var pair = 0; pair < 4; pair++) {
      final first = _random.nextBool() ? 0 : 1;
      halves[first].add(2 * pair);
      halves[1 - first].add(2 * pair + 1);
    }
    _bracketSeeds = [
      for (final half in halves) ...[
        for (final pair in [0, 3, 1, 2]) _ranking[half[pair]],
      ],
    ];
    stage = Stage.knockoutPlayoff;
  }

  int _rank(String clubId) => _ranking.indexOf(clubId);

  void _reach(List<Tie> ties, Stage stage, {String? clubId}) {
    final clubs = [
      for (final t in ties) ...[t.firstLegHome, t.firstLegAway],
      if (clubId != null) clubId
    ];
    final prizes = UefaRules.prizes[type]!;
    final bonus = UefaRules.coefficientPoints[type]!.roundBonus;
    for (final id in clubs) {
      furthestStage[id] = stage;
      _award(id, prizes.forReaching(stage));
      if (stage.index >= Stage.roundOf16.index) coefficients.addPoints(id, bonus);
    }
  }

  void _advance(Stage finished) {
    final ties = knockoutTies[finished]!;
    for (final tie in ties) {
      eliminatedBy[tie.loser!] = tie.winner!;
    }
    final Stage next;
    final List<Tie> nextTies;
    switch (finished) {
      case Stage.knockoutPlayoff:
        next = Stage.roundOf16;
        final winners = <(int, int), String>{
          for (var i = 0; i < ties.length; i++) _playoffGroupOf[i]: ties[i].winner!,
        };
        final groupForSeedPair = [3, 2, 1, 0];
        final used = <String>{};
        nextTies = [];
        for (final seed in _bracketSeeds) {
          final pair = _rank(seed) ~/ 2;
          final group = groupForSeedPair[pair];
          final candidates = [for (var i = 0; i < 2; i++) winners[(group, i)]!]..removeWhere(used.contains);
          final opponent = candidates[_random.nextInt(candidates.length)];
          used.add(opponent);
          nextTies.add(_seededTie(seed, opponent, next));
        }
      case Stage.roundOf16 || Stage.quarterFinal:
        next = finished == Stage.roundOf16 ? Stage.quarterFinal : Stage.semiFinal;
        nextTies = [
          for (var i = 0; i < ties.length; i += 2) _orderedTie(ties[i].winner!, ties[i + 1].winner!, next),
        ];
        if (finished == Stage.quarterFinal) suspensions.clearYellowCards();
      case Stage.semiFinal:
        next = Stage.finalMatch;
        final a = ties[0].winner!, b = ties[1].winner!;
        final aFirst = _random.nextBool();
        nextTies = [
          Tie(firstLegHome: aFirst ? a : b, firstLegAway: aFirst ? b : a, singleMatch: true, label: next.displayName)
        ];
      default:
        throw StateError('Unexpected stage $finished');
    }
    _reach(nextTies, next);
    knockoutTies[next] = nextTies;
    stage = next;
  }

  Tie _orderedTie(String a, String b, Stage stage) =>
      _rank(a) < _rank(b) ? _seededTie(a, b, stage) : _seededTie(b, a, stage);

  List<Club> clubsIn(Stage stage) => [
        for (final t in knockoutTies[stage] ?? const <Tie>[]) ...[
          world.clubs[t.firstLegHome]!,
          world.clubs[t.firstLegAway]!
        ]
      ];
}
