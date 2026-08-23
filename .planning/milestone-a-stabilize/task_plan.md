# Task Plan — Milestone A: Stabilize

Kaynak: `docs/IMPLEMENTATION_PLAN.md` §3 Milestone A + §2 teknik borç tablosu.
İlke: özellik EKLEME yok; yalnızca sağlamlaştırma. Küçük diff + test.

## Durum göstergesi
- [x] Plan kuruldu
- [ ] A00 Baseline
- [ ] A01 (TD-23) UI setup/refresh ayrımı
- [ ] A02 (TD-24) pick_visual_cell
- [ ] A03 (TD-25) can_transition tek hareket gerçeği
- [ ] A04 (TD-26+TD-22) SaveSystem v2 + user://saves/
- [ ] A05 (TD-27) delta/modifier ayrımı
- [ ] A06 Regresyon paketi
- [ ] Exit gate doğrulaması

## Görevler

### A00 Baseline
- Tüm headless testleri koş (`Godot_v4.7.1-stable_win64_console.exe --headless --path . --script res://tests/<t>.gd`), sonuçları `findings.md`'ye yaz.
- `pre-refactor-baseline` tag'i at (yerel; push yok).
- Kural: hiçbir refactor "eski test kırıldı" diyemez.

### A01 — TD-23: `_update_mode_label()` UI kurulumu state refresh ile karışmış
- Kanıt: `game.gd:476-574`. Her çağrıda res_panel+satırları, autosave_label,
  CanvasModulate, OverlayLayer, clock_label yeniden yaratılır; save/load sinyalleri
  yeniden bağlanır.
- Hedef: `_ready() → _setup_ui_once() / _connect_signals_once() / _setup_overlay_once() / _refresh_ui_state()`.
- Refresh hiçbir Node yaratmaz; sadece text/visible/modulate değiştirir.
- Test: `ui_setup_is_idempotent` — mod değişimlerinde node sayısı sabit.

### A02 — TD-24: Elevation-aware tile picking
- Kanıt: `world_grid.gd:221` düz bölme; render `elev_lift_px` (12px/seviye).
- Hedef: `pick_visual_cell(world_pos)` — elevation ters projeksiyonu.
- Test: elev 0/1/4 doğru hücre; uçurum kenarı üst/alt ayrımı; designation görünen kareye düşer.

### A03 — TD-25: Path tutarlılığı
- Kanıt: `grid_pathfinder.gd:240-278` line_of_sight sadece `_can_step`; diagonal'de
  ortogonal komşu kontrolü yok → string-pulling bloklı köşeden kısaltabilir.
- Hedef: `can_transition(from, to)` tek hareket gerçeği; A* expansion + LOS +
  doğrudan hareket aynı API'yi çağırır.
- Test: `path_simplification_never_cuts_blocked_corner`.

### A04 — TD-26+TD-22: SaveSystem v2
- Kanıt: `game.gd:1850-1856` (save kolonist kimliğini taşımaz), `game.gd:216`
  (brave rastgele zar), `game.gd:163` + `main_menu.gd:8` (iki SAVE_DIR).
- Hedef: save v2'ye `colonist_id`, `hp`, `brave`, traits/skills slotları girer;
  dizin `user://saves/` (her iki nokta); v1→v2 migration (eksik alan default);
  `save_version` 1→2. v1 dosyaları hâlâ yüklenir.
- Test: save_load_preserves_hp / _brave / _identity.

### A05 — TD-27: Gece çarpanı ayrımı
- Kanıt: `game.gd:1198-1200` (`scale_f * light`), `colonist.gd:258` (tek dt).
- Hedef: `simulation_delta` / `work_speed_modifier` / `move_speed_modifier` /
  `need_rate_modifier` ayrımı; gece yalnızca işi yavaşlatır.
- Test: gece ihtiyaç/hareket hızına dokunmaz, iş süresini uzatır.

### A06 — Regresyon paketi (A01-A05'in kabul listesi)
- ui_setup_is_idempotent, save_load_preserves_hp, save_load_preserves_brave,
  save_load_preserves_identity, carrying sırasında save/load, raid sırasında save/load.

## Exit gate (IMPLEMENTATION_PLAN §3.A)
- Mevcut davranış korunmuş; tüm testler yeşil.
- Save v2 geriye dönük (v1) yükleniyor.
- UI 100x mod değişiminde node sayısı sabit.

## Agent çalışma protokolü (her görev için, plan §4)
1. İlgili kodu oku, korunacak davranışı listele.
2. En küçük mimari adım.
3. Test ekle/güncelle → ilgili test → tam suite.
4. Testleri silerek/hata bastırarak geçmek YASAK.
5. progress.md güncelle.
