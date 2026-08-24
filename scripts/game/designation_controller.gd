class_name DesignationController
extends RefCounted

# Milestone B / B03: kesim/insa designation durumu + yasam dongusu bu controller'a
# tasindi (game.gd tek sahip degil; controller VERIYI VE kurallari tasir,
# game ince fasad sunar — test/overlay/SaveSystem sozlesmeleri korunur).
#
# Sahip olduklari:
#  - harvest_cells / build_cells / selected_building_id (designation VERISI)
#  - rect/tap designation uygulama, confirm (is uretimi), cancel/abort, prune
#  - insa isi kurallari: yerlesim (baraj=su, merdiven=dik kenar), maliyet kapisi,
#    malzeme rezervasyonu (bedava insa yok), malzeme gelince serbest birakma
#
# NOT: Komut ANLAMINI cizen _handle_click Game'de kalir; buraya o cagirir.
# Uzak komut/QC: _mark_unreachable cooldown cache'i game'de kalir (geneldir).

var _g: Node = null   # GameSession (orchestrator)

var harvest_cells: Array[Vector2i] = []
var build_cells: Array[Vector2i] = []
var selected_building_id: StringName = &"wall"


func _init(game: Node = null) -> void:
	_g = game


## Fare ve dokunmatik suruklemenin ortak rect secim mantigi.
## TD-24: secim ucları gorunum-farkinda donusturulur (yuksek terasta emir
## gorunen kareye duser); aradaki dikdortgen yine hucre uzayinda taranir.
func apply_rect_selection(start_world: Vector2, end_world: Vector2) -> void:
	var start_cell: Vector2i = _g.world.pick_visual_cell(start_world)
	var end_cell: Vector2i = _g.world.pick_visual_cell(end_world)

	var min_x := mini(start_cell.x, end_cell.x)
	var max_x := maxi(start_cell.x, end_cell.x)
	var min_y := mini(start_cell.y, end_cell.y)
	var max_y := maxi(start_cell.y, end_cell.y)

	match _g.input_mode:
		_g.InputMode.DESIGNATE_HARVEST:
			for x in range(min_x, max_x + 1):
				for y in range(min_y, max_y + 1):
					var cell := Vector2i(x, y)
					if _g._has_tree_at(cell) and cell not in harvest_cells:
						harvest_cells.append(cell)
			confirm_harvest_designations()
		_g.InputMode.DESIGNATE_BUILD:
			for x in range(min_x, max_x + 1):
				for y in range(min_y, max_y + 1):
					var cell := Vector2i(x, y)
					if cell not in build_cells:
						build_cells.append(cell)
			confirm_build_designations()
		_g.InputMode.CANCEL:
			for x2 in range(min_x, max_x + 1):
				for y2 in range(min_y, max_y + 1):
					cancel_at(Vector2i(x2, y2))

	_g.redraw_overlays()


# === DESIGNATION CONFIRM ===

func confirm_harvest_designations() -> void:
	for cell in harvest_cells:
		var obj: WorldObject = _g._get_tree_at(cell)
		if obj == null:
			continue
		# B10: yalniz PENDING degil, ASSIGNED/IN_PROGRESS isleri de kapla;
		# ayni agaca ikinci kesim isi acilamaz.
		if _g.job_manager.find_harvest_by_tree(cell) != null:
			continue
		create_harvest_job(obj)


func confirm_build_designations() -> void:
	for cell in build_cells:
		# B10: find_build_at PENDING + IN_PROGRESS ikisini tarar (çift insa işi yok)
		if _g.job_manager.find_build_at(cell) != null:
			continue
		create_build_job(cell)


## IPTAL MODU: hucredeki kesim/insa emrini kaldirir; isi de durdurur.
## TD-20: agac zaten kesilmis olsa bile hayalet isaret temizlenir.
func cancel_at(cell: Vector2i) -> bool:
	var did := false
	# kesim isareti: agac duruyor olsa da olmasa da kaldir (hayalet X kaynagi buydu)
	if cell in harvest_cells:
		harvest_cells.erase(cell)
		did = true
	var hj: Job = _g.job_manager.find_harvest_by_tree(cell)
	if hj != null:
		_abort_job(hj)
		did = true
	# insa emri
	if cell in build_cells:
		build_cells.erase(cell)
		did = true
	var bj: Job = _g.job_manager.find_build_at(cell)
	if bj != null:
		_abort_job(bj)
		did = true
	return did


## Isi kuyruktan cikarir; uzerinde calisan kolonisti de serbest birakir.
func _abort_job(job: Job) -> void:
	var worker := job.assigned_colonist
	_g.job_manager.cancel_job(job)   # rezerv iadesi sinyali burada isler
	if worker != null and worker.current_job == job:
		worker.cancel_current_job()


## TD-17: isi biten/kaybolan emirlerin hayalet isaretlerini temizler.
func prune_stale_designations() -> void:
	var i := harvest_cells.size() - 1
	while i >= 0:
		var cell := harvest_cells[i]
		if not _g._has_tree_at(cell) or _g.job_manager.find_harvest_by_tree(cell) == null:
			harvest_cells.remove_at(i)
		i -= 1
	var k := build_cells.size() - 1
	while k >= 0:
		var bcell := build_cells[k]
		if _g.job_manager.find_build_at(bcell) == null:
			build_cells.remove_at(k)
		k -= 1


# === JOB CREATION (designation'dan doğan işler) ===

func create_harvest_job(obj: WorldObject) -> void:
	var adjacent: Vector2i = _g._find_adjacent_walkable(obj.cell)
	if adjacent == Vector2i(-1, -1):
		return
	var harvest_job := Job.new(Job.Type.HARVEST, adjacent)
	harvest_job.work_duration = obj.harvest_work_duration
	harvest_job.output_resource_id = obj.output_resource_id
	harvest_job.output_amount = obj.output_amount
	harvest_job.harvest_target = obj
	_g.job_manager.add_job(harvest_job)


func create_build_job(cell: Vector2i) -> void:
	# yerlesim kurallari
	var probe := BuildBlueprint.new(selected_building_id)
	if not can_place_building(selected_building_id, cell):
		return
	var def: Dictionary = probe.get_def()
	if def.is_empty():
		return
	var build_job := Job.new(Job.Type.BUILD, cell)
	build_job.work_duration = probe.get_work_duration()
	build_job.building_id = selected_building_id
	build_job.cost = probe.get_cost().duplicate()
	build_job.needs_materials = not stockpile_covers(build_job.cost)
	if not build_job.needs_materials:
		# B1: stoku yeten is DE dogustan rezerve olur; aksi halde tamamlaninca
		# hicbir yerden odun dusmez (bedava insa) ve stoklu/stoksuz yollar
		# farkli davranirdi.
		reserve_cost(build_job)
	_g.job_manager.add_job(build_job)


## Verilen hucredeki insa isini dondurur (overlay 'malzeme bekliyor' gosterimi icin).
func build_job_at(cell: Vector2i) -> Job:
	for j in _g.job_manager.get_pending_jobs():
		if j.type == Job.Type.BUILD and j.target_cell == cell:
			return j
	var prog: Job = _g.job_manager.get_in_progress_job_of_type_at(cell, Job.Type.BUILD)
	return prog


## Yerlesim kurallari: baraj -> yalniz su; merdiven -> dik kenar komşusu şart;
## B9: diger yapilar NE suya NE de dunya nesnesinin (agac/tas/calı) ustune kurulur.
func can_place_building(building_id: StringName, cell: Vector2i) -> bool:
	if not _g.world.is_cell_inside(cell):
		return false
	match building_id:
		&"dam":
			return _g.world.get_cell_type(cell) == WorldGrid.TileType.WATER
		&"stairs":
			if _g.world.get_cell_type(cell) == WorldGrid.TileType.WATER:
				return false
			return _g.world.has_cliff_edge_at(cell)
		_:
			if _g.world.get_cell_type(cell) == WorldGrid.TileType.WATER:
				return false
			# agac/tas/cali ile bina ayni hucrede UST USTE yasayamaz
			return _g._get_tree_at(cell) == null


# === EKONOMI (maliyet kapısı + rezervasyon, Faz 3) ===

func stockpile_covers(cost: Dictionary) -> bool:
	for id: StringName in cost:
		if not _g.stockpile.has_resource(id, int(cost[id])):
			return false
	return true


## Maliyeti depodan duser ve rezerve isaretler.
func reserve_cost(job: Job) -> void:
	for id: StringName in job.cost:
		_g.stockpile.withdraw(id, int(job.cost[id]))
	job.reserved = true


## Malzeme bekleyen isleri depo yeterli olunca serbest birakir.
func unblock_material_jobs() -> void:
	for j in _g.job_manager.get_pending_jobs():
		if j.needs_materials and stockpile_covers(j.cost):
			reserve_cost(j)
			j.needs_materials = false
