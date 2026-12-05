import 'dart:async';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/club_badge.dart';
import '../widgets/tactics_board.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key, required this.match, required this.controller, required this.mode});

  final UserMatch match;
  final GameController controller;
  final MatchMode mode;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  static const speeds = [Duration(milliseconds: 700), Duration(milliseconds: 250), Duration(milliseconds: 60)];

  late final Career career = widget.controller.career!;
  late final World world = career.world;
  late final MatchSimulation sim;
  late final Commentary commentary;
  late final Side userSide = widget.match.userIsHome ? Side.home : Side.away;
  final List<(MatchEvent, String)> feed = [];
  Timer? timer;
  int speed = 0;
  bool paused = true;
  bool started = false;
  bool leaving = false;
  MatchResult? result;

  String get homeName => clubName(world, widget.match.request.homeClubId);
  String get awayName => clubName(world, widget.match.request.awayClubId);

  @override
  void initState() {
    super.initState();
    final request = widget.match.request;
    final random = Random();
    sim = MatchSimulation(
      homeClubId: request.homeClubId,
      awayClubId: request.awayClubId,
      homeLineup: request.homeLineup,
      awayLineup: request.awayLineup,
      weights: world.weights,
      random: random,
      homeAiControlled: !widget.match.userIsHome,
      awayAiControlled: widget.match.userIsHome,
      neutralVenue: request.neutralVenue,
      knockout: request.knockout,
    );
    commentary = Commentary(homeName: homeName, awayName: awayName, random: random);
    if (widget.mode == MatchMode.quick) {
      result = career.quickPlay(widget.match);
      started = true;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _play() {
    started = true;
    paused = false;
    timer?.cancel();
    timer = Timer.periodic(speeds[speed], (_) => _tick());
    setState(() {});
  }

  void _pause() {
    timer?.cancel();
    setState(() => paused = true);
  }

  bool _tick({bool render = true}) {
    if (sim.isFinished) {
      _finish();
      return false;
    }
    var stop = false;
    for (final event in sim.step()) {
      final withScore = event.isGoal || event.type == MatchEventType.halfTime || event.type == MatchEventType.fullTime;
      feed.add((
        event,
        commentary.describe(event, homeGoals: withScore ? sim.homeGoals : null, awayGoals: sim.awayGoals),
      ));
      if (event.type == MatchEventType.halfTime || event.type == MatchEventType.extraTimeStart) stop = true;
      if (event.type == MatchEventType.injury && event.side == userSide) stop = true;
    }
    if (sim.isFinished) {
      _finish();
    } else if (stop && render) {
      _pause();
    }
    if (render && mounted) setState(() {});
    return !stop;
  }

  void _skipToEnd() {
    timer?.cancel();
    while (!sim.isFinished) {
      _tick(render: false);
    }
    _finish();
    setState(() {});
  }

  void _finish() {
    timer?.cancel();
    paused = true;
    result ??= sim.result();
  }

  Future<void> _continue() async {
    if (leaving || result == null) return;
    setState(() => leaving = true);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    await widget.controller.finishMatch(result!);
    if (route != null && route.isActive) navigator.removeRoute(route);
  }

  Widget _continueButton() => FilledButton(
    onPressed: leaving ? null : _continue,
    child: leaving
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
        : const Text('Devam'),
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !started && !leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _continue();
      },
      child: AppBackground(
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.match.label),
            automaticallyImplyLeading: (!started || result != null) && !leaving,
          ),
          body: widget.mode == MatchMode.quick ? _quickResult(context) : _watch(context),
        ),
      ),
    );
  }

  Widget _scoreboard(
    BuildContext context, {
    required int home,
    required int away,
    String? clock,
    String? extra,
    double? progress,
  }) {
    final theme = Theme.of(context);
    final userHome = widget.match.userIsHome;
    Widget team(String name, bool user) => Expanded(
      child: Column(
        children: [
          ClubBadge(name: name, size: 44, highlight: user),
          const SizedBox(height: 6),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: user ? FontWeight.w900 : FontWeight.w600),
          ),
        ],
      ),
    );
    Widget digit(int value) =>
        Text('$value', style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -1));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  team(homeName, userHome),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        digit(home),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(':', style: theme.textTheme.headlineMedium?.copyWith(color: AppColors.draw)),
                        ),
                        digit(away),
                      ],
                    ),
                  ),
                  team(awayName, !userHome),
                ],
              ),
              if (clock != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(clock, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
                ),
              if (progress != null) ...[const SizedBox(height: 10), ProgressLine(value: progress)],
              if (extra != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(extra, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickResult(BuildContext context) {
    final r = result!;
    final theme = Theme.of(context);
    return Column(
      children: [
        _scoreboard(
          context,
          home: r.homeGoals,
          away: r.awayGoals,
          clock: r.wentToPenalties
              ? 'Penaltılar ${r.homePenalties}-${r.awayPenalties}'
              : (r.extraTime ? 'Uzatmalar sonunda' : 'Maç sonu'),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Goller', style: theme.textTheme.titleMedium),
              if (r.goals.isEmpty) const Text('Gol yok.'),
              for (final goal in r.goals)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.sports_soccer),
                  title: Text(
                    '${goal.clock} ${goal.player?.name ?? ''}${goal.type == MatchEventType.penaltyGoal ? ' (pen.)' : ''}',
                  ),
                  subtitle: Text(goal.side == Side.home ? homeName : awayName),
                ),
              if (r.redCards.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Kırmızı kart', style: theme.textTheme.titleMedium),
                for (final p in r.redCards) Text(p.name),
              ],
              if (r.injuries.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Sakatlıklar', style: theme.textTheme.titleMedium),
                for (final injury in r.injuries) Text('${injury.player.name} · ${injury.weeks} hafta'),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(width: double.infinity, child: _continueButton()),
        ),
      ],
    );
  }

  Widget _watch(BuildContext context) {
    final theme = Theme.of(context);
    final finished = result != null;
    final h = sim.home.stats, a = sim.away.stats;
    final possessionTotal = h.possessionMinutes + a.possessionMinutes;
    final possession = possessionTotal == 0 ? 50 : (100 * h.possessionMinutes / possessionTotal).round();
    final clock = !started
        ? 'Başlama vuruşu bekleniyor'
        : finished
        ? (result!.wentToPenalties
              ? 'Maç sonu · Penaltılar ${result!.homePenalties}-${result!.awayPenalties}'
              : 'Maç sonu')
        : "${sim.minute}'";
    return Column(
      children: [
        _scoreboard(
          context,
          home: sim.homeGoals,
          away: sim.awayGoals,
          clock: clock,
          progress: finished ? 1 : sim.minute / 90,
          extra:
              'Şut ${h.shots}(${h.shotsOnTarget}) - ${a.shots}(${a.shotsOnTarget}) · Topla oynama %$possession - %${100 - possession}',
        ),
        Expanded(
          child: feed.isEmpty
              ? _lineups(context)
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  itemCount: feed.length,
                  itemBuilder: (context, index) {
                    final (event, text) = feed[feed.length - 1 - index];
                    return _EventLine(event: event, text: text, userSide: userSide);
                  },
                ),
        ),
        if (!finished) _controls(context),
        if (finished)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(width: double.infinity, child: _continueButton()),
          ),
        if (!finished && paused && started)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Duraklatıldı · değişiklik ve taktik ayarı yapabilirsin', style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }

  Widget _lineups(BuildContext context) {
    final request = widget.match.request;
    final theme = Theme.of(context);
    Widget column(Lineup lineup, String name) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$name (${lineup.formation.name})', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final slot in lineup.starters)
            Text(
              '${slotLabel(slot.position, slot.flank)} ${slot.player.name}',
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              column(request.homeLineup, homeName),
              const SizedBox(width: 12),
              column(request.awayLineup, awayName),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final own = sim.side(userSide);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          FilledButton.icon(
            onPressed: paused ? _play : _pause,
            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            label: Text(!started ? 'Başlat' : (paused ? 'Devam' : 'Durdur')),
          ),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('1x')),
              ButtonSegment(value: 1, label: Text('3x')),
              ButtonSegment(value: 2, label: Text('10x')),
            ],
            selected: {speed},
            onSelectionChanged: (value) {
              speed = value.first;
              if (!paused) _play();
              setState(() {});
            },
          ),
          OutlinedButton(
            onPressed: own.canSubstitute ? () => _substitute(context) : null,
            child: Text('Değişiklik (${own.substitutionLimit - own.substitutionsUsed})'),
          ),
          PopupMenuButton<Tactic>(
            initialValue: own.tactic,
            onSelected: (tactic) => setState(() => sim.setTactic(userSide, tactic)),
            itemBuilder: (_) => [for (final t in Tactic.values) PopupMenuItem(value: t, child: Text(tacticLabels[t]!))],
            child: Chip(label: Text('Taktik: ${tacticLabels[own.tactic]}')),
          ),
          TextButton(onPressed: _skipToEnd, child: const Text('Sonuca git')),
        ],
      ),
    );
  }

  Future<void> _substitute(BuildContext context) async {
    final wasRunning = !paused;
    _pause();
    final own = sim.side(userSide);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.95,
          maxChildSize: 0.95,
          builder: (context, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(child: Text('Oyuncu değişikliği', style: Theme.of(context).textTheme.titleLarge)),
                  Pill('${own.substitutionLimit - own.substitutionsUsed} hak'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                own.canSubstitute
                    ? 'Yedekten bir oyuncuyu sahadaki oyuncunun üzerine sürükle.'
                    : 'Değişiklik hakkın bitti.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              TacticsBoard(
                formation: own.lineup.formation,
                slots: own.slots,
                bench: own.availableBench.toList(),
                benchTitle: 'Yedekler',
                hint: null,
                rating: (player, position, flank) => playerRating(world, player, position, flank),
                canAccept: (dragged, slot, target) {
                  if (!own.canSubstitute) return false;
                  final incoming = slot != null ? dragged : target!;
                  final out = slot != null ? own.slots[slot].player : dragged;
                  return own.availableBench.contains(incoming) && own.slots.any((s) => identical(s.player, out));
                },
                onMove: (dragged, {slot, target}) {
                  final incoming = slot != null ? dragged : target!;
                  final out = slot != null ? own.slots[slot].player : dragged;
                  sim.substitute(userSide, out, incoming);
                  feed.add((sim.events.last, commentary.describe(sim.events.last)));
                  setSheet(() {});
                  setState(() {});
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (wasRunning && mounted && result == null) _play();
  }
}

class _EventLine extends StatelessWidget {
  const _EventLine({required this.event, required this.text, required this.userSide});

  final MatchEvent event;
  final String text;
  final Side userSide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final important =
        event.isGoal ||
        event.type == MatchEventType.redCard ||
        event.type == MatchEventType.halfTime ||
        event.type == MatchEventType.fullTime;
    final icon = switch (event.type) {
      MatchEventType.goal || MatchEventType.penaltyGoal || MatchEventType.shootoutGoal => Icons.sports_soccer,
      MatchEventType.yellowCard => Icons.rectangle,
      MatchEventType.redCard => Icons.rectangle,
      MatchEventType.injury => Icons.healing,
      MatchEventType.substitution => Icons.swap_vert,
      MatchEventType.save => Icons.back_hand,
      _ => null,
    };
    final iconColor = switch (event.type) {
      MatchEventType.yellowCard => const Color(0xFFFBC02D),
      MatchEventType.redCard => const Color(0xFFD32F2F),
      _ => event.side == userSide ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 24, child: icon == null ? null : Icon(icon, size: 16, color: iconColor)),
          Expanded(
            child: Text(
              text,
              style: important
                  ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)
                  : theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
