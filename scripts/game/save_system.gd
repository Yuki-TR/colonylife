class_name SaveSystem
extends RefCounted

# Milestone B / B01: Kaydetme/yükleme game.gd'den buraya taşındı.
# Tek giriş: save_game()/load_game() (game ince fasad olarak aynı imzayı sunar).
# Felsefe: dunya seed ile DETERMINISTIK uretildigi icin harita kaydedilmez;
# yalnizca oyuncunun DEGISTIRDIKLERI + koloni durumu kaydedilir.
# Kesilen agaclar "removed_object_cells", yapilanlar "buildings".

const SAVE_VERSION := 2
const SAVE_DIR := "user://saves/"   # TD-22/A04: mobilde yazilabilir tek dizin

# GameSession referansi (orchestrator). SaveSystem onun kamusal durumunu okur;
# dunya/spawn gibi yardimcilari `_g.` uzerinden cagirir (tek yon: SaveSystem -> Game).
var _g: Node = null


func _init(game: Node = null) -> void:
	_g = game


func save_dir_abs() -> String:
	var d := ProjectSettings.globalize_path(SAVE_DIR)
	DirAccess.make_dir_recursive_absolute(d)
	return d


## B7: rezerv edilmis (depodan dusulmus, isi hala suruyor) malzeme toplami.
func _sum_reserved_costs() -> Dictionary:
	var out: Dictionary = {}
	for j in _g.job_manager.all_jobs():
		if j.reserved:
			for id: StringName in j.cost:
				out[id] = int(out.get(id, 0)) + int(j.cost[id])
	return out


func save_game(path: String) -> Dictionary:
	var data := {
		"save_version": SAVE_VERSION,
		"seed": _g.active_seed,
		"time_speed": _g.time_manager.get_speed(),
		# B7: dunya saati + periyot sayaçlari (yuklemede zaman atlamasin)
		"day_time": _g.day_time,
		"day_count": _g.day_count,
		"migration_timer": _g._migration_timer,
		"raid_timer": _g.RAID_PERIOD if _g.raid_active else _g._raid_timer,
		# B7: rezervli islerin malzemesi depodan dusulmus durumda; load'da
		# isler yeniden kurulup TEKRAR rezerve edecegi icin toplam kaydedilir.
		"reserved_materials": _sum_reserved_costs(),
		"colonists": [],
		"stockpile": _g.stockpile.to_dict(),
		"removed_object_cells": [],
		"buildings": [],
		"resources_on_ground": [],
		"designations": {
			"harvest": [],
			"build": [],
		},
	}
	for c in _g.colonists:
		var carr := {}
		if c.has_carried_item():
			carr = {"id": str(c.carried_item["id"]), "amount": int(c.carried_item["amount"])}
		var trait_arr := []
		for t in c.traits:
			trait_arr.append(str(t))
		# v2: kalici kimlik + saglik + karakterlik alanlar (TD-26)
		data["colonists"].append({
			"id": c.colonist_id,
			"name": c.display_name,
			"cell": [
				_g.world.world_to_cell(c.global_position).x,
				_g.world.world_to_cell(c.global_position).y,
			],
			"body_color": c.body_color.to_html(false),
			"needs": c.needs.to_dict(),
			"carried": carr,
			"hp": c.hp,
			"brave": c.brave,
			"traits": trait_arr,
			"skills": c.skills.duplicate(true),
		})
	for cell in _g.removed_object_cells:
		data["removed_object_cells"].append([cell.x, cell.y])
	for b in _g.built_buildings:
		var bc: Vector2i = b["cell"]
		data["buildings"].append({"id": str(b["id"]), "cell": [bc.x, bc.y]})
	for it in _g.world_items:
		var ic: Vector2i = _g.world.world_to_cell(it.global_position)
		data["resources_on_ground"].append({
			"id": str(it.resource_id), "amount": it.amount, "cell": [ic.x, ic.y],
		})
	data["designations"]["harvest"] = _cells_to_arrays(_g.designated_harvest_cells)
	data["designations"]["build"] = _cells_to_arrays(_g.build_designation_cells)

	var abs_path := save_dir_abs() + path if not path.is_absolute_path() else path
	var file := FileAccess.open(abs_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
		_g._remote_log("SAVE ok: %s" % abs_path)
	return data


func load_game(path: String) -> bool:
	var abs_path := save_dir_abs() + path if not path.is_absolute_path() else path
	var file := FileAccess.open(abs_path, FileAccess.READ)
	if not file:
		_g._remote_log("LOAD HATA: dosya yok " + abs_path)
		return false
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	file.close()
	if err != OK:
		_g._remote_log("LOAD HATA: json parse")
		return false
	var data: Dictionary = json.data
	var ver := int(data.get("save_version", 0))
	if ver > SAVE_VERSION:
		_g._remote_log("LOAD HATA: dosya surumu yeni (%d)" % ver)
		return false
	# Eski surumler once guncel semaya tasinir (eksik alanlara default).
	if ver < SAVE_VERSION:
		match ver:
			1:
				migrate_save_v1_to_v2(data)
			_:
				pass   # bilinmeyen eski surum: alan .get defaultlariyla devam

	_clear_dynamic_entities()

	# kimlik sayaci kayittaki en buyuk id'nin ustunden devam eder (TD-26)
	var max_id := 0

	# 1) dunyayi ayni seed ile yeniden uret (tepe/nehir/agac yerlesimi birebir)
	_g._generate_world(int(data.get("seed", -1)))

	# 2) kesilen dogal nesneleri kaldir
	for arr in data.get("removed_object_cells", []):
		var rc := Vector2i(int(arr[0]), int(arr[1]))
		var obj: WorldObject = _g._get_tree_at(rc)
		if obj == null:
			for o in _g.world_objects:
				if (o as WorldObject).cell == rc:
					obj = o
					break
		if obj != null:
			_g._remove_object(obj)   # B8: hucre zaten burada listeye eklenir; cift append yok

	# 3) yapilan binalar
	for b in data.get("buildings", []):
		var bid := StringName(str(b["id"]))
		var bc := Vector2i(int(b["cell"][0]), int(b["cell"][1]))
		_g._apply_building(bid, bc)
		_g.built_buildings.append({"id": bid, "cell": bc})

	# 4) depo (hucreler + doluluk + envanter)
	if data.has("stockpile"):
		_g.stockpile = StockpileZone.new()
		_g.stockpile.from_dict(data["stockpile"])
		_g.redraw_overlays()

	# 4.5) B7: rezerv iadesi. Adim 7'de isaretler yeniden is kuracak ve kurulan
	# her is yeniden rezerve edecek; kayitta dusulmus malzemeyi simdi geri koyarak
	# cift odeme/buhasma engellenir.
	for rid: String in data.get("reserved_materials", {}):
		var ramt := int(data["reserved_materials"][rid])
		if ramt > 0:
			_g.stockpile.deposit(StringName(rid), ramt)

	# 5) yerdeki esyalar
	for r in data.get("resources_on_ground", []):
		_g._spawn_item(
			StringName(str(r["id"])), int(r["amount"]),
			Vector2i(int(r["cell"][0]), int(r["cell"][1]))
		)

	# 6) kolonistler
	for cd in data.get("colonists", []):
		var cc: Array = cd["cell"]
		var col: Colonist = _g._spawn_colonist(
			str(cd.get("name", "Settler")),
			Color.from_string(str(cd.get("body_color", "f2d8cc")), Color.WHITE),
			Vector2i(int(cc[0]), int(cc[1]))
		)
		# TD-26: kimlik + saglik + karakterlik alanlar kayittan geri yüklenir;
		# brave ARTIK YENIDEN ZARLANMAZ.
		var saved_id := int(cd.get("id", 0))
		col.colonist_id = saved_id
		max_id = maxi(max_id, saved_id)
		col.hp = clampf(float(cd.get("hp", Colonist.HP_MAX)), 0.0, Colonist.HP_MAX)
		col.brave = bool(cd.get("brave", false))
		for t in cd.get("traits", []):
			col.traits.append(StringName(str(t)))
		var sk: Dictionary = cd.get("skills", {})
		for k in sk:
			col.skills[StringName(str(k))] = sk[k]
		# sonraki _physics_process ilk karede simulation_delta yazar (TD-27)
		if cd.has("needs"):
			col.needs.from_dict(cd["needs"])
		var carr: Dictionary = cd.get("carried", {})
		if not carr.is_empty():
			# B7/B4: tasima isi kaydedilmedigi icin zincir kopuk kalirdi; esya
			# kolonistin ayaklarina birakilir, normal HAUL zinciri devralir.
			_g._spawn_item(
				StringName(str(carr["id"])), int(carr["amount"]),
				Vector2i(int(cc[0]), int(cc[1]))
			)
	_g._next_colonist_id = max_id + 1

	# 7) tasarilar + islerin canlanmasi
	_g.designated_harvest_cells.assign(_arrays_to_cells(data.get("designations", {}).get("harvest", [])))
	_g.build_designation_cells.assign(_arrays_to_cells(data.get("designations", {}).get("build", [])))
	_g._confirm_harvest_designations()
	_g._confirm_build_designations()

	# 8) zaman + B7: dunya saati ve periyot sayaçlari geri yüklenir
	_g.day_time = float(data.get("day_time", 0.35))
	_g.day_count = int(data.get("day_count", 1))
	_g._migration_timer = float(data.get("migration_timer", _g.MIGRATION_PERIOD))
	_g._raid_timer = float(data.get("raid_timer", _g.RAID_FIRST))
	_g.time_manager.set_speed(data.get("time_speed", TimeManager.Speed.X1))
	_g._update_time_label()
	_g.camera.global_position = _g.world.cell_to_world(
		_g.world.world_to_cell(_g.colonists[0].global_position)
	) if _g.colonists.size() > 0 else Vector2.ZERO
	_g.redraw_overlays()
	_g._remote_log("LOAD ok: v%d seed=%d kolonist=%d" % [
		ver, _g.active_seed, _g.colonists.size()])
	return true


## v1 -> v2 gecisi (A04): kolonist kimlik/saglik/karakterlik alanlari yoksa
## default ile doldurulur.
##  - id: kayitta yoktu -> sirali yeni kimlik (1..N)
##  - hp: kayitta yoktu -> tam saglik (v0.1'de hasar save arasinda tasinmiyordu)
##  - brave: kayitta yoktu -> DETERMINISTIK false (eski yuklemede rastgele zar
##    atiliyordu; TD-26 bunu hata sayar)
##  - traits/skills: gelecek sistemlerin bos slotlari
static func migrate_save_v1_to_v2(data: Dictionary) -> void:
	var next_id := 1
	for cd in data.get("colonists", []):
		if not cd.has("id") or int(cd["id"]) <= 0:
			cd["id"] = next_id
		next_id = maxi(next_id, int(cd["id"]) + 1)
		if not cd.has("hp"):
			cd["hp"] = Colonist.HP_MAX
		if not cd.has("brave"):
			cd["brave"] = false
		if not cd.has("traits"):
			cd["traits"] = []
		if not cd.has("skills"):
			cd["skills"] = {}
	data["save_version"] = SAVE_VERSION


## Yukleme oncesi dinamik her seyi temizler (dunya haritasi haric).
func _clear_dynamic_entities() -> void:
	_g.job_manager.reset()
	_g.colonists.clear()
	for c in _g.colonists_root.get_children():
		c.queue_free()
	_g.world_objects.clear()
	for o in _g.objects_root.get_children():
		o.queue_free()
	_g.world_items.clear()
	for it in _g.items_root.get_children():
		it.queue_free()
	_g.designated_harvest_cells.clear()
	_g.build_designation_cells.clear()
	_g.removed_object_cells.clear()
	_g.built_buildings.clear()
	_g.workshop_cells.clear()
	_g._personal_intents.clear()
	_g._last_spawn_cell = Vector2i.ZERO
	_g.bar.clear_all()


static func _cells_to_arrays(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		out.append([c.x, c.y])
	return out


static func _arrays_to_cells(arr: Array) -> Array:
	var out: Array[Vector2i] = []
	for a in arr:
		out.append(Vector2i(int(a[0]), int(a[1])))
	return out
