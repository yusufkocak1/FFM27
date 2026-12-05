import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:ffm_core/ffm_core.dart';
import 'package:flutter/foundation.dart';

import '../format.dart';
import 'save_backend.dart';
import 'save_backend_io.dart' if (dart.library.js_interop) 'save_backend_web.dart';

enum SaveSlot {
  auto('auto', 'Otomatik kayıt'),
  slot1('slot1', 'Kayıt 1'),
  slot2('slot2', 'Kayıt 2'),
  slot3('slot3', 'Kayıt 3');

  const SaveSlot(this.key, this.displayName);

  final String key;
  final String displayName;

  static const manual = [slot1, slot2, slot3];
}

class SaveInfo {
  const SaveInfo({
    required this.slot,
    required this.clubId,
    required this.clubName,
    required this.season,
    required this.date,
    required this.savedAt,
    required this.description,
  });

  factory SaveInfo.of(SaveSlot slot, Career career) {
    final phase = career.phase == CareerPhase.season ? 'Hafta ${career.week}' : 'Sezon arası';
    return SaveInfo(
      slot: slot,
      clubId: career.userClubId,
      clubName: career.club.name,
      season: career.world.season,
      date: dateLabel(career.date),
      savedAt: DateTime.now(),
      description: '${career.world.season} · $phase',
    );
  }

  factory SaveInfo.fromJson(SaveSlot slot, Map<String, dynamic> json) => SaveInfo(
    slot: slot,
    clubId: json['clubId'] as String,
    clubName: json['clubName'] as String,
    season: json['season'] as String,
    date: json['date'] as String,
    savedAt: DateTime.parse(json['savedAt'] as String),
    description: json['description'] as String,
  );

  final SaveSlot slot;
  final String clubId;
  final String clubName;
  final String season;
  final String date;
  final DateTime savedAt;
  final String description;

  Map<String, dynamic> toJson() => {
    'clubId': clubId,
    'clubName': clubName,
    'season': season,
    'date': date,
    'savedAt': savedAt.toIso8601String(),
    'description': description,
  };
}

Uint8List _encode(Map<String, dynamic> json) => GZipEncoder().encodeBytes(utf8.encode(jsonEncode(json)));

Map<String, dynamic> _decode(Uint8List bytes) =>
    jsonDecode(utf8.decode(GZipDecoder().decodeBytes(bytes))) as Map<String, dynamic>;

class SaveStore {
  SaveStore([SaveBackend? backend]) : _backend = backend ?? createBackend();

  final SaveBackend _backend;

  String _data(SaveSlot slot) => '${slot.key}.ffm';

  String _meta(SaveSlot slot) => '${slot.key}.json';

  Future<Map<SaveSlot, SaveInfo>> list() async {
    final result = <SaveSlot, SaveInfo>{};
    for (final slot in SaveSlot.values) {
      try {
        final bytes = await _backend.read(_meta(slot));
        if (bytes == null) continue;
        result[slot] = SaveInfo.fromJson(slot, jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
      } catch (_) {
        continue;
      }
    }
    return result;
  }

  Future<SaveInfo> save(SaveSlot slot, Career career) async {
    final info = SaveInfo.of(slot, career);
    final bytes = await compute(_encode, career.toSave());
    await _backend.write(_data(slot), bytes);
    await _backend.write(_meta(slot), utf8.encode(jsonEncode(info.toJson())));
    return info;
  }

  Future<Career> load(SaveSlot slot) async {
    final bytes = await _backend.read(_data(slot));
    if (bytes == null) throw StateError('Kayıt bulunamadı');
    final json = await compute(_decode, bytes);
    return Career.restore(json);
  }

  static const _bonusFlag = 'bonus.flag';

  Future<bool> readBonus() async {
    try {
      return await _backend.read(_bonusFlag) != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> writeBonus() => _backend.write(_bonusFlag, Uint8List.fromList([1]));

  Future<void> delete(SaveSlot slot) async {
    await _backend.delete(_data(slot));
    await _backend.delete(_meta(slot));
  }
}
