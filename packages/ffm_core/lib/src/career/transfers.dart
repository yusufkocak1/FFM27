import 'dart:math';

import '../model/club.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/world.dart';
import 'finance.dart';
import 'valuation.dart';

enum BidOutcome { accepted, countered, rejected }

class BidResponse {
  const BidResponse(this.outcome, this.message, {this.fee});

  final BidOutcome outcome;
  final String message;
  final int? fee;
}

class TransferRecord {
  const TransferRecord({
    required this.week,
    required this.player,
    required this.fromClubId,
    required this.toClubId,
    required this.fee,
  });

  final int week;
  final Player player;
  final String fromClubId;
  final String toClubId;
  final int fee;
}

class IncomingOffer {
  IncomingOffer({required this.player, required this.buyerId, required this.fee, required this.week});

  final Player player;
  final String buyerId;
  final int fee;
  final int week;
}

abstract final class TransferRules {
  static const minSquad = 18;
  static const minUserSquad = 16;
  static const maxSquad = 36;
  static const minGoalkeepers = 2;
  static const maxContractYears = 5;
  static const offerLifetime = 2;

  static bool isWindowOpen(int week) => week <= 9 || (week >= 27 && week <= 31);

  static bool isSummerWindow(int week) => week <= 9;
}

class TransferMarket {
  TransferMarket({required this.world, required this.random, required this.userClubId, required this.finances});

  final World world;
  final Random random;
  String userClubId;
  final Finances finances;
  final List<TransferRecord> history = [];
  final List<IncomingOffer> incoming = [];
  final Map<Player, int> listed = {};
  final Map<Player, int> agreedFees = {};
  final Map<String, double> _strengthCache = {};
  double budgetFactor = 1.0;

  Club get userClub => world.clubs[userClubId]!;

  double rating(Player player) => world.weights.best(player);

  int ageOf(Player player) => player.ageOn(world.seasonStart);

  int contractYearsLeft(Player player) => player.contractUntil.year - world.seasonStart.year;

  double clubStrength(String clubId) => _strengthCache.putIfAbsent(clubId, () {
        final ratings = world.squad(clubId).map(rating).toList()..sort((a, b) => b.compareTo(a));
        final top = ratings.take(14).toList();
        return top.isEmpty ? 0 : top.reduce((a, b) => a + b) / top.length;
      });

  void invalidateStrength() => _strengthCache.clear();

  int askingPrice(Player player) {
    if (player.clubId == World.freeAgentsId) return 0;
    final squad = [...world.squad(player.clubId)]..sort((a, b) => rating(b).compareTo(rating(a)));
    final rank = squad.indexOf(player);
    final importance = rank < 5
        ? 1.6
        : rank < 11
            ? 1.35
            : rank < 18
                ? 1.1
                : 0.9;
    final years = contractYearsLeft(player);
    final contract = years <= 0
        ? 0.5
        : years == 1
            ? 0.75
            : 1.0;
    return Valuation.roundMoney(player.value * importance * contract);
  }

  bool _canLose(String clubId, Player player, int minimum) {
    final squad = world.squad(clubId);
    if (squad.length <= minimum) return false;
    if (player.isGoalkeeper && squad.where((p) => p.isGoalkeeper).length <= TransferRules.minGoalkeepers) return false;
    return true;
  }

  BidResponse bid(Player player, int fee) {
    if (player.clubId == userClubId) return const BidResponse(BidOutcome.rejected, 'Bu oyuncu zaten senin');
    if (player.clubId == World.freeAgentsId) {
      agreedFees[player] = 0;
      return const BidResponse(BidOutcome.accepted, 'Serbest oyuncu, sözleşme görüşmesine geçebilirsin', fee: 0);
    }
    if (fee > finances.balance) return const BidResponse(BidOutcome.rejected, 'Bu teklif için kasada yeterli para yok');
    final seller = world.clubs[player.clubId]!;
    if (!_canLose(seller.id, player, TransferRules.minSquad)) {
      return BidResponse(BidOutcome.rejected, '${seller.name} kadrosu dar olduğu için satmıyor');
    }
    final asking = askingPrice(player);
    if (fee >= asking) {
      agreedFees[player] = fee;
      return BidResponse(BidOutcome.accepted, '${seller.name} teklifi kabul etti', fee: fee);
    }
    if (fee >= asking * 0.75) {
      return BidResponse(BidOutcome.countered, '${seller.name} ${_money(asking)} istiyor', fee: asking);
    }
    return BidResponse(BidOutcome.rejected, '${seller.name} teklifi ciddi bulmadı');
  }

  int wageDemand(Player player) {
    final buyer = userClub;
    final model = Valuation.wage(rating(player), ageOf(player));
    if (player.clubId == World.freeAgentsId) return Valuation.roundWage(max(player.wage, model) * 1.2);
    final seller = world.clubs[player.clubId]!;
    final factor = 1.15 + 0.06 * max(0, seller.reputation - buyer.reputation);
    return Valuation.roundWage(max(player.wage, model * 0.8) * factor);
  }

  String? refusalReason(Player player) {
    if (player.clubId == World.freeAgentsId) return null;
    final seller = world.clubs[player.clubId]!;
    if (seller.reputation - userClub.reputation >= 5) return '${player.name} daha küçük bir kulübe gitmek istemiyor';
    return null;
  }

  int get weeklyWages => world.squad(userClubId).fold(0, (sum, p) => sum + p.wage);

  int wageBudget = 0;

  void setWageBudget() {
    final league = world.leagues[userClub.leagueId]!;
    wageBudget = (FinanceRules.wageCeiling(league, userClub, weeklyWages) * budgetFactor).round();
  }

  int wageCeiling() => wageBudget;

  String? signBlocker(Player player, {required int wage, required int years, required int week}) {
    final fee = agreedFees[player];
    if (fee == null) return 'Önce kulübüyle bonservis anlaşması gerekli';
    if (player.clubId != World.freeAgentsId && !TransferRules.isWindowOpen(week)) return 'Transfer dönemi kapalı';
    if (world.squad(userClubId).length >= TransferRules.maxSquad) {
      return 'Kadro dolu (en çok ${TransferRules.maxSquad})';
    }
    if (years < 1 || years > TransferRules.maxContractYears) {
      return 'Sözleşme 1–${TransferRules.maxContractYears} yıl olmalı';
    }
    final refusal = refusalReason(player);
    if (refusal != null) return refusal;
    if (wage < wageDemand(player)) return '${player.name} en az ${_money(wageDemand(player))}/hafta istiyor';
    if (finances.balance < fee) return 'Bütçe yetersiz';
    if (weeklyWages + wage > wageCeiling()) return 'Maaş bütçesi aşılıyor (tavan ${_money(wageCeiling())}/hafta)';
    return null;
  }

  bool sign(Player player, {required int wage, required int years, required int week}) {
    if (signBlocker(player, wage: wage, years: years, week: week) != null) return false;
    final fee = agreedFees.remove(player)!;
    finances.record(week, LedgerKind.transferOut, fee, note: player.name);
    _move(player, userClubId, fee: fee, week: week);
    player
      ..wage = wage
      ..contractUntil = DateTime(world.seasonStart.year + years, 6, 30);
    listed.remove(player);
    return true;
  }

  void list(Player player, int price) => listed[player] = price;

  void unlist(Player player) => listed.remove(player);

  String? acceptBlocker(IncomingOffer offer, int week) {
    if (!TransferRules.isWindowOpen(week)) return 'Transfer dönemi kapalı';
    if (offer.player.clubId != userClubId) return 'Oyuncu artık kadroda değil';
    if (!_canLose(userClubId, offer.player, TransferRules.minUserSquad)) return 'Kadro çok daralır';
    return null;
  }

  bool accept(IncomingOffer offer, int week) {
    if (acceptBlocker(offer, week) != null) return false;
    finances.record(week, LedgerKind.transferIn, offer.fee, note: offer.player.name);
    _move(offer.player, offer.buyerId, fee: offer.fee, week: week);
    incoming.removeWhere((o) => o.player == offer.player);
    listed.remove(offer.player);
    return true;
  }

  void reject(IncomingOffer offer) => incoming.remove(offer);

  int releaseCost(Player player, int week) {
    final weeksLeft = max(0, player.contractUntil.difference(_dateOf(week)).inDays ~/ 7);
    return (player.wage * weeksLeft * 0.5).round();
  }

  String? releaseBlocker(Player player, int week) {
    if (!_canLose(userClubId, player, TransferRules.minUserSquad)) return 'Kadro çok daralır';
    if (finances.balance < releaseCost(player, week)) return 'Tazminat için bütçe yetersiz';
    return null;
  }

  bool release(Player player, int week) {
    if (releaseBlocker(player, week) != null) return false;
    finances.record(week, LedgerKind.playerWages, releaseCost(player, week), note: '${player.name} fesih');
    _move(player, World.freeAgentsId, fee: 0, week: week);
    listed.remove(player);
    return true;
  }

  int renewalDemand(Player player) {
    final model = Valuation.wage(rating(player), ageOf(player) + 1);
    return Valuation.roundWage(max(player.wage * 1.1, model));
  }

  bool renew(Player player, {required int wage, required int years}) {
    if (player.clubId != userClubId || wage < renewalDemand(player)) return false;
    if (years < 1 || years > TransferRules.maxContractYears) return false;
    player
      ..wage = wage
      ..contractUntil = DateTime(world.seasonStart.year + years, 6, 30);
    return true;
  }

  void advanceWeek(int week) {
    incoming.removeWhere((o) => week - o.week >= TransferRules.offerLifetime || o.player.clubId != userClubId);
    if (!TransferRules.isWindowOpen(week)) return;
    invalidateStrength();
    _generateOffers(week);
    _aiTransfers(week, moves: TransferRules.isSummerWindow(week) ? 30 : 12);
  }

  void _generateOffers(int week) {
    for (final player in world.squad(userClubId)) {
      if (incoming.any((o) => o.player == player)) continue;
      final asking = listed[player];
      final chance = asking != null ? 0.45 : 0.035;
      if (random.nextDouble() >= chance) continue;
      final buyer = _buyerFor(player);
      if (buyer == null) continue;
      final base = asking ?? (askingPrice(player) * 1.15).round();
      final fee = Valuation.roundMoney(base * (0.8 + 0.3 * random.nextDouble()));
      incoming.add(IncomingOffer(player: player, buyerId: buyer.id, fee: fee, week: week));
    }
  }

  Club? _buyerFor(Player player) {
    final r = rating(player);
    final candidates = [
      for (final club in world.clubs.values)
        if (club.id != userClubId &&
            world.squad(club.id).length < TransferRules.maxSquad &&
            (clubStrength(club.id) - r).abs() < 1.6)
          club,
    ];
    if (candidates.isEmpty) return null;
    return candidates[random.nextInt(candidates.length)];
  }

  void _aiTransfers(int week, {required int moves}) {
    final clubs = world.clubs.values.where((c) => c.id != userClubId).toList();
    final byPosition = <Position, List<Player>>{};
    for (final player in world.players.values) {
      if (player.clubId == userClubId) continue;
      byPosition.putIfAbsent(player.primaryPosition, () => []).add(player);
    }
    for (var i = 0; i < moves; i++) {
      final buyer = clubs[random.nextInt(clubs.length)];
      final squad = world.squad(buyer.id);
      if (squad.length >= TransferRules.maxSquad) continue;
      final position = Position.values[random.nextInt(Position.values.length)];
      final current = squad.where((p) => p.positions.contains(position)).map(rating).fold(0.0, max);
      final budget = 0.15 * squad.fold(0, (sum, p) => sum + p.value) + 2000000 * buyer.reputation;
      final strength = clubStrength(buyer.id);
      final pool = byPosition[position] ?? const [];
      Player? best;
      var bestRating = current + 0.4;
      for (var k = 0; k < 80 && pool.isNotEmpty; k++) {
        final candidate = pool[random.nextInt(pool.length)];
        if (candidate.clubId == buyer.id) continue;
        final r = rating(candidate);
        if (r <= bestRating || r > strength + 2.5) continue;
        if (candidate.clubId != World.freeAgentsId) {
          if (clubStrength(candidate.clubId) > strength + 0.6) continue;
          if (!_canLose(candidate.clubId, candidate, TransferRules.minSquad + 2)) continue;
          if (askingPrice(candidate) > budget) continue;
        }
        best = candidate;
        bestRating = r;
      }
      if (best == null) continue;
      final fee = askingPrice(best);
      _move(best, buyer.id, fee: fee, week: week);
      best
        ..wage = max(best.wage, Valuation.wage(rating(best), ageOf(best)))
        ..contractUntil = DateTime(world.seasonStart.year + 2 + random.nextInt(3), 6, 30);
      if (world.squad(buyer.id).length > TransferRules.maxSquad - 2) _releaseWeakest(buyer.id, week);
    }
  }

  void _releaseWeakest(String clubId, int week) {
    final squad = [...world.squad(clubId)]..sort((a, b) => rating(a).compareTo(rating(b)));
    for (final player in squad) {
      if (!player.isGoalkeeper || squad.where((p) => p.isGoalkeeper).length > TransferRules.minGoalkeepers + 1) {
        _move(player, World.freeAgentsId, fee: 0, week: week);
        return;
      }
    }
  }

  void _move(Player player, String toClubId, {required int fee, required int week}) {
    final from = player.clubId;
    world.movePlayer(player, toClubId);
    _strengthCache
      ..remove(from)
      ..remove(toClubId);
    agreedFees.remove(player);
    if (from != World.freeAgentsId || toClubId != World.freeAgentsId) {
      history.add(TransferRecord(week: week, player: player, fromClubId: from, toClubId: toClubId, fee: fee));
    }
  }

  DateTime _dateOf(int week) => world.seasonStart.add(Duration(days: 7 * (week - 1)));

  static String _money(int amount) =>
      amount >= 1000000 ? '€${(amount / 1000000).toStringAsFixed(1)}M' : '€${(amount / 1000).round()}K';
}
