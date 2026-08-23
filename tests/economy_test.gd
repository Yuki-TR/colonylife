extends SceneTree

# Faz 3 ekonomi kabul testleri:
# 1) Depo kapasite modeli (hucre dolulugu, en yakin bos kare, kismi dagitim)
# 2) Insa maliyeti kapisi: malzeme yoksa is atanmaz, depo dolunca rezerve edilir
# 3) Iptal iadesi
# 4) Atolye uretimi: odun -> tahta
# 5) Item renkleri ResourceDB'den

func _init() -> void:
	print("=== Ekonomi testleri ===")

	# --- 1) StockpileZone birim ---
	var sp := StockpileZone.new()
	sp.add_cell(Vector2i(0, 0))
	sp.add_cell(Vector2i(3, 0))
	assert(sp.has_space(), "bos depoda yer var")
	sp.cell_loads[Vector2i(0, 0)] = 8
	var near := sp.get_nearest_free_cell(Vector2i(1, 0))
	assert(near == Vector2i(0, 0), "en yakin bos kare secilmeli (0,0)")
	var accepted := sp.deposit(&"wood", 5)
	assert(accepted == 5, "5 odun kismi dagitilarak kabul")
	assert(int(sp.cell_loads[Vector2i(0, 0)]) == 10, "ilk hucre doldu")
	assert(int(sp.cell_loads[Vector2i(3, 0)]) == 3, "kalan sonrakine gitti")
	var got := sp.withdraw(&"wood", 4)
	assert(got == 4, "4 cekildi")
	assert(int(sp.cell_loads[Vector2i(0, 0)]) == 6, "cekim en yuklu hucreden yapilmali")
	print("[OK] depo kapasite/dagitim/cekis modeli")

	# --- Sahne kurulumu ---
	var scene_packed: PackedScene = load("res://scenes/game.tscn")
	var game: Node = scene_packed.instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var jm = game.job_manager
	var stockpile = game.stockpile

	# --- 2) insa maliyeti kapisi ---
	game.selected_building_id = &"wall"
	# spawn yakininda bilinen yurunebilir hucre kullan
	var target: Vector2i = Vector2i(game._last_spawn_cell) + Vector2i(-2, 0)
	if not game.world.is_walkable(target):
		target = game._last_spawn_cell
	var before_jobs: int = jm.get_job_count()
	game._create_build_job(target)
	assert(jm.get_job_count() == before_jobs + 1, "blueprint is olusturulmali")
	var bjob: Job = null
	for j in jm.get_pending_jobs():
		if j.type == Job.Type.BUILD:
			bjob = j
	assert(bjob != null, "build is kuyrukta")
	assert(bjob.needs_materials, "depo bosken is MALZEME BEKLEMELI")
	await physics_frame
	await physics_frame
	assert(bjob.assigned_colonist == null, "malzemesiz is koloniste ATANMAMALI")
	print("[OK] maliyet kapisi: malzemesiz is bekler ve atanmaz")

	# depoyu doldur -> otomatik serbest kalir
	stockpile.deposit(&"wood", 2)
	var i := 0
	while bjob.needs_materials and i < 120:
		await physics_frame
		i += 1
	assert(not bjob.needs_materials, "odun gelince is serbest kalmali")
	assert(bjob.reserved, "maliyet rezerve edilmeli")
	assert(not stockpile.has_resource(&"wood"), "2 odun dustu (stok 0)")
	i = 0
	while bjob.assigned_colonist == null and i < 240 and bjob.status == Job.Status.PENDING:
		await physics_frame
		i += 1
	assert(bjob.assigned_colonist != null or bjob.status != Job.Status.PENDING,
		"serbest kalinca ise sahiplenildi")
	print("[OK] malzeme gelince is devreye girdi, stok dustu")

	# --- 3) iptal iadesi ---
	var rj := Job.new(Job.Type.PRODUCE, target)
	rj.cost = {&"wood": 2}
	stockpile.deposit(&"wood", 2)
	game._reserve_cost(rj)
	assert(not stockpile.has_resource(&"wood", 1), "rezervasyon stoktan dusmeli")
	game._on_job_cancelled(rj)
	assert(stockpile.has_resource(&"wood", 2), "iptal sonrasi 2 odun IADE")
	print("[OK] iptal iadesi")

	# --- 4) atolye uretimi odun -> tahta ---
	var wcell: Vector2i = game._last_spawn_cell + Vector2i(1, 1)
	if not game.world.is_walkable(wcell):
		wcell = game._last_spawn_cell
	game.workshop_cells.append(wcell)
	var wood_before := int(stockpile.inventory.get(&"wood", 0))
	stockpile.deposit(&"wood", 4)
	var waited := 0
	while int(stockpile.inventory.get(&"plank", 0)) < 1 and waited < 1500:
		await physics_frame
		waited += 1
	assert(int(stockpile.inventory.get(&"plank", 0)) >= 1, "uretim sonrasi tahta olmali")
	var wood_after := int(stockpile.inventory.get(&"wood", 0))
	assert(wood_after <= wood_before + 4 - 2, "en az 2 odun tuketildi")
	print("[OK] atolye uretimi: tahta uretildi, odun tuketildi")

	# --- 5) item rengi DB'den ---
	game._spawn_item(&"stone", 1, game._last_spawn_cell)
	var item: WorldItem = game.world_items[game.world_items.size() - 1]
	assert(item._color == ResourceDB.color_for(&"stone"), "tas rengi DB'den gelmeli")
	print("[OK] item renkleri ResourceDB bagli")

	print("=== TUM EKONOMI TESTLERI GECTI ===")
	quit()
