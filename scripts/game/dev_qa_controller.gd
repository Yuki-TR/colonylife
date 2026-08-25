class_name DevQaController
extends RefCounted

# Milestone B / B07: gorsel QA + uzaktan kumanda hatlari game.gd'den buraya tasindi.
# - COLONY_SHOT=<yol>: 3 sn sonra ekran goruntusu kaydedip kapanir.
# - COLONY_REMOTE=1: shots/cmd.txt dinler; her satir bir komut
#   (mode/click/harvest/sel/buildat/shot/dump/log). Ajan boylece oyunu
#   kendi oynayip goruntulerle dogrular.
# game.gd geriye donuk fasad sunar (game._remote_log dahil — SaveSystem ve
# director'lar bu imzayi kullanmaya devam eder).

var shot_path: String = ""
var shot_timer: float = -1.0
var remote := false
var remote_timer: float = 0.0
var remote_dir: String = ""

# GameSession referansi (orchestrator).
# DIKKAT: `_g: Node` oldugundan `:=` tip cikarimi KULLANILMAZ (acik tip sart).
var _g: Node = null


func _init(game: Node = null) -> void:
	_g = game


## Bir kez: env ile acilan hatlari kurar.
func setup() -> void:
	shot_path = OS.get_environment("COLONY_SHOT")
	if shot_path != "":
		shot_timer = 3.0

	if OS.get_environment("COLONY_REMOTE") == "1":
		remote = true
		remote_dir = ProjectSettings.globalize_path("res://shots/")
		DirAccess.make_dir_recursive_absolute(remote_dir)
		write_log("remote acildi; seed=" + str(_g.active_seed))


## Her frame: zamanlanmis shot (ham delta; pause'tan bagimsiz) + remote yoklama.
func tick(delta: float) -> void:
	if shot_timer > 0.0:
		shot_timer -= delta
		if shot_timer <= 0.0:
			shot_timer = -1.0   # tek atis
			take_shot()
	if remote:
		remote_timer -= delta
		if remote_timer <= 0.0:
			remote_timer = 0.25
			poll()


## Frame cizimi bitince kopya alir; aksi halde GL siyah dondurebiliyor.
func take_shot() -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _g.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(shot_path)
		print("[SHOT] kaydedildi: ", shot_path)
	_g.get_tree().quit()


func write_log(msg: String) -> void:
	var f := FileAccess.open(remote_dir + "log.txt", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(remote_dir + "log.txt", FileAccess.WRITE)
	else:
		f.seek_end()
	f.store_line("[t+%6.1f] %s" % [Time.get_ticks_msec() / 1000.0, msg])
	f.close()


func poll() -> void:
	var f := remote_dir + "cmd.txt"
	if not FileAccess.file_exists(f):
		return
	var txt: String = FileAccess.get_file_as_string(f)
	DirAccess.remove_absolute(f)
	for line in txt.split("\n", false):
		await exec(line.strip_edges())   # sirali yurutme (TD-22)


func exec(line: String) -> void:
	await _exec_inner(line)


## async: pressui icin layout oturmasini bekleyebilir.
func _exec_inner(line: String) -> void:
	var p := line.split(" ")
	match p[0]:
		"mode":
			_g._set_input_mode(int(p[1]))
			write_log("mode=" + p[1])
		"sel":
			_g.selected_building_id = StringName(p[1])
			_g._refresh_ui_state()
			write_log("secili bina=" + p[1])
		"harvest":
			var cell := Vector2i(int(p[1]), int(p[2]))
			if _g._has_tree_at(cell):
				_g.designated_harvest_cells.append(cell)
				_g._confirm_harvest_designations()
				_g.redraw_overlays()
				write_log("harvest emri: " + str(cell))
			else:
				write_log("harvest HATA: agac yok " + str(cell))
		"buildat":
			var before_cnt: int = _g.job_manager.get_job_count()
			_g._create_build_job(Vector2i(int(p[1]), int(p[2])))
			write_log("insa tasari %s,%s secili=%s olusan=%s" % [
				p[1], p[2], _g.selected_building_id,
				str(_g.job_manager.get_job_count() > before_cnt)])
		"cancelat":
			_g._set_input_mode(3)
			_g._cancel_at(Vector2i(int(p[1]), int(p[2])))
			_g._set_input_mode(0)
			write_log("iptal: %s %s" % [p[1], p[2]])
		"harvestnear":
			var want := int(p[1])
			var cpos: Vector2 = (_g.colonists[0] as Colonist).global_position
			var candidates: Array = []
			for o: WorldObject in _g.world_objects:
				if o.object_type == WorldObject.ObjectType.TREE:
					candidates.append(o)
			candidates.sort_custom(func(a: WorldObject, b: WorldObject) -> bool:
				return a.global_position.distance_squared_to(cpos) \
					< b.global_position.distance_squared_to(cpos))
			var made := 0
			for o: WorldObject in candidates:
				if made >= want:
					break
				var before: int = _g.job_manager.get_job_count()
				_g._create_harvest_job(o)
				if _g.job_manager.get_job_count() > before:
					made += 1
					_g.designated_harvest_cells.append(o.cell)
					write_log("harvestnear ok " + str(o.cell))
				else:
					write_log("harvestnear SKIP (ulasilamaz) " + str(o.cell))
			_g.redraw_overlays()
			write_log("harvestnear sonuc=%d/%d" % [made, want])
		"move":
			var idx := int(p[1])
			if idx < _g.colonists.size():
				_g._manual_move(_g.colonists[idx], Vector2i(int(p[2]), int(p[3])))
				write_log("move kolonist[%d] -> %s,%s" % [idx, p[2], p[3]])
		"pressui":
			var btn: Button = find_ui_button(p[1])
			if btn != null:
				# yeni gorunen chip'lerde layout bir frame sonra oturur;
				# aksi halde rect (0,0)'a yiginir, YANLIS buton tiklenir.
				if not btn.is_visible_in_tree():
					await _g.get_tree().process_frame
					await _g.get_tree().process_frame
				var rc: Rect2 = btn.get_global_rect()
				push_ui_click(rc.get_center())
				await _g.get_tree().process_frame
				write_log("UI tiklandi: %s rect=%s mode=%d hiz=%.0f secili=%s" % [
					p[1], str(rc), _g.input_mode, _g.time_manager.get_time_scale(),
					str(_g.selected_building_id)])
			else:
				write_log("UI buton BULUNAMADI: " + p[1])
		"shot":
			remote_shot(p[1])
		"tileat":
			var tc := Vector2i(int(p[1]), int(p[2]))
			write_log("tile(%d,%d)=%d" % [tc.x, tc.y, _g.world.get_cell_type(tc)])
		"save":
			_g.save_game(p[1] if p.size() > 1 else "remote.json")
		"load":
			_g.load_game(p[1] if p.size() > 1 else "remote.json")
		"dump":
			dump_state()
		_:
			write_log("bilinmeyen komut: " + line)


func remote_shot(rel_path: String) -> void:
	# Pencere arkada/minimize iken frame_post_draw askida kalabiliyor;
	# bunun yerine senkron cizim zorla ve hemen kopyala.
	RenderingServer.force_draw()
	var img: Image = _g.get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(remote_dir + rel_path)
		write_log("shot kaydedildi: " + rel_path)
	else:
		write_log("shot BASARISIZ: " + rel_path)


func dump_state() -> void:
	var lines: Array[String] = []
	lines.append("seed=%d mode=%d hiz=%.1f secili_bina=%s" % [
		_g.active_seed, _g.input_mode, _g.time_manager.get_time_scale(), str(_g.selected_building_id)])
	lines.append("stockpile=" + str(_g.stockpile.inventory))
	lines.append("jobs: pending=%d toplam=%d" % [
		_g.job_manager.get_pending_count(), _g.job_manager.get_job_count()])
	for j: Job in _g.job_manager.get_pending_jobs():
		lines.append("  is[P] tip=%d hedef=%s malzeme_bekler=%s" % [
			j.type, str(j.target_cell), str(j.needs_materials)])
	for c: Colonist in _g.colonists:
		if c.current_job != null:
			lines.append("  is[I] %s -> tip=%d hedef=%s" % [
				c.display_name, c.current_job.type, str(c.current_job.target_cell)])
	for i in range(_g.colonists.size()):
		var c: Colonist = _g.colonists[i]
		var jt := -1
		if c.current_job != null:
			jt = c.current_job.type
		lines.append("kolonist[%d] %s pos=%s state=%d job_tip=%d tasiyor=%s wp=%d seg=%d" % [
			i, c.display_name, str(c.global_position.round()), c.state, jt,
			str(c.has_carried_item()), c._waypoints.size(), c._seg_index])
	lines.append("kesim_isaretleri=%s" % str(_g.designated_harvest_cells))
	lines.append("insa_isaretleri=%s" % str(_g.build_designation_cells))
	var agac: Array[String] = []
	var cali: Array[String] = []
	for o: WorldObject in _g.world_objects:
		if o.object_type == WorldObject.ObjectType.TREE:
			agac.append(str(o.cell))
		elif o.object_type == WorldObject.ObjectType.BUSH:
			cali.append(str(o.cell))
	lines.append("agac_hucreleri=" + ",".join(agac))
	lines.append("cali_hucreleri=" + ",".join(cali))
	var f := FileAccess.open(remote_dir + "state.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines))
		f.close()
		write_log("dump yazildi")


## Ekrandaki GERCEK butona sentetik tiklama (GUI katmani uzerinden).
func find_ui_button(label: String) -> Button:
	var target: String = label.to_lower()
	var stack: Array[Node] = [_g.mobile_hud]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for ch: Node in n.get_children():
			stack.append(ch)
		if n is Button and ((n as Button).text.to_lower() == target
				or (n as Button).name.to_lower() == target):
			return n
	return null


func push_ui_click(at_screen: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at_screen
	_g.get_viewport().push_input(ev)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at_screen
	_g.get_viewport().push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at_screen
	_g.get_viewport().push_input(up)
