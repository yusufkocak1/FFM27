import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';

class ClubTab extends StatelessWidget {
  const ClubTab({super.key});

  @override
  Widget build(BuildContext context) {
    final career = GameScope.of(context).career!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        _FinanceCard(career: career),
        const SizedBox(height: 14),
        _BoardCard(career: career),
        const SizedBox(height: 14),
        _FacilitiesCard(career: career),
        const SizedBox(height: 14),
        _StaffCard(career: career),
      ],
    );
  }
}

class _FinanceCard extends StatelessWidget {
  const _FinanceCard({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = career.finances.totals();
    final market = career.market;
    final result = career.finances.seasonResult;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kasa', style: theme.textTheme.titleMedium),
            Text(
              money(career.finances.balance),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: career.finances.balance < 0 ? AppColors.loss : theme.colorScheme.onSurface,
              ),
            ),
            Text(
              'Bu sezon ${signedMoney(result)}',
              style: TextStyle(color: result < 0 ? AppColors.loss : AppColors.green, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              'Haftalık maaş: ${money(market.weeklyWages)} / ${money(market.wageCeiling())}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            ProgressLine(value: market.wageCeiling() == 0 ? 0 : market.weeklyWages / market.wageCeiling()),
            const SizedBox(height: 12),
            for (final kind in LedgerKind.values)
              if (totals[kind] != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(kind.displayName)),
                      Text(
                        signedMoney(totals[kind]!),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: totals[kind]! < 0 ? AppColors.loss : AppColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final confidence = career.boardConfidence;
    final position = career.league.nextRound > 1 ? career.league.table.positionOf(career.userClubId) : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Yönetim güveni', style: theme.textTheme.titleMedium)),
                Text('%$confidence', style: theme.textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: confidence / 100,
                minHeight: 8,
                color: confidence < 35 ? AppColors.loss : (confidence < 60 ? AppColors.orange : AppColors.green),
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Beklenti: ligi ${career.expectedPosition}. sırada bitirmek'
              '${position != null ? ' · şu an $position.' : ''}',
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilitiesCard extends StatelessWidget {
  const _FacilitiesCard({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final dev = career.development;
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Tesisler',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('Bakım: ${money(dev.weeklyMaintenance)}/hafta', style: theme.textTheme.bodySmall),
        ),
        for (final facility in Facility.values)
          Builder(
            builder: (context) {
              final level = DevelopmentRules.level(career.club, facility);
              final project = dev.projectFor(facility);
              final blocker = dev.upgradeBlocker(facility);
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(facility.displayName, style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text(facility.effect, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        if (level < Facility.maxLevel && project == null)
                          TextButton(
                            onPressed: blocker != null
                                ? null
                                : () async {
                                    final ok = await _confirm(
                                      context,
                                      '${facility.displayName} ${level + 1}. seviye',
                                      'Maliyet ${money(DevelopmentRules.upgradeCost(level + 1))}, '
                                          'süre ${DevelopmentRules.upgradeWeeks(level + 1)} hafta. '
                                          'Bakım gideri ${money(DevelopmentRules.weeklyMaintenance(level + 1))}/hafta olur.',
                                    );
                                    if (!ok) return;
                                    dev.startUpgrade(facility, career.week);
                                    controller.refresh();
                                  },
                            child: Text(blocker ?? 'Yükselt · ${money(DevelopmentRules.upgradeCost(level + 1))}'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (var i = 1; i <= Facility.maxLevel; i++)
                          Expanded(
                            child: Container(
                              height: 8,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: i <= level
                                    ? AppColors.green
                                    : (project != null && i == project.targetLevel
                                          ? AppColors.orange
                                          : theme.colorScheme.surfaceContainerHighest),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (project != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Yapım sürüyor · ${project.weeksLeft} hafta kaldı',
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.orange),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _StaffCard extends StatelessWidget {
  const _StaffCard({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final dev = career.development;
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Personel',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Maaşlar: ${money(dev.weeklyStaffWages)}/hafta · işe alımda ${StaffRole.hiringFee} haftalık imza ücreti',
            style: theme.textTheme.bodySmall,
          ),
        ),
        for (final role in StaffRole.values)
          Builder(
            builder: (context) {
              final count = DevelopmentRules.staff(career.club, role);
              final limit = DevelopmentRules.staffLimit(career.club, role);
              final blocker = dev.hireBlocker(role);
              return ListTile(
                title: Text(role.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${money(role.weeklyWage)}/hafta · sınır $limit (${role.facility.displayName})'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: dev.canFire(role)
                          ? () {
                              dev.fire(role);
                              controller.refresh();
                            }
                          : null,
                    ),
                    Text('$count', style: theme.textTheme.titleLarge),
                    IconButton(
                      tooltip: blocker,
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: blocker == null
                          ? () {
                              dev.hire(role, career.week);
                              controller.refresh();
                            }
                          : () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(blocker))),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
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
