# FFM27 – Plan

Basit, hızlı oynanan bir futbol menajerlik oyunu. Kişisel kullanım, reklamsız, offline.

## Platform ve teknoloji
- **Android** (APK ile doğrudan kurulum)
- **Flutter / Dart**
- Başlangıç verisi: uygulamaya gömülü JSON
- Kayıtlı oyun: tüm dünya + kariyer durumu gzip'li JSON olarak uygulama klasöründe (otomatik kayıt + 3 slot)
- Veri hazırlama: Python scripti (repo içinde `tools/`)

## Lig yapısı
İki tür lig olacak:

| Tür | Ligler | Ne olur |
|---|---|---|
| **Oynanabilir** | Süper Lig, 1. Lig | Takımını buradan seçersin, tam fikstür, küme düşme/çıkma |
| **Simüle** | EA FC 27'deki tüm erkek ligleri: 8 büyük lig, İngiltere 2–4, İspanya/İtalya/Fransa 2, Almanya 2–3, İskoçya, Avusturya, İsviçre, Danimarka, Polonya, Norveç, İsveç, Romanya, İrlanda, MLS, Liga MX, Arjantin, Suudi, Kore, Çin, Avustralya, Hindistan; ayrıca tam ligi olmayan kulüpler için "diğer kulüpler" havuzu (Yunanistan, Çekya, Güney Amerika …) | Arka planda hızlı simülasyonla oynanır, oyuncuları transfer edilebilir, takımları Avrupa'ya katılır |

İleride simüle liglerin de oynanabilir yapılması sadece bir bayrak değişikliği olacak (`playable: true`). Kovulup yurt dışından teklif alma da böyle mümkün hale gelir.

## Avrupa kupaları
Üç kupa da 2024 sonrası UEFA formatıyla oynanır (`packages/ffm_core/lib/src/europe`):

| | Şampiyonlar Ligi | Avrupa Ligi | Konferans Ligi |
|---|---|---|---|
| Lig aşaması | 36 takım, 4 torba, her torbadan 2 rakip, 8 maç | 36 takım, 4 torba, 8 maç | 36 takım, 6 torba, her torbadan 1 rakip, 6 maç |
| Eleme turu (çift maç) | kaybeden Avrupa Ligi'ne düşer | kaybeden Konferans Ligi'ne düşer | kaybeden elenir |

- **Katılım**: 5 yıllık ülke katsayısı sıralamasına göre kontenjan tablosu (`UefaRules.accessLists`); kupa sahipleri (ŞL ve AL şampiyonu ŞL'ye, KL şampiyonu AL'ye), 2 Avrupa performans kontenjanı, ülke başına en fazla 7 kulüp.
- **Kura**: aynı ülkeden rakip yok, bir ülkeden en fazla 2 rakip, 4 iç saha / 4 deplasman, üst üste 3 iç saha veya deplasman yok. Fikstür şablonu `tools/league_phase_template.py` ile üretilir; kura kulüpleri şablon yuvalarına ülke kısıtlarını sağlayacak şekilde yerleştirir.
- **Sıralama ölçütleri**: puan, averaj, atılan gol, deplasman golü, galibiyet, deplasman galibiyeti, rakiplerin puanı/averajı/golü, disiplin puanı, kulüp katsayısı.
- **Eleme ağacı**: ilk 8 son 16'ya, 9–24 play-off'a ((9/10–23/24), (11/12–21/22) …). 1-2, 3-4, 5-6, 7-8 farklı yarılarda; üst sıradaki kulüp rövanşı evinde oynar. Deplasman golü yok, uzatma ve penaltı var; final tarafsız sahada tek maç.
- **Kartlar**: 3 sarı = 1 maç ceza; sarılar eleme turundan ve çeyrek finalden sonra silinir. Kırmızı kart ayrıca ceza getirir.
- **Para ve katsayı**: katılım, galibiyet/beraberlik ve tur primleri (yaklaşık rakamlar); galibiyet 2, beraberlik 1 katsayı puanı, tur bonusları. Ülke katsayısı = kulüp puanları / katılımcı sayısı.
- Kura 24 (Konferans Ligi için 8) hazır fikstür şablonundan birine yerleştirme yapar; nadir durumlarda (ör. bir torbada aynı ülkeden 4–5 kulüp) ülke kısıtı çözülemez; o zaman önce "aynı ülkeden en fazla 3 rakip"e, gerekirse daha fazlasına gevşetilir.
- Sınırlamalar: tek eleme turu var. EA verisinde olmayan ülkeler (Sırbistan, İsrail …) yok. Başlangıç kulüp katsayıları yaklaşık değerlerdir (`UefaRules.clubSeeds`).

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

## Kariyer kuralları (uygulanan)
- **Takvim**: sezon 47 hafta (1 Temmuz başlangıç). Transfer dönemi 1–9. ve 27–31. haftalar; serbest oyuncular her zaman imzalanabilir.
- **Gelir**: lig yayın geliri (lige ve itibara göre), sponsorluk (itibar²), iç saha bilet geliri (kapasite × doluluk × bilet fiyatı, Avrupa maçında ×1.6), Avrupa primleri. **Gider**: oyuncu ve personel maaşları, tesis bakımı, yatırımlar, bonservisler.
- **Maaş bütçesi**: sezon başında sabitlenir: mevcut maaşların %110'u ile tahmini haftalık gelirin %75'inden büyük olanı.
- **Transfer**: satıcı kulüp istenen bedeli oyuncunun kadrodaki önemine ve sözleşme süresine göre belirler; %75'in üstündeki tekliflere karşı teklif verir. Oyuncu maaş talebi kulüp itibarı farkıyla artar; 5+ itibar daha büyük kulüpten oyuncu gelmez. Satış listesindeki oyunculara AI kulüplerden teklif gelir. AI kulüpler kendi aralarında transfer yapar.
- **Sezon sonu**: küme düşme/çıkma (Süper Lig 3 düşer, 1. Lig'den 2 direkt + play-off; İngiltere, İspanya, İtalya, Almanya, Fransa alt ligleri de bağlı), yaşa göre gelişim/düşüş (antrenman tesisi ve personel etkiler), emeklilik, altyapıdan gençler (altyapı seviyesi), sözleşmesi bitenlerin ayrılması (AI kulüpler çoğunu yeniler), kadro tamamlama, değerlerin güncellenmesi.
- **Yönetim**: sezon başında kadro gücüne göre beklenen sıra; sezon sonunda güven puanı güncellenir, %20'nin altı kovulma. Beklentinin çok üstünde ya da şampiyon olunca daha büyük kulüplerden teklif gelir.
- **Tesis etkileri**: sağlık merkezi + fizyoterapist + kondisyoner sakatlık süresini kısaltır; analiz departmanı rakip raporunun ayrıntısını belirler; gözlem ağı + gözlemciler transfer pazarında oyuncu gücünün ne kadar net görüneceğini belirler.

## Aşamalar
1. **Veri hattı**: veri setlerini incele, Python scripti, `world.json`
2. **Çekirdek (UI yok)**: Dart modelleri, fikstür üretici, maç motoru, lig tablosu, testler
3. **Avrupa kupaları**: Şampiyonlar Ligi, Avrupa Ligi, Konferans Ligi; eleme turu, kura, lig aşaması, eleme ağacı, katsayılar ✅
4. **Arayüz MVP'si**: takım seç, kadro, maç ekranı, tablo. Bir sezon baştan sona oynanabilir ✅
5. **Kariyer**: transfer, bütçe, sezon geçişi, kovulma / teklifler, tesis yükseltme ve personel alımı ✅
6. **Kayıt / yükleme ve cila**: kayıt/yükleme ✅ (her maç ve sezon adımından sonra otomatik kayıt, 3 elle kayıt slotu, "Devam et"); kalanlar aşağıdaki listede
7. **Genişleme**: daha fazla lig, simüle ligleri oynanabilir yapmak

## Yapılacaklar
- (Yapıldı) Kondisyon: maç dakikasına/yaşa/fiziksele göre yorulma, haftalık toparlanma (kondisyon antrenörü ve antrenman tesisi etkiler), maç gücüne etkisi, AI rotasyonu. Gelecek: maç içi yorulma, yorgunlukta sakatlık riski, antrenman yükü.
- (Yapıldı) İstatistik ekranları: oyuncu sıralamaları (gol, asist, kart, maç), takım sıralamaları ve lig özeti, kendi takımım.
- **Kadro kuralları**: lig bazında yabancı oyuncu sınırı (kadroda ve sahada), yaş kuralları (ör. kadroda yerli genç / U21 zorunluluğu), kural ihlalinde kadro/maç uyarısı ve AI kulüplerin de kurala uyması.
- **Kural lobiciliği**: menajer federasyona kural değişikliği önerisi sunabilir (ör. yabancı sınırını artır/azalt); itibar, başarı ve diğer kulüplerin desteğine göre sezon sonunda oylanır, kabul edilirse sonraki sezondan geçerli olur.
- Türkiye Kupası.
- Sezon başında ilk haftaların tek tuşla geçmesi yerine "haftayı ilerlet" düğmesi.
- APK sabit anahtar imzası: kod hazır, GitHub'a `KEYSTORE_B64` ve `KEYSTORE_PASSWORD` secret'ları eklenince devreye girer.
- Büyük kulüplerin aşırı zenginleşmesini dengeleme.
