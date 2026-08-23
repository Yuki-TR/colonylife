# ColonyLife — Uygulama Ana Planı (IMPLEMENTATION PLAN)

> Durum: Canlı belge · Oluşturma: 2026-08-23
> Kaynak: Mimari inceleme sohbeti + kullanıcı tasarım kararları + bağımsız kod doğrulaması
> (tüm bug iddiaları dosya:satır kanıtıyla teyit edildi).
>
> **Belge ilişkileri:** `ROADMAP.md` v0.1 fazlarını (Faz 0-8, kod tamam) ve mimari
> kanunları yönetir — o kanunlar burada da geçerlidir. Bu belge **v0.1 sonrası**
> yürütmeyi yönetir. Çelişki durumunda: GDD tasarım kaynağı, ROADMAP mimari kural
> kaynağı, bu belge sıra/kapsam kaynağıdır.

---

## 0. Vizyon — Bu Oyun Nedir? (kilitlenmiş konumlandırma)

> ColonyLife, mobil öncelikli, grid tabanlı, sistemik bir koloni simülasyonudur.
> Farklılaştırıcı savaş değildir; **kolonist + üretim + lojistik + arazi/su +
> zamanla gelişen yerleşim** simülasyonudur.

Üç referans oyundan alınan ortak dil (birebir kopya değil, mekanik tarif dili):

| Referans | Alınan katman |
|---|---|
| RimWorld | Bireysel kolonist simülasyonu, iş öncelikleri, karakter/hikâye derinliği |
| Banished | Nüfus/tarım/hayvancılık/mevsim döngüleri, sürdürülebilirlik, evlilik-çocukla büyüme |
| Factorio | Zamanla açılan üretim/lojistik zincirleri, otomasyona yaklaşma |

**Signature mechanic adayı:** Arazi ve su mühendisliği.
Dağı kaz → kanal aç → nehri yönlendir → baraj → rezervuar → sulama → tarım → gıda
fazlası → koloni büyümesi. Yanlış yaparsan: maden su basar, sel evi yıkar,
kuraklık tarlayı öldürür. Simülasyon kendi hikâyesini üretir; scripted event gerekmez.

**Sunum ilkesi:** Mekanik doğruluğu yetmez, oyun "canlı" hissetmeli (bkz. §7).
Simulation ≠ Presentation; simülasyon authoritative kalır, görsel/ses sadece tepki verir.

---

## 1. Kullanıcı Tasarım Kararları (yeniden tartışılmaz)

Aşağıdaki kararlar proje sahibi tarafından verilmiştir; agent bunları değiştirmeye çalışmaz:

1. **İş ataması RimWorld tarzı** olacaktır: FarmerColonist/BuilderColonist gibi kolonist
   alt sınıfları YOK. Her kolonist aynı kişi kalır; iş türleri (WorkType) ve kişi başına
   öncelik tablosu (0=kapalı, 1=en yüksek … 4=düşük) olur. Kapalı iş hiç atanmaz;
   açık işlerde skill + mesafe skorlaması seçer.
2. **Skills** ile karakter becerileri gelir; iş hızı/kalitesi/başarısızlık şansını etkiler.
3. **Tarım kesin gelecek**: Şu an harita bir kez toplanıp bitiyor; yenilenebilir ekonomi
   zorunlu. Mevsimler ve Banished esintili hayvancılık (süt/yün/yumurta/et) tarımla birlikte.
4. **Su lojistik problemi** olacak, ikinci bir hunger barı değil: nehir/kaynak/kuyu →
   taşıma → depo → içme/tarla. Raid sırasında su stokunun az olması sistemik kriz üretir
   ("düşman nehir tarafında, depoda 10 birim su kaldı"). Susuzluk ihtiyacı ancak su
   altyapısı geldikten sonra eklenir.
5. **Oda mantığı şart**: duvar + kapı + kapalı alan + yatak → düzgün uyku. Hastane,
   atölye gibi odalar sonradan sınıflanır.
6. **Sağlık şimdilik basit kalır** (HP modeli yeterli). İleride: ekin zehirlenmesi,
   kötü depolama gibi kaynak kaynaklı sağlık olayları düşünülür; RimWorld body-part
   karmaşıklığı hedef DEĞİL.
7. **Evlilik/çocuk ile organik nüfus büyümesi** (Banished esintili) hedefler arasında;
   veri modeli (kalıcı `colonist_id`, yaş, aile bağları) bunun için şimdiden hazırlanır.
8. **Herkesin bir hikâyesi olsun**: LifeEvent kaydı + insan diline çeviren UI
   ("Random Colonist #8 öldü" değil, "köyün ilk marangozu öldü").
9. **Raid ayarlanabilir baskı sistemidir**, oyunun kimliği değildir: Scenario (başlangıç
   koşulları) ile Threat Mode (Pacifist → Endless Siege) AYRI seçimlerdir. Pasifist
   oyuncu SimCity gibi köy büyütür, isteyen cehennemde hayatta kalır. Biyom/dünya
   seçimi ileri faza.
10. **Üretim devasa ama erişilebilir olacak**: zincir derinliği Factorio seviyesine
    çıkabilir; UI progressive disclosure ile basit başlar (Wood/Food/Stone/Water görünür,
    gerisi teknolojiyle açılır). Her yeni kaynak "oyuncuya hangi yeni kararı açıyor?"
    sorusuna cevap vermeli.
11. **Araştırma kesin gelecek** ama temel sistemlerden (tarım, oda, su, sağlık) SONRA.
12. **3D geçişi değerlendiriliyor** (bkz. Milestone E-F): motivasyon grafik değil,
    hacimdir — dağın içini kazma, katlar, çok boyutlu hareket, farklı yükseklikte su.
    Karar küçük bir dikey dilim prototipinden SONRA verilir.
13. **Mevcut aşama temel atma aşamasıdır**: multiplayer, yüzlerce item, devasa tech tree,
    12 ihtiyaç barı, 50 silah, procedural quest generator, detaylı organ sistemi YOK.
14. **Girdi/görsel cilalar** (hasarda flaş/recoil, inşaatın aşamalı görünmesi, ekran
    sarsıntısı ayarı vb.) özellik listesinde değil, sunum katmanının görevidir (§7).

---

## 2. Doğrulanmış Teknik Borç (TD-23+ · ROADMAP §7'nin devamı)

Tümü statik kod incelemesinde tespit edilip gerçek kod üzerinde dosya:satır ile
doğrulanmıştır (2026-08-23). Sıralama öncelik sırasıdır.

| ID | P | Konu | Kanıt |
|---|---|---|---|
| **TD-23** | **P0** | `_update_mode_label()` UI kurulumu state refresh ile karışmış: her çağrıda `res_panel`+satırları, `autosave_label`, `CanvasModulate`, `OverlayLayer`, `clock_label` yeniden yaratılır; `save_pressed/load_pressed` sinyalleri yeniden bağlanır (callback birikir). 10+ çağrı noktası var; sadece weather_layer'da guard mevcut | `game.gd:476-574` |
| **TD-24** | **P0** | Elevation-aware tile picking yok: render `elev_lift_px` (12px/seviye) ile kaldırıyor ama `world_to_cell()` düz bölme yapıyor. Kolonist hit-testi telafi ediyor (`colonist.gd:95-99`) ama tap→build/harvest designation yolu telafi ETMİYOR; yüksekte yanlış kare seçilir | `world_grid.gd:221`, `world_grid.gd:30,156` |
| **TD-25** | **P0/P1** | Path tutarlılığı: A* diagonal'de iki ortogonal komşuyu yasaklıyor (`_try_neighbor:168-174`) ama `line_of_sight()` sadece `_can_step(prev,cur)` bakıyor → string-pulling güvenli A* yolunu bloklı köşeden kısaltabilir. Tek geçiş API'si (`can_transition`) + regresyon testi şart | `grid_pathfinder.gd:240-278` |
| **TD-26** | **P1** | Save kolonist kimliğini taşımıyor: name/cell/color/needs/carried var; `hp`, `brave`, kalıcı `id` YOK. Load `_spawn_colonist()` üzerinden brave'i yeniden zarlıyor (%35) | `game.gd:1850-1856`, `game.gd:216` |
| **TD-27** | **P1** | Gece çarpanı tüm simülasyonu yavaşlatıyor: `scale_f * light` → `dt = delta * game_time_scale` needs/move/work/eat/sleep/combat dahil hepsine giriyor. Zaman ölçeği ile iş verimliliği ayrılmalı | `game.gd:1198-1200`, `colonist.gd:258` |
| TD-22 | P1 | (Mevcut — güncelleme) `res://saves/` İKİ yerde tanımlı: `game.gd:163` VE `main_menu.gd:8`. Tek string değişikliği yetmez; tek SaveSystem'e taşınmalı | `main_menu.gd:8` |
| **TD-28** | P2 | Bina tanımı üç yerde duplike: `BuildBlueprint.BUILDING_DEFS` + HUD `BUILDING_ENTRIES` + game `BUILDING_TR/BUILDING_HINT`. Resource'a (.tres) göç | `build_blueprint.gd:13`, `mobile_hud.gd:26` |
| **TD-29** | P2 | Job seçimi first-fit: skorlama (öncelik/skill/mesafe/aciliyet) yok; `_jobs` üzerinde lineer tarama; haul keşfi her frame O(items×jobs) tarama. Ölçek riski (40+ kolonist/item) | `job_manager.gd:21-22` |
| **TD-30** | P2 | Mobil safe-area/responsive UI yok; 6 bina tek yatay bar — 30 binada sürdürülemez. `DisplayServer.get_display_safe_area()` kullanılmalı | `mobile_hud.gd` |
| **TD-31** | P2 | CI yok: headless test suite GitHub Actions'a bağlanmadı | repo kökü |

**Bağlam notu:** `.planning/mekanik-tutarlilik-auditi` (M1-M10 durum-sızıntı denetimi)
tamamlanmış ve fix'leri commit 8471901'de. Yeni işler bu envanteri baz almalı; M-kalemleri
iki kez çözülmemeli.

---

## 3. Milestone Yol Haritası

Sıra kilitli. Her milestone'un **exit gate**'i geçilmeden sonrakine geçilmez.
Küçük diff + test ilkesi ROADMAP §4'ten aynen geçerli.

### Milestone A — Stabilize (özellik EKLEME, sadece sağlamlaştırma)

- [ ] **A00 Baseline:** Tüm headless testleri koş, sonuç kaydet, `pre-refactor-baseline` tag at. Hiçbir refactor "eski test kırıldı" kabul etmez.
- [ ] **A01 (TD-23):** `_ready() → _setup_ui_once() / _connect_signals_once() / _setup_overlay_once() / _refresh_ui_state()` ayrımı. Refresh hiçbir Node yaratmaz; sadece text/visible/modulate değiştirir.
- [ ] **A02 (TD-24):** `pick_visual_cell(world_pos)` — elevation ters projeksiyonu. Test: elev 0/1/4 doğru hücre, uçurum kenarı üst-alt ayrımı, build designation görünen kareye düşer.
- [ ] **A03 (TD-25):** `can_transition(from, to)` tek hareket gerçeği; A* neighbor expansion + line_of_sight + doğrudan hareket doğrulaması aynı API'yi çağırır. Test: `path_simplification_never_cuts_blocked_corner`.
- [ ] **A04 (TD-26+TD-22):** SaveSystem v2 — `colonist_id`, `hp`, `brave`, traits/skills slotları save'e girer; dizin `user://saves/` (her İKİ nokta); v1→v2 migration fonksiyonu (eksik alanlara default). `save_version` artar.
- [ ] **A05 (TD-27):** `simulation_delta` / `work_speed_modifier` / `move_speed_modifier` / `need_rate_modifier` ayrımı. Gece yalnızca işi yavaşlatır.
- [ ] **A06:** Regresyon paketi: ui_setup_is_idempotent, save_load_preserves_hp, save_load_preserves_brave, save_load_preserves_identity, carrying sırasında save/load, raid sırasında save/load.

**Exit gate:** Mevcut tüm davranış korunmuş; tüm testler yeşil; save v2 geriye dönük yükleniyor; UI 100x mod değişiminde node sayısı sabit.

### Milestone B — game.gd Decomposition (orchestrator'a dönüş)

Hedef sahiplik dağılımı (hepsi sahneye bağlı, autoload DEĞİL):

```
GameSession (game.gd)          ← orchestration: sistemleri kurar/bağlar/başlatır
├── SaveSystem                 ← A04'ten gelir, tek giriş
├── WorldInputController       ← input semantiği (tap/drag/mod tablosu)
├── DesignationController      ← harvest/build designation durumu
├── RaidDirector               ← raid timer + spawn + tepki
├── MigrationDirector          ← göçmen periyodu
├── NeedDirector               ← kişisel ihtiyaç niyet zinciri tetikleyicisi
├── DevQaController            ← COLONY_SHOT / COLONY_REMOTE hatları
├── HUD setup                  ← MobileHud + ColonistBar kurulum/refresh
└── game_events.gd             ← gameplay event bus (sim → presentation köprüsü)
```

- [ ] B01-B07: Yukarıdaki çıkarımlar, sırayla, her biri ayrı PR + test.
- [ ] Event bus ilk sinyaller: `building_completed`, `colonist_damaged`, `colonist_died`, `job_started/completed`, `item_picked/dropped`, `crop_harvested`, `raid_started`.
- [ ] `game.gd` 800 satır kuralı (ROADMAP §6.1) yeniden ihlal edilmeden ölçülür; orchestrator rolüne yaklaştıkça raporlanır.

**Exit gate:** game.gd gameplay implementasyonu İÇERMEZ (dünya üretimi hariç kompozisyon kökü kalır); tüm sinyaller yukarı akar; testler yeşil.

### Milestone C — Job AI v2 (işin kalbi)

Yapı:

```
scripts/simulation/jobs/
├── job.gd                  ← id, def_id, target_cell, status, worker_id, payload
├── job_status.gd           ← PENDING→RESERVED→TRAVELING→WORKING→COMPLETED / FAILED/CANCELLED/INTERRUPTED
├── job_manager.gd          ← indeksler: pending_by_work_type, jobs_by_worker
├── job_scheduler.gd        ← candidate filter → score
├── reservation_manager.gd  ← ITEM/CELL/OBJECT/BUILDING/WORKSTATION rezervleri
├── givers/*.gd             ← "hangi işler var?" (haul_giver event-driven)
├── drivers/*.gd            ← "iş NASIL yapılır?" state machine'leri
└── work/
    ├── work_type_def.gd    ← Resource (.tres): hauling, construction, farming, mining…
    └── work_settings.gd    ← kolonist başına öncelik dict (0=disabled…4=low)
```

- [ ] C01 WorkTypeDef (.tres) + WorkSettings + SkillSet (level/xp; etki: hız, kalite, hata şansı)
- [ ] C02 ReservationManager (double-reservation yasak; FAILED/CANCELLED rezervi serbest bırakır)
- [ ] C03 JobDriver base (`start/tick/cancel → RUNNING/COMPLETED/FAILED`) + Move/Harvest/Haul/Build/Produce driver'ları — mevcut 5 job tipinin birebir davranış muhafazasıyla taşıması
- [ ] C04 JobGiver'lar; haul keşfi event-driven (item spawn → giver notify) veya düşük frekanslı scan
- [ ] C05 Scheduler skoru: `work_priority + job_urgency + skill*5 − travel_cost − danger_cost`; filtreleme skordan ÖNCE (priority=0 reject, unreachable reject)
- [ ] C06 Work priority UI (satır=kolonist, sütun=iş; tap döngüsü —→4→3→2→1)
- [ ] C07 AI debug inspector: her kolonist için current job + reason + candidate scores + rejection sebepleri gösterilebilmeli

**Exit gate:** Disabled iş ASLA atanmıyor; priority 1 makul koşulda 4'ü yener; double reservation yok; job seçimi deterministik ve debug edilebilir; mevcut economy/autonomy/build_flow testleri yeşil.

### Milestone D — WorldModel Soyutlama (koordinat DEĞİŞMEDEN!)

> ⚠️ Düzeltme notu: Koordinat tipi (Vector2i→Vector3i) bu milestone'da DEĞİŞMEZ.
> Veri/çizim ayrımı önce yapılır; koordinat dönüşümü E'deki yeni yazımda olur.

- [ ] D01 `WorldModel` (RefCounted): tile/elevation/object VERİSİ; draw YOK
- [ ] D02 `WorldObjectRegistry`: `objects_by_cell: Dictionary[Vector2i, Object]` index — `_get_tree_at` O(1)
- [ ] D03 Renderer (WorldGrid Node2D) salt WorldModel okur; `_draw` sadece sunum
- [ ] D04 Navigation interface (`is_blocked/can_step/get_path`) renderer'dan bağımsızlaşır
- [ ] D05 Job indeksleri (C'den): type/status index + cached available list

**Exit gate:** Çekirdek gameplay kodu Node2D çizim sınıfına veri bağımlılığı taşımıyor; performans proxi testleri iyileşme veya eşitlik gösteriyor.

### Milestone E — 3D Dikey Dilim + KARAR KAPISI

Ayrı branch. Kapsam bilinçli küçük: 20×20 harita, 1 kolonist, sabit ORTHOGONAL Camera3D
(rotasyon API'de YOK), pan+zoom, ray-based tile picking (`project_ray_origin/normal`),
düz tile mesh, 2 kat (Z0/Z1), merdiven, kazılabilen 1 hücre, AnimatedSprite3D kolonist
(idle/walk ×4 yön), Android profil ölçümü.

- [ ] E01-E11 yukarıdaki kalemler + cihaz FPS raporu (3/12 kolonist, 1x/3x senaryoları F'de geneller)

**Karar kapısı (gitmeden cevaplanacak sorular):** Sabit kamera + sprite kolonist iyi mi
hissettiriyor? Ray picking dokunuşta isabetli mi? Kat gizleme/cutaway okunur mu? Orta
seviye telefonda frame bütçesi (≤33ms) tutuyor mu?

- **YES → Milestone F.** NO → 3D rafa; 2D devam eder, D soyutlaması zaten kazançtır. Vizyon
  (dağ kazma, katlar) ertelenmiş sayılır, iptal edilmiş değil.

### Milestone F — Full 3D Migration (E kabul edilirse)

- [ ] F01 WorldRenderer3D chunk bazlı (16×16 chunk, dirty-chunk redraw; MultiMesh: grass/tree/rock/dekorasyon)
- [ ] F02-F09 nature/buildings/items/views/selection/overlays/designations/weather/day-night taşınır
- [ ] F10 Save pozisyonları Vector3i; vN→vN+1 migration
- [ ] F11 Layer slice UI ("Z +1 / Z 0 / Z −1") + cutaway: aktif kat üstündekiler gizlenir
- [ ] F12 Eski 2D renderer yalnız bu aşamanın SONUNDA silinir (strangler pattern)

### Milestone G — Sürdürülebilir Koloni (oyun döngüsünün kapanması)

- [ ] G01-G03 Kapı + yatak + RoomSystem (event-driven dirty; flood-fill enclosed/roofed; bed sayısı → Bedroom/Dormitory)
- [ ] G04-G07 FarmZone designation → PlantJob → CropDef (.tres) growth tick → HarvestJob → food item → mevcut haul/stockpile/eat zinciri
- [ ] G08 Yenilenebilir doğa: ağaç/çalı regrowth (kontrollü)
- [ ] G09 Mevsimler: Spring/Summer/Autumn/Winter → temperature + crop growth + rain prob. etkiler
- [ ] G10 Sunum: crop stage görselleri (boş→sürülmüş→filiz→olgun→hasada hazır), inşaat aşama görselleri (temel→iskelet→duvar→bitmiş) — UI'sız bilgi

**Exit gate:** Dışarıdan yiyecek spawn olmadan koloni süresiz sürdürülebilir; kışa hazırlıksız girmenin cezası vardır ama kaçınılmaz değildir.

### Milestone H — Su Lojistiği

- [ ] H01-H05 Su resource + kaynak tipleri (nehir/kaynak/kuyu) + Water Barrel/Tank + stockpile dışı su deposu
- [ ] H06-H07 FetchWaterJob + Thirst need (su altyapısı VAR OLDUĞU İÇİN eklenir)
- [ ] H08 Su overlay (kaynak/stok görselleştirme)

**Exit gate:** Koloni su altyapısı kurulmadan sürdürülemez; raid su kaynağını kapatınca stok yönetimi gerçek karar haline gelir.

### Milestone I — Dinamik Su + Kazı (signature mechanic)

- [ ] I01-I03 Cellular water sim (hücre başına `water_amount 0..N`, 2-5 Hz tick, yüksek→alçak akış + dengeleme, dirty-region only — bütün harita her tick taranmaz; fiziksel fluid YOK)
- [ ] I04-I06 Baraj gerçekten akışı keser → upstream dolur → rezervuar; kanal; sulama (tarla fertility/water bonusu)
- [ ] I07-I08 Sel davranışı + kuraklık/yağmur entegrasyonu (hava artık gameplay)
- [ ] I09-I10 Terrain excavation (ROCK/SOIL→AIR) + tünel-su etkileşimi (su tablasına ulaşan maden dolar — scripted değil, sistemden)

**Exit gate:** "Dağı kaz → kanal aç → sula" zinciri elle kurulabiliyor; hatalı kazı sistemsel sonuç üretiyor.

### Milestone J — Koloni Derinliği (insan katmanı)

- [ ] J01-J03 Traits + expanded skills + LifeEvent/Memory kaydı (`JOINED_COLONY, FIRST_HARVEST, SURVIVED_RAID, FRIEND_DIED, GOT_MARRIED, CHILD_BORN…`)
- [ ] J04-J07 RelationshipSystem (friendship/romance/family) + yaş modeli + aile + çocuk (stage: child/teen/adult; farklı iş kapasitesi) — Banished büyüme modeli
- [ ] J08-J09 Hayvancılık: Pasture zone + Animal entity (chicken/sheep/cow) + Animal Handling work type + ürünler (yumurta/süt/yün/et) + kış yemi
- [ ] J10-J11 Sağlık v2: injury states + bleeding/infection + Doctor job + medical bed + medicine (basit tutulur; body-part yok)
- [ ] Kolonist paneli hikâye gösterir: isim/yaş + life event özet cümleleri + sistemik veriler

### Milestone K — Üretim Zincirleri + Research

- [ ] K01-K03 RecipeDef (.tres: inputs/outputs/work_type/skill/workstation) + production bills + progressive disclosure UI
- [ ] K04 Zincirler (her biri yeni karar açmalı): Wood→Plank→Furniture · Wheat→Flour→Bread · Wool→Cloth→Clothing · Ore→Ingot→Tool→Machine parts
- [ ] K05-K07 Research: dallar (Survival/Construction/Water/Agriculture/Medicine/Defense/Industry); Water dalı: Well→Storage→Canal→Reservoir→Waterwheel→Pump
- [ ] K08 Tech unlock'ları mevcut sistemlere bağlanır (retrofit yok, kapı zaten açık)

### Milestone L — Senaryolar + Event Director

- [ ] L01-L02 ScenarioDef (New Settlement / Old Village / Exiles / Last Survivor / Primitive Tribe…) + ThreatModeDef (Pacifist→Endless Siege) — AYRI seçimler
- [ ] L03 EventDirector: pressure score (population/wealth/food/water security/mood/recent deaths/tech/season/difficulty) → event pool (positive/neutral/challenge/threat/disaster) + recovery window
- [ ] L04 RaidDirector EventDirector'ın alt sistemi olur; sabit timer ölür
- [ ] L05-L07 Barışçıl eventler (gezgin, ticaret, verimli yağmur) + felaketler (kuraklık, hastalık, yangın, ürün hastalığı) + göçmen varyantları
- [ ] L09-L10 Dünya/biyom seçimi (biome/climate/rainfall/river frequency/ore)

---

## 4. Agent Çalışma Protokolü (her task için)

1. Aktif planı ve ilgili dokümanı oku; mevcut implementasyonu incele.
2. Korunacak davranış sözleşmelerini listele; etkilenen testleri belirle.
3. Hedef tasarıma ilerleyen EN KÜÇÜK mimari adımı yap.
4. Test ekle/güncelle → ilgili testleri koş → tam suite'i koş.
5. Hata bastırarak testleri YEŞİLE GETİRME; test silerek geçme.
6. Raporla: değişen dosyalar, mimari değişiklik, davranış farkı, eklenen testler, takip kalemleri.
7. `.planning/<milestone-slug>/task_plan.md + findings.md + progress.md` tutulur (mevcut workflow).

## 5. Genişletilmiş DON'T Listesi (ROADMAP §5'e ek)

- ❌ game.gd'yi başka bir 3000 satırlık manager ile değiştirmek (parçalanma B'de tanımlı shape'e uyar)
- ❌ Colonist'i FarmerColonist/BuilderColonist diye subclasslamak (karar: §1.1)
- ❌ Vector2i→Vector3i dönüşümünü D milestone'una sıkıştırmak (E'deki yeni yazımda olur)
- ❌ Her hücreyi Node yapmak; her frame bütün haritayı/job havuzunu taramak
- ❌ Fiziksel fluid simülasyonu denemek (cellular model yeterli)
- ❌ UI içinde gameplay business logic; AnimatedSprite event'ini simulation authority yapmak
- ❌ Content ID'lerini birden fazla scriptte hard-code etmek (TD-28 dersi)
- ❌ "Temporary workaround" diyerek mimari sınır delmek; broken save migration ile ship etmek

## 6. Definition of Done (her milestone/task)

Çalışıyor + regresyon yok + test var + save/load çalışıyor (migration dahil) + debug görünürlüğü
var + tek doğruluk kaynağı (duplikasyon yok) + yeni dev manager yok + sessiz exception swallow
yok + mobile etkileşimi düşünüldü + gelecek mimariyi ZORLAŞTIRMADI.

## 7. Sunum / Game Feel İlkeleri (sürekli geçerli)

Simülasyon authoritative; view sadece dinler. Hedefler:

| Eylem | Sunum |
|---|---|
| Hasar | 60-100ms flash + mikro recoil + HP trail + hit sesi (kamera shake SADECE büyük olaylarda; 0-100% + reduced-motion ayarı) |
| İnşaat | Blueprint → temel → iskelet → bitmiş; progress görselden okunur |
| Tarım | Stage görselleri (bkz. G10) |
| Taşıma | Pickup animasyonu → carried attachment → drop bounce |
| Ses | Ambient/work/nature/UI/combat bus'ları; zoom'a göre mix (yakın işçi sesleri ↔ uzak köy ambiyansı) |

Kural: animasyon frame'i simulation kararı VERMEZ ("balta 4. frame'de ağaç düşer" YOK);
simulation `work impact` timestamp yayınlar, view ses/partikül bağlar.

## 8. Test Stratejisi Ekleri (Milestone'lara dağıtılır)

Regresyon: A06 listesi. Invariant (soak): 50 kolonist × 3x × 200 job × uzun simülasyon sonunda:
resource ≥ 0, reserved ≥ 0, item'in iki carrier'ı yok, job'un iki worker'ı yok, ölü kolonist aktif
job sahibi değil, iptal iş rezerv bırakmış değil, position NaN değil, kolonist solid hücrede değil.
CI (TD-31): push/PR'da headless suite.

---

## 9. Açık Sorular (karar zamanı gelince)

| Soru | Ne zaman |
|---|---|
| Godot binary/CI runner: headless suite hangi imajda koşacak? | Milestone A00 |
| 3D karar kapısı kriterlerinin sayısal eşikleri (FPS, ms/frame) | E sonu |
| Thirst barı mı su-item tüketimi mi (UI sadeliği)? | H başlangıcı |
| Çocuk/yaş modelinin save vN etkisi | J başlangıcı |
