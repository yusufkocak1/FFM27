# FFM27

**Fast Football Manager**: çevrimdışı Android futbol menajerliği (Flutter). Tasarım ve yol haritası: [PLAN.md](PLAN.md).

## Yapı
- `tools/`: veri hattı (Python), `assets/data/world.json` üretir
- `packages/ffm_core/`: oyun çekirdeği (Dart, UI yok): maç motoru, ligler, Avrupa kupaları, kariyer
- `lib/`: Flutter arayüzü

## Çalıştırma
```bash
flutter run
```
Web'de denemek için:
```bash
flutter build web --release && cd build/web && python3 -m http.server 8765
```
Çekirdek testleri:
```bash
cd packages/ffm_core && dart test
```

## APK
Her push'ta GitHub Actions `Android APK` iş akışı bir release APK üretir; çalıştırmanın sayfasındaki `ffm27-apk` artifact'ından indirilir.
