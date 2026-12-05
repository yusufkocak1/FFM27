import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/market_filter.dart';
import '../theme/app_theme.dart';

Future<void> showMarketFilterSheet(
  BuildContext context, {
  required Career career,
  required MarketFilter filter,
  required int Function() count,
  required VoidCallback onChanged,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.85,
    maxChildSize: 0.95,
    builder: (context, scroll) =>
        _FilterSheet(career: career, filter: filter, count: count, onChanged: onChanged, scroll: scroll),
  ),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.career,
    required this.filter,
    required this.count,
    required this.onChanged,
    required this.scroll,
  });

  final Career career;
  final MarketFilter filter;
  final int Function() count;
  final VoidCallback onChanged;
  final ScrollController scroll;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  MarketFilter get filter => widget.filter;

  void _change(VoidCallback update) {
    setState(update);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final world = widget.career.world;
    final leagues = world.leagues.values.where((l) => l.clubIds.isNotEmpty).toList()
      ..sort((a, b) {
        if (a.playable != b.playable) return a.playable ? -1 : 1;
        return a.name.compareTo(b.name);
      });
    final addable = [
      for (final key in attributeLabels.keys)
        if (!filter.attributes.containsKey(key)) key,
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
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
                  Expanded(child: Text('Detaylı arama', style: theme.textTheme.titleLarge)),
                  TextButton(
                    onPressed: filter.activeCount == 0 && filter.sort == MarketSort.rating && !filter.ascending
                        ? null
                        : () => _change(filter.reset),
                    child: const Text('Temizle'),
                  ),
                ],
              ),
              _section('Sıralama'),
              Wrap(
                spacing: 8,
                children: [
                  for (final sort in MarketSort.values)
                    ChoiceChip(
                      label: Text(sort.label),
                      selected: filter.sort == sort,
                      showCheckmark: false,
                      onSelected: (_) => _change(() => filter.sort = sort),
                    ),
                  FilterChip(
                    avatar: Icon(filter.ascending ? Icons.arrow_upward : Icons.arrow_downward, size: 16),
                    label: Text(filter.ascending ? 'Artan' : 'Azalan'),
                    onSelected: (_) => _change(() => filter.ascending = !filter.ascending),
                  ),
                ],
              ),
              _section('Mevki'),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final p in [null, ...Position.values])
                    ChoiceChip(
                      label: Text(p == null ? 'Tümü' : positionLabels[p]!),
                      selected: filter.position == p,
                      showCheckmark: false,
                      onSelected: (_) => _change(() => filter.position = p),
                    ),
                ],
              ),
              _section('Yaş: ${filter.minAge} – ${filter.maxAge}'),
              RangeSlider(
                values: RangeValues(filter.minAge.toDouble(), filter.maxAge.toDouble()),
                min: MarketFilter.minAgeLimit.toDouble(),
                max: MarketFilter.maxAgeLimit.toDouble(),
                divisions: MarketFilter.maxAgeLimit - MarketFilter.minAgeLimit,
                labels: RangeLabels('${filter.minAge}', '${filter.maxAge}'),
                onChanged: (v) => _change(() {
                  filter.minAge = v.start.round();
                  filter.maxAge = v.end.round();
                }),
              ),
              _section('Güç: ${filter.minRating} – ${filter.maxRating}'),
              RangeSlider(
                values: RangeValues(filter.minRating.toDouble(), filter.maxRating.toDouble()),
                max: MarketFilter.ratingLimit.toDouble(),
                divisions: MarketFilter.ratingLimit,
                labels: RangeLabels('${filter.minRating}', '${filter.maxRating}'),
                onChanged: (v) => _change(() {
                  filter.minRating = v.start.round();
                  filter.maxRating = v.end.round();
                }),
              ),
              _section('Piyasa değeri: ${_price(filter.minPriceStep, minimum: true)} – ${_price(filter.maxPriceStep)}'),
              RangeSlider(
                values: RangeValues(filter.minPriceStep.toDouble(), filter.maxPriceStep.toDouble()),
                max: MarketFilter.priceSteps.length.toDouble(),
                divisions: MarketFilter.priceSteps.length,
                labels: RangeLabels(_price(filter.minPriceStep, minimum: true), _price(filter.maxPriceStep)),
                onChanged: (v) => _change(() {
                  filter.minPriceStep = v.start.round();
                  filter.maxPriceStep = v.end.round();
                }),
              ),
              _section('Taraf'),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Sol'),
                    selected: filter.flank == Flank.left,
                    onSelected: (v) => _change(() => filter.flank = v ? Flank.left : null),
                  ),
                  ChoiceChip(
                    label: const Text('Sağ'),
                    selected: filter.flank == Flank.right,
                    onSelected: (v) => _change(() => filter.flank = v ? Flank.right : null),
                  ),
                ],
              ),
              _section('Diğer'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilterChip(
                    label: const Text('Serbest oyuncular'),
                    selected: filter.freeOnly,
                    onSelected: (v) => _change(() => filter.freeOnly = v),
                  ),
                  FilterChip(
                    label: const Text('Sözleşmesi bitiyor'),
                    selected: filter.endingContract,
                    onSelected: (v) => _change(() => filter.endingContract = v),
                  ),
                  ChoiceChip(
                    label: const Text('Sol ayak'),
                    selected: filter.foot == Foot.left,
                    onSelected: (v) => _change(() => filter.foot = v ? Foot.left : null),
                  ),
                  ChoiceChip(
                    label: const Text('Sağ ayak'),
                    selected: filter.foot == Foot.right,
                    onSelected: (v) => _change(() => filter.foot = v ? Foot.right : null),
                  ),
                ],
              ),
              _section('Lig'),
              DropdownButton<String?>(
                isExpanded: true,
                value: filter.leagueId,
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Tüm ligler')),
                  for (final league in leagues) DropdownMenuItem<String?>(value: league.id, child: Text(league.name)),
                ],
                onChanged: (v) => _change(() => filter.leagueId = v),
              ),
              _section('Özellikler'),
              if (filter.attributes.isEmpty)
                Text(
                  'Her özellik için alt ve üst değer seç. İkisini aynı yaparsan tam o değerdekiler gelir (ör. Kafa 15, Pas 16–20).',
                  style: theme.textTheme.bodySmall,
                ),
              for (final entry in filter.attributes.entries.toList())
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${attributeLabels[entry.key]}: ${_range((low: entry.value.$1, high: entry.value.$2))}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => _change(() => filter.attributes.remove(entry.key)),
                        ),
                      ],
                    ),
                    RangeSlider(
                      values: RangeValues(entry.value.$1.toDouble(), entry.value.$2.toDouble()),
                      min: 1,
                      max: 20,
                      divisions: 19,
                      labels: RangeLabels('${entry.value.$1}', '${entry.value.$2}'),
                      onChanged: (v) => _change(() => filter.attributes[entry.key] = (v.start.round(), v.end.round())),
                    ),
                  ],
                ),
              if (addable.isNotEmpty)
                PopupMenuButton<String>(
                  onSelected: (key) => _change(() => filter.attributes[key] = (14, 20)),
                  itemBuilder: (_) => [
                    for (final key in addable) PopupMenuItem(value: key, child: Text(attributeLabels[key]!)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_circle_outline, color: AppColors.green),
                        SizedBox(width: 8),
                        Text(
                          'Özellik ekle',
                          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green),
                        ),
                      ],
                    ),
                  ),
                ),
              if (DevelopmentRules.scoutingError(widget.career.club) >= 0.6)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Gözlem ağın zayıf olduğu için özellik değerleri yaklaşık eşleşir.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text('${widget.count()} oyuncuyu göster'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _price(int step, {bool minimum = false}) {
    if (step >= MarketFilter.priceSteps.length) return 'Sınırsız';
    return step == 0 && minimum ? 'Ücretsiz' : money(MarketFilter.priceSteps[step]);
  }

  String _range(({int low, int high}) r) => r.low == r.high ? '${r.low}' : '${r.low} – ${r.high}';

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
  );
}
