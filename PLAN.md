# FFM27 – Plan

Basit, hızlı oynanan bir futbol menajerlik oyunu. Kişisel kullanım, reklamsız, offline.

## Platform ve teknoloji
- **Android** (APK ile doğrudan kurulum)
- **Flutter / Dart**
- Başlangıç verisi: uygulamaya gömülü JSON
- Kayıtlı oyun: SQLite (sqflite) veya Hive
- Veri hazırlama: Python scripti (repo içinde `tools/`)

## Lig yapısı
İki tür lig olacak:

| Tür | Ligler | Ne olur |
|---|---|---|
| **Oynanabilir** | Süper Lig, 1. Lig | Takımını buradan seçersin, tam fikstür, küme düşme/çıkma |
| **Simüle** | İngiltere, İspanya, İtalya, Almanya, Fransa, Portekiz, Hollanda, Belçika (+ sonra diğerleri) | Arka planda hızlı simülasyonla oynanır, oyuncuları transfer edilebilir, takımları Avrupa'ya katılır |

İleride simüle liglerin de oynanabilir yapılması sadece bir bayrak değişikliği olacak (`playable: true`). Kovulup yurt dışından teklif alma da böyle mümkün hale gelir.

## Avrupa kupaları
- **Şampiyonlar Ligi**, güncel format: 36 takımlı lig aşaması (her takım 8 maç), 9–24 arası play-off, sonra son 16'dan finale tek maç/çift maç eleme.
- Katılımcılar her sezon, önceki sezonun lig sıralamalarından belirlenir (ülke kotaları sabit tablo).
- Kapsam dışındaki ülkelerden gelen takımlar için küçük bir "diğer kulüpler" havuzu tutulur (ör. Celtic, Salzburg, Kızılyıldız).
- Sonraki aşamada Avrupa Ligi ve Konferans Ligi aynı motorla eklenir.

## Oyuncu verisi
Oyuncu modeli: `name, age, position (GK/DF/MF/FW), rating (1–99), value, wage, nationality, clubId`

Kaynaklar:
1. **EA FC veri seti (Kaggle, CSV)**: Süper Lig ve büyük Avrupa ligleri için gerçekçi `rating`.
2. **Transfermarkt tabanlı veri seti (Kaggle)**: EA FC'de olmayan ligler, özellikle **TFF 1. Lig**. Bu oyuncularda `rating`, piyasa değeri, yaş ve lig seviyesinden formülle türetilir.
3. Eksik kalan kadrolar için elle düzenlenebilir bir `overrides.json`.

Python scripti bu kaynakları birleştirir ve `assets/data/world.json` üretir. Yeni sezon geldiğinde CSV'ler güncellenir, script yeniden çalıştırılır.

> Not: Veri setlerinin TFF 1. Lig'i ne kadar kapsadığı, ilk adımda indirip kontrol edilecek.

## Oyun döngüsü (bir hafta)
1. Kadro / diziliş / taktik (Hücum–Dengeli–Defans)
2. Maç (saha görseli yok, sadece metin). İki mod:
   - **İzle**: dakika dakika akan skor ve olay metni, hız ayarı, devre arası ve maç içi değişiklik
   - **Hızlı sonuç**: maç anında simüle edilir, skor ve golcüler direkt gösterilir
   - Varsayılan mod ayarlardan seçilir, her maç öncesi de değiştirilebilir
3. Diğer tüm maçlar (tüm ligler + Avrupa) anında simüle edilir
4. Tablo, fikstür, gol krallığı güncellenir
5. Transfer penceresiyse: teklif ver / al / sat

Sezon sonu: küme düşme/çıkma, yaşlanma ve gelişim, emeklilik, yeni genç oyuncular, Avrupa kotaları, menajer değerlendirmesi (kovulma / teklif).

## Maç motoru
- Takım gücü: ilk 11'den hesaplanan hücum, orta saha ve defans puanı
- 90 dakika × olay olasılığı (atak, şut, gol), ev sahibi avantajı ve taktik çarpanı
- Golcü seçimi: mevkiye göre ağırlıklı rastgele
- Kart ve sakatlık: düşük olasılıklı olaylar
- Arka plan maçları için aynı mantığın tek adımlı hızlı versiyonu

## Aşamalar
1. **Veri hattı**: veri setlerini incele, Python scripti, `world.json`
2. **Çekirdek (UI yok)**: Dart modelleri, fikstür üretici, maç motoru, lig tablosu, testler
3. **Şampiyonlar Ligi**: kura, lig aşaması, eleme ağacı
4. **Arayüz MVP'si**: takım seç, kadro, maç ekranı, tablo. Bir sezon baştan sona oynanabilir
5. **Kariyer**: transfer, bütçe, sezon geçişi, kovulma / teklifler
6. **Kayıt / yükleme ve cila**: Türkiye Kupası, Avrupa Ligi, istatistik ekranları
7. **Genişleme**: daha fazla lig, simüle ligleri oynanabilir yapmak
