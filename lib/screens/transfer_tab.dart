import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../game/market_filter.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';
import 'market_filter_sheet.dart';
import 'player_sheet.dart';

class TransferTab extends StatelessWidget {
  const TransferTab({super.key});

  @override
  Widget build(BuildContext context) {
    final career = GameScope.of(context).career!;
    final offers = career.market.incoming.length;
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          _WindowBanner(career: career),
          TabBar(
            tabs: [
              const Tab(text: 'Pazar'),
              Tab(text: offers > 0 ? 'Teklifler ($offers)' : 'Teklifler'),
              const Tab(text: 'Hareketler'),
            ],
          ),
          const Expanded(child: TabBarView(children: [_MarketView(), _OffersView(), _MovesView()])),
        ],
      ),
    );
  }
}

class _WindowBanner extends StatelessWidget {
  const _WindowBanner({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final open = career.transferWindowOpen;
    final market = career.market;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(open ? Icons.lock_open : Icons.lock_outline, color: open ? AppColors.green : AppColors.orange),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      open ? 'Transfer dönemi açık' : 'Transfer dönemi kapalı',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      open
                          ? (career.week <= 9 ? '9. haftaya kadar' : '31. haftaya kadar')
                          : (career.week < 27
                                ? '27. haftada açılır · serbest oyuncular her zaman'
                                : 'Sezon sonunda açılır'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(money(career.finances.balance), style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    'Maaş ${money(market.weeklyWages)}/${money(market.wageCeiling())}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarketView extends StatefulWidget {
  const _MarketView();

  @override
  State<_MarketView> createState() => _MarketViewState();
}

class _MarketViewState extends State<_MarketView> {
  static const shownLimit = 60;

  final filter = MarketFilter();
  final search = MarketSearch();

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final results = search.run(career, filter);
    final theme = Theme.of(context);
    final active = filter.activeCount;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Oyuncu ara',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: theme.cardTheme.color,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                onChanged: (v) => setState(() => filter.query = v),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: active > 0,
              label: Text('$active'),
              child: IconButton.filledTonal(
                tooltip: 'Detaylı arama',
                icon: const Icon(Icons.tune),
                onPressed: () => showMarketFilterSheet(
                  context,
                  career: career,
                  filter: filter,
                  count: () => search.run(career, filter).length,
                  onChanged: () => setState(() {}),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final p in [null, ...Position.values])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(p == null ? 'Tümü' : positionLabels[p]!),
                    selected: filter.position == p,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => filter.position = p),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${results.length} oyuncu · ${filter.sort.label} ${filter.ascending ? '↑' : '↓'}'
                  '${results.length > shownLimit ? ' · ilk $shownLimit' : ''}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (active > 0)
                TextButton(onPressed: () => setState(filter.reset), child: const Text('Filtreleri temizle')),
            ],
          ),
        ),
        Card(
          child: Column(
            children: [
              for (final player in results.take(shownLimit))
                ListTile(
                  dense: true,
                  leading: SizedBox(width: 36, child: Text(positionLabels[player.primaryPosition]!)),
                  title: Text(player.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${clubName(world, player.clubId)} · ${ageOf(world, player)} yaş · ${money(player.value)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Pill(scoutedLabel(career, player)),
                  onTap: () => showPlayerSheet(context, controller, player),
                ),
              if (results.isEmpty) const ListTile(title: Text('Bu ölçütlerde oyuncu yok')),
            ],
          ),
        ),
      ],
    );
  }
}

class _OffersView extends StatelessWidget {
  const _OffersView();

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final market = career.market;
    final agreed = market.agreedFees.entries.where((e) => e.key.clubId != career.userClubId).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      children: [
        SectionCard(
          title: 'Gelen teklifler',
          children: [
            if (market.incoming.isEmpty)
              const ListTile(dense: true, title: Text('Şu an teklif yok. Satış listesine oyuncu koyabilirsin.')),
            for (final offer in market.incoming)
              ListTile(
                title: Text('${offer.player.name} · ${money(offer.fee)}'),
                subtitle: Text('${clubName(world, offer.buyerId)} · değeri ${money(offer.player.value)}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Reddet',
                      icon: const Icon(Icons.close, color: AppColors.loss),
                      onPressed: () {
                        market.reject(offer);
                        controller.refresh();
                      },
                    ),
                    IconButton(
                      tooltip: 'Kabul et',
                      icon: const Icon(Icons.check_circle, color: AppColors.green),
                      onPressed: () {
                        final blocker = market.acceptBlocker(offer, career.week);
                        if (blocker != null) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(blocker)));
                          return;
                        }
                        market.accept(offer, career.week);
                        controller.refresh();
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: 'Satış listen',
          children: [
            if (market.listed.isEmpty)
              const ListTile(dense: true, title: Text('Kadro sekmesinde bir oyuncuya dokunarak listeye koyabilirsin.')),
            for (final entry in market.listed.entries)
              ListTile(
                dense: true,
                title: Text(entry.key.name),
                subtitle: Text('İstenen ${money(entry.value)}'),
                onTap: () => showPlayerSheet(context, controller, entry.key),
              ),
          ],
        ),
        if (agreed.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Anlaşılan bonservisler',
            children: [
              for (final entry in agreed)
                ListTile(
                  dense: true,
                  title: Text(entry.key.name),
                  subtitle: Text('${clubName(world, entry.key.clubId)} · ${money(entry.value)} · sözleşme bekliyor'),
                  onTap: () => showPlayerSheet(context, controller, entry.key),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _MovesView extends StatelessWidget {
  const _MovesView();

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final moves = career.market.history.where((r) => r.toClubId != World.freeAgentsId).toList().reversed.toList();
    final own = moves.where((r) => r.fromClubId == career.userClubId || r.toClubId == career.userClubId).toList();
    final big = [...moves]..sort((a, b) => b.fee.compareTo(a.fee));
    Widget line(TransferRecord r) => ListTile(
      dense: true,
      title: Text(r.player.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${clubName(world, r.fromClubId)} → ${clubName(world, r.toClubId)} · hafta ${r.week}'),
      trailing: Text(r.fee == 0 ? 'bedelsiz' : money(r.fee)),
      onTap: () => showPlayerSheet(context, controller, r.player),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      children: [
        SectionCard(
          title: 'Senin transferlerin',
          children: [
            if (own.isEmpty) const ListTile(dense: true, title: Text('Henüz yok')),
            for (final r in own) line(r),
          ],
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: 'Dönemin en pahalıları',
          children: [
            if (big.isEmpty) const ListTile(dense: true, title: Text('Henüz transfer yok')),
            for (final r in big.take(20)) line(r),
          ],
        ),
      ],
    );
  }
}
