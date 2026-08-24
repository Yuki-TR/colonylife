# Progress — Milestone B: game.gd Decomposition

| Tarih | Adım | Durum | Not |
|---|---|---|---|
| 2026-08-24 | Plan kuruldu | ✅ | B01-B09 kapsamı + B01 detayı |
| 2026-08-24 | B01 SaveSystem | ✅ | `scripts/game/save_system.gd` (RefCounted, tek sahip). game.gd -260 satır (2102→1840 civarı) ince fasad + const alias. main_menu SAVE_DIR duplikasyonu kapandı (SaveSystem.SAVE_DIR). Basilan tuzak: SaveSystem icin `_g`: Node oldugundan `:=` tip cikarimi YASAK (acik tip sart); `_save_dir_abs` game'de fasad olarak kaldi (testler cagiriyor). Tam suite 26/26 PASS (runner'in Start-Job TIMEOUT'lari artefakt; tek basina kosunca yesil). |
