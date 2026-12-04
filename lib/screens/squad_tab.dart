import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../widgets/stars.dart';
import 'contracts_screen.dart';
import 'player_sheet.dart';
import '../widgets/section_card.dart';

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
                      ..starters = [for (final s in lineup.starters) s.player];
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
                          ..starters = [for (final s in picked.starters) s.player];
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
        SectionCard(
          title: 'İlk 11',
          children: [
            for (final (i, slot) in lineup.starters.indexed)
              ListTile(
                dense: true,
                leading: SizedBox(
                  width: 40,
                  child: Text(positionLabels[slot.position]!, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                title: Text(slot.player.name),
                subtitle: Text(
                  [
                    positionLabels[slot.player.primaryPosition]!,
                    '${ageOf(world, slot.player)} yaş',
                    ?_status(career, slot.player),
                  ].join(' · '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RatingChip(playerRating(world, slot.player, slot.position)),
                    IconButton(
                      tooltip: 'Değiştir',
                      icon: const Icon(Icons.swap_vert),
                      onPressed: () => _choosePlayer(context, i, slot.position, lineup),
                    ),
                  ],
                ),
                onTap: () => showPlayerSheet(context, controller, slot.player),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: 'Yedekler',
          children: [for (final player in lineup.bench) _PlayerTile(player: player, world: world, career: career)],
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: 'Kadro dışı',
          children: [
            for (final player in squad.where((p) => !starters.contains(p) && !lineup.bench.contains(p)))
              _PlayerTile(player: player, world: world, career: career),
          ],
        ),
      ],
    );
  }

  Future<void> _choosePlayer(BuildContext context, int index, Position position, Lineup lineup) async {
    final controller = GameScope.read(context);
    final career = controller.career!;
    final world = career.world;
    final candidates = [...world.squad(career.userClubId)]
      ..sort((a, b) => playerRating(world, b, position).compareTo(playerRating(world, a, position)));
    final chosen = await showModalBottomSheet<Player>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            ListTile(title: Text('${positionLabels[position]} için oyuncu seç')),
            for (final player in candidates)
              ListTile(
                enabled: career.isAvailableDomestic(player),
                leading: Text(positionLabels[player.primaryPosition]!),
                title: Text(player.name),
                subtitle: Text(_status(career, player) ?? (lineup.players.contains(player) ? 'İlk 11\'de' : '')),
                trailing: RatingChip(playerRating(world, player, position)),
                onTap: () => Navigator.pop(context, player),
              ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    final starters = [for (final s in lineup.starters) s.player];
    final previous = starters.indexOf(chosen);
    if (previous >= 0) starters[previous] = starters[index];
    starters[index] = chosen;
    career.selection
      ..automatic = false
      ..formation = lineup.formation
      ..starters = starters;
    controller.selectionChanged();
  }
}

String? _status(Career career, Player player) {
  final injury = career.injuries.weeksLeft(player);
  if (injury != null) return 'Sakat · $injury hafta';
  final ban = career.league.availability.bannedMatches(player);
  if (ban != null) return 'Cezalı · $ban maç';
  if (career.market.listed.containsKey(player)) return 'Satış listesinde';
  if (contractEnding(career, player)) return 'Sözleşme bitiyor';
  return null;
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({required this.player, required this.world, required this.career});

  final Player player;
  final World world;
  final Career career;

  @override
  Widget build(BuildContext context) {
    final status = _status(career, player);
    return ListTile(
      dense: true,
      leading: SizedBox(width: 40, child: Text(positionLabels[player.primaryPosition]!)),
      title: Text(player.name),
      subtitle: Text(['${ageOf(world, player)} yaş', money(player.value), ?status].join(' · ')),
      trailing: RatingChip(playerRating(world, player)),
      onTap: () => showPlayerSheet(context, GameScope.read(context), player),
    );
  }
}
