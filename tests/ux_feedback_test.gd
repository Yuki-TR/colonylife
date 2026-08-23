extends SceneTree

# UX geri bildirim testi: kaynak barı metni, yol önizleme verisi, depo çizim girdisi.

func _init() -> void:
	print("=== UX gorus testi ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	# 1) kaynak paneli: depoya odun koy -> satir guncellenmeli (~0.3sn throttle)
	game.stockpile.deposit(&"wood", 7)
	var i := 0
	while i < 40 and not game.resource_summary_text().contains("Odun: 7"):
		await physics_frame
		i += 1
	assert(game.resource_summary_text().contains("Odun: 7"),
		"panelde Odun: 7 gorunmeli, text=" + str(game.resource_summary_text()))
	assert(game._res_rows.size() == 4, "4 kaynak satiri olmali")
	assert((game._res_rows[&"plank"] as Label).text.contains("Tahta"), "Turkce ad 'Tahta'")
	print("[OK] kaynak paneli guncelleniyor + Turkce adlar")

	# 1b) overlay katmani sahnede en ustte kurulu
	assert(game.overlay != null, "OverlayLayer kurulmus olmali")
	assert(game.overlay.get_index() == game.get_child_count() - 1, "overlay son cocuk (en ustte) olmali")
	print("[OK] overlay katmani en ustte")

	# 2) secim + yol verisi: emir verilen kolonistin waypoint'i dolu olmali
	#    (nokta/X cizimi OverlayLayer'da, veri kaynagi burasi)
	var c: Colonist = game.colonists[0]
	c.select()
	assert(c.selected, "secim calisiyor")
	var base: Vector2i = game._last_spawn_cell
	var target := Vector2i(-1, -1)
	for off in [Vector2i(4, 2), Vector2i(3, 0), Vector2i(0, 3), Vector2i(-3, 2), Vector2i(2, -3), Vector2i(-4, -2), Vector2i(5, 5), Vector2i(-5, 4)]:
		var cand: Vector2i = base + off
		if game.world.is_walkable(cand) and game.world.pathfinder.get_path(base, cand).size() > 0:
			target = cand
			break
	assert(target.x >= 0, "ulasilabilir hedef bulunmali")
	c.move_to_cell(target)
	assert(c._waypoints.size() > 1, "yol onizlemesi icin waypoint'ler hesaplanmali")
	print("[OK] secim + yol onizleme verisi")

	# 3) depo cizimi veri kaynagi: cells dolu olmali (overlay bunu cizer)
	assert(game.stockpile.cells.size() >= 9, "depo bolgesi hucreleri atanmis olmali")
	print("[OK] depo bolgesi verisi hazir")

	# 4) IPTAL MODU: kesim emri ver -> iptal et -> isaret VE is kalkmali
	var tree: WorldObject = null
	for o in game.world_objects:
		if o.object_type == WorldObject.ObjectType.TREE:
			tree = o
			break
	assert(tree != null, "haritada agac olmali")
	game.designated_harvest_cells.append(tree.cell)
	game._create_harvest_job(tree)
	assert(game.job_manager.find_harvest_by_tree(tree.cell) != null, "kesim isi kurulu")
	game.input_mode = 3   # CANCEL
	assert(game._cancel_at(tree.cell), "iptal bir sey kaldirilmali")
	assert(not (game.designated_harvest_cells as Array).has(tree.cell), "isaret kalkmali")
	assert(game.job_manager.find_harvest_by_tree(tree.cell) == null, "is iptal edilmeli")
	print("[OK] iptal modu: emir + isaret birlikte kaldiriliyor")

	# 5) hayalet temizlik: agaci olmayan tasarlama isareti silinmeli
	var ghost: Vector2i = Vector2i(game._last_spawn_cell) + Vector2i(8, 8)
	if not game._has_tree_at(ghost):
		game.designated_harvest_cells.append(ghost)
		game._prune_stale_designations()
		assert(not (game.designated_harvest_cells as Array).has(ghost), "hayalet X temizlenmeli")
		print("[OK] hayalet isaret otomatik temizleniyor")

	print("=== TUM UX TESTLERI GECTI ===")
	quit()
