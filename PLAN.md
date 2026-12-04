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
Temel alanlar: `name, birthDate, position, clubId, nationality, value, wage, contractUntil`

### Özellikler (1–20 ölçeği)
**Saha oyuncuları (14):**
- Teknik: Bitiricilik, Uzaktan şut, Pas, Orta, Top sürme, İlk kontrol, Kafa, Top kapma, Markaj
- Zihinsel: Pozisyon alma, Vizyon, Soğukkanlılık
- Fiziksel: Hız, Güç/dayanıklılık

**Kaleciler (8):** Refleks, Elle kontrol, Bire bir, Hava topu, Pozisyon alma, Ayakla oyun, Degaj, Liderlik

Mevki gücü (GK, CB, FB, DM, CM, AM, W, ST), özelliklerin mevkiye özgü ağırlıklarla birleşimidir. Maç motoru özellikleri doğrudan kullanır (şut: Bitiricilik vs Refleks/Bire bir, oyun kontrolü: Pas/Vizyon, duran top: Kafa vs Hava topu).

### Kaynaklar
| Lig | Kaynak |
|---|---|
| Süper Lig + Avrupa ligleri | Kaggle EA FC 27 veri seti (`mikedpad/ea-sports-fc27-player-ratings`, 2026-27 kadroları; `KAGGLE_API_TOKEN` ile), özellikler 1–20'ye dönüştürülür. FC 26 seti yedek kaynak ve 1. Lig eşleştirmesi için kullanılır |
| TFF 1. Lig | Vikipedi kadroları; FC 26'da kaydı olan oyuncular gerçek özellikleriyle, diğerleri mevki şablonundan kontrollü rastgelelikle üretilir |
| Piyasa değeri, sözleşme, doğum tarihi | Transfermarkt veri seti (`https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/*.csv.gz`, anahtarsız) |

Transfermarkt setinde TFF 1. Lig yok (kontrol edildi). Python scripti (`tools/`) kaynakları birleştirir ve `assets/data/world.json` üretir. Eksikler için elle düzenlenebilir `overrides.json`.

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

## Kulüp gelişimi: tesisler ve personel
Her kulübün bir teknik direktörü (gerçek isim, Vikipedi), 5 tesisi ve personel kadrosu vardır. Başlangıç değerleri kulübün büyüklüğünden türetilir (`world.json` içinde `facilities`, `staff`). Oyuncu kulübü devraldığında eski teknik direktörün yerini alır; diğer kulüplerin hocaları kovulma/teklif döngüsünde yer değiştirir.

**Tesisler (seviye 1–5).** Yükseltme yönetimden bütçe onayı ister, bir maliyeti ve tamamlanma süresi (hafta) vardır, her seviye haftalık bakım gideri ekler.

| Tesis | Etkisi |
|---|---|
| Antrenman tesisi | Oyuncu gelişim hızı, yaşlı oyuncularda düşüşün yavaşlaması |
| Altyapı akademisi | Sezon sonu gelen genç oyuncuların sayısı ve kalitesi |
| Sağlık merkezi | Sakatlık olasılığı ve iyileşme süresi |
| Analiz departmanı | Maç öncesi rakip raporu, taktik çarpanına küçük bonus |
| Gözlem ağı | Transfer listesinde özelliklerin ne kadar net görüneceği, yurt dışından oyuncu keşfi |

**Personel (sayı).** Her rol için en az/en çok sayı vardır (`staffRoles`); her personel haftalık maaş alır. Üst sınırı ilgili tesisin seviyesi belirler (ör. 1. seviye antrenman tesisinde en çok 3 antrenör).

| Rol | Etkisi |
|---|---|
| Antrenör | Saha oyuncularının gelişim hızı (antrenman tesisiyle çarpılır) |
| Kaleci antrenörü | Kalecilerin gelişimi |
| Kondisyoner | Maç içi yorulma, sakatlık riski |
| Analist | Analiz departmanının etkisini artırır |
| Gözlemci | Gözlem ağının etkisini artırır, aynı anda izlenebilecek oyuncu sayısı |
| Fizyoterapist | İyileşme süresi |

Etkiler küçük ve birikimlidir: tek sezonda fark yaratmaz, birkaç sezonluk yatırımda kulübü bir üst seviyeye taşır.

## Aşamalar
1. **Veri hattı**: veri setlerini incele, Python scripti, `world.json`
2. **Çekirdek (UI yok)**: Dart modelleri, fikstür üretici, maç motoru, lig tablosu, testler
3. **Şampiyonlar Ligi**: kura, lig aşaması, eleme ağacı
4. **Arayüz MVP'si**: takım seç, kadro, maç ekranı, tablo. Bir sezon baştan sona oynanabilir
5. **Kariyer**: transfer, bütçe, sezon geçişi, kovulma / teklifler, tesis yükseltme ve personel alımı
6. **Kayıt / yükleme ve cila**: Türkiye Kupası, Avrupa Ligi, istatistik ekranları
7. **Genişleme**: daha fazla lig, simüle ligleri oynanabilir yapmak
