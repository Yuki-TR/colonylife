extends SceneTree

# TD-26+TD-22 / Milestone A04 kabul testleri (SaveSystem v2):
#
#  - save_load_preserves_hp        : hasar save/load dongusunde kaybolmaz
#  - save_load_preserves_brave     : brave load'da YENIDEN ZARLANMAZ (deterministik)
#  - save_load_preserves_identity  : kalici colonist_id isimle beraber geri gelir;
#                                    id'ler tekil; sayac kayittan buyuk devam eder
#  - carrying save/load            : elde tasinan esya yerde bulunur (B7/B4 sozlesmesi)
#  - raid save/load                : raid sirasinda kayit yuklenir; davranis korunur
#  - v1 -> v2 disk migration       : eski surum dosya user tarafindan acilir

func _wait(cond: Callable, max_frames: int) -> bool:
	var i := 0
	while i < max_frames:
		if cond.call():
			return true
		await physics_frame
		i += 1
	return cond.call()


func _by_name(game: Node) -> Dictionary:
	var out := {}
	for c in game.colonists:
		out[c.display_name] = c
	return out


func _init() -> void:
	print("=== Save v2 kimlik/saglik testleri (TD-26) ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	assert(game.SAVE_VERSION == 2, "SAVE_VERSION 2 olmali")
	assert(String(game.SAVE_DIR) == "user://saves/", "kayit dizini user:// olmali (TD-22)")

	# --- durum hazirla ---
	var cs: Array = game.colonists
	assert(cs.size() == 3, "3 kolonist")
	cs[0].take_damage(58.0)          # hp: 100 -> 42
	cs[0].brave = true
	cs[1].brave = false
	cs[2].brave = true
	var ids_before := {}
	var hp_before := {}
	var brave_before := {}
	for c in cs:
		ids_before[c.display_name] = int(c.colonist_id)
		hp_before[c.display_name] = float(c.hp)
		brave_before[c.display_name] = bool(c.brave)
	assert(cs[0].hp == 42.0, "hasar uygulandi")

	# --- KAYDET ---
	var data: Dictionary = game.save_game("identity_save.json")
	var cl: Array = data["colonists"]
	assert(cl[0].has("id") and cl[0].has("hp") and cl[0].has("brave"),
		"v2 kolonist alani kaydedilmis")
	assert(cl[0]["traits"] != null and cl[0]["skills"] != null, "traits/skills slotlari kayitta")

	# --- BOZ ---
	for c in cs:
		c.brave = not c.brave      # hepsini tersine cevir
		c.hp = 7.0                 # hepsini yarala
	await physics_frame

	# --- YUKLE ---
	assert(game.load_game("identity_save.json"), "load basarili")
	await physics_frame

	# save_load_preserves_hp
	var after := _by_name(game)
	for nm in ids_before:
		var col: Colonist = after[nm]
		assert(col.hp == hp_before[nm],
			"hp korundu (%s): %f != %f" % [nm, col.hp, hp_before[nm]])
	print("[OK] save_load_preserves_hp")

	# save_load_preserves_brave (+ ikinci yuklemede ayni sonuc: zar yok, deterministik)
	for i in range(2):
		var byname := _by_name(game)
		for nm in brave_before:
			assert(byname[nm].brave == brave_before[nm],
				"brave korundu (%s)" % nm)
		assert(game.load_game("identity_save.json"), "tekrar load")
		await physics_frame
	print("[OK] save_load_preserves_brave (iki yukleme ayni sonuc)")

	# save_load_preserves_identity
	var seen_ids := {}
	for c in game.colonists:
		var want: int = ids_before[c.display_name]
		assert(int(c.colonist_id) == want,
			"kimlik isimle beraber geldi (%s): %d != %d" % [c.display_name, c.colonist_id, want])
		seen_ids[int(c.colonist_id)] = true
	assert(seen_ids.size() == 3, "id'ler tekil")
	var mx := 0
	for idv in seen_ids:
		mx = maxi(mx, idv)
	assert(int(game._next_colonist_id) > mx, "sayac kayittan buyuk devam eder")
	print("[OK] save_load_preserves_identity")

	# --- carrying sirasinda save/load (esya ayaklara duser, kaybolmaz) ---
	var c0: Colonist = game.colonists[0]
	var ccell: Vector2i = game.world.world_to_cell(c0.global_position)
	c0.pickup_item(&"wood", 4)
	assert(c0.has_carried_item(), "elde esya var")
	game.save_game("carrying_save.json")
	assert(game.load_game("carrying_save.json"), "load")
	await physics_frame
	var found := false
	for it in game.world_items:
		if it.resource_id == &"wood" and it.amount == 4 \
				and game.world.world_to_cell(it.global_position) == ccell:
			found = true
	assert(found, "tasinan esya yuklemede ayni hucrede yerde")
	for c in game.colonists:
		assert(not c.has_carried_item(), "yeni kolonistin eli bos")
	print("[OK] carrying save/load sozlesmesi")

	# --- raid sirasinda save/load (mevcut davranis: raid devam eder, timer resetlenir) ---
	game._start_raid()
	assert(game.raid_active, "raid aktif")
	var raider_count: int = game.raiders.size()
	assert(raider_count >= 1, "en az 1 Raider dogdu")
	var rdata: Dictionary = game.save_game("raid_save.json")
	assert(float(rdata["raid_timer"]) == float(game.RAID_PERIOD),
		"aktif rafta timer PERIYOT olarak yazilir")
	assert(game.load_game("raid_save.json"), "raid sirasinda load")
	await physics_frame
	await physics_frame
	assert(game.raid_active, "raid durumu korunur (yeni davranis DEGIL, mevcut)")
	assert(game.raiders.size() == raider_count, "Raider sayisi degismez")
	assert(float(game._raid_timer) == float(game.RAID_PERIOD), "raid timer periyoda resetli")
	print("[OK] raid save/load davranisi korundu")

	# --- v1 dosya diskten yukleniyor (explicit migration) ---
	var v1 := {
		"save_version": 1,
		"seed": int(game.active_seed),
		"time_speed": 1,
		"day_time": 0.4,
		"day_count": 2,
		"migration_timer": 77.0,
		"raid_timer": 123.0,
		"colonists": [],
	}
	for i in range(3):
		var cc: Vector2i = game._free_cell_near(game._last_spawn_cell, i)
		v1["colonists"].append({
			"name": "Eski%d" % i,
			"cell": [cc.x, cc.y],
			"body_color": "f2d8cc",
			"needs": {"hunger": 55.0, "rest": 66.0, "mood": 80.0},
			"carried": {},
			# ID/hp/brave/traits/skills YOK — v1 imzasi
		})
	var f := FileAccess.open(game._save_dir_abs() + "v1_migration.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(v1))
	f.close()
	assert(game.load_game("v1_migration.json"), "v1 dosya yukleniyor")
	await physics_frame
	assert(game.colonists.size() == 3, "v1 kolonistler geldi")
	var mig_ids := {}
	for c in game.colonists:
		assert(int(c.colonist_id) > 0, "migration kimlik atadi")
		mig_ids[int(c.colonist_id)] = true
		assert(c.hp == Colonist.HP_MAX, "migration default hp tam")
		assert(c.brave == false, "migration brave DETERMINISTIK false (zar yok)")
		assert(c.traits.is_empty() and c.skills.is_empty(), "slotlar bos kuruldu")
	assert(mig_ids.size() == 3, "migration id'ler tekil")
	print("[OK] v1 -> v2 disk migration")

	print("=== TUM SAVE V2 TESTLERI GECTI ===")
	quit()
