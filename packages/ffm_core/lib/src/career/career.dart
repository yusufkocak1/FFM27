import 'dart:math';

import '../competition/fitness.dart';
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
import '../save/codec.dart';
import '../team/lineup.dart';
import 'club_development.dart';
import 'finance.dart';
import 'player_growth.dart';
import 'season_end.dart';
import 'transfers.dart';

part 'career_save.dart';

class TeamSelection {
  TeamSelection(
      {required this.formation,
      required this.starters,
      this.tactic = Tactic.balanced,
      this.automatic = true,
      List<Player>? bench})
      : bench = bench ?? [];

  Formation formation;
  Tactic tactic;
  List<Player> starters;
  List<Player> bench;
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

enum CareerPhase { season, seasonOver, unemployed }

class NewsItem {
  const NewsItem(this.week, this.text);

  final int week;
  final String text;
}

class SeasonSummary {
  SeasonSummary({
    required this.season,
    required this.clubId,
    required this.leagueId,
    required this.position,
    required this.leagueSize,
    required this.championId,
    required this.movements,
    required this.europe,
    required this.europeanWinners,
    required this.topScorer,
    required this.financialResult,
    required this.verdict,
    required this.leftOnFree,
    required this.emergencySignings,
    required this.growth,
    required this.jobOffers,
  });

  final String season;
  final String clubId;
  final String leagueId;
  final int position;
  final int leagueSize;
  final String championId;
  final List<Movement> movements;
  final String? europe;
  final Map<CompetitionType, String?> europeanWinners;
  final (Player, int)? topScorer;
  final int financialResult;
  final BoardVerdict verdict;
  final List<Player> leftOnFree;
  final List<Player> emergencySignings;
  final GrowthReport growth;
  final List<String> jobOffers;

  Movement? movementOf(String clubId) {
    for (final m in movements) {
      if (m.clubId == clubId) return m;
    }
    return null;
  }
}

class Career {
  Career({required this.world, required String userClubId, required this.random, this.budgetBonus = false})
      : _userClubId = userClubId {
    finances = Finances(balance: _initialBalance(userClubId));
    development = ClubDevelopment(club: club, finances: finances);
    market = TransferMarket(world: world, random: random, userClubId: userClubId, finances: finances)
      ..budgetFactor = _budgetFactor;
    injuries.durationFactor = (player) {
      final club = world.clubs[player.clubId];
      return club == null ? 1.0 : DevelopmentRules.injuryDurationFactor(club);
    };
    coefficients = Coefficients.initial(world);
    _startSeason(rankings: DomesticRankings.estimate(world, random), holders: const {});
  }

  Career._restored({required this.world, required String userClubId, required this.random, this.budgetBonus = false})
      : _userClubId = userClubId;

  factory Career.restore(Map<String, dynamic> json, {Random? random}) => _restoreCareer(json, random ?? Random());

  Map<String, dynamic> toSave() => _careerToJson(this);

  static const firstLeagueWeek = 5;
  static const lastLeagueWeek = 46;
  static const lastWeek = EuropeanSeason.lastWeek;

  static const bonusFactor = 1.25;

  final World world;
  bool budgetBonus;
  String _userClubId;
  final Random random;
  final Injuries injuries = Injuries();
  final Map<String, LeagueSeason> leagues = {};
  final Map<String, List<int>> leagueWeeks = {};
  late Coefficients coefficients;
  late EuropeanSeason europe;
  late TeamSelection selection;
  late Finances finances;
  late ClubDevelopment development;
  late TransferMarket market;
  final List<PlayedUserMatch> userMatches = [];
  final List<SeasonSummary> history = [];
  final List<NewsItem> news = [];
  CareerPhase phase = CareerPhase.season;
  int seasonNumber = 1;
  int boardConfidence = Board.initialConfidence;
  int expectedPosition = 1;
  SeasonSummary? lastSummary;

  int week = 1;
  bool _europeDone = false;
  UserMatch? _pending;
  MatchResult? _userResult;
  int _prizeMoneyPaid = 0;
  Map<String, List<String>> _nextRankings = const {};
  Map<CompetitionType, String?> _holders = const {};
  int _europeSeed = 0;
  Map<String, List<String>> _seasonRankings = const {};
  Map<CompetitionType, String?> _seasonHolders = const {};
  Map<String, dynamic> _coefficientsAtStart = const {};
  List<MatchResult> _europeLog = [];
  int _europeCursor = 0;

  double get _budgetFactor => budgetBonus ? bonusFactor : 1.0;

  String get userClubId => _userClubId;

  Club get club => world.clubs[userClubId]!;

  LeagueSeason get league => leagues[club.leagueId]!;

  bool get isFinished => week > lastWeek;

  bool get transferWindowOpen => TransferRules.isWindowOpen(week);

  DateTime get date => world.seasonStart.add(Duration(days: 7 * (week - 1)));

  int _initialBalance(String clubId) =>
      (FinanceRules.initialBalance(world.clubs[clubId]!, world.squad(clubId).fold(0, (sum, p) => sum + p.value)) *
              _budgetFactor)
          .round();

  void _startSeason({required Map<String, List<String>> rankings, required Map<CompetitionType, String?> holders}) {
    leagues.clear();
    leagueWeeks.clear();
    injuries.clear();
    Fitness.reset(world.players.values);
    for (final league in world.leagues.values.where((l) => !l.pool)) {
      leagues[league.id] =
          LeagueSeason(world: world, league: league, availability: Availability(injuries: injuries), random: random);
    }
    for (final entry in leagues.entries) {
      final rounds = entry.value.rounds;
      leagueWeeks[entry.key] = [
        for (var r = 0; r < rounds; r++) firstLeagueWeek + r * (lastLeagueWeek - firstLeagueWeek + 1) ~/ rounds
      ];
    }
    _europeSeed = random.nextInt(0x7fffffff);
    _seasonRankings = rankings;
    _seasonHolders = holders;
    _coefficientsAtStart = jsonCopy(coefficients.toJson());
    _europeLog = [];
    _europeCursor = 0;
    europe = _createEurope();
    week = 1;
    _europeDone = false;
    _pending = null;
    _userResult = null;
    _prizeMoneyPaid = 0;
    userMatches.clear();
    finances.startSeason();
    market
      ..incoming.clear()
      ..agreedFees.clear()
      ..history.clear()
      ..invalidateStrength()
      ..setWageBudget();
    selection = _automaticSelection(world.squad(userClubId));
    _setExpectation();
    phase = CareerPhase.season;
  }

  EuropeanSeason _createEurope() => EuropeanSeason(
        world: world,
        coefficients: coefficients,
        domesticRankings: _seasonRankings,
        random: Random(_europeSeed),
        holders: _seasonHolders,
        injuries: injuries,
        play: _europePlay,
        lineupFor: _lineupFor,
      );

  MatchResult _europePlay(MatchRequest request) {
    if (_europeCursor < _europeLog.length) {
      final logged = _europeLog[_europeCursor++];
      if (logged.homeClubId != request.homeClubId || logged.awayClubId != request.awayClubId) {
        throw StateError('Saved European results do not match the draw');
      }
      return logged;
    }
    final result = _play(request);
    _europeLog.add(result);
    _europeCursor++;
    return result;
  }

  void _setExpectation() {
    final ids = [...world.leagues[club.leagueId]!.clubIds]
      ..sort((a, b) => market.clubStrength(b).compareTo(market.clubStrength(a)));
    expectedPosition = ids.indexOf(userClubId) + 1;
  }

  void _addNews(String text) => news.add(NewsItem(week, text));

  void _endOfWeek() {
    _recoverCondition();
    final league = world.leagues[club.leagueId]!;
    finances
      ..record(week, LedgerKind.playerWages, FinanceRules.weeklyPlayerWages(world.squad(userClubId)))
      ..record(week, LedgerKind.broadcast, FinanceRules.seasonBroadcast(league, club) ~/ lastWeek)
      ..record(week, LedgerKind.sponsorship, FinanceRules.seasonSponsorship(club) ~/ lastWeek);
    final prize = europe.prizeMoney[userClubId] ?? 0;
    if (prize > _prizeMoneyPaid) {
      finances.record(week, LedgerKind.prizeMoney, prize - _prizeMoneyPaid);
      _prizeMoneyPaid = prize;
    }
    for (final project in development.advanceWeek(week)) {
      _addNews('${project.facility.displayName} ${project.targetLevel}. seviyeye yükseltildi.');
    }
    market.advanceWeek(week + 1);
  }

  SeasonSummary endSeason() {
    if (!isFinished || phase != CareerPhase.season) throw StateError('Season is not over');
    final table = league.table;
    final position = table.positionOf(userClubId);
    final leagueSize = table.standings.length;
    final championId = table.standings.first.clubId;
    final scorers = league.topScorers(limit: 1);
    final europeanCompetition = europeanCompetitionOf(userClubId);
    final europeStatus = europeanCompetition == null ? null : _europeStatus(europeanCompetition);
    final europeanTrophy = europe.winners.values.contains(userClubId);
    _holders = europe.close();
    _nextRankings = {
      for (final l in world.leagues.values)
        if (!l.pool && l.tier == 1 && l.country != null && leagues[l.id] != null)
          l.country!: DomesticRankings.fromTable(leagues[l.id]!.table),
    };
    final leagueId = club.leagueId;
    final seasonEnd = SeasonEnd(world: world, random: random);
    final movements = seasonEnd.promoteAndRelegate(leagues);
    seasonEnd.adjustReputations(leagues, movements);
    final move = movements.where((m) => m.clubId == userClubId).firstOrNull;
    final relegated = move != null && world.leagues[move.toLeagueId]!.tier > world.leagues[move.fromLeagueId]!.tier;
    final verdict = Board.evaluate(
      expected: expectedPosition,
      actual: position,
      leagueSize: leagueSize,
      confidence: boardConfidence,
      relegated: relegated,
      promoted: move != null && !relegated,
      champion: championId == userClubId,
      financialResult: finances.seasonResult,
      europeanTrophy: europeanTrophy,
    );
    boardConfidence = verdict.confidence;
    final season = world.season;
    final growth = GrowthReport();
    final players = PlayerGrowth(world: world, random: random)..ageSeason(growth);
    world.advanceSeason();
    final leftOnFree = seasonEnd.expireContracts(userClubId: userClubId, newSeasonStart: world.seasonStart);
    players
      ..retire(growth, protectedClubId: userClubId)
      ..youthIntake(growth, seasonNumber: seasonNumber);
    final emergencySignings = seasonEnd.fillSquads(userClubId: userClubId);
    seasonEnd.trimFreeAgents();
    final summary = SeasonSummary(
      season: season,
      clubId: userClubId,
      leagueId: leagueId,
      position: position,
      leagueSize: leagueSize,
      championId: championId,
      movements: movements,
      europe: europeStatus,
      europeanWinners: _holders,
      topScorer: scorers.isEmpty ? null : (scorers.first.key, scorers.first.value.goals),
      financialResult: finances.seasonResult,
      verdict: verdict,
      leftOnFree: leftOnFree,
      emergencySignings: emergencySignings,
      growth: growth,
      jobOffers: _jobOffers(verdict, position),
    );
    history.add(summary);
    lastSummary = summary;
    seasonNumber++;
    phase = verdict.fired ? CareerPhase.unemployed : CareerPhase.seasonOver;
    return summary;
  }

  String _europeStatus(EuropeanCompetition competition) {
    final id = userClubId;
    if (competition.winner == id) return '${competition.type.displayName} şampiyonu';
    final stage = competition.furthestStage[id];
    return '${competition.type.displayName}: ${stage?.displayName ?? Stage.qualifying.displayName}';
  }

  List<String> _jobOffers(BoardVerdict verdict, int position) {
    final overachieved = verdict.expected - verdict.actual >= 3 || position == 1;
    if (!verdict.fired && !overachieved) return const [];
    final own = club.reputation;
    final candidates = [
      for (final c in world.clubs.values)
        if (c.id != userClubId &&
            world.leagues[c.leagueId]!.playable &&
            (verdict.fired
                ? c.reputation < own && c.reputation >= own - 6
                : c.reputation > own && c.reputation <= own + 5))
          c.id,
    ]..shuffle(random);
    if (verdict.fired && candidates.isEmpty) {
      candidates.addAll([
        for (final c in world.clubs.values)
          if (c.id != userClubId && world.leagues[c.leagueId]!.playable) c.id,
      ]..sort((a, b) => world.clubs[a]!.reputation.compareTo(world.clubs[b]!.reputation)));
    }
    return candidates.take(verdict.fired ? 3 : 2).toList();
  }

  void takeJob(String clubId) {
    if (phase == CareerPhase.season) throw StateError('Jobs change between seasons');
    _userClubId = clubId;
    finances = Finances(balance: _initialBalance(clubId));
    development = ClubDevelopment(club: club, finances: finances);
    market = TransferMarket(world: world, random: random, userClubId: clubId, finances: finances)
      ..budgetFactor = _budgetFactor
      ..setWageBudget();
    boardConfidence = Board.initialConfidence;
    phase = CareerPhase.seasonOver;
    _addNews('${club.name} ile anlaştın.');
  }

  void startNextSeason() {
    if (phase != CareerPhase.seasonOver) throw StateError('Cannot start a new season now');
    _startSeason(rankings: DomesticRankings.estimate(world, random, known: _nextRankings), holders: _holders);
  }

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
        _endOfWeek();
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
    if (match.userIsHome && !match.request.neutralVenue) {
      finances.record(week, LedgerKind.matchday, FinanceRules.matchdayRevenue(club, european: match.stage != null));
    }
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
        final theirs =
            LineupPicker(world.weights).pickBest(world.squad(opponentId), available: competition.isAvailable);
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
    if (result != null && result.homeClubId == request.homeClubId && result.awayClubId == request.awayClubId) {
      Fitness.applyMatch(request, result, date);
      return result;
    }
    final played = quickMatch(request, world.weights, random);
    Fitness.applyMatch(request, played, date);
    return played;
  }

  void _recoverCondition() {
    final rates = <String, double>{};
    for (final player in world.players.values) {
      final rate = rates.putIfAbsent(player.clubId, () {
        final club = world.clubs[player.clubId];
        if (club == null) return Fitness.baseRecovery;
        return (Fitness.baseRecovery +
                0.03 * (DevelopmentRules.staff(club, StaffRole.fitnessCoaches) - 2) +
                0.02 * (DevelopmentRules.level(club, Facility.training) - 3))
            .clamp(0.4, 0.8);
      });
      Fitness.recover([player], rate);
    }
  }

  Lineup? _lineupFor(Club club) {
    if (_europeCursor < _europeLog.length) return Lineup(formation: Formation.f442, starters: [], bench: []);
    if (club.id != userClubId) return null;
    final result = _userResult;
    if (result == null) return null;
    return userMatches.last.match.userIsHome
        ? userMatches.last.match.request.homeLineup
        : userMatches.last.match.request.awayLineup;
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
        ..starters = [for (final s in best.starters) s.player]
        ..bench = List.of(best.bench);
      return best;
    }
    final positions = selection.formation.slots;
    final seen = <Player>{};
    final kept = List<Player?>.generate(positions.length, (i) {
      final chosen = i < selection.starters.length ? selection.starters[i] : null;
      return chosen != null && chosen.clubId == userClubId && available(chosen) && seen.add(chosen) ? chosen : null;
    });
    final used = <Player>{...kept.whereType<Player>()};
    final starters = <LineupSlot>[];
    for (final (i, position) in positions.indexed) {
      final flank = selection.formation.flanks[i];
      final player = kept[i] ?? _bestFor(position, flank, squad.where((p) => available(p) && !used.contains(p)));
      if (player == null) continue;
      used.add(player);
      starters.add(LineupSlot(position, player, flank: flank));
    }
    final rest = squad.where((p) => available(p) && !used.contains(p)).toList()
      ..sort((a, b) => _bestRating(b).compareTo(_bestRating(a)));
    final chosenBench = <Player>[
      for (final p in selection.bench)
        if (p.clubId == userClubId && available(p) && !used.contains(p)) p,
    ].toSet().take(picker.benchSize).toList();
    final bench = <Player>[
      ...chosenBench,
      if (chosenBench.isEmpty) ...rest.where((p) => p.isGoalkeeper).take(1),
      ...rest
          .where((p) => !chosenBench.contains(p) && (chosenBench.isEmpty ? !p.isGoalkeeper : true))
          .take(picker.benchSize - (chosenBench.isEmpty ? 1 : chosenBench.length)),
    ];
    return Lineup(formation: selection.formation, starters: starters, bench: bench, tactic: selection.tactic);
  }

  Player? _bestFor(Position position, Flank? flank, Iterable<Player> candidates) {
    Player? best;
    var bestRating = double.negativeInfinity;
    for (final player in candidates) {
      final rating = world.weights.pickRating(player, position, flank);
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
          if (competition.qualifyingEntrants.contains(clubId) || competition.leaguePhaseEntrants.contains(clubId))
            competition.type.displayName,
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
