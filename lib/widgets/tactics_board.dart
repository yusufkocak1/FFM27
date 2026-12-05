import 'dart:async';

import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../theme/app_theme.dart';

class _DragAutoScroller {
  static Timer? _timer;
  static Offset _pointer = Offset.zero;

  static void start(BuildContext context) {
    stop();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!context.mounted) return stop();
      final scrollable = Scrollable.maybeOf(context);
      final box = scrollable?.context.findRenderObject() as RenderBox?;
      if (scrollable == null || box == null || !box.attached) return;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      const zone = 110.0;
      var delta = 0.0;
      if (_pointer.dy < top + zone) {
        delta = -14 * ((top + zone - _pointer.dy) / zone).clamp(0.0, 1.5);
      } else if (_pointer.dy > bottom - zone) {
        delta = 14 * ((_pointer.dy - (bottom - zone)) / zone).clamp(0.0, 1.5);
      }
      if (delta == 0) return;
      final position = scrollable.position;
      position.jumpTo((position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent));
    });
  }

  static void update(Offset pointer) => _pointer = pointer;

  static void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

typedef BoardMove = void Function(Player dragged, {int? slot, Player? target});

class TacticsBoard extends StatelessWidget {
  const TacticsBoard({
    super.key,
    required this.formation,
    required this.slots,
    required this.bench,
    required this.rating,
    required this.onMove,
    this.reserves = const [],
    this.benchTitle = 'Yedekler',
    this.hint = 'Oyuncuyu basılı tutup sürükle, bırakılan oyuncuyla yer değiştirir.',
    this.status,
    this.canAccept,
    this.onTap,
  });

  final Formation formation;
  final List<LineupSlot> slots;
  final List<Player> bench;
  final List<Player> reserves;
  final String benchTitle;
  final String? hint;
  final double Function(Player player, Position position, Flank? flank) rating;
  final String? Function(Player player)? status;
  final bool Function(Player dragged, int? slot, Player? target)? canAccept;
  final BoardMove onMove;
  final void Function(Player player)? onTap;

  static const _layouts = {
    '4-4-2': [
      (0.5, 0.9),
      (0.12, 0.72),
      (0.37, 0.75),
      (0.63, 0.75),
      (0.88, 0.72),
      (0.12, 0.46),
      (0.38, 0.5),
      (0.62, 0.5),
      (0.88, 0.46),
      (0.36, 0.17),
      (0.64, 0.17),
    ],
    '4-3-3': [
      (0.5, 0.9),
      (0.12, 0.72),
      (0.37, 0.75),
      (0.63, 0.75),
      (0.88, 0.72),
      (0.5, 0.58),
      (0.28, 0.45),
      (0.72, 0.45),
      (0.14, 0.2),
      (0.86, 0.2),
      (0.5, 0.14),
    ],
    '4-2-3-1': [
      (0.5, 0.9),
      (0.12, 0.72),
      (0.37, 0.75),
      (0.63, 0.75),
      (0.88, 0.72),
      (0.36, 0.58),
      (0.64, 0.58),
      (0.14, 0.34),
      (0.5, 0.34),
      (0.86, 0.34),
      (0.5, 0.13),
    ],
    '3-5-2': [
      (0.5, 0.9),
      (0.24, 0.74),
      (0.5, 0.77),
      (0.76, 0.74),
      (0.08, 0.46),
      (0.5, 0.6),
      (0.3, 0.42),
      (0.7, 0.42),
      (0.92, 0.46),
      (0.36, 0.17),
      (0.64, 0.17),
    ],
    '5-3-2': [
      (0.5, 0.9),
      (0.08, 0.58),
      (0.3, 0.74),
      (0.5, 0.77),
      (0.7, 0.74),
      (0.92, 0.58),
      (0.25, 0.45),
      (0.5, 0.47),
      (0.75, 0.45),
      (0.36, 0.17),
      (0.64, 0.17),
    ],
  };

  List<(double, double)> _points() {
    final layout = _layouts[formation.name] ?? _layouts['4-4-2']!;
    final used = <int>{};
    final points = <(double, double)>[];
    for (final slot in slots) {
      var index = -1;
      for (var i = 0; i < formation.slots.length; i++) {
        if (!used.contains(i) && formation.slots[i] == slot.position) {
          index = i;
          break;
        }
      }
      if (index < 0) {
        for (var i = 0; i < formation.slots.length; i++) {
          if (!used.contains(i)) {
            index = i;
            break;
          }
        }
      }
      used.add(index);
      points.add(layout[index.clamp(0, layout.length - 1)]);
    }
    return points;
  }

  bool _accepts(Player dragged, int? slot, Player? target) => canAccept?.call(dragged, slot, target) ?? true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = _points();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = width * 1.22;
            return ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _PitchPainter())),
                    for (final (i, slot) in slots.indexed)
                      Positioned(
                        left: points[i].$1 * width - 36,
                        top: points[i].$2 * height - 30,
                        width: 72,
                        child: _node(context, i, slot),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        if (hint != null) Text(hint!, style: theme.textTheme.bodySmall),
        const SizedBox(height: 10),
        Text(benchTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final p in bench) _chip(context, p)]),
        if (reserves.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Kadro dışı', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final p in reserves) _chip(context, p)]),
        ],
      ],
    );
  }

  String _lastName(Player player) {
    final parts = player.name.split(' ');
    return parts.length > 1 ? parts.last : parts.first;
  }

  Widget _node(BuildContext context, int index, LineupSlot slot) {
    final player = slot.player;
    final value = rating(player, slot.position, slot.flank);
    final note = status?.call(player);
    Widget face({bool hot = false, double scale = 1}) => Transform.scale(
      scale: scale,
      child: _NodeFace(
        position: slotLabel(slot.position, slot.flank),
        name: _lastName(player),
        rating: value,
        condition: player.condition,
        warning: note != null,
        hot: hot,
      ),
    );
    return DragTarget<Player>(
      onWillAcceptWithDetails: (d) => !identical(d.data, player) && _accepts(d.data, index, null),
      onAcceptWithDetails: (d) => onMove(d.data, slot: index),
      builder: (context, candidates, _) => LongPressDraggable<Player>(
        data: player,
        delay: const Duration(milliseconds: 120),
        onDragStarted: () => _DragAutoScroller.start(context),
        onDragUpdate: (d) => _DragAutoScroller.update(d.globalPosition),
        onDragEnd: (_) => _DragAutoScroller.stop(),
        feedback: Material(
          color: Colors.transparent,
          child: SizedBox(width: 72, child: face(scale: 1.15)),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: face()),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap == null ? null : () => onTap!(player),
          child: face(hot: candidates.isNotEmpty),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, Player player) {
    final theme = Theme.of(context);
    final note = status?.call(player);
    final blocked = note != null;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: blocked ? AppColors.loss : theme.dividerColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(playerLabel(player), style: theme.textTheme.labelSmall),
          const SizedBox(width: 6),
          Text(_lastName(player), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 6),
          Text(
            rating(player, player.primaryPosition, null).toStringAsFixed(1),
            style: TextStyle(fontWeight: FontWeight.w800, color: blocked ? AppColors.loss : AppColors.green),
          ),
          const SizedBox(width: 6),
          Text(
            '%${player.condition.round()}',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: conditionColor(player.condition)),
          ),
          if (blocked)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.healing, size: 14, color: AppColors.loss),
            ),
        ],
      ),
    );
    return DragTarget<Player>(
      onWillAcceptWithDetails: (d) => !identical(d.data, player) && _accepts(d.data, null, player),
      onAcceptWithDetails: (d) => onMove(d.data, target: player),
      builder: (context, candidates, _) => LongPressDraggable<Player>(
        data: player,
        maxSimultaneousDrags: blocked ? 0 : 1,
        delay: const Duration(milliseconds: 120),
        onDragStarted: () => _DragAutoScroller.start(context),
        onDragUpdate: (d) => _DragAutoScroller.update(d.globalPosition),
        onDragEnd: (_) => _DragAutoScroller.stop(),
        feedback: Material(color: Colors.transparent, child: chip),
        childWhenDragging: Opacity(opacity: 0.3, child: chip),
        child: GestureDetector(
          onTap: onTap == null ? null : () => onTap!(player),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: candidates.isEmpty
                  ? null
                  : [BoxShadow(color: AppColors.yellow, blurRadius: 8, spreadRadius: 2)],
            ),
            child: chip,
          ),
        ),
      ),
    );
  }
}

class _NodeFace extends StatelessWidget {
  const _NodeFace({
    required this.position,
    required this.name,
    required this.rating,
    required this.condition,
    required this.warning,
    required this.hot,
  });

  final String position;
  final String name;
  final double rating;
  final double condition;
  final bool warning;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(
                  color: hot ? AppColors.yellow : (warning ? AppColors.loss : AppColors.forest),
                  width: hot ? 4 : 2.5,
                ),
                boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 4, offset: Offset(0, 2))],
              ),
              child: Text(
                rating.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.forest, fontSize: 14),
              ),
            ),
            Positioned(
              right: -6,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: AppColors.forest, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  position,
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Container(
            width: 38,
            height: 6,
            alignment: Alignment.centerLeft,
            color: const Color(0xCCFFFFFF),
            child: Container(
              width: 38 * (condition / 100).clamp(0.08, 1.0),
              height: 6,
              color: conditionColor(condition),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(8)),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stripe = size.height / 10;
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripe, size.width, stripe),
        Paint()..color = i.isEven ? const Color(0xFF2F8F5B) : const Color(0xFF2A8453),
      );
    }
    final line = Paint()
      ..color = const Color(0xAAFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const m = 10.0;
    final w = size.width, h = size.height;
    canvas.drawRect(Rect.fromLTRB(m, m, w - m, h - m), line);
    canvas.drawLine(Offset(m, h / 2), Offset(w - m, h / 2), line);
    canvas.drawCircle(Offset(w / 2, h / 2), w * 0.13, line);
    canvas.drawRect(Rect.fromCenter(center: Offset(w / 2, m + h * 0.085), width: w * 0.58, height: h * 0.17), line);
    canvas.drawRect(Rect.fromCenter(center: Offset(w / 2, h - m - h * 0.085), width: w * 0.58, height: h * 0.17), line);
    canvas.drawRect(Rect.fromCenter(center: Offset(w / 2, m + h * 0.035), width: w * 0.26, height: h * 0.07), line);
    canvas.drawRect(Rect.fromCenter(center: Offset(w / 2, h - m - h * 0.035), width: w * 0.26, height: h * 0.07), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
