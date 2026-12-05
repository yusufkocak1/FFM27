# Veri hattı

`assets/data/world.json` dosyasını üretir.

```bash
pip install -r tools/requirements.txt
python3 tools/build_world.py
```

`KAGGLE_API_TOKEN` ortam değişkeni gerekir. İndirilenler `tools/cache/` altında tutulur (git dışı); silinirse yeniden indirilir.

| Adım | Kaynak |
|---|---|
| Süper Lig, 8 Avrupa ligi, "diğer kulüpler" havuzu | EA FC 27 (Kaggle `mikedpad/ea-sports-fc27-player-ratings`), `--ea-source fc26` ile FC 26 |
| Piyasa değeri, sözleşme | Transfermarkt (doğum tarihi + isim ile eşleştirme) |
| 1. Lig kadroları, stadyumlar | İngilizce Vikipedi, `2026–27 TFF 1. Lig` ve kulüp sayfaları |
| 1. Lig özellikleri | Varsa FC 26 kaydı, yoksa mevki profilinden kontrollü rastgele üretim |
| Teknik direktörler | Vikipedi lig sezon sayfalarındaki "Personnel" tablosu, yoksa kulüp sayfası bilgi kutusu |
| Tesis ve personel | Kulüp itibarından türetilen başlangıç değerleri |
| Sol/sağ taraf (bek, kanat) | EA ayrıntılı mevkileri (LB, RB, LW, RW...), Transfermarkt alt mevkisi; yoksa ayak ve oyuncu kimliğinden türetme |
| Eksik değerler | Eşleşen oyunculardan öğrenilen değer modeli (reyting, yaş, lig) |

Elle düzeltmeler: `tools/data/overrides.json`

```json
{
  "players": {"ea231747": {"value": 90000000, "attributes": {"pace": 20}}},
  "clubs": {"corum": {"stadium": "Çorum Şehir Stadyumu", "facilities": {"youth": 3}}},
  "managers": {"malmo-ff": {"name": "Örnek Hoca", "nationality": "Sweden"}},
  "removePlayers": ["w-bursaspor-ornek-oyuncu"],
  "addPlayers": []
}
```

Lig listesi, havuz kulüpleri, mevki ağırlıkları ve ölçek ayarları `tools/ffm/config.py` içindedir.

## Kadro güncellemesi (Aralık 2026)

`python3 tools/squad_updates.py --apply` Wikipedia'daki güncel kulüp kadrolarını okur, mevcut oyuncuları
(benzersiz isim + uyruk eşleşmesiyle) yeni kulüplerine taşır ve `tools/data/overrides.json` içine yazar.
Yeni oyuncu eklemez. Ardından `python3 tools/build_world.py` ile `world.json` yeniden üretilir.
