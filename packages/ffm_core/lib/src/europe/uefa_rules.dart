enum CompetitionType {
  championsLeague('ucl', 'Şampiyonlar Ligi', pots: 4, opponentsPerPot: 2, leaguePhaseMatchdays: 8),
  europaLeague('uel', 'Avrupa Ligi', pots: 4, opponentsPerPot: 2, leaguePhaseMatchdays: 8),
  conferenceLeague('uecl', 'Konferans Ligi', pots: 6, opponentsPerPot: 1, leaguePhaseMatchdays: 6);

  const CompetitionType(this.id, this.displayName,
      {required this.pots, required this.opponentsPerPot, required this.leaguePhaseMatchdays});

  final String id;
  final String displayName;
  final int pots;
  final int opponentsPerPot;
  final int leaguePhaseMatchdays;

  static const leaguePhaseClubs = 36;

  CompetitionType? get lower => switch (this) {
        championsLeague => europaLeague,
        europaLeague => conferenceLeague,
        conferenceLeague => null,
      };
}

enum Stage {
  qualifying('Eleme play-off turu'),
  leaguePhase('Lig aşaması'),
  knockoutPlayoff('Son 16 play-off'),
  roundOf16('Son 16'),
  quarterFinal('Çeyrek final'),
  semiFinal('Yarı final'),
  finalMatch('Final');

  const Stage(this.displayName);

  final String displayName;

  bool get isKnockout => index >= knockoutPlayoff.index;
}

class AccessSlot {
  const AccessSlot(this.fromRank, this.toRank, this.clubs);

  final int fromRank;
  final int toRank;
  final int clubs;
}

class AccessList {
  const AccessList({required this.direct, required this.qualifying});

  final List<AccessSlot> direct;
  final List<AccessSlot> qualifying;
}

class PrizeTable {
  const PrizeTable({
    required this.participation,
    required this.win,
    required this.draw,
    required this.knockoutPlayoff,
    required this.roundOf16,
    required this.quarterFinal,
    required this.semiFinal,
    required this.finalist,
    required this.winner,
  });

  final int participation;
  final int win;
  final int draw;
  final int knockoutPlayoff;
  final int roundOf16;
  final int quarterFinal;
  final int semiFinal;
  final int finalist;
  final int winner;

  int forReaching(Stage stage) => switch (stage) {
        Stage.knockoutPlayoff => knockoutPlayoff,
        Stage.roundOf16 => roundOf16,
        Stage.quarterFinal => quarterFinal,
        Stage.semiFinal => semiFinal,
        Stage.finalMatch => finalist,
        _ => 0,
      };
}

class CoefficientPoints {
  const CoefficientPoints({required this.leaguePhaseBonus, required this.roundBonus});

  static const win = 2.0;
  static const draw = 1.0;
  static const qualifyingWin = 1.0;
  static const qualifyingDraw = 0.5;

  final double leaguePhaseBonus;
  final double roundBonus;
}

class UefaRules {
  static const europeanPerformanceSpots = 2;
  static const yellowCardsForBan = 3;

  static const accessLists = {
    CompetitionType.championsLeague: AccessList(
      direct: [AccessSlot(1, 4, 4), AccessSlot(5, 5, 3), AccessSlot(6, 6, 2), AccessSlot(7, 10, 1)],
      qualifying: [AccessSlot(5, 10, 1), AccessSlot(11, 30, 1)],
    ),
    CompetitionType.europaLeague: AccessList(
      direct: [AccessSlot(1, 4, 2), AccessSlot(5, 9, 1)],
      qualifying: [AccessSlot(5, 10, 1), AccessSlot(11, 30, 1)],
    ),
    CompetitionType.conferenceLeague: AccessList(
      direct: [AccessSlot(1, 6, 1)],
      qualifying: [AccessSlot(7, 10, 1), AccessSlot(11, 30, 1)],
    ),
  };

  static const prizes = {
    CompetitionType.championsLeague: PrizeTable(
      participation: 18620000,
      win: 2100000,
      draw: 700000,
      knockoutPlayoff: 1000000,
      roundOf16: 11000000,
      quarterFinal: 12500000,
      semiFinal: 15000000,
      finalist: 18500000,
      winner: 6500000,
    ),
    CompetitionType.europaLeague: PrizeTable(
      participation: 4310000,
      win: 450000,
      draw: 150000,
      knockoutPlayoff: 300000,
      roundOf16: 1750000,
      quarterFinal: 3000000,
      semiFinal: 5000000,
      finalist: 7000000,
      winner: 6000000,
    ),
    CompetitionType.conferenceLeague: PrizeTable(
      participation: 3170000,
      win: 400000,
      draw: 133000,
      knockoutPlayoff: 100000,
      roundOf16: 800000,
      quarterFinal: 1300000,
      semiFinal: 2500000,
      finalist: 4000000,
      winner: 3000000,
    ),
  };

  static const coefficientPoints = {
    CompetitionType.championsLeague: CoefficientPoints(leaguePhaseBonus: 6, roundBonus: 1.5),
    CompetitionType.europaLeague: CoefficientPoints(leaguePhaseBonus: 3, roundBonus: 1),
    CompetitionType.conferenceLeague: CoefficientPoints(leaguePhaseBonus: 2, roundBonus: 0.5),
  };

  static const qualifyingWeeks = [7, 8];

  static const leaguePhaseWeeks = {
    CompetitionType.championsLeague: [11, 13, 16, 18, 21, 23, 29, 30],
    CompetitionType.europaLeague: [11, 13, 16, 18, 21, 23, 29, 30],
    CompetitionType.conferenceLeague: [13, 16, 18, 21, 23, 24],
  };

  static const knockoutWeeks = {
    Stage.knockoutPlayoff: [33, 34],
    Stage.roundOf16: [36, 37],
    Stage.quarterFinal: [40, 41],
    Stage.semiFinal: [43, 44],
  };

  static const finalWeek = {
    CompetitionType.championsLeague: 47,
    CompetitionType.europaLeague: 46,
    CompetitionType.conferenceLeague: 46,
  };

  static const associationSeeds = {
    'England': 115.0,
    'Italy': 99.0,
    'Spain': 93.0,
    'Germany': 87.0,
    'France': 72.0,
    'Netherlands': 64.0,
    'Portugal': 63.0,
    'Belgium': 56.0,
    'Türkiye': 48.0,
    'Czech Republic': 47.0,
    'Greece': 44.0,
    'Poland': 41.0,
    'Norway': 40.0,
    'Austria': 35.0,
    'Switzerland': 33.0,
    'Scotland': 32.0,
    'Sweden': 30.0,
    'Cyprus': 29.0,
    'Croatia': 28.0,
    'Romania': 26.0,
    'Hungary': 25.0,
    'Ukraine': 24.0,
    'Azerbaijan': 23.0,
    'Bulgaria': 22.0,
  };

  static const clubSeeds = {
    'real-madrid': 143.0,
    'manchester-city': 137.0,
    'fc-bayern-munchen': 136.0,
    'liverpool': 125.0,
    'paris-sg': 125.0,
    'inter': 116.0,
    'chelsea': 113.0,
    'borussia-dortmund': 109.0,
    'fc-barcelona': 103.0,
    'arsenal': 103.0,
    'leverkusen': 93.0,
    'atletico-de-madrid': 92.0,
    'sl-benfica': 90.0,
    'man-utd': 89.0,
    'atalanta': 88.0,
    'as-roma': 87.0,
    'rb-leipzig': 82.0,
    'spurs': 81.0,
    'fc-porto': 77.0,
    'villarreal-cf': 76.0,
    'sporting-cp': 75.0,
    'west-ham': 74.0,
    'frankfurt': 73.0,
    'juventus': 73.0,
    'club-brugge': 69.0,
    'olympiacos-fc': 67.0,
    'ajax': 67.0,
    'ac-milan': 66.0,
    'fiorentina': 66.0,
    'rangers': 65.0,
    'psv': 63.0,
    'lazio': 63.0,
    'feyenoord': 62.0,
    'fenerbahce': 60.0,
    'sevilla-fc': 60.0,
    'ssc-napoli': 59.0,
    'om': 58.0,
    'shakhtar-donetsk': 57.0,
    'rb-salzburg': 56.0,
    'slavia-praha': 53.0,
    'fk-bodo-glimt': 53.0,
    'losc-lille': 53.0,
    'galatasaray': 52.0,
    'real-betis': 52.0,
    'aston-villa': 52.0,
    'ol': 52.0,
    'real-sociedad': 51.0,
    'az': 50.0,
    'dinamo-zagreb': 50.0,
    'athletic-club': 48.0,
    'sc-braga': 48.0,
    'r-union-st-g': 47.0,
    'f-c-kobenhavn': 46.0,
    'paok-fc': 45.0,
    'bsc-young-boys': 45.0,
    'viktoria-plzen': 44.0,
    'pfc-ludogorets': 42.0,
    'qarabag-fk': 42.0,
    'celtic': 41.0,
    'ferencvarosi-tc': 40.0,
    'fc-midtjylland': 40.0,
    'rsc-anderlecht': 40.0,
    'as-monaco': 40.0,
    'fc-basel-1893': 38.0,
    'sparta-praha': 38.0,
    'kaa-gent': 38.0,
    'fc-twente': 34.0,
    'molde-fk': 33.0,
    'legia-warszawa': 32.0,
    'sk-sturm-graz': 32.0,
    'besiktas': 30.0,
  };
}
