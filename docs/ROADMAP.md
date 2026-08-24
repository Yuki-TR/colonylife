# ColonyLife — Yürütme Planı ve Mimari Kurallar (ROADMAP)

> Durum: Canlı belge · Oluşturma: 2026-08-22
> Bu belge **yürütmeyi** yönetir: ne yapılacak, ne yapılmayacak, mimari hangi
> kurallarla büyüyecek. Tasarım detayı GDD'dedir (`docs/GDD.md`); ikisi çelişirse
> GDD tasarım, bu belge sıra/kural kaynağıdır.
>
> **v0.1 sonrası** yürütme (Milestone A-L, TD-23+ teknik borç, kilitli tasarım
> kararları): `docs/IMPLEMENTATION_PLAN.md`. Bu belgenin §4/§5/§6 kuralları orada da geçerlidir.

---

## 1. Hedef ve Başarı Tanımı

**Hedef:** Telefonda (önce Android) akıcı çalışan, RimWorld esintili ama kendi
kimliği olan grid tabanlı koloni simülasyonu. PC prototip geliştirme ortamıdır,
birincil platform mobil.

**Ürün başarı tanımı (v0.1 "oynanabilir dilim"):**
1. Oyuncu telefonda **sadece dokunarak** oynayabilir (hiçbir zorunlu eylem klavyede değil).
2. 5+ kolonist ile ağaç kesme → taşıma → inşa döngüsü çalışır.
3. Kolonistler ihtiyaçlarına tepki verir (aç → yer, yorgun → uyur).
4. Kayıt/yükleme kayıpsız çalışır.
5. Orta seviye bir telefonda 30 FPS'in altına düşmez (50x50 harita).

---

## 2. Mevcut Durum (kodla doğrulanmış)

| Sistem | Durum | Not |
|---|---|---|
| Grid + A* yol bulma + smooth path | ✅ | String-pulling var |
| Kolonist hareket/animasyon/seçim | ✅ | |
| HARVEST job (ağaç → odun) | ✅ | Çekirdek döngü kanıtlandı |
| HAUL + stockpile envanteri | ✅ | İki duraklı akış; kilitlenme giderildi |
| BUILD ataması | ⚠️ | Maliyet hiç harcanmıyor (TD-04) |
| İhtiyaçlar (hunger/rest/mood) | ✅ | Otonom döngü canlı: aç → depodan yer, yorgun → uyur |
| TimeManager (pause/1x/2x/3x) | ✅ | Kolonistler ölçekliyor (`game_time_scale`) |
| Save/Load fonksiyonu | ⚠️ | UI'sız, save_version alanı yok |
| Dokunmatik tap/pinch/pan + jest ayrımı | ✅ | Komut parmak bırakılınca tetiklenir |
| Tek parmak kamera pan | ✅ | NORMAL modda; designate'de rect seçimi |
| HUD butonları (hız/mod/bina) | ✅ | MobileHud, klavye kısayolları da canlı |
| İsim üretici + göçmen eventi (sınır 12) | ✅ | Faz 5; `migration_test` yeşil |
| Raid/flee/melee combat + minimal ölüm | ✅ | Faz 6; `raid_test` yeşil |
| Gün/gece döngüsü + gece uyku tercihi | ✅ | Faz 7; `day_night_test` yeşil |
| Hava (yağmur, sadece atmosfer) | ✅ | Faz 7; `weather_layer.gd` |
| Ana menü (yeni oyun/devam) | ✅ | Faz 8; `main_menu_test` yeşil |

---

## 3. Faz Planı

Her fazın **kabul kriterleri** vardır; kriterler geçilmeden sonraki faza geçilmez.
"Çalışan dikey dilim" her fazda korunur.

### Faz 0 — Mobil oynanabilirlik temeli ← KOD TAMAM (cihaz doğrulaması bekler)
- [x] P0 hata düzeltmeleri (TD-01, TD-02, TD-03 + deposit sinyal sırası hatası)
- [x] Tap/drag ayrımı: komut parmak **bırakılınca** tetiklenir; eşik aşılırsa jest olur
- [x] Normal mod: tek parmak sürükle = kamera pan
- [x] Designate modu: tek parmak sürükle = kare seçimi; iki parmak = zoom+pan
- [x] Mobil HUD: hız butonları (II/1x/2x/3x), mod butonları (Sec/Kes/Insa), bina çipleri
- [x] `emulate_mouse_from_touch=false` — fare ve dokunuş ayrı, deterministik yollar

**Kabul:** Fare taklıyken tüm eski davranışlar aynen çalışır; dokunmatikte tap=komut,
sürükle=pan/seçim, pinch=zoom; klavye kısayolları hâlâ çalışır. Headless testler yeşil.

### Faz 1 — Dünya üretimi ← KOD TAMAM (kabul testleri yeşil)
- [x] Seed'li harita üretici: çimen/toprak/su/kum lekeleri, ağaç kümeleri, taşlar
- [x] Sabit test verisi (test_obstacles, tree_cells, sabit spawn) kaldırıldı
- [x] Spawn noktası: geçilebilir merkez bulunur + BFS ile kaynak erişilebilirliği garantisi
**Kabul:** Aynı seed → birebir aynı harita; rastgele seed → oynanabilir başlangıç.

### Faz 2 — İhtiyaçlar davranışa bağlanır ← KOD TAMAM (otonomi testi yeşil)
- [x] Yemek kaynağı: çalı (harvest → food) + EAT durumu
- [x] Uyku: SLEEP durumu — v1 yerinde uyuma; yatak görseli/objesi Faz 5'e ertelendi
- [x] Otomatik karar: IDLE kolonist önce kişisel ihtiyca bakar (niyet sistemi, oyuncu emri önceliği korunur)
- [x] Mood sonuçları: ColonistBar'da gerçek barlar görünür (uyarı ikonu sonraki faza)
**Kabul:** Kolonistler saatlerce kendi halinde yaşar; açlık/rest kritik eşiğe inince
kendi kendine yer/uyur; müdahalesiz kolonist ölmez (v0.1'de ölüm yok, %0'a sabitlenir).

### Faz 2B — Yükseklik, Nehirler & Barajlar ← KOD TAMAM (kullanıcı isteği)
- [x] Yükseklik haritası (0..4 seviye, hücre başına byte — Node yok)
- [x] Eğim kuralı: |Δh|≤1 yürünür; üzeri uçurum → özel grid A* yazıldı (AStarGrid2D yetmezdi)
- [x] Garantili en az bir ÇIKILAZ zirve (dik halka) + tek doğal rampa koridoru
- [x] Nehirler: yüksek kaynaktan aşağıya kazınan su yatakları + kum kıyılar
- [x] Uçurum kenar gölgesi + rakim aydınlatması (okunur arazi)
- [x] MERDIVEN binası: dik kenara kurulur, |Δh|≤2 geçiş açar (ucurum tırmanma v1)
- [x] BARAJ binası: yalnız su üzerine kurulur, nehri bloklar
- [ ] Su akış simülasyonu (barajın suyu gerçekten tutması) — akış modeli fazi için not

### Faz 3 — Ekonomi zinciri ← KOD TAMAM (ekonomi testi yeşil)
- [x] İnşa maliyeti: malzeme yoksa iş kuyrukta BEKLER (atanmaz), depo yeterli olunca rezerve edilip serbest kalır; iptalde iade
- [x] Haul iyileştirme: en yakın boş depo karesi + hücre başı kapasite (10) + dolunca taşıma durur
- [x] Atölye üretimi: odun×2 → tahta×1 (PRODUCE işi, rezervasyonlu, tek üretim kuyruğu)
- [x] ResourceDef'ler gerçekten yüklenir: item renkleri .tres'ten (TD-05 kapandı)
- [x] Atölyeye özel tezgah görseli (TD-08 kapandı)
**Kabul:** Odunsuz duvar çekilemez; odun deposuna düşer, duvar işi otomatik ilerler.

### Faz 4 — Kayıt/Yükleme ← KOD TAMAM (save_load_test yeşil)
- [x] `save_version` alanı + ileri sürüm reddi (göç stratejisi: v arttıkça load'da dönüşüm fonksiyonları)
- [x] Seed-tabanlı dünya geri yükleme: harita KAYDEDİLMEZ, seed ile yeniden üretilir; farklar (kesilen nesneler `removed_object_cells`, yapılan binalar) ayrıca saklanır
- [x] Yerdeki eşyalar, depo (hücre+doluluk+envanter), kolonistler (isim/renk/konum/ihtiyaç/taşıdığı), zaman hızı, tasarilar → tam serialize; yükleme sonrası işler tasarılardan canlanır
- [x] Otomatik kayıt: 60 oyun-saniyesinde bir `saves/autosave.json` + HUD göstergesi
- [x] HUD Kaydet/Yukle butonları (manual.json)
- Not: aktif iş kuyruğu kaydedilmez (v1); tasarilar işleri yeniden üretir, kolonistler IDLE doğar ve otonomi devralir
**Kabul:** Kaydet → uygulama kapat/aç → yükle → dünya birebir devam eder.

### Faz 5 — Koloni büyümesi ← KOD TAMAM (buyume testi yeşil)
- [x] İsim üretici (`name_generator.gd`, seed'li + benzersiz) + ColonistBar gerçek ihtiyaç barları (TD-07)
- [x] Göçmen eventi (basit): periyodik yeni kolonist, MAX_COLONISTS sınırı (12)
- [x] Performans proxi testi: 12 kolonist × 90 frame headless smoke (`migration_test`)
**Kabul:** PC proxy yeşil; "10 kolonist @ 2x mobilde 30 FPS" kabulü cihaz doğrulamasına kaldı (Faz 8 export ile birlikte).

### Faz 6 — Tehdit & Savaş ← KOD TAMAM (akin testi yeşil)
- [x] Basit raid: harita kenarından gelen melee düşman (`raider.gd`)
- [x] Fleeing durumu; kolonist saldırısı (melee, karşılıklı combat)
- [x] Sağlık/yara minimal modeli: ölüm → listeden çıkış + ColonistBar temizliği
**Kabul:** Raid gelir, kolonistler kaçar/savunur; ölüm/kayıp net. Kalıcılık kararı (open decisions) raid ile netleşti: v0.1'de kalıcı kayıp.

### Faz 7 — Environment ← KOD TAMAM (environment testi yeşil)
- [x] Gün/gece döngüsü: `day_time` + `_sky_color` (CanvasModulate) + saat göstergesi + gece iş hızı ~0.7
- [x] Gece uyku tercihi: `REST_NIGHT_THRESHOLD` — gece IDLE kolonist daha erken uyumayı tercih eder (oyuncu emri önceliği korunur)
- [x] Hava: yağmur görsel (`weather_layer.gd`, CanvasLayer, ≤180 damla tek `_draw`) — sadece atmosfer, gameplay etkisi yok
**Kabul:** Döngü görsel olarak okunur (`_sky_color` süreklilik testi); gece uyku tercihi davranışı testle kanıtlandı (`day_night_test`).

### Faz 8 — Meta & Kimlik ← KOD TAMAM (cihaz adımı hariç)
- [x] Ana menü (yeni oyun/devam/çıkış) — `main_menu.tscn`; Devam, `manual.json` > `autosave.json`
- [x] Tema kimliği paketi: `docs/THEME.md` (isimlendirme, palet, font kararı — v0.1 kararları)
- [ ] Android export pipeline'ı + gerçek cihaz profiler raporu ← export_presets.cfg iskeleti hazır; SDK/cihaz bekliyor
**Kabul:** Menü akışı testle kanıtlandı (`main_menu_test`); cihaz raporu donanım gerektirir.

---

## 4. Yapılacaklar (DO)

1. **Her değişiklik küçük ve doğrulanabilir olsun.** Bir faz içinde bile adımlar
   headless testle doğrulanır.
2. **Veri Node'dan önce gelir.** Statik şeyler (tile, tanım, tarif) dizi/dictionary/
   Resource; Node sadece canlı varlık.
3. **Signal ile yukarı, doğrudan çağrı ile aşağı.** Child parent'a signal verir;
   parent child'ı tanıdığı metodla çağırır. Kardeş node'lar birbirini çağırmaz.
4. **Tek sahip ilkesi.** Her sistem (job kuyruğu, zaman, dünya verisi) tek node'ta
   yaşar; başka kimse durumunu kopyalamaz.
5. **Zaman ölçekleme tek noktadan.`TimeManager.get_time_scale()` dışında kimse
   delta'yı çarpamaz.
6. **Girdi katmanları sıralı:** HUD Control butonları → Game (komut semantiği:
   tap/drag ne demek?) → CameraController (gezinti). Katmanlar event'i tüketir ya da
   bırakır; ikisi de aynı eventi anlamlandırmaz.
7. **Testler kodun parçası.** Davranış eklerken en az bir headless senaryosu ekle/güncelle.
8. **Türkçe yorum/GDD, İngilizce tanımlayıcı.** (Mevcut konvansiyon.)

## 5. Yapılmayacaklar (DON'T)

1. **Autoload patlaması yok.** Global state yalnızca gerçekten global olan şeylere
   (ileride: Settings/Audio). Koloni verisi asla autoload olmaz.
2. **Tile başına Node yok.** 2500 tile = 2500 node demek değil (GDD §7.2 zaten yasakladı).
3. **Ana menü erken yapılmaz.** Çekirdek döngü doğrulanmadan kabuk yazılmaz.
4. **Motor sürümü oynanmaz.** Godot 4.7.1-stable sabit; 4.8-dev'e geçilmez.
5. **Multiplayer/mod desteği/modding API'si düşünülmez.** v0.x kapsamı dışı.
6. **Premature optimizasyon yok — ama bütçe ihlali de toleranssız.** Ölçmeden
   optimize etme; ölçülünce erteleyip düzeltme (profiler > tahmin).
7. **Klavyeye yeni zorunlu eylem bağlanmaz.** Her yeni oyuncu eyleminin birincil
   girdisi dokunma/fare olmak zorunda; klavye sadece kısayol.
8. **Magic number/string yok.** Tile tipleri, bina id'leri enum/StringName sabitlerinden.
9. **Save formatını bozan değişiklik save_version artırmadan yapılmaz.**
10. **Büyük refactor tek seferde yapılmaz.** Strangler pattern: eski yol çalışırken
    yenisi yanına eklenir, testler yeşile oturunca eskisi silinir.

---

## 6. Mimari Kurallar

### 6.1 Sahne yapısı ve sahiplik
```
Game                        game.gd — kompozisyon kökü, input semantiği
├── World                   world_grid.gd — tile VERİSİ + pathfinder sahibi
│   └── (Ground/Objects TileMapLayer'a geçiş Faz 1'de değerlendirilir)
├── Objects                 WorldObject'ler (canlı, kesilebilir)
├── Items                   WorldItem'ler (yerdeki eşya)
├── Colonists               Colonist'ler
├── Camera2D / CameraController   gezinti; CameraController kamera pozisyonunun TEK yazıcısı
├── JobManager              iş kuyruğunun TEK sahibi (sahne içi, autoload DEĞİL)
├── TimeManager             zaman ölçeğinin TEK sahibi (sahne içi)
├── StockpileZone           depo envanterinin TEK sahibi (RefCounted)
└── HUD (CanvasLayer)       ColonistBar + MobileHud + etiketler
```
Kural: `game.gd` 800 satırı geçerse komut işleme (`game_input_handler`) ayrı
RefCounted'a taşınır — yeni node açılmaz.

### 6.2 Veri–Node ayrımı
- Tile türleri: `WorldGrid._tiles: PackedByteArray` (satır-bazlı index).
- Yürünebilirlik: `GridPathfinder` (AStarGrid2D sarmalayıcı) — WorldGrid dışına açılmaz.
- Tanımlar (bina, kaynak, tarif): Önce sabit dictionary (`BuildBlueprint.BUILDING_DEFS`),
  Faz 3'te `.tres` Resource'a göç (`ResourceDef` kalıbı genişletilerek). Kod tarafı
  `get_def()` fasadı üzerinden okuduğu sürece göç şeffaftır.
- Canlı varlık (kolonist, ağaç, item): Node. Silinme `queue_free`; diziden çıkarma
  sahibi olan game'de yapılır.

### 6.3 Job sistemi kanunları
1. İş durumu **yalnızca JobManager** tarafından değiştirilir (complete/cancel).
2. Süre ilerletme (`tick_work`) **tek yerden**: kolonist WORKING iken kendi job'unu
   ilerletir; JobManager.tick sahnedeyken çağrılmaz (testlerde serbest). Çift sayım
   yasaktır (TD-02 bu yüzden vardı).
3. Kolonist job sahibi değildir: `current_job` referansı tutar, kararları game +
   JobManager verir.
4. Yeni iş tipi ekleme sırası: `Job.Type` → oluşturan factory (game) → varış/çalışma
   davranışı (`_on_colonist_arrived`/`work_done`) → tamamlanma etkisi. Dört nokta
   aynı PR'da.

### 6.4 Input mimarisi
- Cihaz ayrımı: `emulate_mouse_from_touch=false`. Fare yolu ve dokunuş yolu bağımsız
  fonksiyonlardadır; ortak anlam `_apply_rect_selection()` gibi paylaşılan metotlara
  düşer.
- Tap: basış→bırakış arası hareket < `DRAG_THRESHOLD` (8px). Eşiği aşan her dokunuş
  jesttir (pan veya rect), komut değildir.
- Mod tablosu:

| Jest | NORMAL | DESIGNATE_* |
|---|---|---|
| Tap | seç/komut | kare ekle/kaldır |
| 1 parmak drag | kamera pan | kare dikdörtgen seçimi |
| 2 parmak drag | pan (+pinch zoom) | pan (+pinch zoom) |
| Fare sol tık | seç | kare toggle |
| Fare sol drag | rect seçim | rect seçim |
| Fare sağ tık | seçili koloniste MOVE | — |
| Tekerlek / orta tuş | zoom / pan | zoom / pan |

### 6.5 Zaman
- `TimeManager` sahne içi; `game._physics_process` her frame kolonistlere
  `game_time_scale` yazar. Pause → scale 0 → hareket/ihtiyaç/iş donar.
- Gelecekte gün/gece (Faz 7) TimeManager'a `in_game_hours` ekler; mekanik saat
  ihtiyacı doğana kadar takvim modeli YAZILMAZ.

### 6.6 Save şeması kuralları
- Kök dict'te zorunlu: `save_version:int`.
- Yazma tek giriş: `game.save_game()`; okuma tek giriş: `load_game()`.
- RefCounted sistemler (StockpileZone, ColonistNeeds) `to_dict/from_dict` sunar;
  game bunları birleştirir. Node referansları ASLA serialize edilmez; id/cell ile
  ifade edilir.

### 6.7 Performans bütçesi (ölçülecekler)
| Metrik | Bütçe |
|---|---|
| Frame (PC debug) | 16 ms |
| Frame (Android release, orta cihaz) | 33 ms |
| 50x50 _draw tam yenilenme | < 4 ms |
| Pathfinder istek/frame | ≤ 8 (kuyruk gerekiyorsa Faz 5'te) |
| `_auto_create_haul_jobs` | frame başına O(items×jobs) kabul; items>50 olursa event'e çevrilir |

### 6.8 Test stratejisi
- Headless SceneTree scriptleri (`tests/*.gd`), Godot CLI:
  `Godot --headless --path . --script res://tests/<test>.gd`
- Milestone kabulünde en az: mantık testi + scene smoke.
- Debug/araç niteliğindeki scriptler (`*_debug`, `enum_inspect`) test sayılmaz.

---

## 7. Teknik Borç Defteri

| ID | Öncelik | Konu |
|---|---|---|
| TD-01 | ~~P0~~ | ✅ Düzeltildi (Faz 0): HAUL iki duraklı akış + eşya kaybolursa iptal |
| TD-02 | ~~P0~~ | ✅ Düzeltildi (Faz 0): tek tick kolonistte, `game_time_scale` ile pause uyumlu |
| TD-03 | ~~P0~~ | ✅ Düzeltildi (Faz 0): smoke testi kod-spawn kolonistleri sayıyor |
| TD-04 | ~~P1~~ | ✅ Düzeltildi (Faz 3): maliyet kapısı + rezervasyon + iptal iadesi |
| TD-05 | ~~P1~~ | ✅ Düzeltildi (Faz 3): ResourceDB item renklerine bağlandı; plank eklendi |
| TD-06 | ~~P0~~ | ✅ Düzeltildi (Faz 0): tap/jest ayrımı, `_apply_rect_selection` ortak mantık |
| TD-07 | ~~P1~~ | ✅ Düzeltildi (ajan hattı): ColonistBar gerçek ihtiyaç barları |
| TD-08 | ~~P2~~ | ✅ Düzeltildi (Faz 3): WORKSHOP tile'ı özel görselli |
| TD-09 | P2 | Sağ tık hem pan (CameraController) hem MOVE komutu (game) tetikliyor |
| TD-10 | ~~P2~~ | ✅ Düzeltildi (Faz 1): seed'li üretici (`world_generator.gd`), sabit listeler silindi |
| TD-11 | ~~P0~~ | ✅ Düzeltildi (Faz 0): `complete_job` sinyali temizlikten önce yayınlanıyor; depo teslimi artık işliyor |
| TD-12 | ~~P1~~ | ✅ Düzeltildi (Faz 2): niyet sistemi ile otonom yeme/uyuma game'e bağlandı |
| TD-13 | ~~P0~~ | ✅ Düzeltildi (Faz 3): `finish_work` sinyali null'lamadan ÖNCE yayınlanıyordu — hasat/inşa/üretim çıktıları sessizce kayboluyordu (prob ile yakalandı) |
| TD-14 | ~~P0~~ | ✅ Düzeltildi (oyuncu geri bildirimi): fare hareketi tuş basılı değilken de sürükleme başlatıyordu → tek tıktan sonra imleçte seçim dikdörtgeni geziyordu. Kural netleşti: bas-çek = tek komut, basılı tut + 8px sürükle = alan (fare/dokunmatik aynı) |
| TD-15 | ~~P1~~ | ✅ Düzeltildi (oyuncu geri bildirimi): otonom taşıma/yeme yürüyüşleri de yol+X çiziyordu → fantom emir algısı. Yol artık yalnız oyuncu emirlerinde (MOVE/HARVEST/BUILD) |
| TD-16 | ~~P1~~ | ✅ Düzeltildi (oyuncu geri bildirimi): yükselti okunmuyordu → katman aydınlığı + eşik kontur hatları + kalın/tırtıklı uçurum kenarları. Malzeme bekleyen inşalar amber kesikli çerçeve + "! odun" etiketi alıyor; mod etiketi yerleşim kısıtını söylüyor (baraj=suya, merdiven=dik kenara) |
| TD-19 | ~~P0~~ | ✅ Düzeltildi (görsel QA): `apply_tiles`'e elev parametresi hiç geçirilmiyordu — tepeler üreticide vardı, oyunda sıfırlanıyordu. Oyun içi ekran görüntüsü aracı (`COLONY_SHOT` env) eklendi |
| TD-20 | ~~P1~~ | ✅ Düzeltildi (oyuncu geri bildirimi): hayalet X (ağacı kesilmiş işaretler temizlenmiyordu), İptal modu (HUD "Iptal" + C tuşu; tıkla/sürükle emir kaldırır), yapı iptali giriş yolu testle kanıtlandı |
| TD-21 | P2 | 2.5D cilama: açılış kamerası yakın (z=1.0), doğu/batı yüzler yalnız uçurumda (plato içi "[ ]" artığı giderildi) |
| TD-22 | P1 | Kayıt dizini `res://saves/` gerçek APK'da yazılabilir değil → `user://saves/` göçü Android export öncesi ŞART (detay: THEME.md §5; save_version etkilemez, testler de taşınmalı) |

---

## 8. Açık Kararlar (karar zamanı gelince)

| Karar | En geç | Not |
|---|---|---|
| Tema/kimlik (uzay/ortaçağ/post-apok/ada) | Faz 6 başında | Mimari tema-bağımsız; görsel+içerik paketi etkilenecek |
| Farklılaşma mihenk taşı (neyle "RimWorld değil bu" denicek?) | Faz 6 öncesi | Adaylar: mood sosyal ağ, hikâye üreten olaylar, hafif otomasyon zinciri |
| Arayüz dili TR/EN/i18n | Faz 8 | Kod zaten İngilizce tanımlayıcı |
| Ölüm cezası modeli (kalıcı mı?) | ~~Faz 6~~ ✅ | Faz 6 ile netleşti: v0.1'de ölen kolonist kalıcı kayıp (liste+bar temizliği); ruh/madalya gibi yumuşak modeller sonraya |
