# ColonyLife

RimWorld esintili, grid tabanlı, mobil-öncelikli koloni simülasyonu — **Godot 4.7.1 + GDScript**.
Önce PC'de prototiplenir, Android/iOS'a export edilir. Pixel art (32×32), dokunmatik kontrol,
A* yol bulma, iş kuyruğu, ihtiyaç sistemi ve ekonomi zinciriyle çalışan bir dikey dilim.

> Durum: oynanabilir prototip (v0.x). Tasarım için [`docs/GDD.md`](docs/GDD.md),
> yürütme planı için [`docs/ROADMAP.md`](docs/ROADMAP.md), görsel kimlik için
> [`docs/THEME.md`](docs/THEME.md) okunabilir.

---

## Ne çalışıyor? (mevcut dilim)

| Sistem | Not |
|---|---|
| Grid + A* yol bulma | String-pulling ile akıcı yol; 2.5D yükseklik terasları (eğim/ucurum kurallı) |
| Kolonist hareket/seçim | 2 kare yürüme animasyonu, tap/fare seçim |
| İş sistemi | `MOVE / HARVEST / HAUL / BUILD / PRODUCE`; JobManager tek sahip |
| Kaynak toplama | Ağaç→odun, taş→taş, çalı→yemek |
| Taşıma & depolama | İki duraklı HAUL; hücre başı kapasiteli depo bölgesi |
| İnşa + malzeme rezervasyonu | Maliyet kapısı: malzeme yoksa iş bekler, gelince rezerve olur; iptalde iade |
| Atölye üretimi | Odun×2 → Tahta×1 |
| İhtiyaçlar | Hunger/Rest/Mood; aç kolonist oto-forage zinciri (çalı tasarımı→hasat→taşıma→yeme) |
| Zaman | Pause/1x/2x/3x; gece iş yavaşlar, gece erken uyku tercihi |
| Gün/gece + hava | CanvasModulate gökyüzü döngüsü, yağmur atmosferi |
| Akın (raid) | Kenardan melee düşman; cesurlar savaşır, korkaklar kaçar; kalıcı ölüm |
| Göçmen | Periyodik yeni yerleşimci (maks 12), seed'li benzersiz isim üretici |
| Save/Load | Seed-deterministik dünya + fark kaydı; autosave 60 sn |
| Ana menü | Yeni oyun / Devam / Çıkış |

### Mekanik tutarlılık auditi (2026-08-23)
Kod tabanı "sürahi elde kalır mı" sınıfı fiziksel durum sızıntılarına karşı denetlendi;
bulunan 11 bulgu + 2 kök neden düzeltildi (bedava inşa, uzaktan-iş, yemek buharlaşması,
taşıma iptali, Depo binası, hayalet emirler, save/load çift ödemesi vb.).
Detaylı bulgu raporu: [`.planning/mekanik-tutarlilik-auditi/findings.md`](.planning/mekanik-tutarlilik-auditi/findings.md).

---

## Nasıl çalıştırılır?

1. [Godot 4.7.1-stable](https://godotengine.org/download/archive/) indirin.
2. `project.godot`'u Godot'ta açın → F5 (veya `scenes/main_menu.tscn`).
3. CLI ile:

```powershell
Godot_v4.7.1-stable_win64.exe --path "proje/kökü"
```

## Testler

Headless SceneTree scriptleri — hepsi kendi kendini doğrular, `quit()` ile çıkar:

```powershell
Godot_v4.7.1-stable_win64_console.exe --headless --path . --script res://tests/<test>.gd
```

Önemli testler: `job_system_test` · `economy_test` · `build_flow_test` · `input_cancel_test`
· `save_load_test` · `autonomy_test` · `food_autonomy_test` · `raid_test` · `needs_behavior_test`
· `day_night_test` · `migration_test` · `scene_smoke`

Görsel QA araçları: `COLONY_SHOT=<yol>` env ile açılış +3 sn'de ekran görüntüsü alıp çıkar;
`COLONY_REMOTE=1` ile `shots/cmd.txt` üzerinden komutla sürülebilir (`dump`, `shot`, `harvestnear`...).

## Proje yapısı

```
scripts/
├── game/       game.gd (kompozisyon kökü), job/job_manager, stockpile, blueprint, zaman
├── colonists/  colonist.gd, colonist_needs.gd, raider.gd, name_generator.gd
├── world/      world_grid.gd, grid_pathfinder.gd, world_generator.gd, overlay/weather layer
├── hud/        mobile_hud.gd, colonist_bar.gd
data/           kaynak .tres tanımları (ResourceDB)
docs/           GDD · ROADMAP · THEME
tests/          headless kabul testleri
```

## Mimari kurallar (katkıda bulunanlar/Aİ'ler için)

Tam liste `docs/ROADMAP.md §4-6`'da; en kritik olanları:

1. **Veri Node'dan önce gelir** — tile/tanım = dizi/dictionary/Resource; Node yalnız canlı varlık.
2. **Signal ile yukarı, çağrıyla aşağı** — kardeş node'lar birbirini çağırmaz.
3. **Tek sahip ilkesi** — iş kuyruğu JobManager'da, zaman TimeManager'da yaşar; kopyalanmaz.
4. **Zaman ölçeği tek noktadan** — yalnızca `TimeManager.get_time_scale()` delta'yı çarpar.
5. **Yeni iş tipi = 4 nokta aynı değişiklikte**: `Job.Type` → oluşturan factory → varış/çalışma davranışı → tamamlanma etkisi.
6. **Save formatını bozan değişiklik `save_version` artırmadan yapılmaz.**
7. **Her davranış değişikliğiyle en az bir headless test eklenir/güncellenir.**
8. Klavye yalnızca kısayoldur; her oyuncu eyleminin birincil girdisi fare/dokunma olmalı.

## Bilinen borçlar ve sıradaki adımlar

- TD-22: kayıt dizini `res://saves/` → `user://saves/` (Android export öncesi şart)
- `_update_mode_label` her çağrıda HUD save/load sinyallerini yeniden bağlıyor (yeniden bağlama hatası)
- `game.gd` ~2000 satır → input handler ayrılması gerekiyor (ROADMAP kuralı)
- Susuzluk ihtiyacı, yatak objesi, HP yenilenmesi, kapı/oda sistemi, tarım, araştırma ağacı henüz yok
- UI yol haritası: yeni-koloni sihirbazı (dünya parametreleri + önizleme), karakter editörü
  (cinsiyet/kıyafet/özellikler), pause menüsü + ayarlar

Katkı fikri mi arıyorsunuz? `docs/GDD.md §10` açık kararlar listesi ve ROADMAP §7 teknik borç
defteri iyi başlangıç noktalarıdır.

## Lisans

TBD (henüz belirlenmedi).
