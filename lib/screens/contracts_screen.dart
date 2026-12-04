import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/stars.dart';

class ContractsScreen extends StatelessWidget {
  const ContractsScreen({super.key, required this.controller});

  final GameController controller;

  static Future<void> open(BuildContext context, GameController controller) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ContractsScreen(controller: controller)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final career = controller.career!;
        final world = career.world;
        final market = career.market;
        final ending = world.squad(career.userClubId).where((p) => contractEnding(career, p)).toList()
          ..sort((a, b) => bestRating(world, b).compareTo(bestRating(world, a)));
        final extra = ending.fold(0, (sum, p) => sum + market.renewalDemand(p) - p.wage);
        final theme = Theme.of(context);
        return AppBackground(
          child: Scaffold(
            appBar: AppBar(title: const Text('Sözleşmeler')),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          ending.isEmpty
                              ? 'Sezon sonunda biten sözleşme yok'
                              : '${ending.length} sözleşme sezon sonunda bitiyor',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text('Yenilenmeyen oyuncular sezon sonunda bedelsiz ayrılır.'),
                        const SizedBox(height: 4),
                        Text(
                          'Haftalık maaş: ${money(market.weeklyWages)} · bütçe ${money(market.wageCeiling())}',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (ending.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () {
                              for (final p in ending) {
                                market.renew(p, wage: market.renewalDemand(p), years: 2);
                              }
                              controller.refresh();
                            },
                            child: Text('Hepsini 2 yıl uzat (+${money(extra)}/hafta)'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                for (final player in ending)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(player.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                                      Text(
                                        '${positionLabels[player.primaryPosition]} · ${ageOf(world, player)} yaş · '
                                        '${money(player.wage)} → ${money(market.renewalDemand(player))}/hf',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                RatingChip(bestRating(world, player)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                for (final years in [1, 2, 3, 4])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        foregroundColor: AppColors.green,
                                      ),
                                      onPressed: () {
                                        market.renew(player, wage: market.renewalDemand(player), years: years);
                                        controller.refresh();
                                      },
                                      child: Text('$years yıl'),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
