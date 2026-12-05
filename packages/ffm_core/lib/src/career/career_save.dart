part of 'career.dart';

const saveFormatVersion = 1;

Map<String, dynamic> _careerToJson(Career c) {
  if (c._pending == null && c._userResult != null) throw StateError('Cannot save in the middle of a match');
  final refs = PlayerRefs(c.world);
  final codec = SaveCodec(refs);
  final squad = c.world.squad(c.userClubId).toSet();

  Map<String, dynamic> summary(SeasonSummary s, {required bool detailed}) => {
        'season': s.season,
        'clubId': s.clubId,
        'leagueId': s.leagueId,
        'position': s.position,
        'leagueSize': s.leagueSize,
        'championId': s.championId,
        'movements': [
          for (final m in s.movements) [m.clubId, m.fromLeagueId, m.toLeagueId, m.viaPlayoff],
        ],
        'europe': s.europe,
        'winners': {for (final e in s.europeanWinners.entries) e.key.name: e.value},
        if (s.topScorer != null) 'topScorer': [refs.encode(s.topScorer!.$1), s.topScorer!.$2],
        'financialResult': s.financialResult,
        'verdict': {
          'expected': s.verdict.expected,
          'actual': s.verdict.actual,
          'confidence': s.verdict.confidence,
          'change': s.verdict.change,
          'fired': s.verdict.fired,
          'message': s.verdict.message,
        },
        'jobOffers': s.jobOffers,
        if (detailed) ...{
          'leftOnFree': [for (final p in s.leftOnFree) refs.encode(p)],
          'emergencySignings': [for (final p in s.emergencySignings) refs.encode(p)],
          'growth': {
            'ratingChange': {
              for (final e in s.growth.ratingChange.entries)
                if (squad.contains(e.key)) refs.encode(e.key): e.value,
            },
            'retired': [
              for (final p in s.growth.retired)
                if (p.clubId == s.clubId || p.clubId == c.userClubId) refs.encode(p),
            ],
            'youth': [
              for (final p in s.growth.youth)
                if (p.clubId == c.userClubId) refs.encode(p),
            ],
          },
        },
      };

  final json = <String, dynamic>{
    'version': saveFormatVersion,
    'userClubId': c.userClubId,
    if (c.budgetBonus) 'budgetBonus': true,
    'phase': c.phase.name,
    'seasonNumber': c.seasonNumber,
    'boardConfidence': c.boardConfidence,
    'expectedPosition': c.expectedPosition,
    'week': c.week,
    'europeDone': c._europeDone,
    'prizeMoneyPaid': c._prizeMoneyPaid,
    'nextRankings': c._nextRankings,
    'holders': _holdersToJson(c._holders),
    'europeSeason': {
      'seed': c._europeSeed,
      'rankings': c._seasonRankings,
      'holders': _holdersToJson(c._seasonHolders),
      'coefficients': c._coefficientsAtStart,
      'week': c.europe.week,
      'log': [for (final r in c._europeLog) codec.result(r)],
      'suspensions': {for (final e in c.europe.competitions.entries) e.key.name: e.value.suspensions.toJson()},
    },
    'coefficients': c.coefficients.toJson(),
    'injuries': c.injuries.toJson(),
    'condition': {
      for (final p in c.world.players.values)
        if (p.condition < 99.5) p.id: p.condition.round(),
    },
    'leagueWeeks': c.leagueWeeks,
    'leagues': {
      for (final e in c.leagues.entries)
        e.key: {
          'fixtures': [for (final f in e.value.fixtures) codec.fixture(f)],
          'results': [for (final r in e.value.results) codec.compactResult(r)],
          'nextRound': e.value.nextRound,
          'stats': codec.stats(e.value.playerStats),
          'suspensions': e.value.availability.suspensions.toJson(),
        },
    },
    'selection': {
      'formation': c.selection.formation.name,
      'tactic': c.selection.tactic.name,
      'starters': [for (final p in c.selection.starters) refs.encode(p)],
      'automatic': c.selection.automatic,
      'bench': [for (final p in c.selection.bench) refs.encode(p)],
    },
    'finances': {
      'balance': c.finances.balance,
      'ledger': [
        for (final e in c.finances.ledger) [e.week, e.kind.name, e.amount, e.note],
      ],
    },
    'projects': [
      for (final p in c.development.projects) [p.facility.name, p.targetLevel, p.weeksLeft, p.cost],
    ],
    'market': {
      'wageBudget': c.market.wageBudget,
      'history': [
        for (final r in c.market.history) [r.week, refs.encode(r.player), r.fromClubId, r.toClubId, r.fee],
      ],
      'incoming': [
        for (final o in c.market.incoming) [refs.encode(o.player), o.buyerId, o.fee, o.week],
      ],
      'listed': {for (final e in c.market.listed.entries) refs.encode(e.key): e.value},
      'agreed': {for (final e in c.market.agreedFees.entries) refs.encode(e.key): e.value},
    },
    'userMatches': [
      for (final played in c.userMatches)
        {
          'week': played.match.week,
          'competitionId': played.match.competitionId,
          'competitionName': played.match.competitionName,
          if (played.match.stage != null) 'stage': played.match.stage!.name,
          if (played.match.round != null) 'round': played.match.round,
          'userIsHome': played.match.userIsHome,
          'home': codec.lineup(played.match.request.homeLineup),
          'away': codec.lineup(played.match.request.awayLineup),
          if (played.match.request.neutralVenue) 'neutral': true,
          if (played.match.request.knockout != null)
            'knockout': [played.match.request.knockout!.homeCarry, played.match.request.knockout!.awayCarry],
          'result': codec.result(played.result),
        },
    ],
    'news': [
      for (final n in c.news) [n.week, n.text],
    ],
    'history': [
      for (final s in c.history)
        if (!identical(s, c.lastSummary)) summary(s, detailed: false),
    ],
    if (c.lastSummary != null) 'lastSummary': summary(c.lastSummary!, detailed: true),
  };
  json['ghosts'] = refs.ghostsToJson();
  json['world'] = c.world.toJson();
  return json;
}

Map<String, String?> _holdersToJson(Map<CompetitionType, String?> holders) =>
    {for (final e in holders.entries) e.key.name: e.value};

Map<CompetitionType, String?> _holdersFromJson(Object? json) => {
      for (final e in (json as Map? ?? const {}).entries)
        CompetitionType.values.byName(e.key as String): e.value as String?,
    };

Map<String, List<String>> _rankingsFromJson(Object? json) => {
      for (final e in (json as Map? ?? const {}).entries) e.key as String: List<String>.from(e.value as List),
    };

Career _restoreCareer(Map<String, dynamic> json, Random random) {
  final version = json['version'] as int? ?? 0;
  if (version > saveFormatVersion) throw FormatException('Unsupported save version $version');
  final world = World.fromJson(json['world'] as Map<String, dynamic>);
  final refs = PlayerRefs(world)..loadGhosts(json['ghosts'] as Map<String, dynamic>? ?? const {});
  final codec = SaveCodec(refs);
  final c = Career._restored(
    world: world,
    userClubId: json['userClubId'] as String,
    random: random,
    budgetBonus: json['budgetBonus'] as bool? ?? false,
  );

  final financesJson = json['finances'] as Map<String, dynamic>;
  c.finances = Finances(balance: financesJson['balance'] as int);
  for (final e in financesJson['ledger'] as List) {
    final entry = e as List;
    c.finances.ledger.add(LedgerEntry(
      week: entry[0] as int,
      kind: LedgerKind.values.byName(entry[1] as String),
      amount: entry[2] as int,
      note: entry[3] as String?,
    ));
  }
  c.development = ClubDevelopment(club: c.club, finances: c.finances);
  for (final p in json['projects'] as List) {
    final project = p as List;
    c.development.projects.add(FacilityProject(
      facility: Facility.values.byName(project[0] as String),
      targetLevel: project[1] as int,
      weeksLeft: project[2] as int,
      cost: project[3] as int,
    ));
  }
  final marketJson = json['market'] as Map<String, dynamic>;
  c.market = TransferMarket(world: world, random: random, userClubId: c.userClubId, finances: c.finances)
    ..budgetFactor = c.budgetBonus ? Career.bonusFactor : 1.0
    ..wageBudget = marketJson['wageBudget'] as int;
  for (final r in marketJson['history'] as List) {
    final record = r as List;
    c.market.history.add(TransferRecord(
      week: record[0] as int,
      player: refs.decode(record[1] as String),
      fromClubId: record[2] as String,
      toClubId: record[3] as String,
      fee: record[4] as int,
    ));
  }
  for (final o in marketJson['incoming'] as List) {
    final offer = o as List;
    final player = refs.find(offer[0] as String);
    if (player == null) continue;
    c.market.incoming
        .add(IncomingOffer(player: player, buyerId: offer[1] as String, fee: offer[2] as int, week: offer[3] as int));
  }
  for (final e in (marketJson['listed'] as Map).entries) {
    final player = refs.find(e.key as String);
    if (player != null) c.market.listed[player] = e.value as int;
  }
  for (final e in (marketJson['agreed'] as Map).entries) {
    final player = refs.find(e.key as String);
    if (player != null) c.market.agreedFees[player] = e.value as int;
  }
  c.injuries.durationFactor = (player) {
    final club = world.clubs[player.clubId];
    return club == null ? 1.0 : DevelopmentRules.injuryDurationFactor(club);
  };

  for (final e in (json['leagueWeeks'] as Map).entries) {
    c.leagueWeeks[e.key as String] = List<int>.from(e.value as List);
  }
  for (final e in (json['leagues'] as Map).entries) {
    final id = e.key as String;
    final data = e.value as Map<String, dynamic>;
    final fixtures = [for (final f in data['fixtures'] as List) codec.fixtureFrom(f as List)];
    final clubIds = <String>[];
    final seen = <String>{};
    for (final f in fixtures) {
      if (seen.add(f.homeClubId)) clubIds.add(f.homeClubId);
      if (seen.add(f.awayClubId)) clubIds.add(f.awayClubId);
    }
    final availability = Availability(injuries: c.injuries);
    availability.suspensions.load(data['suspensions'] as Map<String, dynamic>, refs.find);
    c.leagues[id] = LeagueSeason.restore(
      world: world,
      league: world.leagues[id]!,
      availability: availability,
      random: random,
      clubIds: clubIds,
      fixtures: fixtures,
      results: [for (final r in data['results'] as List) codec.compactResultFrom(r as List)],
      nextRound: data['nextRound'] as int,
      stats: codec.statsFrom(data['stats'] as Map<String, dynamic>),
    );
  }

  final europeJson = json['europeSeason'] as Map<String, dynamic>;
  c._europeSeed = europeJson['seed'] as int;
  c._seasonRankings = _rankingsFromJson(europeJson['rankings']);
  c._seasonHolders = _holdersFromJson(europeJson['holders']);
  c._coefficientsAtStart = europeJson['coefficients'] as Map<String, dynamic>;
  c.coefficients = Coefficients.fromJson(jsonCopy(c._coefficientsAtStart));
  c._europeLog = [for (final r in europeJson['log'] as List) codec.resultFrom(r as Map<String, dynamic>)];
  c._europeCursor = 0;
  c.europe = c._createEurope();
  final europeWeek = europeJson['week'] as int;
  while (c.europe.week < europeWeek) {
    c.europe.playWeek();
  }
  if (c._europeCursor != c._europeLog.length) throw StateError('Saved European results were not all replayed');
  for (final e in (europeJson['suspensions'] as Map).entries) {
    c.europe.competitions[CompetitionType.values.byName(e.key as String)]!.suspensions
        .load(e.value as Map<String, dynamic>, refs.find);
  }

  c.phase = CareerPhase.values.byName(json['phase'] as String);
  if (c.phase != CareerPhase.season) {
    c.coefficients = Coefficients.fromJson(json['coefficients'] as Map<String, dynamic>);
  }
  c.injuries.load(json['injuries'] as Map<String, dynamic>, refs.find);
  for (final e in (json['condition'] as Map<String, dynamic>? ?? const {}).entries) {
    final player = world.players[e.key];
    if (player != null) player.condition = (e.value as num).toDouble();
  }

  final selectionJson = json['selection'] as Map<String, dynamic>;
  c.selection = TeamSelection(
    formation: Formation.byName(selectionJson['formation'] as String),
    tactic: Tactic.values.byName(selectionJson['tactic'] as String),
    starters: [
      for (final id in selectionJson['starters'] as List)
        if (refs.find(id as String) case final player?) player,
    ],
    automatic: selectionJson['automatic'] as bool,
    bench: [
      for (final id in selectionJson['bench'] as List? ?? const [])
        if (refs.find(id as String) case final player?) player,
    ],
  );

  for (final m in json['userMatches'] as List) {
    final data = m as Map<String, dynamic>;
    final result = codec.resultFrom(data['result'] as Map<String, dynamic>);
    final knockout = data['knockout'] as List?;
    c.userMatches.add(PlayedUserMatch(
      UserMatch(
        week: data['week'] as int,
        competitionId: data['competitionId'] as String,
        competitionName: data['competitionName'] as String,
        stage: data['stage'] == null ? null : Stage.values.byName(data['stage'] as String),
        round: data['round'] as int?,
        userIsHome: data['userIsHome'] as bool,
        request: MatchRequest(
          homeClubId: result.homeClubId,
          awayClubId: result.awayClubId,
          homeLineup: codec.lineupFrom(data['home'] as Map<String, dynamic>),
          awayLineup: codec.lineupFrom(data['away'] as Map<String, dynamic>),
          neutralVenue: data['neutral'] as bool? ?? false,
          knockout:
              knockout == null ? null : KnockoutContext(homeCarry: knockout[0] as int, awayCarry: knockout[1] as int),
          competition: data['competitionId'] as String,
        ),
      ),
      result,
    ));
  }

  for (final n in json['news'] as List) {
    c.news.add(NewsItem((n as List)[0] as int, n[1] as String));
  }

  SeasonSummary summary(Map<String, dynamic> s) {
    final verdict = s['verdict'] as Map<String, dynamic>;
    final growth = GrowthReport();
    final growthJson = s['growth'] as Map<String, dynamic>?;
    if (growthJson != null) {
      for (final e in (growthJson['ratingChange'] as Map).entries) {
        growth.ratingChange[refs.decode(e.key as String)] = (e.value as num).toDouble();
      }
      growth.retired.addAll([for (final id in growthJson['retired'] as List) refs.decode(id as String)]);
      growth.youth.addAll([for (final id in growthJson['youth'] as List) refs.decode(id as String)]);
    }
    final topScorer = s['topScorer'] as List?;
    return SeasonSummary(
      season: s['season'] as String,
      clubId: s['clubId'] as String,
      leagueId: s['leagueId'] as String,
      position: s['position'] as int,
      leagueSize: s['leagueSize'] as int,
      championId: s['championId'] as String,
      movements: [
        for (final m in s['movements'] as List)
          Movement(
            clubId: (m as List)[0] as String,
            fromLeagueId: m[1] as String,
            toLeagueId: m[2] as String,
            viaPlayoff: m[3] as bool,
          ),
      ],
      europe: s['europe'] as String?,
      europeanWinners: _holdersFromJson(s['winners']),
      topScorer: topScorer == null ? null : (refs.decode(topScorer[0] as String), topScorer[1] as int),
      financialResult: s['financialResult'] as int,
      verdict: BoardVerdict(
        expected: verdict['expected'] as int,
        actual: verdict['actual'] as int,
        confidence: verdict['confidence'] as int,
        change: verdict['change'] as int,
        fired: verdict['fired'] as bool,
        message: verdict['message'] as String,
      ),
      leftOnFree: [for (final id in s['leftOnFree'] as List? ?? const []) refs.decode(id as String)],
      emergencySignings: [for (final id in s['emergencySignings'] as List? ?? const []) refs.decode(id as String)],
      growth: growth,
      jobOffers: List<String>.from(s['jobOffers'] as List),
    );
  }

  for (final s in json['history'] as List) {
    c.history.add(summary(s as Map<String, dynamic>));
  }
  if (json['lastSummary'] case final Map<String, dynamic> last) {
    c.lastSummary = summary(last);
    c.history.add(c.lastSummary!);
  }

  c.seasonNumber = json['seasonNumber'] as int;
  c.boardConfidence = json['boardConfidence'] as int;
  c.expectedPosition = json['expectedPosition'] as int;
  c.week = json['week'] as int;
  c._europeDone = json['europeDone'] as bool;
  c._prizeMoneyPaid = json['prizeMoneyPaid'] as int;
  c._nextRankings = _rankingsFromJson(json['nextRankings']);
  c._holders = _holdersFromJson(json['holders']);
  c._pending = null;
  c._userResult = null;
  return c;
}
