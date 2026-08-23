extends SceneTree

# Faz 2B kabul testleri: yukseklik/egim/merdiven/baraj kurallari.
#
# Tepe semasi (14x14, merkez 7,7):
#   d<=1 -> h=3 (zirve platosu)   d==2 -> h=1 (dik halka |dh|=2)   diger -> 0

func _init() -> void:
	print("=== Yukseklik sistemleri testi ===")
	var world := WorldGrid.new()
	world.map_size = Vector2i(14, 14)
	root.add_child(world)
	await physics_frame

	var tiles := PackedByteArray()
	var elev := PackedByteArray()
	tiles.resize(14 * 14)
	elev.resize(14 * 14)
	for y in range(14):
		for x in range(14):
			var d := maxi(absi(x - 7), absi(y - 7))
			var hv := 0
			if d <= 1:
				hv = 3
			elif d == 2:
				hv = 1
			elev[y * 14 + x] = hv
	world.apply_tiles(tiles, elev)
	await physics_frame

	# 1) dik halka (|dh|=2): zirveye dogrudan yol YOK
	assert(world.pathfinder.get_path(Vector2i(4, 7), Vector2i(7, 7)).size() == 0,
		"cikmaz tepenin dibinden zirveye yol olmamali")
	print("[OK] cikilaz tepe: dik kenar gecis engelli")

	# 2) egim |dh|=1 gecilebilir: h1 halka ile dis cevre arasinda yol var
	assert(world.pathfinder.get_path(Vector2i(9, 9), Vector2i(12, 12)).size() > 0,
		"dusuk egim yurunebilir olmali")
	print("[OK] egim (|dh|<=1) gecisi")

	# 1b) merdivensizken baska giris noktalarindan da zirve KAPALI
	assert(world.pathfinder.get_path(Vector2i(4, 4), Vector2i(7, 7)).size() == 0,
		"kuzeybatisndan da cikilamaz (merdiven yok)")
	assert(world.pathfinder.get_path(Vector2i(10, 10), Vector2i(7, 7)).size() == 0,
		"guneydogusundan da cikilamaz (merdiven yok)")
	print("[OK] merdivensiz tum yaklasimlar kapali")

	# 3) merdiven ucurum gecisi acar
	world.set_cell_type(Vector2i(5, 7), WorldGrid.TileType.STAIRS)
	var p := world.pathfinder.get_path(Vector2i(4, 7), Vector2i(7, 7))
	assert(p.size() > 0, "merdivenle zirveye cikilmali")
	assert(world.pathfinder.is_stairs(Vector2i(5, 7)), "merdiven bayragi pathfinder'a islenmeli")
	# dis hat bagli oldugu icin uzak kosedan gelinince de AYNI merdivenden gecilir
	var p2 := world.pathfinder.get_path(Vector2i(4, 4), Vector2i(7, 7))
	assert(p2.size() > 0 and Vector2i(5, 7) in p2,
		"uzak yaklasim bile yerlesen merdiveni kullanmali")
	print("[OK] merdiven muafiyeti (yalniz yerlestigi kenardan)")

	# 4) kose kesme yasaği yükseklikte de korunur
	world.set_cell_type(Vector2i(10, 9), 1)   # duvar
	world.set_cell_type(Vector2i(9, 10), 1)   # duvar
	var q := world.pathfinder.get_path(Vector2i(9, 9), Vector2i(10, 10))
	assert(q.size() > 0, "detour ile ulasilabilmeli")
	assert(not (q[0] == Vector2i(9, 9) and q[1] == Vector2i(10, 10)),
		"kosegen kesme yapmamali (iki dik komsu kapali)")
	print("[OK] kose kesme korumasi")

	# 5) BARAJ: su zaten engel; dam da engel ve su uzerine kurulabilir
	world.set_cell_type(Vector2i(3, 11), WorldGrid.TileType.WATER)
	assert(not world.is_walkable(Vector2i(3, 11)), "su engel")
	world.set_cell_type(Vector2i(3, 11), WorldGrid.TileType.DAM)
	assert(not world.is_walkable(Vector2i(3, 11)), "baraj da engel")
	assert(world.tile_blocks(WorldGrid.TileType.DAM), "tile_blocks(DAM)=true")
	print("[OK] baraj tile kurallari")

	# 6) has_cliff_edge_at: merdiven adayi tespiti
	assert(world.has_cliff_edge_at(Vector2i(6, 7)), "halkada dik kenar raporlanmali")
	assert(not world.has_cliff_edge_at(Vector2i(1, 1)), "duz alanda dik kenar yok")
	print("[OK] dik kenar tespiti (merdiven yerlesim on kosulu)")

	print("=== TUM YUKSEKLIK TESTLERI GECTI ===")
	quit()
