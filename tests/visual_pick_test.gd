extends SceneTree

# TD-24 / Milestone A02 kabul testi: pick_visual_cell (elevation ters projeksiyonu)
#
# Garanti eder:
#  1) Duz arazide world_to_cell ile ayni sonuc.
#  2) Yuksek teras (elev 4) gorunur merkezine tiklama DOGRU hucreye duser
#     (eski duz bolme bir ust satira duserdi).
#  3) Ucurum kenarinda ust/alt ayrimi: yuz bosluguna tiklama UST terasi,
#     alt bandin icine tiklama ALT hucreyi verir.
#  4) Tum seviyelerde round-trip: hucrenin gorunur merkezi -> ayni hucre.
#  5) Entegrasyon: DESIGNATE_BUILD emri gorunen kareye duser.

func _init() -> void:
	print("=== Gorunum-farkinda hucre secimi testi (TD-24) ===")
	var world := WorldGrid.new()
	world.map_size = Vector2i(14, 14)
	root.add_child(world)
	await physics_frame

	# Harita semasi (uretici ile ayni sinirlar: komsu |dh| <= 2):
	#  - tepe (7,7): d<=1 -> 3, d==2 -> 1 (elevation_test kalibi)
	#  - merdiven sutonu x=3: satir 8..11 -> 1,2,3,4 (guneye dogru yukselir)
	#  - dik ucurum sutonu x=10: (10,8)=2, (10,9)=0 (uretici halka kurali |dh|=2)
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
	for i in range(4):
		elev[(8 + i) * 14 + 3] = i + 1
	elev[8 * 14 + 10] = 2
	elev[9 * 14 + 10] = 0
	world.apply_tiles(tiles, elev)
	await physics_frame

	var s := float(WorldGrid.TILE_PX)

	# --- 1) duz zemin: eski davranis korunur ---
	var flat := Vector2i(2, 11)
	assert(world.get_elev(flat) == 0, "test duzlemi gercekten duz olmali")
	var flat_pt := Vector2(flat.x * s + 16.0, flat.y * s + 16.0)
	assert(world.pick_visual_cell(flat_pt) == flat, "duz zeminde dogru hucre")
	assert(world.pick_visual_cell(flat_pt) == world.world_to_cell(flat_pt),
		"duz zeminde world_to_cell ile ayni")
	print("[OK] duz zemin: duz bolme ile ayni sonuc")

	# --- 2) yuksek teras: gorunen ust serit dogru hucreye duser ---
	var peak := Vector2i(3, 11)
	assert(world.get_elev(peak) == 4, "merdiven tepesi elev 4 olmali")
	var lift := 4.0 * WorldGrid.ELEV_STEP   # 48px
	var peak_probe := Vector2(peak.x * s + 16.0, peak.y * s + 4.0 - lift)
	assert(world.world_to_cell(peak_probe) != peak,
		"ESKI davranis bu tiklamayi yanlis hucreye aliyor (test anlami)")
	assert(world.pick_visual_cell(peak_probe) == peak,
		"elev-4 hucrenin gorunen seridine tiklama kendine dönmeli")
	print("[OK] elev-4 teras: gorunen serit -> dogru hucre (naive sapar)")

	# --- 3) ucurum ust/alt ayrimi (kolon x=10: satir8=3, satir9=0) ---
	var up := Vector2i(10, 8)
	var down := Vector2i(10, 9)
	var top_up := 8.0 * s - 3.0 * WorldGrid.ELEV_STEP          # bant ust siniri
	var bottom_up := top_up + s
	var top_down := 9.0 * s                                     # alt hucre banti (lift 0)
	# ust banda tiklama -> ust hucre (naive burada 6-7'ye duserdi)
	var p_upper_band := Vector2(10 * s + 16.0, top_up + 16.0)
	assert(world.pick_visual_cell(p_upper_band) == up, "ust teras bandi -> ust hucre")
	# yuz boslugu [bottom_up, top_down): ust terasin guney yuzune tiklama
	assert(bottom_up < top_down, "dh=3 ucurumda gorunmez bosluk vardir")
	var p_face := Vector2(10 * s + 16.0, (bottom_up + top_down) * 0.5)
	assert(world.pick_visual_cell(p_face) == up,
		"ucurum YUZUNA tiklama ust terasa dusebilir (%s)" % str(world.pick_visual_cell(p_face)))
	# alt banda tiklama -> alt hucre
	var p_lower_band := Vector2(10 * s + 16.0, top_down + 16.0)
	assert(world.pick_visual_cell(p_lower_band) == down, "alt bant -> alt hucre")
	print("[OK] ucurum: yuz -> ust teras, bant -> alt hucre (ust/alt ayrımı)")

	# --- 4) round-trip: tum hucreler, tum yukseklikler ---
	# Not: dik kuzey yamacta guneydeki yuksek siranin bandi alt siranin bandinin
	# ALT kismini ekranda orter (cizim sirasi oyle) -> merkez noktası baska
	# hucreye dusebilir. Bu yuzden her hucrenin GUVENLI gorunen seridi olan
	# ust kenardan (top+4px; sonradan cizim en fazla 2px yuz + 8px bindirmeli)
	# orneklenir.
	for y in range(14):
		for x in range(14):
			var c := Vector2i(x, y)
			var vis_probe := Vector2(
				float(c.x) * s + 16.0,
				float(c.y) * s + 4.0 - world.elev_lift_px(c)
			)
			assert(world.pick_visual_cell(vis_probe) == c,
				"round-trip basarisiz: %s -> %s" % [str(c), str(world.pick_visual_cell(vis_probe))])
	print("[OK] round-trip: 196 hucrenin gorunen ust seridi kendisine donuyor")

	# --- 5) entegrasyon: insa emri gorunen kareye duser ---
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var gworld: WorldGrid = game.world
	# naive ile pick'in ayrildigi bir yukselti bul (gorunen ust serit noktasi)
	var target := Vector2i(-1, -1)
	for y in range(gworld.map_size.y):
		for x in range(gworld.map_size.x):
			var c2 := Vector2i(x, y)
			if gworld.get_elev(c2) >= 1:
				var vp := Vector2(float(c2.x) * s + 16.0, float(c2.y) * s + 4.0 - gworld.elev_lift_px(c2))
				if gworld.world_to_cell(vp) != c2:
					target = c2
					break
		if target.x >= 0:
			break
	assert(target.x >= 0, "haritada en az 1 yukseklik-kaymali hucre bulunmali")

	game._set_input_mode(2)   # DESIGNATE_BUILD
	game.selected_building_id = &"floor"
	var tvp := Vector2(float(target.x) * s + 16.0, float(target.y) * s + 4.0 - gworld.elev_lift_px(target))
	assert(gworld.pick_visual_cell(tvp) == target, "pick probe hedefe donmeli")
	game._handle_click(tvp)
	assert(game.build_designation_cells.has(target),
		"insa emri GORUNEN hucreye dusmeli: %s" % str(target))
	print("[OK] entegrasyon: build designation gorunen kareye dustu (%s)" % str(target))

	print("=== VISUAL PICK TESTLERI GECTI ===")
	quit()
