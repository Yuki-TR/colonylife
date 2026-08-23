extends SceneTree

# Yapı akışı uçtan uca: tasarlama -> malzeme yok(bekler) -> odun gel -> insa edilir.

func _wait(cond: Callable, max_frames: int) -> bool:
	var i := 0
	while i < max_frames:
		if cond.call():
			return true
		await physics_frame
		i += 1
	return cond.call()

func _init() -> void:
	print("=== Yapi akisi testi ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var world = game.world
	var stockpile = game.stockpile
	var jm = game.job_manager

	# spawn yakininda gecerli bir hucre sec
	var base: Vector2i = game._last_spawn_cell
	var cell := Vector2i(-1, -1)
	for off in [Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2)]:
		var cand: Vector2i = base + off
		if world.is_walkable(cand):
			cell = cand
			break
	assert(cell.x >= 0, "aday hucre bulunamadi")

	# 1) kullanici akisi: odun YOKKEN duvar tasara
	game.selected_building_id = &"wall"
	game._create_build_job(cell)
	var bjob: Job = null
	for j in jm.get_pending_jobs():
		if j.type == Job.Type.BUILD:
			bjob = j
	assert(bjob != null, "is olustu")
	assert(bjob.needs_materials, "odun yoksa is BEKLEMELI")

	# 2) depoya 2 odun girer -> otomatik serbest kalmali
	stockpile.deposit(&"wood", 2)
	var ok := await _wait(func() -> bool: return bjob.reserved and not bjob.needs_materials, 240)
	assert(ok, "odun gelince rezerve edilip serbest kalmali")

	# 3) kolonist gidip insa etmeli (yurume + 3sn calisma payi)
	ok = await _wait(func() -> bool:
		return world.get_cell_type(cell) == WorldGrid.TileType.STONE_WALL, 1500)
	assert(ok, "duvar insa edilmis olmali (tile=STONE_WALL)")
	print("[OK] tam dongu: tasarlama -> bekleme -> odun -> INSA EDILDI")

	# 4) merdiven yerlesim kurali: dik kenari olmayan yere RED
	var flat := base + Vector2i(6, 0)
	if world.is_walkable(flat) and not world.has_cliff_edge_at(flat):
		var before: int = jm.get_job_count()
		game.selected_building_id = &"stairs"
		game._create_build_job(flat)
		assert(jm.get_job_count() == before, "duz zemine merdiven REDDEDILMELI")
		print("[OK] merdiven kurallari: duz zemin reddi")

	print("=== TUM YAPI AKIS TESTLERI GECTI ===")
	quit()
