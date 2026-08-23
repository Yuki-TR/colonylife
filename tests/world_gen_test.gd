extends SceneTree

# Faz 1 kabul testleri: seed'li dunya uretimi.
# Kabul kriterleri (ROADMAP): ayni seed -> birebir ayni harita,
# rastgele/tum seedler -> oynanabilir baslangic.

const GEN := preload("res://scripts/world/world_generator.gd")
const MAP := Vector2i(50, 50)


func _init() -> void:
	print("=== Dunya uretimi testleri ===")

	# 1) DETERMINIZM: ayni seed -> birebir ayni sonuc
	var gen_a = GEN.new()
	var gen_b = GEN.new()
	var ra: Dictionary = gen_a.generate(MAP, 12345)
	var rb: Dictionary = gen_b.generate(MAP, 12345)
	assert(ra["ok"], "12345 seed'i ok donmeli")
	assert(rb["ok"], "ayni seed ikinci kosuda da ok")
	assert(ra["tiles"] == rb["tiles"], "tile dizisi birebir ayni olmali")
	assert(ra["elev"] == rb["elev"], "yukseklik dizisi birebir ayni olmali")
	assert(ra["trees"] == rb["trees"], "agac listesi ayni olmali")
	assert(ra["rocks"] == rb["rocks"], "tas listesi ayni olmali")
	assert(ra["spawn"] == rb["spawn"], "spawn ayni olmali")
	print("[OK] determinizm (seed=12345)")

	# 2) farkli seed -> farkli harita (istatistiksel olarak kesin)
	var rc: Dictionary = gen_a.generate(MAP, 99999)
	assert(rc["tiles"] != ra["tiles"], "farkli seed farkli tile uretmeli")
	print("[OK] farkli seed -> farkli harita")

	# 3) tile degerleri gecerli enum araliginda
	for v in ra["tiles"]:
		assert(v >= 0 and v <= 5, "gecersiz tile degeri: %d" % v)
	print("[OK] tile degerleri gecerli")

	_validate_playable(ra)

	# 4) gercek WorldGrid entegrasyonu: apply_tiles + yurunebilirlik kurallari
	var world := WorldGrid.new()
	world.map_size = MAP
	root.add_child(world)
	await physics_frame
	world.apply_tiles(ra["tiles"], ra["elev"])

	# uretici kenar halkaya dokunmaz -> (0,0) her zaman cimen ve yurunebilir kalir
	assert(world.is_walkable(Vector2i(0, 0)), "kenar hucre yurunebilir kalmali")
	var spawn: Vector2i = ra["spawn"]
	assert(world.is_walkable(spawn), "spawn yurunebilir olmali")
	assert(world.get_cell_type(spawn) != WorldGrid.TileType.WATER, "spawn suda degil")

	# her agac/tas icin: hucre suda degil + en az bir yurunebilir komsu
	for cell_v in ra["trees"]:
		var cell: Vector2i = cell_v
		assert(world.get_cell_type(cell) != WorldGrid.TileType.WATER, "agac suda olmaz: %s" % cell)
		assert(_walkable_neighbor_exists(world, cell), "agaca ulasilabilir komsu yok: %s" % cell)
	for cell_v in ra["rocks"]:
		var cell: Vector2i = cell_v
		assert(world.get_cell_type(cell) != WorldGrid.TileType.WATER, "tas suda olmaz: %s" % cell)
		assert(_walkable_neighbor_exists(world, cell), "tasa ulasilabilir komsu yok: %s" % cell)
	print("[OK] WorldGrid apply_tiles + nesne yerlesim kurallari")

	# 5) coklu seed sagligi: 20 seed'in hepsi oynanabilir donsun
	var gen_c = GEN.new()
	var ok_count := 0
	for s in range(1000, 1020):
		var r: Dictionary = gen_c.generate(MAP, s)
		if r["ok"]:
			ok_count += 1
			_validate_playable(r)
	assert(ok_count == 20, "20/20 seed oynanabilir olmali, oldu: %d" % ok_count)
	print("[OK] 20 farkli seed'in hepsi oynanabilir")

	print("=== TUM DUNYA URETIMI TESTLERI GECTI ===")
	quit()


func _validate_playable(r: Dictionary) -> void:
	var spawn: Vector2i = r["spawn"]
	assert(spawn.x >= 0, "spawn bulundu")
	assert(r["unclimbable_peak"] == true, "en az bir cikilaz zirve garantili")
	var water := 0
	var high_water := false
	for i in range((r["tiles"] as PackedByteArray).size()):
		if int(r["tiles"][i]) == WorldGrid.TileType.WATER:
			water += 1
			if int(r["elev"][i]) >= 3:
				high_water = true   # yuksekten inen nehir kaniti
	assert(water > 0, "haritada en az bir su olmali (cesitlilik)")
	assert(high_water, "yuksek rakimda su olmali (nehir kaynagi)")
	assert((r["trees"] as Array).size() >= 5, "en az 5 erisilebilir agac")
	assert((r["rocks"] as Array).size() >= 3, "en az 3 erisilebilir tas")
	assert((r["bushes"] as Array).size() >= 4, "en az 4 erisilebilir calı (yemek zinciri)")


func _walkable_neighbor_exists(world: WorldGrid, cell: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if world.is_walkable(cell + Vector2i(d.x, d.y)):
			return true
	return false
