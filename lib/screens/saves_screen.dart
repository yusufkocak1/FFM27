import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../game/game_scope.dart';
import '../game/storage/save_store.dart';
import '../theme/app_theme.dart';
import '../widgets/club_badge.dart';

class SavesScreen extends StatelessWidget {
  const SavesScreen({super.key, required this.saving});

  final bool saving;

  static Future<void> open(BuildContext context, {required bool saving}) {
    final controller = GameScope.read(context);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScope(
          controller: controller,
          child: SavesScreen(saving: saving),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final slots = saving ? SaveSlot.manual : SaveSlot.values;
    return AppBackground(
      child: Scaffold(
        appBar: AppBar(title: Text(saving ? 'Oyunu kaydet' : 'Kayıtlı oyunlar')),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Headline(dark: saving ? 'Kaydet,' : 'Kaldığın', accent: saving ? 'sonra devam et' : 'yerden devam'),
                const SizedBox(height: 6),
                Text(
                  'Oyun her maçtan ve sezon adımından sonra otomatik kaydedilir.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                for (final slot in slots)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SlotCard(
                      slot: slot,
                      info: controller.saves[slot],
                      saving: saving,
                      onTap: () => saving ? _save(context, controller, slot) : _load(context, controller, slot),
                      onDelete: controller.saves[slot] == null || saving
                          ? null
                          : () => _delete(context, controller, slot),
                    ),
                  ),
              ],
            ),
            if (controller.busy)
              const ColoredBox(
                color: Color(0x33000000),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(BuildContext context, GameController controller, SaveSlot slot) async {
    final existing = controller.saves[slot];
    if (existing != null &&
        !await _confirm(context, '${slot.displayName} üzerine yaz', '${existing.clubName} kaydı silinecek.')) {
      return;
    }
    final failure = await controller.saveGame(slot);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure ?? '${slot.displayName} kaydedildi')));
    if (failure == null) Navigator.pop(context);
  }

  Future<void> _load(BuildContext context, GameController controller, SaveSlot slot) async {
    final info = controller.saves[slot];
    if (info == null) return;
    if (controller.career != null &&
        !await _confirm(
          context,
          'Kaydı yükle',
          'Kaydedilmemiş ilerlemen kaybolabilir. ${info.clubName} kaydı açılsın mı?',
        )) {
      return;
    }
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    final failure = await controller.loadGame(slot);
    if (failure != null) messenger.showSnackBar(SnackBar(content: Text(failure)));
  }

  Future<void> _delete(BuildContext context, GameController controller, SaveSlot slot) async {
    if (!await _confirm(context, '${slot.displayName} silinsin mi?', 'Bu işlem geri alınamaz.')) return;
    await controller.deleteSave(slot);
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({required this.slot, required this.info, required this.saving, required this.onTap, this.onDelete});

  final SaveSlot slot;
  final SaveInfo? info;
  final bool saving;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = this.info;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: info == null
            ? CircleAvatar(
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                child: Icon(slot == SaveSlot.auto ? Icons.autorenew : Icons.save_outlined),
              )
            : ClubBadge(name: info.clubName),
        title: Text(info?.clubName ?? '${slot.displayName} · boş', style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          info == null
              ? (saving ? 'Dokunarak kaydet' : 'Boş')
              : '${slot.displayName} · ${info.description}\n${_savedAt(info.savedAt)}',
        ),
        isThreeLine: info != null,
        trailing: onDelete == null
            ? null
            : IconButton(tooltip: 'Sil', icon: const Icon(Icons.delete_outline), onPressed: onDelete),
        onTap: onTap,
      ),
    );
  }

  String _savedAt(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Kaydedildi ${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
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
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tamam')),
        ],
      ),
    ) ??
    false;
