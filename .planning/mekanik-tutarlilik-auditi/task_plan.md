# Task Plan — Mekanik Tutarlılık Auditi (Fiziksel Durum Sızıntıları)

## Amaç
Oyundaki TÜM mekanikleri listeleyip her birini "gerçek dünya tutarlılığı" açısından denetlemek.
Kullanıcının verdiği hata kalıpları:
1. **Sürahi kalıbı**: Bir nesne alındıktan sonra (sürahi/balta/eşya) işlem yarıda kesilirse nesne
   elde mi kalıyor, yerine mi geri konuyor, yok mu oluyor?
2. **Önkoşul kalıbı**: Su içmeden önce sürahide su var mı kontrolü gibi — eylem başlamadan
   önkoşullar doğrulanıyor mu?
3. **İptal kalıbı**: İş iptal edilince dünyada neyin kalıp neyin gitmesi gerektiği tutarlı mı?
   (işaret/balta/rezerve malzeme/kolonyistdeki taşınan eşya)

## Kapsam — Mekanik Envanteri (kod taramasından çıkarıldı)
| # | Mekanik | Dosyalar |
|---|---------|----------|
| M1 | İş yaşam döngüsü + iptal (MOVE/HARVEST/HAUL/BUILD/PRODUCE) | job.gd, job_manager.gd, game.gd (_abort_job, _cancel_at, _on_job_cancelled) |
| M2 | Taşıma/envanter korunumu (pickup, drop, iki bacaklı haul) | colonist.gd (carried_item), game.gd (_on_colonist_arrived HAUL dalı) |
| M3 | Kişisel ihtiyaç hattı (yemek/uyku niyet zinciri) | game.gd (_try_start_personal_need, _personal_intents), colonist.gd (personal_action) |
| M4 | İnşa ekonomisi + malzeme rezervasyonu | game.gd (_reserve_cost, _unblock_material_jobs, _stockpile_covers) |
| M5 | Üretim döngüsü (atolye girdi→çıktı) | game.gd (_try_create_production, PRODUCE tamamlama) |
| M6 | Dünya nesnesi/eşya yaşam döngüsü (spawn/remove/blocked/save diff) | world_object.gd, world_item.gd, game.gd (_spawn_item, _remove_object) |
| M7 | İhtiyaçlar & zaman (hunger/rest/mood, gece ışık çarpanı, pause) | colonist_needs.gd, time_manager.gd, game.gd (_physics_process) |
| M8 | Savaş/akin/kacış × iş etkileşimi | game.gd (_react_colonists_to_raid, _flee_cell_for), raider.gd, colonist.gd (FIGHTING) |
| M9 | Kayıt/Yükleme durum sadakati (taşınanlar, rezervler, niyetler, işler) | game.gd (save_game/load_game/_clear_dynamic_entities) |
| M10 | Görsel/işaret senkronu (overlay işaretleri, hayalet X) | overlay_layer.gd, game.gd (_prune_stale_designations, redraw_overlays) |

## Sub-Agent / İş Akışı Haritası (kapsama haritası)
| Workstream | Sahip Agent | Kapsanan Mekanikler | Tamam sayılır için zorunlu |
|------------|-------------|---------------------|---------------------------|
| W-A | reviewer | M1 + M10 | İptal yollarının tamamı izlenmiş; işaret-iş tutarlılığı kanıtlanmış |
| W-B | code-reviewer | M2 + M9 | Her pickup/drop/ölüm/yükleme yolunda eşya muhasebesi yapılmış |
| W-C | code-reviewer | M3 + M7 | Yemek/uyku zinciri kesinti senaryolarıyla izlenmiş; zaman çarpanları doğrulanmış |
| W-D | reviewer | M4 + M5 | Rezerve/harcama/iade muhasebesi tüm dallarda denetlenmiş |
| W-E | silent-failure-hunter | M6 + M8 | Kaçış/iş etkileşimi ve nesne silinme yarışları kanıtlanmış |

Entegrasyon sahibi: ana ajan (ox-alpha) — bulguları tek findings.md'de birleştirir,
eksik segment olmadığını karşılaştırarak doğrular.

## Fazlar
1. [x] Kod tabanı keşfi, mekanik envanteri
2. [ ] 5 paralel sub-agent denetimi (W-A..W-E)
3. [ ] Bulguların birleştirilmesi, çift sayım temizliği, dosya:satır kanıtları
4. [ ] findings.md + kullanıcı raporu (önem sırasıyla)

## Kısıtlar
- SADECE analiz: kod değişikliği yok (kullanıcı "incele" dedi).
- Her bulgu dosya:satır kanıtı + yeniden üretim senaryosu ile gelmeli.
- Test yazma yok; mevcut testler sadece referans.
