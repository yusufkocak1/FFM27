import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void playSeason(Career career) {
  while (true) {
    final match = career.nextUserMatch();
    if (match == null) break;
    career.completeUserMatch(career.quickPlay(match));
  }
}

void main() {
  test('two seasons keep leagues, squads and finances consistent', () {
    final world = loadWorld();
    final sizes = {for (final l in world.leagues.values) l.id: l.clubIds.length};
    final career = Career(world: world, userClubId: 'kasimpasa', random: Random(11));
    final startBalance = career.finances.balance;
    playSeason(career);
    final summary = career.endSeason();
    expect(world.season, '2027-28');
    for (final l in world.leagues.values) {
      expect(l.clubIds.length, sizes[l.id], reason: l.id);
      for (final id in l.clubIds) {
        expect(world.clubs[id]!.leagueId, l.id);
      }
    }
    expect(summary.movements.where((m) => m.fromLeagueId == 'tr1'), hasLength(3));
    expect(summary.movements.where((m) => m.fromLeagueId == 'tr2'), hasLength(3));
    expect(summary.growth.youth, isNotEmpty);
    expect(summary.growth.retired, isNotEmpty);
    for (final club in world.clubs.values) {
      if (club.id == career.userClubId) continue;
      final squad = world.squad(club.id);
      expect(squad.length, greaterThanOrEqualTo(SeasonEndRules.minSquad), reason: club.id);
      expect(squad.where((p) => p.isGoalkeeper).length, greaterThanOrEqualTo(2), reason: club.id);
    }
    expect(career.market.history, isNotEmpty);
    expect(career.finances.ledger.where((e) => e.kind == LedgerKind.matchday), isNotEmpty);
    expect(career.finances.balance, isNot(startBalance));

    if (career.phase == CareerPhase.unemployed) career.takeJob(summary.jobOffers.first);
    career.startNextSeason();
    expect(career.week, 1);
    expect(career.userMatches, isEmpty);
    playSeason(career);
    expect(career.league.table.row(career.userClubId).played, career.league.rounds);
    career.endSeason();
    expect(world.season, '2028-29');
  });

  test('buying and selling through the market', () {
    final world = loadWorld();
    final career = Career(world: world, userClubId: 'fenerbahce', random: Random(3));
    final market = career.market;
    final target = world.squad('kasimpasa').reduce((a, b) => world.weights.best(a) > world.weights.best(b) ? a : b);
    final asking = market.askingPrice(target);
    expect(market.bid(target, asking ~/ 3).outcome, BidOutcome.rejected);
    final counter = market.bid(target, (asking * 0.8).round());
    expect(counter.outcome, BidOutcome.countered);
    expect(market.bid(target, counter.fee!).outcome, BidOutcome.accepted);
    final demand = market.wageDemand(target);
    expect(market.signBlocker(target, wage: demand - 500, years: 3, week: 1), isNotNull);
    final balance = career.finances.balance;
    expect(market.signBlocker(target, wage: demand, years: 3, week: 1), isNull);
    expect(market.sign(target, wage: demand, years: 3, week: 1), isTrue);
    expect(target.clubId, 'fenerbahce');
    expect(career.finances.balance, balance - counter.fee!);
    expect(market.signBlocker(target, wage: demand, years: 3, week: 15), isNotNull);

    final seller = world.squad('fenerbahce').last;
    market.list(seller, 1000000);
    for (var w = 1; w <= 8 && market.incoming.where((o) => o.player == seller).isEmpty; w++) {
      market.advanceWeek(w);
    }
    final offer = market.incoming.firstWhere((o) => o.player == seller);
    expect(market.accept(offer, 5), isTrue);
    expect(seller.clubId, offer.buyerId);
  });

  test('facility upgrades take time and money', () {
    final world = loadWorld();
    final career = Career(world: world, userClubId: 'kasimpasa', random: Random(1));
    final dev = career.development;
    final level = DevelopmentRules.level(career.club, Facility.training);
    final balance = career.finances.balance;
    expect(dev.startUpgrade(Facility.training, 1), isTrue);
    expect(career.finances.balance, balance - DevelopmentRules.upgradeCost(level + 1));
    expect(dev.upgradeBlocker(Facility.training), isNotNull);
    for (var w = 1; w <= DevelopmentRules.upgradeWeeks(level + 1); w++) {
      dev.advanceWeek(w);
    }
    expect(DevelopmentRules.level(career.club, Facility.training), level + 1);
    expect(dev.projects, isEmpty);
  });
}
