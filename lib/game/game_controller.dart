import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

enum MatchMode { watch, quick }

World _parseWorld(String text) => World.parse(text);

class GameController extends ChangeNotifier {
  String? _worldJson;
  World? world;
  Career? career;
  UserMatch? next;
  bool busy = false;
  String? error;
  MatchMode matchMode = MatchMode.watch;
  ThemeMode themeMode = ThemeMode.light;

  bool get loaded => world != null;

  Future<void> load() async {
    try {
      _worldJson = await rootBundle.loadString('assets/data/world.json');
      world = await compute(_parseWorld, _worldJson!);
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  Future<void> startCareer(String clubId) async {
    await _run(() async {
      world = await compute(_parseWorld, _worldJson!);
      career = Career(world: world!, userClubId: clubId, random: Random());
      next = career!.nextUserMatch();
    });
  }

  void quitCareer() {
    career = null;
    next = null;
    notifyListeners();
  }

  Future<void> finishMatch(MatchResult result) async {
    await _run(() async {
      career!.completeUserMatch(result);
      next = career!.nextUserMatch();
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

  Future<void> endSeason() => _run(() async => career!.endSeason());

  Future<void> startNextSeason() => _run(() async {
    career!.startNextSeason();
    next = career!.nextUserMatch();
  });

  void takeJob(String clubId) {
    career!.takeJob(clubId);
    notifyListeners();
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
      debugPrintStack(stackTrace: stack);
    }
    busy = false;
    notifyListeners();
  }
}
