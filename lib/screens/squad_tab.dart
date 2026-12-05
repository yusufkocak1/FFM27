import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import 'contracts_screen.dart';
import 'player_sheet.dart';
import '../widgets/tactics_board.dart';

class SquadTab extends StatelessWidget {
  const SquadTab({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final selection = career.selection;
    final available = career.isAvailableDomestic;
    final lineup = career.userLineup(available);
    final starters = lineup.players.toSet();
    final squad = [...world.squad(career.userClubId)]
      ..sort((a, b) {
        final c = a.primaryPosition.index.compareTo(b.primaryPosition.index);
        return c != 0 ? c : bestRating(world, b).compareTo(bestRating(world, a));
      });

    void update(void Function() change) {
      change();
      controller.selectionChanged();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Otomatik kadro'),
                  subtitle: const Text('Her maç en güçlü 11 ve diziliş seçilir'),
                  value: selection.automatic,
                  onChanged: (value) => update(() {
                    selection
                      ..automatic = value
                      ..formation = lineup.formation
                      ..starters = [for (final s in lineup.starters) s.player]
                      ..bench = List.of(lineup.bench);
                  }),
                ),
                Row(
                  children: [
                    const Text('Diziliş  '),
                    DropdownButton<Formation>(
                      value: Formation.all.firstWhere((f) => f.name == lineup.formation.name),
                      items: [for (final f in Formation.all) DropdownMenuItem(value: f, child: Text(f.name))],
                      onChanged: (f) => update(() {
                        if (f == null) return;
                        final picked = LineupPicker(world.weights)
                            .pick(world.squad(career.userClubId), f, available: available);
                        selection
                          ..automatic = false
                          ..formation = f
                          ..starters = [for (final s in picked.starters) s.player]
                          ..bench = List.of(picked.bench);
                      }),
                    ),
                    const Spacer(),
                    DropdownButton<Tactic>(
                      value: selection.tactic,
                      items: [for (final t in Tactic.values) DropdownMenuItem(value: t, child: Text(tacticLabels[t]!))],
                      onChanged: (t) => update(() => selection.tactic = t ?? selection.tactic),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (world.squad(career.userClubId).any((p) => contractEnding(career, p)))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit_document),
              label: const Text('Sözleşmesi biten oyuncular'),
              onPressed: () => ContractsScreen.open(context, controller),
            ),
          ),
        const SizedBox(height: 14),
        TacticsBoard(
          formation: lineup.formation,
          slots: lineup.starters,
          bench: lineup.bench,
          reserves: [
            for (final p in squad)
              if (!starters.contains(p) && !lineup.bench.contains(p)) p,
          ],
          rating: (player, position, flank) => playerRating(world, player, position, flank),
          status: (player) {
            final injury = career.injuries.weeksLeft(player);
            if (injury != null) return 'Sakat · $injury hafta';
            final ban = career.league.availability.bannedMatches(player);
            if (ban != null) return 'Cezalı · $ban maç';
            return null;
          },
          canAccept: (dragged, slot, target) => available(dragged) && (target == null || available(target)),
          onTap: (player) => showPlayerSheet(context, controller, player),
          onMove: (dragged, {slot, target}) {
            final other = slot != null ? lineup.starters[slot].player : target;
            if (other == null || identical(other, dragged)) return;
            final order = [for (final s in lineup.starters) s.player];
            final bench = List.of(lineup.bench);
            final draggedStart = order.indexOf(dragged), draggedBench = bench.indexOf(dragged);
            final otherStart = order.indexOf(other), otherBench = bench.indexOf(other);
            if (draggedStart < 0 && draggedBench < 0 && otherStart < 0 && otherBench < 0) return;
            if (draggedStart >= 0) order[draggedStart] = other;
            if (draggedBench >= 0) bench[draggedBench] = other;
            if (otherStart >= 0) order[otherStart] = dragged;
            if (otherBench >= 0) bench[otherBench] = dragged;
            update(() {
              selection
                ..automatic = false
                ..formation = lineup.formation
                ..starters = order
                ..bench = bench;
            });
          },
        ),
      ],
    );
  }
}
