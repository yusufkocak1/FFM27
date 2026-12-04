import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../widgets/stars.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  String leagueId = 'tr1';
  final Map<String, List<(Club, double)>> _clubs = {};

  List<(Club, double)> clubsOf(World world, String id) => _clubs.putIfAbsent(id, () {
    final list = [for (final club in world.clubsOf(id)) (club, clubStrength(world, club.id))]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return list;
  });

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final world = controller.world!;
    final leagues = world.leagues.values.where((l) => l.playable).toList();
    final clubs = clubsOf(world, leagueId);
    final strongest = clubs.first.$2, weakest = clubs.last.$2;
    return Scaffold(
      appBar: AppBar(title: const Text('FFM27 · Yeni kariyer')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Sezon ${world.season} · Takımını seç', style: Theme.of(context).textTheme.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<String>(
              segments: [for (final league in leagues) ButtonSegment(value: league.id, label: Text(league.name))],
              selected: {leagueId},
              onSelectionChanged: (value) => setState(() => leagueId = value.first),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              itemCount: clubs.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final (club, strength) = clubs[index];
                final stars = strongest == weakest ? 3.0 : 1 + 4 * (strength - weakest) / (strongest - weakest);
                return ListTile(
                  title: Text(club.name),
                  subtitle: Text(
                    [
                      if (club.manager != null) 'Teknik direktör: ${club.manager!.name}',
                      if (club.stadium != null) club.stadium!,
                    ].join(' · '),
                  ),
                  trailing: Stars(value: stars),
                  onTap: () => _confirm(context, club),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(BuildContext context, Club club) async {
    final controller = GameScope.read(context);
    final world = controller.world!;
    final squad = world.squad(club.id);
    final value = squad.fold(0, (sum, p) => sum + p.value);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(club.name),
        content: Text(
          'Kadro: ${squad.length} oyuncu\nKadro değeri: ${money(value)}\n'
          'Tesis seviyeleri: ${club.facilities.values.join('/')}\n\nBu takımı çalıştırmak istiyor musun?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Başla')),
        ],
      ),
    );
    if (ok == true) await controller.startCareer(club.id);
  }
}
