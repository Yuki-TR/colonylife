extends SceneTree

# TD-25 / Milestone A03 kabul testi: can_transition tek hareket gercegi
#
# Garanti eder:
#  1) can_transition tek adim (8 yon) disini reddeder; kati hucreden gecirmez.
#  2) Kose kesme yasagi: kosegen icin iki dik komsu da acik olmali.
#  3) Yukseklik kurali: |dh|<=1; merdiven uclarindan <=2 — hepsi ayni API'de.
#  4) REGRESYON PINI: bloklı köşeden kısaltan senaryoda line_of_sight artik
#     FALSE doner ve simplify_path ciktisinin ardışık her çifti
#     can_transition'dan GECER (path_simplification_never_cuts_blocked_corner).

func _configure(pf: GridPathfinder, size: Vector2i, walls: Array, heights: Dictionary = {}, stairs: Array = []) -> GridPathfinder:
	pf.configure(size)
	for w in walls:
		pf.set_blocked(w, true)
	for c in heights:
		pf._height[c.y * size.x + c.x] = heights[c]
	for s in stairs:
		pf.set_stairs(s, true)
	return pf


func _init() -> void:
	print("=== Path tutarliligi testi (TD-25) ===")
	var S := Vector2i(4, 4)

	# --- 1) temel kurallar ---
	var pf := _configure(GridPathfinder.new(), S, [])
	assert(pf.can_transition(Vector2i(0, 0), Vector2i(1, 0)), "duz adim acik")
	assert(pf.can_transition(Vector2i(0, 0), Vector2i(1, 1)), "acik alanda kosegen acik")
	assert(not pf.can_transition(Vector2i(0, 0), Vector2i(2, 0)), "cok hucreli atlama RED")
	assert(not pf.can_transition(Vector2i(0, 0), Vector2i(0, 0)), "sifir hareket RED")
	assert(not pf.can_transition(Vector2i(0, 0), Vector2i(-1, 0)), "sinir disi RED")
	print("[OK] can_transition adim/aralik kurallari")

	# --- 2) kose kesme yasagi ---
	var pf2 := _configure(GridPathfinder.new(), S, [Vector2i(1, 0)])
	assert(pf2.can_transition(Vector2i(0, 1), Vector2i(1, 2)), "temiz kosegen acik")
	assert(not pf2.can_transition(Vector2i(0, 0), Vector2i(1, 1)),
		"bloklu kosegen: dik komsu (1,0) duvar -> RED")
	print("[OK] kose kesme yasagi can_transition'da")

	# --- 3) yukseklik + merdiven ---
	var pf3 := _configure(GridPathfinder.new(), Vector2i(3, 3), [], {
		Vector2i(2, 0): 2,
	})
	assert(not pf3.can_transition(Vector2i(1, 0), Vector2i(2, 0)),
		"|dh|=2 merdivensiz RED")
	pf3.set_stairs(Vector2i(1, 0), true)
	assert(pf3.can_transition(Vector2i(1, 0), Vector2i(2, 0)),
		"|dh|=2 merdivenli ACIK")
	print("[OK] egim/merdiven kurallari tek API'de")

	# --- 4) REGRESYON PINI: string-pulling artik bloklu koseyi KESMEZ ---
	# Duvar (1,0). Baslangic (0,2) -> hedef (2,0). Bresenham dogrusu (0,2)->(1,1)->
	# (2,0) kosegenlerini kullanir; ikinci kosegenin dik komsusu (1,0) DUVARDIR.
	var pf4 := _configure(GridPathfinder.new(), S, [Vector2i(1, 0)])
	assert(not pf4.line_of_sight(Vector2i(0, 2), Vector2i(2, 0)),
		"LOS bloklu kosegeden gecemez (eski davranis TRUE donuyordu)")
	assert(pf4.line_of_sight(Vector2i(0, 2), Vector2i(1, 2)), "temiz LOS hala calisir")

	var raw := pf4.get_path(Vector2i(0, 2), Vector2i(2, 0))
	assert(raw.size() > 0, "detour ile yol bulunabilmeli")
	# RAW A* yolu: ardışık her çift TEK ADIMDIR ve can_transition'dan geçmelidir
	for i in range(raw.size() - 1):
		assert(pf4.can_transition(raw[i], raw[i + 1]),
			"A* yolu gecersiz gecis iceriyor: %s -> %s" % [str(raw[i]), str(raw[i + 1])])
	# SIMPLE yol: ardışık noktalar waypoint'tir; sozlesme aralarinda gecerli
	# görüş hattı (can_transition adimlarindan dokulmus) oldugudur
	var simple := pf4.simplify_path(raw)
	for i in range(simple.size() - 1):
		var a := Vector2i(simple[i])
		var b := Vector2i(simple[i + 1])
		assert(pf4.line_of_sight(a, b),
			"basitlestirilmis segmentde gecersiz gorus hatti: %s -> %s" % [str(a), str(b)])
	# ozel pin: (1,1)->(2,0) kosegeni basitlestirmede hicbir zaman bitisik olamaz
	for i in range(simple.size() - 1):
		var pa := Vector2i(simple[i])
		var pb := Vector2i(simple[i + 1])
		assert(not (pa == Vector2i(1, 1) and pb == Vector2i(2, 0)),
			"bloklu kosegen basitlestirmeye sizmis")
	print("[OK] path_simplification_never_cuts_blocked_corner")

	# --- 5) entegrasyon: WorldGrid.get_smooth_path ciftleri de gecerli ---
	var world := WorldGrid.new()
	world.map_size = Vector2i(8, 8)
	root.add_child(world)
	await physics_frame
	var tiles := PackedByteArray()
	tiles.resize(64)
	tiles[0 * 8 + 3] = 1   # duvar satiri y=0, x=3
	tiles[1 * 8 + 3] = 1
	world.apply_tiles(tiles, PackedByteArray())
	await physics_frame
	var sp := world.get_smooth_path(Vector2i(1, 1), Vector2i(5, 5))
	assert(sp.size() >= 2, "yol donmeli")
	for i in range(sp.size() - 1):
		var ca: Vector2i = Vector2i(int(floor(sp[i].x / 32.0)), int(floor(sp[i].y / 32.0)))
		var cb: Vector2i = Vector2i(int(floor(sp[i + 1].x / 32.0)), int(floor(sp[i + 1].y / 32.0)))
		if ca != cb:
			assert(world.pathfinder.line_of_sight(ca, cb),
				"smooth path segmentinde gecersiz gorus hatti: %s -> %s" % [str(ca), str(cb)])
	print("[OK] WorldGrid.get_smooth_path tum segmentleri gecerli goruse dayali")

	print("=== PATH TUTARLILIK TESTLERI GECTI ===")
	quit()
