# ffm_core

Oyunun arayüzsüz çekirdeği: veri modelleri, kadro seçimi, maç motoru, fikstür ve puan tablosu. Saf Dart; Flutter uygulaması bu paketi kullanır.

```bash
cd packages/ffm_core
dart pub get
dart test
```

Deneme araçları (`assets/data/world.json` okunur):

```bash
dart run bin/watch_match.dart galatasaray fenerbahce
```

```bash
dart run bin/watch_match.dart galatasaray fenerbahce 42 300
```

```bash
dart run bin/simulate_season.dart tr1
```

```bash
dart run tool/calibrate.dart tr1 5
```

Avrupa kupaları (sezon sayısı, tohum, takip edilen ülke):

```bash
dart run bin/simulate_europe.dart 2 42 Türkiye
```

| Klasör | İçerik |
|---|---|
| `lib/src/model` | `World`, `Club`, `Player`, `League`, `PositionWeights` (mevki gücü) |
| `lib/src/team` | `Formation`, `Tactic`, `LineupPicker` (otomatik ilk 11), `TeamStrength` (defans/orta saha/hücum) |
| `lib/src/match` | `MatchSimulation` (dakika dakika, İzle modu), `QuickMatch` (arka plan maçları), `MatchModel` (ortak olasılıklar), `Commentary` (Türkçe anlatım) |
| `lib/src/competition` | `FixtureGenerator`, `LeagueTable` (puan, ikili averaj, averaj, atılan gol), `LeagueSeason`, `Availability` (sakatlık, kart cezası) |
| `lib/src/europe` | `UefaRules`, `Coefficients`, `Qualification`, `LeaguePhaseDraw`, `LeaguePhaseTable`, `Tie`, `EuropeanCompetition`, `EuropeanSeason` |

Kalibrasyon hedefleri (Süper Lig): maç başına ~2.7 gol, %42–45 ev sahibi galibiyeti, %23–26 beraberlik, ~0.2 kırmızı kart, gol kralı 22–33 gol. Ayarlar `MatchModel` içindeki sabitlerdedir.
