import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../game/storage/save_store.dart';
import '../theme/app_theme.dart';
import '../widgets/stars.dart';
import '../widgets/club_badge.dart';
import '../widgets/theme_toggle.dart';
import 'saves_screen.dart';

const favouriteClubId = 'fenerbahce';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  String leagueId = 'tr1';
  final Map<String, List<(Club, double)>> _clubs = {};
  int _secretTaps = 0;
  DateTime _lastSecretTap = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _secretTap() async {
    final now = DateTime.now();
    _secretTaps = now.difference(_lastSecretTap) > const Duration(seconds: 2) ? 1 : _secretTaps + 1;
    _lastSecretTap = now;
    if (_secretTaps < 5) return;
    _secretTaps = 0;
    final controller = GameScope.read(context);
    final input = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kod'),
        content: TextField(
          controller: input,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, input.text), child: const Text('Tamam')),
        ],
      ),
    );
    if (code == null || !mounted) return;
    final ok = await controller.unlockBonus(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Kod kabul edildi' : 'Geçersiz kod')));
  }

  List<(Club, double)> clubsOf(World world, String id) => _clubs.putIfAbsent(id, () {
    final list = [for (final club in world.clubsOf(id)) (club, clubStrength(world, club.id))]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return list;
  });

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final world = controller.world!;
    final theme = Theme.of(context);
    final leagues = world.leagues.values.where((l) => l.playable).toList();
    final clubs = clubsOf(world, leagueId);
    final strongest = clubs.first.$2, weakest = clubs.last.$2;
    double starsOf(double strength) =>
        strongest == weakest ? 3.0 : 1 + 4 * (strength - weakest) / (strongest - weakest);
    final favourite = world.clubs[favouriteClubId];
    return AppBackground(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('FFM27'),
          actions: [ThemeToggle(controller: controller)],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const Headline(dark: 'Takımını seç,', accent: 'efsaneni yaz'),
            const SizedBox(height: 6),
            Text('Sezon ${world.season} · ${world.clubs.length} kulüp', style: theme.textTheme.bodyLarge),
            if (controller.saves.isNotEmpty) ...[const SizedBox(height: 18), _ContinueCard(saves: controller.saves)],
            if (favourite != null) ...[
              const SizedBox(height: 18),
              _FavouriteCard(club: favourite, onStart: () => _confirm(context, favourite), onSecretTap: _secretTap),
            ],
            const SizedBox(height: 18),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final league in leagues)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(league.name),
                        selected: league.id == leagueId,
                        showCheckmark: false,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        onSelected: (_) => setState(() => leagueId = league.id),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  for (final (i, (club, strength)) in clubs.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      title: Text(club.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        [
                          if (club.manager != null) club.manager!.name,
                          if (club.stadium != null) club.stadium!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Stars(value: starsOf(strength)),
                      onTap: () => _confirm(context, club),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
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

class _FavouriteCard extends StatelessWidget {
  const _FavouriteCard({required this.club, required this.onStart, required this.onSecretTap});

  final Club club;
  final VoidCallback onStart;
  final VoidCallback onSecretTap;

  static const navy = Color(0xFF13235B);
  static const gold = Color(0xFFFFE14D);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -40,
            child: Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [gold, navy], stops: [0.5, 0.5]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onSecretTap,
                  child: const Pill('Favori takımın', icon: Icons.favorite),
                ),
                const SizedBox(height: 10),
                Text(club.name, style: theme.textTheme.headlineSmall),
                if (club.stadium != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 60),
                    child: Text(club.stadium!, style: theme.textTheme.bodyMedium),
                  ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: navy, foregroundColor: gold),
                  onPressed: onStart,
                  icon: const Icon(Icons.sports_soccer),
                  label: Text('${club.name} ile başla'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.saves});

  final Map<SaveSlot, SaveInfo> saves;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final latest = saves.values.reduce((a, b) => a.savedAt.isAfter(b.savedAt) ? a : b);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClubBadge(name: latest.clubName, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(latest.clubName, style: theme.textTheme.titleMedium),
                      Text('${latest.slot.displayName} · ${latest.description}', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Devam et'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final failure = await controller.loadGame(latest.slot);
                      if (failure != null) messenger.showSnackBar(SnackBar(content: Text(failure)));
                    },
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () => SavesScreen.open(context, saving: false),
                  child: const Text('Kayıtlı oyunlar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
