import 'dart:math';

import '../model/club.dart';
import '../model/league.dart';
import '../model/player.dart';

enum LedgerKind {
  matchday('Bilet geliri', true),
  broadcast('Yayın geliri', true),
  sponsorship('Sponsorluk', true),
  prizeMoney('Avrupa primleri', true),
  transferIn('Satış gelirleri', true),
  transferOut('Transfer harcamaları', false),
  playerWages('Oyuncu maaşları', false),
  staffWages('Personel maaşları', false),
  maintenance('Tesis bakımı', false),
  construction('Tesis yatırımı', false);

  const LedgerKind(this.displayName, this.income);

  final String displayName;
  final bool income;
}

class LedgerEntry {
  const LedgerEntry({required this.week, required this.kind, required this.amount, this.note});

  final int week;
  final LedgerKind kind;
  final int amount;
  final String? note;
}

class Finances {
  Finances({required this.balance});

  int balance;
  final List<LedgerEntry> ledger = [];

  void record(int week, LedgerKind kind, int amount, {String? note}) {
    if (amount == 0) return;
    final signed = kind.income ? amount.abs() : -amount.abs();
    balance += signed;
    ledger.add(LedgerEntry(week: week, kind: kind, amount: signed, note: note));
  }

  Map<LedgerKind, int> totals() {
    final totals = <LedgerKind, int>{};
    for (final entry in ledger) {
      totals[entry.kind] = (totals[entry.kind] ?? 0) + entry.amount;
    }
    return totals;
  }

  int get seasonResult => ledger.fold(0, (sum, e) => sum + e.amount);

  void startSeason() => ledger.clear();
}

abstract final class FinanceRules {
  static const weeksPerSeason = 47;
  static const homeMatchesBasis = 17;

  static const _leagueBroadcast = {
    'en1': 110000000,
    'es1': 55000000,
    'de1': 50000000,
    'it1': 50000000,
    'fr1': 30000000,
    'sa1': 18000000,
    'tr1': 14000000,
    'en2': 9000000,
    'pt1': 10000000,
    'nl1': 10000000,
    'be1': 9000000,
    'us1': 9000000,
    'mx1': 8000000,
  };

  static int seasonBroadcast(League league, Club club) {
    final base = _leagueBroadcast[league.id] ??
        switch (league.tier) {
          1 => 6000000,
          2 => league.id == 'tr2' ? 2500000 : 3000000,
          _ => 1000000,
        };
    return (base * (0.4 + 0.6 * club.reputation / 20)).round();
  }

  static int seasonSponsorship(Club club) => 40000 * club.reputation * club.reputation;

  static double attendanceShare(Club club) => (0.35 + 0.035 * club.reputation).clamp(0.3, 0.98);

  static int ticketPrice(Club club) => 4 + club.reputation;

  static int matchdayRevenue(Club club, {bool european = false}) {
    final capacity = club.capacity ?? 10000;
    final revenue = capacity * attendanceShare(club) * ticketPrice(club) * (european ? 1.6 : 1.0);
    return revenue.round();
  }

  static int weeklyPlayerWages(Iterable<Player> squad) => squad.fold(0, (sum, p) => sum + p.wage);

  static int initialBalance(Club club, int squadValue) => (0.08 * squadValue + 1000000 * club.reputation).round();

  static int estimatedWeeklyIncome(League league, Club club) {
    final perSeason =
        seasonBroadcast(league, club) + seasonSponsorship(club) + matchdayRevenue(club) * homeMatchesBasis;
    return perSeason ~/ weeksPerSeason;
  }

  static int wageCeiling(League league, Club club, int currentWages) =>
      max((currentWages * 1.1).round(), (estimatedWeeklyIncome(league, club) * 0.75).round());
}
