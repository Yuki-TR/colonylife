# ColonyLife — Oyun Tasarım Dokümanı (GDD)

> Durum: Tasarım aşaması · Son güncelleme: 2026-07-15
> Bu doküman canlıdır; kodlandıkça güncellenir.

## 1. Vizyon

Rimworld tarzı, grid tabanlı, koloni yönetim/survival oyunu. Pixel art görsel stil,
mobil için tasarlanmış dokunmatik kontrol. Önce bilgisayarda prototiplenir, sonra
Android ve iOS'a export edilir.

**İlk prototip tek oynanabilir dikey dilimle doğrulanır:** bir kolonist dokunulan
kareye engellerin etrafından dolanarak yürür. Tüm diğer sistemler bu zincirin
üzerine kurulur: grid → seçim → yol bulma → hareket → görev yürütme.

## 2. Teknik Seçimler

| Karar                | Seçim                | Notlar                                              |
|----------------------|----------------------|-----------------------------------------------------|
| Motor                | Godot 4.7.1-stable   | Geliştirme sırasında 4.8-dev gibi sürümlere geçilmez |
| Renderer             | Compatibility        | Mobil için en uyumlu, pixel art için yeterli        |
| Dil                  | GDScript             | Hızlı geliştirme, geniş topluluk dökümanı           |
| Tile boyutu          | 32x32 piksel         | Detaylı pixel art havası (Stardew kıvamı)           |
| Tile filtreleme      | Nearest               | Piksel keskinliği için proje genel ayarı             |
| Temel çözünürlük     | 1280x720 (landscape) | Godot mobil landscape önerisi; aspect = expand     |
| Yön                  | Yalnız landscape     | Portre ilk sürümde desteklenmez (farklı UI düzeni)  |
| Harita boyutu        | 50x50 tile (prototip)| Production'da daha büyük olabilir                  |
| Başlangıç kolonisti  | 1 (prototip)         | Modlarla 3-5/10-20 ölçeklenir                       |
| TileMap düğümü       | TileMapLayer          | Eski `TileMap` deprecated; 4.7'de layer tabanlı     |
| Yol bulma            | AStarGrid2D          | Godot'un native grid A* sınıfı                      |
| Çapraz hareket       | `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES` | Köşe kesme korunur, açık alanda çapraz izin verilir |
| Save dosya formatı   | JSON (ilk)            | Büyüyünce binary/bölünmüş                           |
| Tile/bina tanımları  | Godot Resource (.tres) | Inspector + serileştirme avantajı                 |
| Hedef platform       | PC prototip → Android + iOS | Mobil export son milestone                |
| Input sistemi        | Mouse + Touch birlikte destekler | Prototipten beri                    |
| Git                  | Açılır                | İlk commit'ten önce                                  |

## 3. Tema

**Şu an netleştirilmemiş.** Mimari, tema-bağımsız (modüler) tasarlanır:
- Kolonistler "Colonists" soyut adla anılır, grafikler sonradan değiştirilebilir.
- Tile/bina grafikleri `res://assets/tiles/<theme>/` altında tema-klasörlüdür.
- İlk başta "nötr" tema: sade tileset (çimenlik, taş, ağaç, su), sade kolonist.
- Karar verilince sadece klasör değişir; kod aynı kalır.

Olası temalar (karar bekliyor): uzay kolonisi, orta çağ, post-apocalyptic, izole ada.

## 4. Oyun Akışı (Sonraki Aşama)

İlk milestone'da ana menü kurulmaz. Doğrudan `game.tscn` açılır ve prototip
oynanır. Menü + kayıt sistemi oyunun çekirdek döngüsü doğrulandıktan sonra eklenir.

```
Ana Menü  ──[Yeni Oyun]──>  Koloni Kurulum Ekranı  ──>  Oyun Sahnesi
   │                            (kolonist sayısı,                    │
   ├──[Devam Et]──> Kayıt       mod, harita boyutu)                  │
   │                                                                 │
   └──[Ayarlar]──> Ayarlar                                           │
                                                                      ▼
                                                               [Esc → Menü]
```

### Zaman Kontrolü (Rimworld tarzı) — Milestone 5
- **Duraklat** (default açılış)
- **Normal** (1x)
- **Hızlı** (2x)
- **Çok Hızlı** (3x)
- `TimeManager` (oyun sahnesi içinde, autoload değil), hız değişince delta çarpanını günceller.

## 5. Koloni Büyüklüğü & Modlar (Sonraki Aşama)

| Mod        | Kolonist | Kaynak | Düşman Frekansı | Not              |
|------------|----------|--------|-----------------|------------------|
| Huzur      | 5        | Bol    | Yok             | Öğrenme modu     |
| Normal     | 3-5      | Dengeli| Düşük           | Varsayılan       |
| Zor        | 3        | Kısıtlı| Yüksek          | Deneyimli oyuncu |
| Kolosu     | 10-20    | Dengeli| Yüksek          | Yönetim yoğun    |

Mimari 40+ kolonisti destekleyecek şekilde tasarlanır (mobil 30 FPS min bütçe).

## 6. Çekirdek Sistemler (Eklenecek Sıra)

### 6.1 Kolonist & Hareket (Bu milestone)
- **AStarGrid2D** ile yol bulma, çapraz kapalı.
- **State Machine (basit)**: `IDLE`, `MOVING`.
- Daha sonra: `WORKING`, `SLEEPING`, `EATING`, `FLEEING`.
- **Görev Kuyruğu (Job Queue)**: Merkezi kuyruk; boşta kolonist uygun görev alır.
- **İhtiyaçlar (Needs)**: Hunger, Rest, Mood.
- **Envanter**: 1 slot başta → 2-3 slot.
- **Beceriler**: XP bazlı, sonraki aşama.

### 6.2 Kaynak Toplama (Milestone 2 — öncelikli ilk dikey dilim)
**Ağaç kesme akışı:**
```
Oyuncu ağaca dokunur
        ↓
"Kes" emri verir
        ↓
JobManager bir HarvestJob oluşturur
        ↓
Boş kolonist görevi sahiplenir
        ↓
Ağacın yanındaki ulaşılabilir kareye yürür
        ↓
3 sn çalışır
        ↓
Ağaç silinir
        ↓
5 wood oluşur
```
Bu tek özellik: obje seçimi, iş emri, kuyruk, state machine, yol bulma, çalışma
süresi, dünya durumu değişimi, kaynak üretimi — hepsini birden test eder.

### 6.3 Taşıma & Depolama (Milestone 3)
- Yerde duran eşya, tek slot envanter, stockpile zone, `HaulJob`, odunu depoya taşıma.

### 6.4 İnşa (Milestone 4)
- Duvar blueprint'i, malzeme gereksinimi, malzeme taşıma, `BuildJob`,
  yol bulma grid'ini güncelleme.

### 6.5 İhtiyaçlar & Zaman (Milestone 5)
- Hunger, Rest, yemek, uyku alanı, Pause, 1x, 2x, 3x.

### 6.6 Düşmanlar & Savaş (Milestone 6+)
- Akın (Raid), melee önce, sonra ranged, yaralanma sistemi.

### 6.7 Environment (Milestone 6+)
- Gün/gece, mevsimler, hava, sıcaklık (basit HeatMap).

### 6.8 Araştırma & Tech Tree (Milestone 6+)
- Araştırma Masası, `Research` görevi, tech node'ları.

## 7. Mimari (Kod)

### 7.1 İlk Sahne Yapısı (Milestone 1)

```text
Game (Node2D)                 game.gd
├── World (Node2D)            WorldGrid.gd
│   ├── Ground (TileMapLayer)
│   ├── Objects (TileMapLayer)
│   └── Designations (TileMapLayer)   # İleride
├── Colonists (Node2D)
│   └── Colonist (Node2D)    Colonist.gd
│       └── Sprite2D
├── Systems (Node)           # İleride JobManager/TimeManager buraya
├── Camera2D
└── HUD (CanvasLayer)        # İleride
```

### 7.2 Tile verisi — Node DEĞİL, veri kabı

**Önemli**: `Tile.gd` ile her tile için ayrı Node oluşturmuyoruz. 50x50 = 2.500
tile, Node olarak 2.500 sahne düğümü demek; harita büyüyünce patlar.

Bunun yerine:
- **Görüntü**: `TileMapLayer`
- **Yürünebilirlik**: `AStarGrid2D` (solid olarak işaretlenen kareler)
- **Tile türü**: dizi veya dictionary (`String` key → tile türü)
- **Değişken tile durumu**: yalnızca gerektiğinde `RefCounted`/`Resource` nesnesi
- **Aktif varlıklar** (kolonist, canlı ağaç, bina): Node

Godot önerisi: Veri için Node yerine `RefCounted` veya `Resource` kullan. `Resource`
Inspector desteği + serileştirme avantajı sağlar.

### 7.3 İlk Sınıflar (Milestone 1)

#### `GridPathfinder` (`res://scripts/world/grid_pathfinder.gd`) — `RefCounted`
- `AStarGrid2D` sarmalar.
- `configure(map_size, cell_size)`, `set_blocked(cell, blocked)`,
  `is_blocked(cell)`, `get_path(from, to) -> Array[Vector2i]`.
- `diagonal_mode = DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`.

#### `WorldGrid` (`res://scripts/world/world_grid.gd`) — `Node2D`
- `Ground`/`Objects` TileMapLayer'ları.
- `pathfinder: GridPathfinder`.
- `world_to_cell`, `cell_to_world`, `set_cell_blocked`, `is_cell_inside`.

#### `Colonist` (`res://scripts/colonists/colonist.gd`) — `Node2D`
- State enum: `IDLE`, `MOVING`.
- `move_speed`, `move_to_cell(target)`.
- `_physics_process`'ta path takibi, hedefe varışta `IDLE`'a dönüş.
- İlk prototipte sadece renkli bir kare (Sprite2D); animasyon/ihtiyaç/envanter yok.

#### `Game` (`res://scripts/game/game.gd`) — `Node2D`
- `WorldGrid` ve `Colonist`'i `_ready`'da bağlar.
- `_unhandled_input`: sol tık (`InputEventMouseButton`) VEYA dokunma
  (`InputEventScreenTouch`) → `_command_move(world_pos)`.
- Hedef kare harita içinde mi kontrolü + koloniste komut.

### 7.4 Autoload (Azaltılmış)

GDD ilk versiyonunda 6 autoload vardı: GameManager, TimeManager, WorldManager,
JobManager, EventManager, ConfigManager. **Bu fazla.** Removed:

```text
Autoload:
└── GameState  (sadece AppState/SceneRouter gibi sınırlandırılmış bir kök)

Game sahnesinin içinde:
├── WorldGrid        (sahneye ait)
├── JobManager       (sahneye/koloniye ait)
├── TimeManager      (sahneye ait)
└── EventManager     (sahneye ait)
```

WorldGrid/JobManager oynanan koloniye ait sistemler; global olmak zorunda değil.
Global erişim büyüdükçe hatanın kaynağını bulmak zorlaşır. Godot autoload'u
yalnızca kapsamı gerçekten geniş ve kendi verisini yöneten sistemlerde öneriyor.

İlk prototipte hiç autoload yoktur. Sahne içi doğrudan bağımlılık enjeksiyonu
yeterli (örn. `colonist.initialize(world)`).

### 7.5 Tile/Bina Tanımları — `.tres` Resource (JSON yerine)

İlk GDD'de tile/bina tanımları JSON planlanmıştı. **Değiştirildi:**

- **Tile/bina tanımları**: Godot `Resource` (`.tres`), Inspector'dan düzenlenebilir,
  serileştirme hazır.
- **Save dosyası**: İlk başta JSON (debug kolay), büyüyünce binary/bölünmüş.
- **Mod desteği gelirse**: dış JSON okuyucu eklenir.

Örnek (ileride):
```gdscript
class_name BuildingDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var size: Vector2i = Vector2i.ONE
@export var wood_cost: int = 0
@export var blocks_movement: bool = true
```

## 8. Kontrol Şeması (Mobil)

| Eylem                 | Dokunmatik                        |
|-----------------------|-----------------------------------|
| Tile/obje seç         | Tek dokunuş                       |
| Çok kareli bina/zone  | Dokun + sürükle                   |
| Kamera taşı           | Tek parmak sürükle (boş alanda)   |
| Zoom                  | İki parmak pinch                  |
| Komut ver (colonist)  | Seç + hedef tile'a dokun          |
| Menü (inşa)           | Alt panel — kategori + ikon       |
| Zaman kontrol         | Üst bar düğmeleri                 |

Mouse sürümü: sol tık = dokunma, orta tık sürükle = kamera, tekerlek = zoom.

## 9. Milestone Sırası (Revize)

### Milestone 1 — Hareket Prototipi ← ŞİMDİ
- Godot 4.7.1 projesi aç + ayarlar (1280x720, Compatibility, nearest, 32x32)
- Git deposu aç
- `game.tscn` + `Ground`/`Objects` TileMapLayer ekle
- `GridPathfinder` (AStarGrid2D)
- `WorldGrid`
- `Colonist` (IDLE/MOVING)
- `game.gd` (mouse + touch input)
- 50x50 çimen harita + birkaç taş engel
- **Tamamlandı koşulları (6):**
  1. 50x50 harita ekranda
  2. Bir kolonist var
  3. Birkaç kare engelli
  4. Boş kareye dokununca kolonist oraya yürüyor
  5. Engelin içinden değil çevresinden geçiyor
  6. Ekran dışı dokunuş hata üretmiyor

### Milestone 2 — Görev Sistemi (Ağaç Kesme)
- `Job` sınıfı, `JobManager`, görev sahiplenme
- `Idle → Moving → Working → Idle` state machine genişletme
- Ağaç kesme (HarvestJob): 3 sn → 5 wood

### Milestone 3 — Taşıma ve Depolama
- Yerde eşya, tek slot envanter, Stockpile zone, `HaulJob`, odunu depoya taşı

### Milestone 4 — İnşa
- Duvar blueprint, malzeme gereksinimi, taşımak, `BuildJob`, grid güncelleme

### Milestone 5 — İhtiyaçlar & Zaman
- Hunger, Rest, yemek, uyku alanı, Pause/1x/2x/3x

### Milestone 6 — Kayıt (Save/Load)
- `save_version`, dünya seed, tile değişiklikleri, kolonistler, job'lar, eşyalar, binalar

### Milestone 7 — Mobil Doğrulama
- Android export, dokunmatik kamera, pinch zoom, UI ölçekleme, gerçek cihaz profiler

### Milestone 8+ — Ana Menü & Genişletme
- Ana menü, mod seçimi, ayarlar
- Savaş & akın, environment, araştırma

**Not**: Ana menü ancak M7'den sonra eklenir. Çekirdek oyun doğrulanmadan
kabuk yapılmaz.

## 10. Açık Kararlar (Karar Bekliyor)

- [ ] **Tema**: uzay / orta çağ / post-apocalyptic / izole ada / başkası
- [ ] **Karakter ifadesi**: kolonist görseli (stick figure vs detaylı)
- [ ] **Kayıt sıklığı**: otomatik mi, manuel mi, hangi aralık?
- [ ] **Çoklu koloni**: oyuncu tek mi, NPC koloniler de olacak mı?
- [ ] **Arayüz dili**: Türkçe mi İngilizce mi? (i18n sistemi kurulursa ikisi de)

## 11. Notlar / Stograf

GDScript stil:
- `snake_case` dosya/değişken, `PascalCase` sınıf/node.
- Tip ipuçları kullan (`var x: int = 0`).
- Yorumları az, minimalist tut (kod açık olsun).
- Performance bütçe: mobil 30 FPS min, PC 60 FPS hedef.
- Pixel art için proje genel `texture filtering = nearest`.
- Godot 4.6 yerine 4.7.1 kullan. 4.8-dev'e geçme.
- Eski `TileMap` node'u deprecated; `TileMapLayer` kullan.
