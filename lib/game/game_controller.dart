import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'storage/save_store.dart';

enum MatchMode { watch, quick }

World _parseWorld(String text) => World.parse(text);

class GameController extends ChangeNotifier with WidgetsBindingObserver {
  GameController({SaveStore? store}) : store = store ?? SaveStore() {
    WidgetsBinding.instance.addObserver(this);
  }

  final SaveStore store;
  Map<SaveSlot, SaveInfo> saves = {};
  String? _worldJson;
  World? world;
  Career? career;
  UserMatch? next;
  bool busy = false;
  String? error;
  MatchMode matchMode = MatchMode.watch;
  ThemeMode themeMode = ThemeMode.light;
  bool bonusActive = false;

  static const _bonusCode = 'senol25';

  bool get loaded => world != null;

  Future<void> load() async {
    try {
      _worldJson = await rootBundle.loadString('assets/data/world.json');
      world = await compute(_parseWorld, _worldJson!);
    } catch (e) {
      error = '$e';
    }
    bonusActive = await store.readBonus();
    await refreshSaves();
    notifyListeners();
  }

  Future<bool> unlockBonus(String code) async {
    if (code.trim() != _bonusCode) return false;
    if (!bonusActive) {
      bonusActive = true;
      await store.writeBonus();
      notifyListeners();
    }
    return true;
  }

  Future<void> refreshSaves() async {
    saves = await store.list();
    notifyListeners();
  }

  Future<String?> loadGame(SaveSlot slot) async {
    String? failure;
    await _run(() async {
      try {
        final loaded = await store.load(slot);
        career = loaded;
        next = loaded.phase == CareerPhase.season ? loaded.nextUserMatch() : null;
      } catch (e) {
        failure = 'Kayıt açılamadı: $e';
      }
    });
    return failure;
  }

  Future<String?> saveGame(SaveSlot slot) async {
    busy = true;
    notifyListeners();
    await SchedulerBinding.instance.endOfFrame;
    final failure = await _saveTo(slot);
    busy = false;
    notifyListeners();
    return failure;
  }

  Future<String?> _saveTo(SaveSlot slot) async {
    final current = career;
    if (current == null) return 'Kayıt edilecek oyun yok';
    try {
      saves[slot] = await store.save(slot, current);
      return null;
    } catch (e) {
      return 'Kaydedilemedi: $e';
    }
  }

  Future<void> deleteSave(SaveSlot slot) async {
    await store.delete(slot);
    saves.remove(slot);
    notifyListeners();
  }

  Future<void> _autosave() async {
    if (career == null) return;
    final failure = await _saveTo(SaveSlot.auto);
    if (failure != null) debugPrint(failure);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !busy) _autosave();
  }

  Future<void> startCareer(String clubId) async {
    await _run(() async {
      final fresh = await compute(_parseWorld, _worldJson!);
      career = Career(world: fresh, userClubId: clubId, random: Random(), budgetBonus: bonusActive);
      next = career!.nextUserMatch();
      await _autosave();
    });
  }

  Future<void> quitCareer() async {
    await _autosave();
    career = null;
    next = null;
    notifyListeners();
  }

  Future<void> finishMatch(MatchResult result) async {
    await _run(() async {
      career!.completeUserMatch(result);
      next = career!.nextUserMatch();
      await _autosave();
    });
  }

  void setMatchMode(MatchMode mode) {
    matchMode = mode;
    notifyListeners();
  }

  void toggleTheme() {
    themeMode = themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void selectionChanged() => notifyListeners();

  void refresh() => notifyListeners();

  Future<void> endSeason() => _run(() async {
    career!.endSeason();
    await _autosave();
  });

  Future<void> startNextSeason() => _run(() async {
    career!.startNextSeason();
    next = career!.nextUserMatch();
    await _autosave();
  });

  void takeJob(String clubId) {
    career!.takeJob(clubId);
    notifyListeners();
    _autosave();
  }

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    notifyListeners();
    await SchedulerBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 16));
    try {
      await action();
    } catch (e, stack) {
      error = '$e';
      debugPrint('$e');
      debugPrintStack(stackTrace: stack);
    }
    busy = false;
    notifyListeners();
  }
}
