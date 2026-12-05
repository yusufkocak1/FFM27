import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/stars.dart';
import 'club_screen.dart';

Future<void> showPlayerSheet(BuildContext context, GameController controller, Player player) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListenableBuilder(
          listenable: controller,
          builder: (context, _) => _PlayerSheet(controller: controller, player: player, scroll: scroll),
        ),
      ),
    );

enum _Tone { success, warning, error, info }

class _Response {
  const _Response(this.tone, this.title, this.text, {this.actionLabel, this.onAction});

  final _Tone tone;
  final String title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
}

class _PlayerSheet extends StatefulWidget {
  const _PlayerSheet({required this.controller, required this.player, required this.scroll});

  final GameController controller;
  final Player player;
  final ScrollController scroll;

  @override
  State<_PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<_PlayerSheet> {
  _Response? response;

  GameController get controller => widget.controller;
  Player get player => widget.player;
  ScrollController get scroll => widget.scroll;

  void _respond(_Tone tone, String title, String text, {String? actionLabel, VoidCallback? onAction}) {
    if (!mounted) return;
    setState(() => response = _Response(tone, title, text, actionLabel: actionLabel, onAction: onAction));
  }

  @override
  Widget build(BuildContext context) {
    final career = controller.career!;
    final world = career.world;
    final theme = Theme.of(context);
    final own = player.clubId == career.userClubId;
    final market = career.market;
    final listedPrice = market.listed[player];
    final exact = own || DevelopmentRules.scoutingError(career.club) < 0.6;
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: theme.dividerColor, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(player.name, style: theme.textTheme.headlineSmall),
                  Text(
                    '${player.positions.map((p) => playerLabel(player, p)).join(', ')} · ${ageOf(world, player)} yaş'
                    '${player.nationality != null ? ' · ${player.nationality}' : ''}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (world.clubs.containsKey(player.clubId))
                    InkWell(
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        ClubScreen.open(navigator.context, player.clubId, controller: controller);
                      },
                      child: Text(
                        '${clubName(world, player.clubId)} ›',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Text(
                      clubName(world, player.clubId),
                      style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.green),
                    ),
                ],
              ),
            ),
            if (own || exact)
              RatingChip(bestRating(world, player))
            else
              Pill(scoutedLabel(career, player), icon: Icons.search),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _Fact(label: 'Değer', value: money(player.value)),
            ),
            Expanded(
              child: _Fact(label: 'Maaş', value: '${money(player.wage)}/hf'),
            ),
            Expanded(
              child: _Fact(label: 'Sözleşme', value: '${player.contractUntil.year}'),
            ),
          ],
        ),
        if (own) ...[const SizedBox(height: 14), _ConditionBar(condition: player.condition)],
        const SizedBox(height: 16),
        if (own) ..._ownActions(context, career, listedPrice) else ..._buyActions(context, career),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: response == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _ResponseCard(response: response!, onDismiss: () => setState(() => response = null)),
                ),
        ),
        const SizedBox(height: 16),
        Text('Özellikler', style: theme.textTheme.titleMedium),
        if (!exact) Text('Gözlem ağın geliştikçe değerler netleşir', style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        for (final entry in player.attributes.entries)
          _AttributeBar(label: attributeLabels[entry.key] ?? entry.key, value: entry.value, blurred: !exact),
      ],
    );
  }

  List<Widget> _ownActions(BuildContext context, Career career, int? listedPrice) {
    final market = career.market;
    final ending = contractEnding(career, player);
    return [
      if (ending)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Sözleşmesi sezon sonunda bitiyor. Yenilenmezse serbest kalır.',
            style: TextStyle(color: AppColors.loss, fontWeight: FontWeight.w600),
          ),
        ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.tonalIcon(
            icon: const Icon(Icons.edit_document),
            label: const Text('Sözleşme yenile'),
            onPressed: () => _renew(context, career),
          ),
          if (listedPrice == null)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.sell_outlined),
              label: const Text('Satış listesine koy'),
              onPressed: () async {
                final price = await askMoney(
                  context,
                  title: 'İstenen bonservis',
                  initial: player.value,
                  maximum: max(player.value * 3, 1000000),
                );
                if (price == null) return;
                market.list(player, price);
                controller.refresh();
              },
            )
          else
            FilledButton.tonalIcon(
              icon: const Icon(Icons.remove_shopping_cart_outlined),
              label: Text('Listeden çıkar (${money(listedPrice)})'),
              onPressed: () {
                market.unlist(player);
                controller.refresh();
              },
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: Text('Serbest bırak (${money(market.releaseCost(player, career.week))})'),
            onPressed: () async {
              final blocker = market.releaseBlocker(player, career.week);
              if (blocker != null) return _respond(_Tone.error, 'Serbest bırakılamadı', blocker);
              final ok = await _confirm(
                context,
                'Serbest bırak',
                '${player.name} ile sözleşme feshedilecek. Tazminat: ${money(market.releaseCost(player, career.week))}',
              );
              if (!ok || !context.mounted) return;
              market.release(player, career.week);
              controller.refresh();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    ];
  }

  Future<void> _renew(BuildContext context, Career career) async {
    final demand = career.market.renewalDemand(player);
    final terms = await askContract(
      context,
      title: 'Sözleşme yenile',
      wage: demand,
      hint: 'Talep: ${money(demand)}/hf',
    );
    if (terms == null || !context.mounted) return;
    final ok = career.market.renew(player, wage: terms.$1, years: terms.$2);
    controller.refresh();
    if (ok) {
      _respond(_Tone.success, 'Sözleşme yenilendi', '${player.name} ${terms.$2} yıllık yeni sözleşme imzaladı.');
    } else {
      _respond(_Tone.error, 'Teklif reddedildi', '${player.name} bu maaş ve süreyle yenilemek istemiyor.');
    }
  }

  List<Widget> _buyActions(BuildContext context, Career career) {
    final market = career.market;
    final agreed = market.agreedFees[player];
    final free = player.clubId == World.freeAgentsId;
    final window = career.transferWindowOpen || free;
    return [
      if (!window)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Transfer dönemi kapalı. Yaz: 1–9. hafta, devre arası: 27–31. hafta.'),
        ),
      if (agreed != null)
        FilledButton.icon(
          icon: const Icon(Icons.draw_outlined),
          label: Text('Sözleşme görüş${agreed > 0 ? ' (bonservis ${money(agreed)})' : ''}'),
          onPressed: window ? () => _negotiate(context, career) : null,
        )
      else
        FilledButton.icon(
          icon: const Icon(Icons.local_offer_outlined),
          label: Text(free ? 'Sözleşme teklif et' : 'Bonservis teklif et'),
          onPressed: !window
              ? null
              : () async {
                  if (free) {
                    market.bid(player, 0);
                    controller.refresh();
                    return _negotiate(context, career);
                  }
                  final fee = await askMoney(
                    context,
                    title: 'Bonservis teklifi',
                    initial: player.value,
                    maximum: max(player.value * 3, 1000000),
                    hint: 'Piyasa değeri ${money(player.value)} · Bakiyen ${money(career.finances.balance)}',
                  );
                  if (fee == null || !context.mounted) return;
                  await _placeBid(context, career, fee);
                },
        ),
    ];
  }

  Future<void> _placeBid(BuildContext context, Career career, int fee) async {
    final result = career.market.bid(player, fee);
    controller.refresh();
    switch (result.outcome) {
      case BidOutcome.accepted:
        _respond(_Tone.success, 'Bonservis anlaşması', '${result.message} · ${money(result.fee ?? fee)}');
        await _negotiate(context, career);
      case BidOutcome.countered:
        final counter = result.fee!;
        _respond(
          _Tone.warning,
          'Karşı teklif geldi',
          '${result.message}. Teklifin ${money(fee)} idi.',
          actionLabel: counter > career.finances.balance ? null : '${money(counter)} ile kabul et',
          onAction: () => _placeBid(context, career, counter),
        );
      case BidOutcome.rejected:
        _respond(_Tone.error, 'Teklif reddedildi', result.message);
    }
  }

  Future<void> _negotiate(BuildContext context, Career career) async {
    final market = career.market;
    final refusal = market.refusalReason(player);
    if (refusal != null) return _respond(_Tone.error, 'Oyuncu görüşmeyi reddetti', refusal);
    final terms = await askContract(
      context,
      title: '${player.name} ile görüşme',
      wage: Valuation.roundWage(player.wage * 1.2),
      hint: 'Maaş bütçesi: ${money(market.weeklyWages)} / ${money(market.wageCeiling())} haftalık',
    );
    if (terms == null || !context.mounted) return;
    final blocker = market.signBlocker(player, wage: terms.$1, years: terms.$2, week: career.week);
    if (blocker != null) return _respond(_Tone.error, 'Sözleşme yapılamadı', blocker);
    market.sign(player, wage: terms.$1, years: terms.$2, week: career.week);
    controller.refresh();
    _respond(_Tone.success, 'Transfer tamamlandı', '${player.name} artık ${career.club.name} oyuncusu!');
  }
}

Future<bool> _confirm(BuildContext context, String title, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Onayla')),
        ],
      ),
    ) ??
    false;

Future<int?> askMoney(
  BuildContext context, {
  required String title,
  required int initial,
  required int maximum,
  String? hint,
}) {
  var value = initial.clamp(0, maximum).toDouble();
  return showDialog<int>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(money(Valuation.roundMoney(value)), style: Theme.of(context).textTheme.headlineMedium),
            Slider(value: value, max: maximum.toDouble(), onChanged: (v) => setState(() => value = v)),
            if (hint != null) Text(hint, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () => Navigator.pop(context, value == 0 ? 0 : Valuation.roundMoney(value)),
            child: const Text('Tamam'),
          ),
        ],
      ),
    ),
  );
}

Future<(int, int)?> askContract(BuildContext context, {required String title, required int wage, String? hint}) {
  var value = wage.toDouble();
  var years = 3;
  final maximum = max(wage * 3, 20000).toDouble();
  return showDialog<(int, int)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Haftalık maaş', style: Theme.of(context).textTheme.labelLarge),
            Text(
              money(Valuation.roundWage(value)),
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            Slider(
              value: value.clamp(500, maximum),
              min: 500,
              max: maximum,
              onChanged: (v) => setState(() => value = v),
            ),
            if (hint != null) Text(hint, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [for (var y = 1; y <= 5; y++) ButtonSegment(value: y, label: Text('$y yıl'))],
              selected: {years},
              onSelectionChanged: (v) => setState(() => years = v.first),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () => Navigator.pop(context, (Valuation.roundWage(value), years)),
            child: const Text('Teklif et'),
          ),
        ],
      ),
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

class _AttributeBar extends StatelessWidget {
  const _AttributeBar({required this.label, required this.value, required this.blurred});

  final String label;
  final int value;
  final bool blurred;

  @override
  Widget build(BuildContext context) {
    final shown = blurred ? (value / 3).round() * 3 : value;
    final color = shown >= 15
        ? AppColors.green
        : shown >= 11
        ? AppColors.greenSoft
        : AppColors.orange;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: shown / 20,
                minHeight: 8,
                color: color,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          SizedBox(
            width: 34,
            child: Text(
              blurred ? '~$shown' : '$value',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResponseCard extends StatelessWidget {
  const _ResponseCard({required this.response, required this.onDismiss});

  final _Response response;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, icon) = switch (response.tone) {
      _Tone.success => (AppColors.green, Icons.check_circle),
      _Tone.warning => (AppColors.orange, Icons.swap_horiz),
      _Tone.error => (AppColors.loss, Icons.cancel),
      _Tone.info => (AppColors.draw, Icons.info),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(response.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(response.text, style: theme.textTheme.bodyMedium),
                if (response.actionLabel != null) ...[
                  const SizedBox(height: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
                    onPressed: response.onAction,
                    child: Text(response.actionLabel!),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Kapat',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

class _ConditionBar extends StatelessWidget {
  const _ConditionBar({required this.condition});

  final double condition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = condition >= 90 ? 'Dinç' : (condition >= 75 ? 'İyi' : (condition >= 60 ? 'Yorgun' : 'Çok yorgun'));
    return Row(
      children: [
        Text('Kondisyon', style: theme.textTheme.labelLarge),
        const SizedBox(width: 12),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (condition / 100).clamp(0.0, 1.0),
              minHeight: 10,
              color: conditionColor(condition),
              backgroundColor: theme.dividerColor,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text('%${condition.round()} · $label', style: theme.textTheme.labelLarge),
      ],
    );
  }
}
