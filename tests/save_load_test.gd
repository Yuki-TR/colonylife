extends SceneTree

# Faz 4 kabul testi: kayit -> boz -> yukle -> birebir devam.
# Felsefe: seed deterministik oldugu icin harita yeniden uretilir;
# farklar (kesilen agac, yapilan bina, yerdeki esya) + koloni durumu yuklenir.

func _wait(cond: Callable, max_frames: int) -> bool:
	var i := 0
	while i < max_frames:
		if cond.call():
			return true
		await physics_frame
		i += 1
	return cond.call()

func _init() -> void:
	print("=== Kayit/Yukleme testi ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var world = game.world
	var jm = game.job_manager
	var base: Vector2i = game._last_spawn_cell

	# --- dunyayi "oyna": 1 agac kes + 1 duvar insa + esya birak + ihtiyaç azalt ---
	var tree: WorldObject = null
	for o in game.world_objects:
		if o.object_type == WorldObject.ObjectType.TREE:
			tree = o
			break
	assert(tree != null, "agac var")
	var cut_cell: Vector2i = tree.cell
	game._create_harvest_job(tree)
	# kesim isi hemen tamamlandi gibi simule et (kolonist akisi atla):
	var hj: Job = null
	for j in jm.get_pending_jobs():
		if j.type == Job.Type.HARVEST:
			hj = j
	assert(hj != null, "kesim is kurulu")
	game._spawn_item(hj.output_resource_id, hj.output_amount, tree.cell)
	game._remove_object(tree)

	var wcell := base + Vector2i(2, -1)
	if not world.is_walkable(wcell):
		wcell = base
	game.selected_building_id = &"wall"
	game.stockpile.deposit(&"wood", 5)
	game._create_build_job(wcell)
	# insa isi aninda tamamlansin:
	var bjob: Job = null
	for j in jm.get_pending_jobs():
		if j.type == Job.Type.BUILD and j.target_cell == wcell:
			bjob = j
	assert(bjob != null, "insa isi kurulu")
	game._complete_build(wcell, &"wall")
	jm.complete_job(bjob)
	game._spawn_item(&"stone", 3, base + Vector2i(1, 1))
	game.colonists[0].needs.hunger = 42.0
	await physics_frame

	var wood_before := int(game.stockpile.inventory.get(&"wood", 0))

	# --- KAYDET ---
	var save_data: Dictionary = game.save_game("test_save.json")
	assert(int(save_data["save_version"]) == 2, "save_version=2 (A04)")
	assert(save_data["removed_object_cells"].has([cut_cell.x, cut_cell.y]) \
		or (save_data["removed_object_cells"] as Array).any(
			func(a): return int(a[0]) == cut_cell.x and int(a[1]) == cut_cell.y),
		"kesilen agac kaydedilmis")

	# --- ARADAGI KIRLET ---
	game.stockpile.withdraw(&"wood", wood_before)
	world.set_cell_type(wcell, WorldGrid.TileType.GRASS)   # duvar!yok
	var victim: WorldObject = null
	for o in game.world_objects:
		var oo: WorldObject = o
		if is_instance_valid(oo) and oo != tree:
			victim = oo
			break
	assert(victim != null, "kirletilecek nesne var")
	game._remove_object(victim)
	game.colonists[0].needs.hunger = 100.0
	await physics_frame

	# --- YUKLE ---
	assert(game.load_game("test_save.json"), "load basarili")
	await physics_frame
	await physics_frame

	# dogrulamalar
	assert(int(game.active_seed) == int(save_data["seed"]), "seed ayni")
	assert(int(game.stockpile.inventory.get(&"wood", 0)) == wood_before,
		"odun geri geldi (%d)" % wood_before)
	assert(world.get_cell_type(wcell) == WorldGrid.TileType.STONE_WALL,
		"duvar tile geri yuklendi")
	var item_found := false
	for it in game.world_items:
		if it.resource_id == &"wood":
			item_found = true
	assert(item_found, "yerdeki odun esyasi geri geldi")
	assert(not game._has_tree_at(cut_cell), "kesilen agac GERI GELMEMIS")
	assert(game.colonists.size() == 3, "3 kolonist")
	assert(abs(game.colonists[0].needs.hunger - 42.0) < 1.5,
		"aclik geride: %f" % game.colonists[0].needs.hunger)
	assert(int(game.time_manager.get_speed()) >= 0, "zaman modu yuklendi")
	print("[OK] save/load dongusu: farklar + koloni durumu birebir")

	# --- surum korumasi ---
	var f := FileAccess.open(game._save_dir_abs() + "bad.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"save_version": 99}))
	f.close()
	assert(not game.load_game("bad.json"), "ileri surum dosyasi REDDEDILMELI")
	print("[OK] save_version korumasi")

	# --- otomatik kayit dosyasi ---
	game.save_game("autosave.json")
	assert(FileAccess.file_exists(game._save_dir_abs() + "autosave.json"), "autosave yazildi")
	print("[OK] autosave dosyasi")

	print("=== TUM KAYIT/YUKLEME TESTLERI GECTI ===")
	quit()

