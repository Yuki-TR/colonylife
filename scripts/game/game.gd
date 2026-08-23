extends Node2D

enum InputMode {
	NORMAL,
	DESIGNATE_HARVEST,
	DESIGNATE_BUILD,
	CANCEL,
}

@onready var world: WorldGrid = $World
@onready var colonists_root: Node2D = $Colonists
@onready var objects_root: Node2D = $Objects
@onready var items_root: Node2D = $Items
@onready var bar: ColonistBar = $HUD/ColonistBar
@onready var camera: Camera2D = $Camera2D
@onready var camera_ctrl: CameraController = $CameraController
@onready var time_label: Label = $HUD/TimeLabel
@onready var mode_label: Label = $HUD/ModeLabel
@onready var mobile_hud: MobileHud = $HUD/MobileHud

var colonists: Array[Colonist] = []
var job_manager: JobManager = JobManager.new()
var time_manager: TimeManager = TimeManager.new()
var stockpile: StockpileZone = StockpileZone.new()
var world_objects: Array[WorldObject] = []
var world_items: Array[WorldItem] = []

# Otonom ihtiyac niyetleri: Colonist -> {"kind": StringName}
# Kolonist depoya yururken/yerken normal is atanmasin diye kilit gorevi gorur.
var _personal_intents: Dictionary = {}

# Ekonomi (Faz 3): atolye hucreleri + uretim tetikleyici soguma sayaci
var workshop_cells: Array[Vector2i] = []
var _prod_cooldown: float = 0.0

# Kaynak paneli (UX): depo icerigi satir satir, ust uste binmez
var res_panel: PanelContainer = null
var _res_rows: Dictionary = {}
var _res_label_frame := 0
# Dunya uzeri isaretlerin EN USTTE cizildigi katman
var overlay: OverlayLayer = null
# FAZ 7: hava atmosfer katmani (dunya ustunde, HUD altinda; yalnizca gorsel)
var weather_layer: WeatherLayer = null

# Gorsel QA araci: COLONY_SHOT=<yol> ile baslatilirsa 3 sn sonra ekran
# goruntusunu kaydedip kapanir (pencereler arasinda kaybolan dogrulama icin).
var _shot_path: String = ""
var _shot_timer: float = -1.0

# UZAKTAN KUMANDA (QA): COLONY_REMOTE=1 ile acilirsa shots/cmd.txt dinler;# her satir bir komut: mode/click/harvest/sel/buildat/shot/dump/log
# Ajan boylece oyunu kendim oynayip goruntulerle dogrular.
var _remote := false
var _remote_timer: float = 0.0
var _remote_dir: String = ""

# Insa modu etiketinde Turkce bina adlari + yerlesim kisitlari
const BUILDING_TR := {
	&"wall": "Duvar", &"floor": "Zemin", &"stockpile": "Depo",
	&"workshop": "Atolye", &"dam": "Baraj", &"stairs": "Merdiven",
}
const BUILDING_HINT := {
	&"dam": " (sadece SUYA kurulur)",
	&"stairs": " (sadece DIK KENARA)",
}

# Designation sistemi
var input_mode: InputMode = InputMode.NORMAL
var designated_harvest_cells: Array[Vector2i] = []
var build_designation_cells: Array[Vector2i] = []
var selected_building_id: StringName = &"wall"

# Drag selection (fare)
var _drag_start: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
const DRAG_THRESHOLD: float = 8.0

# Touch gesture state (dokunmatik)
# Tap: basış-bırakış arası hareket esik alti -> komut. Ustunde -> jest (pan/rect).
var _touches: Dictionary = {}              # index -> Vector2 (screen)
var _touch_tap_index: int = -1             # bekleyen tap adayinin touch index'i
var _touch_tap_start: Vector2 = Vector2.ZERO
var _touch_pan_active: bool = false        # NORMAL mod tek parmak pan
var _touch_rect_active: bool = false       # DESIGNATE mod tek parmak rect secim
var _touch_rect_start_world: Vector2 = Vector2.ZERO
var _touch_rect_cur_world: Vector2 = Vector2.ZERO

# Dunya uretimi: -1 = rastgele seed; sabit deger ayni haritayi uretir.
@export var world_seed: int = -1
var active_seed: int = 0

const BODY_COLORS: Array[Color] = [
	Color(0.95, 0.78, 0.62),
	Color(0.62, 0.78, 0.95),
	Color(0.78, 0.95, 0.62),
	Color(0.95, 0.62, 0.78),
	Color(0.62, 0.95, 0.88),
]


func _ready() -> void:
	_generate_world()
	_spawn_colonists()

	add_child(job_manager)
	job_manager.job_completed.connect(_on_job_completed)
	job_manager.job_cancelled.connect(_on_job_cancelled)

	add_child(time_manager)
	time_manager.speed_changed.connect(_on_speed_changed)

	bar.colonist_clicked.connect(_on_bar_clicked)

	mobile_hud.speed_selected.connect(_on_hud_speed)
	mobile_hud.mode_selected.connect(_on_hud_mode)
	mobile_hud.building_selected.connect(_on_hud_building)

	if not camera.is_inside_tree():
		await get_tree().process_frame
	var center_world := Vector2.ZERO
	for c in colonists:
		center_world += c.global_position
	center_world /= max(1, colonists.size())
	camera.global_position = center_world
	camera.make_current()

	# Baslangic kamerasi: tum haritayi sigdirmak yerine kolonistlerin
	# oldugu yerde OYNANABILIR zoom (RimWorld acilisi). Keşif tekerlek/pinch ile.
	camera_ctrl.set_default_zoom(1.0)

	# TD-23: kurulumlar bir kez; sonrasinda yalnizca refresh cagrilir.
	_setup_overlay_once()
	_setup_ui_once()
	_connect_signals_once()
	_setup_dev_qa_once()

	_update_time_label()
	_update_resource_label()
	_refresh_ui_state()


const COLONIST_COUNT := 3
# FAZ 5: koloni buyumesi
const MAX_COLONISTS := 12
const MIGRATION_PERIOD := 90.0
var _migration_timer: float = MIGRATION_PERIOD

# FAZ 6: akin
const RAID_FIRST := 240.0
const RAID_PERIOD := 300.0
var raid_active := false
var _raid_timer: float = RAID_FIRST
var raiders: Array[Raider] = []

# FAZ 7: gun/gece
const DAY_LENGTH := 240.0   # oyun-saniyesi (tam gun)
var day_time := 0.35        # 0..1 (0 = gece yarisi)
var day_count := 1
var canvas_mod: CanvasModulate = null
var clock_label: Label = null

var _last_spawn_cell := Vector2i.ZERO

# === FAZ 4: KAYIT / YUKLEME ===
const SAVE_VERSION := 2
const AUTOSAVE_PERIOD := 60.0   # oyun-saniyesi
# TD-22/A04: kayit dizini TEK dogruluk noktasi user:// (mobilde yazilabilir tek yer).
# main_menu.gd de ayni sabiti kullanir; res://saves/ SADECE eski PC kayitlari icin.
const SAVE_DIR := "user://saves/"

# Kalici kolonist kimligi (save v2): her spawn tekil sayac alir; load'da kayittan okunur.
var _next_colonist_id: int = 1

# oyuncunun dunyada degistirdikleri (seed ile yeniden uretim + farklar)
var removed_object_cells: Array[Vector2i] = []   # kesilen/kirilan agac-tas-cali
var built_buildings: Array[Dictionary] = []      # {id, cell}
var _autosave_timer: float = AUTOSAVE_PERIOD
var autosave_label: Label = null


func _save_dir_abs() -> String:
	var d := ProjectSettings.globalize_path(SAVE_DIR)
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _generate_world(forced_seed: int = -1) -> void:
	active_seed = forced_seed if forced_seed >= 0 \
		else (world_seed if world_seed >= 0 else int(Time.get_unix_time_from_system()) % 2147483647)
	var gen := WorldGenerator.new()
	var result: Dictionary = gen.generate(world.map_size, active_seed)
	# TD-19 KRITIK: elev parametresi eksikti -> tepeler oyunda hic gorunmuyordu!
	world.apply_tiles(result["tiles"], result["elev"])
	_last_spawn_cell = result["spawn"]
	print(
		"[World] seed=%d agac=%d tas=%d calı=%d spawn=%s" % [
			result["seed_used"],
			(result["trees"] as Array).size(),
			(result["rocks"] as Array).size(),
			(result["bushes"] as Array).size(),
			result["spawn"],
		]
	)

	# once dogal nesneler (engeller pathfinder'a islenir), sonra depo yeri secilir
	_spawn_nature(result["trees"], result["rocks"], result["bushes"])
	_setup_stockpile_near(_last_spawn_cell)


func _spawn_colonists() -> void:
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = active_seed
	var taken: Array[String] = []
	for i in range(COLONIST_COUNT):
		var cell := _free_cell_near(_last_spawn_cell, i)
		var nm := NameGenerator.pick_unique(name_rng, taken)
		taken.append(nm)
		var c := _spawn_colonist(nm, BODY_COLORS[i % BODY_COLORS.size()], cell)
		c.brave = (randi() % 100) < 35   # %35 savasmaya yatkin (yalniz YENI oyun)


func _spawn_colonist(display_name: String, color: Color, cell: Vector2i) -> Colonist:
	var c := Colonist.new()
	c.display_name = display_name
	c.body_color = color
	c.colonist_id = _next_colonist_id   # TD-26: kalici kimlik
	_next_colonist_id += 1
	c.initialize(world, cell)
	c.add_to_group("colonists")
	colonists_root.add_child(c)
	colonists.append(c)
	bar.register_colonist(c)
	c.arrived_at_target.connect(_on_colonist_arrived.bind(c))
	c.move_failed.connect(_on_colonist_move_failed.bind(c))   # K1: yol hatasi ayri yol
	c.work_completed.connect(_on_colonist_work_done.bind(c))
	c.personal_action_finished.connect(_on_personal_action_finished.bind(c))
	c.died.connect(_on_colonist_died)
	return c


## FAZ 5: harita kenarindan yeni yerlesimci gelir.
func _spawn_migrant() -> void:
	if colonists.size() >= MAX_COLONISTS:
		return
	var cell := _edge_cell()
	if cell.x < 0:
		return
	var taken: Array[String] = []
	for c in colonists:
		taken.append(c.display_name)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var nm := NameGenerator.pick_unique(rng, taken)
	var c2 := _spawn_colonist(nm, BODY_COLORS[colonists.size() % BODY_COLORS.size()], cell)
	c2.brave = (randi() % 100) < 35   # yeni gelen icin tek zar (load'da ZAR ATILMAZ)
	if autosave_label != null:
		autosave_label.text = "Yeni gocmen: %s" % nm
	_remote_log("gocmen geldi: " + nm)


## Kenarda rastgele yurunebilir hucre; yoksa (-1,-1).
func _edge_cell() -> Vector2i:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for tries in range(60):
		var side := rng.randi_range(0, 3)
		var t := rng.randi_range(2, map_edge_max(side) - 3)
		var cell: Vector2i
		match side:
			0: cell = Vector2i(t, 1)
			1: cell = Vector2i(t, world.map_size.y - 2)
			2: cell = Vector2i(1, t)
			_: cell = Vector2i(world.map_size.x - 2, t)
		if world.is_walkable(cell):
			return cell
	return Vector2i(-1, -1)


func map_edge_max(_side: int) -> int:
	return maxi(world.map_size.x, world.map_size.y)


# === FAZ 7: GUN / GECE ===

func _is_night() -> bool:
	return day_time < 0.12 or day_time > 0.88


func _light_factor() -> float:
	if _is_night():
		return 0.7          # gece isi yavas
	if day_time < 0.20 or day_time > 0.80:
		return 0.85         # safak/aksam
	return 1.0


func _sky_color(t: float) -> Color:
	var night := Color(0.40, 0.46, 0.70)
	var dusk := Color(0.98, 0.72, 0.50)
	var day := Color.WHITE
	if t < 0.12:
		return night.lerp(dusk, t / 0.12)
	elif t < 0.25:
		return dusk.lerp(day, (t - 0.12) / 0.13)
	elif t < 0.75:
		return day
	elif t < 0.88:
		return day.lerp(dusk, (t - 0.75) / 0.13)
	return dusk.lerp(night, (t - 0.88) / 0.12)


# === FAZ 6: AKIN ===

func _start_raid() -> void:
	if colonists.size() == 0:
		return
	raid_active = true
	var count := 1 + int(colonists.size() / 4)
	for i in range(count):
		var cell := _edge_cell()
		if cell.x < 0:
			continue
		var r := Raider.new()
		r.game_time_scale_getter = func(): return time_manager.get_time_scale()
		r.setup(world, cell)
		add_child(r)
		r.died.connect(_on_raider_died)
		raiders.append(r)
	if autosave_label != null:
		autosave_label.text = "AKIN! %d dusman" % raiders.size()
	_remote_log("RAID basladi: %d dusman" % raiders.size())


func _on_raider_died(r: Raider) -> void:
	raiders.erase(r)


func _now_sec() -> float:
	return Time.get_ticks_msec() / 1000.0


## Kac / savas kararlari (brave olanlar saldirir, digerleri kacar).
func _react_colonists_to_raid() -> void:
	var now := _now_sec()
	for c in colonists:
		if not is_instance_valid(c) or c.is_dead():
			continue
		var nearest: Node2D = null
		var nd := INF
		for r in raiders:
			if not is_instance_valid(r):
				continue
			var d := c.global_position.distance_squared_to(r.global_position)
			if d < nd:
				nd = d
				nearest = r
		if nearest == null:
			continue
		var dist := sqrt(nd)
		if c.brave:
			if c.state != Colonist.State.FIGHTING and c.current_job == null:
				c.start_fighting(nearest)
		elif dist < 200.0 and now > c.fleeing_until and c.state != Colonist.State.MOVING:
			var flee := _flee_cell_for(c, nearest)
			if flee.x >= 0:
				c.move_to_cell(flee)
				c.fleeing_until = now + 2.0


## Tehlikeden en uzak yurunebilir hucre (yakin cevede).
func _flee_cell_for(c: Colonist, threat: Node2D) -> Vector2i:
	var from_c := world.world_to_cell(c.global_position)
	var tcell := world.world_to_cell(threat.global_position)
	var best := Vector2i(-1, -1)
	var best_d := -1
	for dx in range(-5, 6):
		for dy in range(-5, 6):
			var cand := from_c + Vector2i(dx, dy)
			if not world.is_walkable(cand):
				continue
			var d := (cand.x - tcell.x) * (cand.x - tcell.x) \
				+ (cand.y - tcell.y) * (cand.y - tcell.y)
			var walk_d := absi(dx) + absi(dy)
			if d > best_d and walk_d <= 7:
				best_d = d
				best = cand
	return best


func _on_colonist_died(c: Colonist) -> void:
	if c.current_job != null:
		job_manager.cancel_job(c.current_job)
	_drop_carried_to_ground(c)   # B4: esyasi yerde kalir, node ile buharasmaz
	colonists.erase(c)
	bar.remove_colonist(c)
	_personal_intents.erase(c)
	# moral darbesi
	for other in colonists:
		other.needs.mood = maxf(0.0, other.needs.mood - 25.0)
	_remote_log("kolonist OLDU: " + c.display_name)
	c.queue_free()


## Spawn cevresinde halka halka bos ve yurunebilir hucre arar.
func _free_cell_near(center: Vector2i, index: int) -> Vector2i:
	var found: Array[Vector2i] = []
	for radius in range(0, 6):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(abs(dx), abs(dy)) != radius:
					continue
				var cell := center + Vector2i(dx, dy)
				if world.is_walkable(cell) and cell not in found:
					found.append(cell)
		if found.size() > index:
			break
	if found.size() == 0:
		return clamp_cell_to_map(center)
	return found[mini(index, found.size() - 1)]


func clamp_cell_to_map(cell: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(cell.x, 0, world.map_size.x - 1),
		clampi(cell.y, 0, world.map_size.y - 1)
	)


## Spawn etrafinda tamami yurunebilir ilk 3x3 bolgeyi depo yapar.
func _setup_stockpile_near(spawn_cell: Vector2i) -> void:
	var offsets: Array[Vector2i] = [
		Vector2i(2, 2), Vector2i(-4, 2), Vector2i(2, -4),
		Vector2i(-4, -4), Vector2i(0, 3), Vector2i(0, -5),
	]
	for off in offsets:
		var cells: Array[Vector2i] = []
		var ok := true
		for dx in range(3):
			for dy in range(3):
				var cell := spawn_cell + off + Vector2i(dx, dy)
				cells.append(cell)
				if not world.is_walkable(cell):
					ok = false
		if ok:
			for cell in cells:
				stockpile.add_cell(cell)
			return
	# fallback: yurunebilir olanlari tek tek al (merkez bolgesi)
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var cell := spawn_cell + Vector2i(dx, dy)
			if world.is_walkable(cell):
				stockpile.add_cell(cell)


func _spawn_nature(tree_cells: Array, rock_cells: Array, bush_cells: Array) -> void:
	for cell in tree_cells:
		_add_object(WorldObject.ObjectType.TREE, cell)
	for cell in rock_cells:
		_add_object(WorldObject.ObjectType.ROCK, cell)
	for cell in bush_cells:
		_add_object(WorldObject.ObjectType.BUSH, cell)


func _add_object(object_type: int, cell: Vector2i) -> void:
	if not world.is_walkable(cell):
		return
	var obj := WorldObject.new()
	obj.setup(object_type, cell, world)
	objects_root.add_child(obj)
	world_objects.append(obj)
	if obj.blocks_movement:
		world.set_cell_blocked(cell, true)


# === INPUT MODE ===

func _set_input_mode(mode: InputMode) -> void:
	input_mode = mode
	_is_dragging = false
	_touch_rect_active = false
	_touch_pan_active = false
	_touch_tap_index = -1
	_refresh_ui_state()
	redraw_overlays()


# === UI KURULUM / TAZELEME AYRIMI (TD-23, Milestone A01) ===
# Kurulum (_setup_*_once) YALNIZCA _ready()'de bir kez calisir ve node yaratir.
# _refresh_ui_state() hicbir Node yaratmaz/baglamaz; yalnizca text/visible/
# modulate gibi durum yazarlari. Mod degisimi gibi sik cagri noktalari SADECE
# refresh'i cagirir; aksi halde panel/overlay birikir ve sinyaller cogalir.

## Bir kez: HUD widget'larini yaratir (kaynak paneli + etiketler).
func _setup_ui_once() -> void:
	# kaynak paneli: baslik + her kaynak ayri satir (sol ust, mod etiketinin alti)
	res_panel = PanelContainer.new()
	res_panel.position = Vector2(10, 84)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.05, 0.07, 0.70)
	psb.set_corner_radius_all(5)
	psb.content_margin_left = 8.0
	psb.content_margin_right = 8.0
	psb.content_margin_top = 4.0
	psb.content_margin_bottom = 4.0
	res_panel.add_theme_stylebox_override("panel", psb)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	res_panel.add_child(vbox)
	var title := Label.new()
	title.text = "Depo"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	vbox.add_child(title)
	for id in ResourceDB.all_ids():
		var row := Label.new()
		row.add_theme_font_size_override("font_size", 14)
		vbox.add_child(row)
		_res_rows[id] = row
	$HUD.add_child(res_panel)

	# oto-kayit gostergesi (kaynak panelinin alti)
	autosave_label = Label.new()
	autosave_label.position = Vector2(10, 226)
	autosave_label.add_theme_font_size_override("font_size", 11)
	autosave_label.add_theme_color_override("font_color", Color(0.7, 0.9, 0.7, 0.85))
	$HUD.add_child(autosave_label)

	clock_label = Label.new()
	clock_label.position = Vector2(10, 196)
	clock_label.add_theme_font_size_override("font_size", 13)
	clock_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.80))
	$HUD.add_child(clock_label)


## Bir kez: HUD save/load butonu sinyallerini baglar (yeniden baglama birikmez).
func _connect_signals_once() -> void:
	mobile_hud.save_pressed.connect(_on_hud_save)
	mobile_hud.load_pressed.connect(_on_hud_load)


## Bir kez: dunya uzeri gorsel katmanlari kurar.
## Sirasi onemli: canvas_mod -> weather -> overlay; overlay EN SON cocuk kalmali
## (her seyin ustune cizer). weather_layer CanvasLayer(layer=0): dunya canvas'inin
## ustunde, HUD CanvasLayer'inin (layer=1) altinda.
func _setup_overlay_once() -> void:
	canvas_mod = CanvasModulate.new()
	canvas_mod.color = Color.WHITE
	add_child(canvas_mod)

	if weather_layer == null:
		weather_layer = WeatherLayer.new()
		weather_layer.setup(active_seed)
		add_child(weather_layer)

	overlay = OverlayLayer.new()
	overlay.game = self
	add_child(overlay)


## Bir kez: gorsel QA / uzaktan kumanda hatlari (env ile acilir).
func _setup_dev_qa_once() -> void:
	_shot_path = OS.get_environment("COLONY_SHOT")
	if _shot_path != "":
		_shot_timer = 3.0

	if OS.get_environment("COLONY_REMOTE") == "1":
		_remote = true
		_remote_dir = ProjectSettings.globalize_path("res://shots/")
		DirAccess.make_dir_recursive_absolute(_remote_dir)
		_remote_log("remote acildi; seed=" + str(active_seed))


## Sik cagrilan durum tazelemesi: HICBIR node yaratmaz, HICBIR sinyal baglamaz.
func _refresh_ui_state() -> void:
	if mobile_hud != null:
		mobile_hud.set_mode_ui(input_mode)
		mobile_hud.set_building_ui(selected_building_id)
		mobile_hud.set_build_row_visible(input_mode == InputMode.DESIGNATE_BUILD)

	if mode_label == null:
		return
	match input_mode:
		InputMode.NORMAL:
			mode_label.text = "MOD: Normal | H=Kes B=Insa Esc=Cik"
			mode_label.modulate = Color.WHITE
		InputMode.DESIGNATE_HARVEST:
			mode_label.text = "KESIM EMRI - Agaclarla tikla/surukle | Esc=Iptal"
			mode_label.modulate = Color(1.0, 0.6, 0.3)
		InputMode.DESIGNATE_BUILD:
			var bname: String = BUILDING_TR.get(selected_building_id, str(selected_building_id))
			var hint: String = BUILDING_HINT.get(selected_building_id, "")
			mode_label.text = "INSA: %s%s - kareye tikla | 1-6 Esc=Iptal" % [bname, hint]
			mode_label.modulate = Color(0.3, 0.8, 1.0)
		InputMode.CANCEL:
			mode_label.text = "IPTAL MODU - isaretli agac/yapiya tikla veya surukle | C/Esc=Cik"
			mode_label.modulate = Color(1.0, 0.45, 0.35)


# === INPUT ===

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_handle_key_input(event as InputEventKey)
		return

	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
		return

	if event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
		return

	# Not: emulate_mouse_from_touch=false -> fare ve dokunma yollari bagimsiz.
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
		return

	if event is InputEventScreenDrag:
		_handle_touch_drag(event as InputEventScreenDrag)
		return


# === TOUCH GESTURES ===

func _handle_touch(st: InputEventScreenTouch) -> void:
	if st.pressed:
		_touches[st.index] = st.position
		if _touches.size() == 1:
			# ilk parmak: tap adayi
			_touch_tap_index = st.index
			_touch_tap_start = st.position
			_touch_pan_active = false
			_touch_rect_active = false
		else:
			# ikinci parmak geldi: tap/rect/pan iptal, pinch + pan'a devret
			_touch_tap_index = -1
			_touch_pan_active = false
			if _touch_rect_active:
				_touch_rect_active = false
				redraw_overlays()
	else:
		_touches.erase(st.index)
		if st.index == _touch_tap_index:
			var moved := st.position.distance_to(_touch_tap_start) > DRAG_THRESHOLD
			if not moved and not _touch_rect_active:
				# TEMIZ TAP -> komut
				_handle_click(_screen_to_world_pos(st.position))
			_touch_tap_index = -1
		if _touch_rect_active:
			_touch_rect_active = false
			_apply_rect_selection(_touch_rect_start_world, _touch_rect_cur_world)
			redraw_overlays()


func _handle_touch_drag(sd: InputEventScreenDrag) -> void:
	_touches[sd.index] = sd.position

	# 2+ parmak: pinch zoom ve iki parmak pan CameraController'da; burada is yok.
	if _touches.size() >= 2 or sd.index != _touch_tap_index:
		return

	match input_mode:
		InputMode.NORMAL:
			# esik asilana dek bekle, sonra kamera pan
			if not _touch_pan_active and sd.position.distance_to(_touch_tap_start) > DRAG_THRESHOLD:
				_touch_pan_active = true
			if _touch_pan_active:
				camera_ctrl.pan_by_screen(sd.relative)
		InputMode.DESIGNATE_HARVEST, InputMode.DESIGNATE_BUILD:
			if not _touch_rect_active and sd.position.distance_to(_touch_tap_start) > DRAG_THRESHOLD:
				_touch_rect_active = true
				_touch_rect_start_world = _screen_to_world_pos(_touch_tap_start)
			if _touch_rect_active:
				_touch_rect_cur_world = _screen_to_world_pos(sd.position)
				redraw_overlays()


func _handle_key_input(event: InputEventKey) -> void:
	match event.keycode:
		KEY_C:
			if input_mode == InputMode.CANCEL:
				_set_input_mode(InputMode.NORMAL)
			else:
				_set_input_mode(InputMode.CANCEL)
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			# B6: Esc yalnizca moddan cikar. Emirler ve isaretler YASAMAYA DEVAM EDER
			# (RimWorld beklentisi) — isaret silinip isi yasanacak "ters hayalet" yasak.
			if input_mode != InputMode.NORMAL:
				_set_input_mode(InputMode.NORMAL)
			else:
				_deselect_all()
			get_viewport().set_input_as_handled()
		KEY_H:
			_set_input_mode(InputMode.DESIGNATE_HARVEST)
			get_viewport().set_input_as_handled()
		KEY_B:
			_set_input_mode(InputMode.DESIGNATE_BUILD)
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			time_manager.toggle_pause()
			_update_time_label()
			get_viewport().set_input_as_handled()
		KEY_TAB:
			time_manager.cycle_speed()
			_update_time_label()
			get_viewport().set_input_as_handled()
		KEY_1:
			if input_mode == InputMode.DESIGNATE_BUILD:
				selected_building_id = &"wall"
				_refresh_ui_state()
			else:
				time_manager.set_speed(TimeManager.Speed.X1)
				_update_time_label()
			get_viewport().set_input_as_handled()
		KEY_2:
			if input_mode == InputMode.DESIGNATE_BUILD:
				selected_building_id = &"floor"
				_refresh_ui_state()
			else:
				time_manager.set_speed(TimeManager.Speed.X2)
				_update_time_label()
			get_viewport().set_input_as_handled()
		KEY_3:
			if input_mode == InputMode.DESIGNATE_BUILD:
				selected_building_id = &"stockpile"
				_refresh_ui_state()
			else:
				time_manager.set_speed(TimeManager.Speed.X3)
				_update_time_label()
			get_viewport().set_input_as_handled()
		KEY_4:
			if input_mode == InputMode.DESIGNATE_BUILD:
				selected_building_id = &"workshop"
				_refresh_ui_state()
			get_viewport().set_input_as_handled()
		KEY_5:
			if input_mode == InputMode.DESIGNATE_BUILD:
				selected_building_id = &"dam"
				_refresh_ui_state()
			get_viewport().set_input_as_handled()
		KEY_6:
			if input_mode == InputMode.DESIGNATE_BUILD:
				selected_building_id = &"stairs"
				_refresh_ui_state()
			get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_start = event.position
			_is_dragging = false
		else:
			if _is_dragging:
				_handle_drag_end(event.position)
			else:
				# TD-20: gizli mouse bagimliligi yerine event pozisyonu
				# (test edilebilir + dokunmatik emulasyonuyla tutarli)
				_handle_click(_screen_to_world_pos(event.position))
			_is_dragging = false
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var sel: Variant = _current_selection()
		if sel != null:
			var target_cell := world.world_to_cell(get_global_mouse_position())
			if world.is_cell_inside(target_cell):
				_manual_move(sel as Colonist, target_cell)
		get_viewport().set_input_as_handled()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	# TD-14 DUZELTME: Surukleme SADECE sol tus basilirken baslar.
	# Eskiden tus durumu kontrol edilmiyordu; tek tiklamadan sonra fareyi
	# gezdirmek "alan seciyorum" algisi yaratiyordu (imlecte dikdortgen geziyordu).
	# Kural (fare ve dokunmatik ayni):
	#   bas -> cek (<8px hareket)  = TEK TIK / komut
	#   basili tut + surukle (>=8px) = ALAN SECIMI
	if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
		return
	if input_mode == InputMode.NORMAL:
		return   # normal modda surukleme ile alan secilmez
	if not _is_dragging:
		if event.position.distance_squared_to(_drag_start) > DRAG_THRESHOLD * DRAG_THRESHOLD:
			_is_dragging = true
			redraw_overlays()


func _handle_drag_end(end_screen_pos: Vector2) -> void:
	_apply_rect_selection(_screen_to_world_pos(_drag_start), _screen_to_world_pos(end_screen_pos))


## Fare ve dokunmatik suruklemenin ortak rect secim mantigi.
## TD-24: secim ucları gorunum-farkinda donusturulur (yuksek terasta emir
## gorunen kareye duser); aradaki dikdortgen yine hucre uzayinda taranir.
func _apply_rect_selection(start_world: Vector2, end_world: Vector2) -> void:
	var start_cell := world.pick_visual_cell(start_world)
	var end_cell := world.pick_visual_cell(end_world)

	var min_x := mini(start_cell.x, end_cell.x)
	var max_x := maxi(start_cell.x, end_cell.x)
	var min_y := mini(start_cell.y, end_cell.y)
	var max_y := maxi(start_cell.y, end_cell.y)

	match input_mode:
		InputMode.DESIGNATE_HARVEST:
			for x in range(min_x, max_x + 1):
				for y in range(min_y, max_y + 1):
					var cell := Vector2i(x, y)
					if _has_tree_at(cell) and cell not in designated_harvest_cells:
						designated_harvest_cells.append(cell)
			_confirm_harvest_designations()
		InputMode.DESIGNATE_BUILD:
			for x in range(min_x, max_x + 1):
				for y in range(min_y, max_y + 1):
					var cell := Vector2i(x, y)
					if cell not in build_designation_cells:
						build_designation_cells.append(cell)
			_confirm_build_designations()
		InputMode.CANCEL:
			for x2 in range(min_x, max_x + 1):
				for y2 in range(min_y, max_y + 1):
					_cancel_at(Vector2i(x2, y2))

	redraw_overlays()


func _handle_click(world_position: Vector2) -> void:
	# TD-24: emir hedefi GORUNEN kareye duser (elevation ters projeksiyonu).
	var target_cell := world.pick_visual_cell(world_position)
	match input_mode:
		InputMode.DESIGNATE_HARVEST:
			var cell := target_cell
			if _has_tree_at(cell):
				if cell in designated_harvest_cells:
					# B6: isareti kaldirmak isi de iptal eder (isaret-is butunlugu)
					designated_harvest_cells.erase(cell)
					var hj := job_manager.find_harvest_by_tree(cell)
					if hj != null:
						_abort_job(hj)
				else:
					designated_harvest_cells.append(cell)
				_confirm_harvest_designations()
				redraw_overlays()
			return

		InputMode.DESIGNATE_BUILD:
			var cell := target_cell
			if cell in build_designation_cells:
				# B6: isareti kaldirmak isi de iptal eder (rezerv iadesi _abort_job'da)
				build_designation_cells.erase(cell)
				var bj := job_manager.find_build_at(cell)
				if bj != null:
					_abort_job(bj)
			else:
				build_designation_cells.append(cell)
			_confirm_build_designations()
			redraw_overlays()
			return

		InputMode.NORMAL:
			var hit: Colonist = null
			for c in colonists:
				if c.contains_world_point(world_position):
					hit = c
					break
			if hit != null:
				hit.select()
				return
			_deselect_all()

		InputMode.CANCEL:
			_cancel_at(target_cell)
			redraw_overlays()


func _manual_move(colonist: Colonist, target_cell: Vector2i) -> void:
	_personal_intents.erase(colonist)   # oyuncu emri kisisel niyeti iptal eder
	if colonist.current_job != null:
		job_manager.cancel_job(colonist.current_job)
		colonist.cancel_current_job()
	colonist.clear_combat()             # B11: savas hedefi artigi kalmasin
	# B4: elinde eski tasiyistan kalan esya varsa YERE birakilir (sürahi elde kalmaz);
	# normal HAUL zinciri onu depoya tasir.
	_drop_carried_to_ground(colonist)
	var move_job := Job.new(Job.Type.MOVE, target_cell)
	job_manager.add_job(move_job)
	move_job.assign(colonist)
	colonist.assign_job(move_job)


## B4: eldeki esyayi bulundugu hucreye geri birakir (iptal/olum/yol hatasi).
## Esya yerde WorldItem olarak yasar; _auto_create_haul_jobs depoya tasir.
func _drop_carried_to_ground(c: Colonist) -> void:
	if not c.has_carried_item():
		return
	var item: Dictionary = c.drop_carried()
	_spawn_item(item["id"], int(item["amount"]), c.get_cell_approx())


# Ulasilamaz hedef susturmasi (B2/B10 takibi): is uretimi/arama dongulerinin
# her frame yeniden deneyip sikismesini engelleyen kisa cooldown.
var _unreachable_until: Dictionary = {}

func _mark_unreachable(key: String, secs: float = 4.0) -> void:
	_unreachable_until[key] = _now_sec() + secs

func _is_unreachable(key: String) -> bool:
	return _now_sec() < float(_unreachable_until.get(key, 0.0))


## K1/B2: yol bulunamadi artik "vardim" gibi islenmez. Is guvenli bitirilir,
## hedef kisa sureligine ulasilamaz isaretlenir, eldeki esya yere konur.
func _on_colonist_move_failed(c: Colonist) -> void:
	_personal_intents.erase(c)
	var job := c.current_job
	if job != null:
		c.current_job = null
		match job.type:
			Job.Type.HAUL:
				_mark_unreachable("haul:" + str(job.target_cell))
			Job.Type.HARVEST:
				if job.harvest_target != null and is_instance_valid(job.harvest_target):
					_mark_unreachable("harvest:" + str((job.harvest_target as WorldObject).cell))
			Job.Type.BUILD:
				_mark_unreachable("build:" + str(job.target_cell))
		job_manager.cancel_job(job)   # rezerv iadesi sinyali burada isler
	_drop_carried_to_ground(c)


# === DESIGNATION CONFIRM ===

func _confirm_harvest_designations() -> void:
	for cell in designated_harvest_cells:
		var obj: WorldObject = _get_tree_at(cell)
		if obj == null:
			continue
		# B10: yalniz PENDING degil, ASSIGNED/IN_PROGRESS isleri de kapla;
		# ayni agaca ikinci kesim isi acilamaz.
		if job_manager.find_harvest_by_tree(cell) != null:
			continue
		_create_harvest_job(obj)


func _confirm_build_designations() -> void:
	for cell in build_designation_cells:
		# B10: find_build_at PENDING + IN_PROGRESS ikisini tarar (çift insa işi yok)
		if job_manager.find_build_at(cell) != null:
			continue
		_create_build_job(cell)


## IPTAL MODU: hucredeki kesim/insa emrini kaldirir; isi de durdurur.
## TD-20: agac zaten kesilmis olsa bile hayalet isaret temizlenir.
func _cancel_at(cell: Vector2i) -> bool:
	var did := false
	# kesim isareti: agac duruyor olmasa da kaldir (hayalet X kaynagi buydu)
	if cell in designated_harvest_cells:
		designated_harvest_cells.erase(cell)
		did = true
	var hj := job_manager.find_harvest_by_tree(cell)
	if hj != null:
		_abort_job(hj)
		did = true
	# insa emri
	if cell in build_designation_cells:
		build_designation_cells.erase(cell)
		did = true
	var bj := job_manager.find_build_at(cell)
	if bj != null:
		_abort_job(bj)
		did = true
	return did


## Isi kuyruktan cikarir; uzerinde calisan kolonisti de serbest birakir.
func _abort_job(job: Job) -> void:
	var worker := job.assigned_colonist
	job_manager.cancel_job(job)   # rezerv iadesi sinyali burada isler
	if worker != null and worker.current_job == job:
		worker.cancel_current_job()


## TD-17: isi biten/kaybolan emirlerin hayalet isaretlerini temizler.
func _prune_stale_designations() -> void:
	var i := designated_harvest_cells.size() - 1
	while i >= 0:
		var cell := designated_harvest_cells[i]
		if not _has_tree_at(cell) or job_manager.find_harvest_by_tree(cell) == null:
			designated_harvest_cells.remove_at(i)
		i -= 1
	var k := build_designation_cells.size() - 1
	while k >= 0:
		var bcell := build_designation_cells[k]
		if job_manager.find_build_at(bcell) == null:
			build_designation_cells.remove_at(k)
		k -= 1


func _deselect_all() -> void:
	for c in colonists:
		c.deselect()


# === JOB CREATION ===

func _create_harvest_job(obj: WorldObject) -> void:
	var adjacent := _find_adjacent_walkable(obj.cell)
	if adjacent == Vector2i(-1, -1):
		return
	var harvest_job := Job.new(Job.Type.HARVEST, adjacent)
	harvest_job.work_duration = obj.harvest_work_duration
	harvest_job.output_resource_id = obj.output_resource_id
	harvest_job.output_amount = obj.output_amount
	harvest_job.harvest_target = obj
	job_manager.add_job(harvest_job)


func _create_build_job(cell: Vector2i) -> void:
	# su uzerindeki mevcut atamayi kontrol etmeden once yerlesim kurallari
	var probe := BuildBlueprint.new(selected_building_id)
	if not _can_place_building(selected_building_id, cell):
		return
	var def: Dictionary = probe.get_def()
	if def.is_empty():
		return
	var build_job := Job.new(Job.Type.BUILD, cell)
	build_job.work_duration = probe.get_work_duration()
	build_job.building_id = selected_building_id
	build_job.cost = probe.get_cost().duplicate()
	build_job.needs_materials = not _stockpile_covers(build_job.cost)
	if not build_job.needs_materials:
		# B1: stoku yeten is DE dogustan rezerve olur; aksi halde tamamlaninca
		# hicbir yerden odun dusmez (bedava insa) ve stoklu/stoksuz yollar
		# farkli davranirdi.
		_reserve_cost(build_job)
	job_manager.add_job(build_job)


## Verilen hucredeki insa isini dondurur (overlay 'malzeme bekliyor' gosterimi icin).
func build_job_at(cell: Vector2i) -> Job:
	for j in job_manager.get_pending_jobs():
		if j.type == Job.Type.BUILD and j.target_cell == cell:
			return j
	var prog := job_manager.get_in_progress_job_of_type_at(cell, Job.Type.BUILD)
	return prog


# === EKONOMI (Faz 3) ===

func _stockpile_covers(cost: Dictionary) -> bool:
	for id: StringName in cost:
		if not stockpile.has_resource(id, int(cost[id])):
			return false
	return true


## Maliyeti depodan duser ve rezerve isaretler.
func _reserve_cost(job: Job) -> void:
	for id: StringName in job.cost:
		stockpile.withdraw(id, int(job.cost[id]))
	job.reserved = true


## Malzeme bekleyen isleri depo yeterli olunca serbest birakir.
func _unblock_material_jobs() -> void:
	for j in job_manager.get_pending_jobs():
		if j.needs_materials and _stockpile_covers(j.cost):
			_reserve_cost(j)
			j.needs_materials = false


## Atolye varsa ve girdi hazirsa tek PRODUCE isi kuyruga birakir.
func _try_create_production() -> void:
	if workshop_cells.is_empty():
		return
	var bp := BuildBlueprint.new(&"workshop")
	var def: Dictionary = bp.get_def()
	var inputs: Dictionary = def.get("inputs", {})
	var produces: StringName = def.get("produces", &"")
	if produces == &"" or inputs.is_empty():
		return
	for j in job_manager.get_pending_jobs():
		if j.type == Job.Type.PRODUCE:
			return   # kuyrukta uretim var; yigin biriktirme
	if job_manager.get_in_progress_job_of_type(Job.Type.PRODUCE) != null:
		return
	if not _stockpile_covers(inputs):
		return
	# Atolye hucresi ENGELLI tile'dir; is hedefi KOMSU bos kare olmali.
	# (Eski kod engelli hedefe yol bulamayip K1 hatasindan "uzaktan" uretim yapardi.)
	var prod_target := _find_adjacent_walkable(workshop_cells[0])
	if prod_target == Vector2i(-1, -1):
		return   # atolyeye ulasilamiyor: sonraki tikte tekrar dene
	var job := Job.new(Job.Type.PRODUCE, prod_target)
	job.work_duration = float(def.get("produce_time", 3.0))
	for id: StringName in inputs:
		job.cost[id] = int(inputs[id])
	job.produces_id = produces
	job.produces_amount = int(def.get("produces_amount", 1))
	job.needs_materials = true
	job_manager.add_job(job)


## Yerlesim kurallari: baraj -> yalniz su; merdiven -> dik kenar komşusu şart;
## B9: diger yapilar NE suya NE de dunya nesnesinin (agac/tas/calı) ustune kurulur.
func _can_place_building(building_id: StringName, cell: Vector2i) -> bool:
	if not world.is_cell_inside(cell):
		return false
	match building_id:
		&"dam":
			return world.get_cell_type(cell) == WorldGrid.TileType.WATER
		&"stairs":
			if world.get_cell_type(cell) == WorldGrid.TileType.WATER:
				return false
			return world.has_cliff_edge_at(cell)
		_:
			if world.get_cell_type(cell) == WorldGrid.TileType.WATER:
				return false
			# agac/tas/cali ile bina ayni hucrede UST USTE yasayamaz
			return _get_tree_at(cell) == null


func _create_haul_job(item: WorldItem) -> void:
	if not stockpile.has_space():
		return
	var from_cell := world.world_to_cell(item.global_position)
	var dest := stockpile.get_nearest_free_cell(from_cell)   # Faz 3: en yakin bos kare
	if dest == Vector2i(-1, -1):
		return
	var haul_job := Job.new(Job.Type.HAUL, world.world_to_cell(item.global_position))
	haul_job.item_id = item.resource_id
	haul_job.item_amount = item.amount
	haul_job.destination_cell = dest
	haul_job.haul_item_ref = item
	job_manager.add_job(haul_job)


# === HELPERS ===

func _has_tree_at(cell: Vector2i) -> bool:
	return _get_tree_at(cell) != null


func _get_tree_at(cell: Vector2i) -> WorldObject:
	for obj in world_objects:
		if obj.cell == cell:
			return obj
	return null


func _find_adjacent_walkable(cell: Vector2i) -> Vector2i:
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	for d in dirs:
		var c := cell + d
		if world.is_walkable(c):
			return c
	return Vector2i(-1, -1)


func _screen_to_world_pos(screen_pos: Vector2) -> Vector2:
	var canvas_transform: Transform2D = get_viewport().get_canvas_transform()
	return canvas_transform.affine_inverse() * screen_pos


# === GAME LOOP ===

func _physics_process(delta: float) -> void:
	# TD-27/A05: kolonistlere ölçekli kalp atışı yazılır; pause -> 0 -> hepsi donar.
	# Gece çarpanı BURAYA GİRMEZ; aşağıda yalnızca work_speed_modifier'a bağlanır.
	var scale_f: float = time_manager.get_time_scale()
	var sim_delta: float = delta * scale_f
	for c in colonists:
		c.simulation_delta = sim_delta

	# Ekonomi tik'i (oyun-zamaninda 0.5 sn'de bir; pause'ta durur)
	_prod_cooldown -= delta * scale_f
	if _prod_cooldown <= 0.0:
		_prod_cooldown = 0.5
		_unblock_material_jobs()
		_try_create_production()
		_prune_stale_designations()   # TD-17: hayalet isaretler birikmesin
		redraw_overlays()

	_try_assign_idle_colonists()
	_auto_create_haul_jobs()

	# kaynak barini ~0.3 sn'de bir tazele
	_res_label_frame += 1
	if _res_label_frame >= 20:
		_res_label_frame = 0
		_update_resource_label()

	# biri yuruyorsa yol noktalari her frame tazelensin (akici takip)
	for c in colonists:
		if c.state == Colonist.State.MOVING:
			redraw_overlays()
			break

	# zamanlanmis ekran goruntusu (gorsel QA)
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_shot_timer = -1.0   # tek atis
			_take_shot()

# oto-kayit (oyun-zamaninda 60 sn; pause'ta saymaz)
	if time_manager.get_time_scale() > 0.0:
		_autosave_timer -= delta * time_manager.get_time_scale()
		if _autosave_timer <= 0.0:
			_autosave_timer = AUTOSAVE_PERIOD
			save_game("autosave.json")
			if autosave_label != null:
				autosave_label.text = "oto-kayit: %s" % Time.get_time_string_from_system().substr(0, 5)

	# FAZ 5: gocmen eventi (oyun-zamaninda periyodik; sinirli sayida kolonist)
	if colonists.size() < MAX_COLONISTS and time_manager.get_time_scale() > 0.0:
		_migration_timer -= delta * time_manager.get_time_scale()
		if _migration_timer <= 0.0:
			_migration_timer = MIGRATION_PERIOD
			_spawn_migrant()

	# FAZ 7: gun/gece ilerleyisi + gokyuzu rengi + saat
	# TD-27: isik faktoru ARTIK yalnizca IS verimliligine girer (work_speed_modifier);
	# ihtiyaç/hareket/savaş gece tam hızda akar.
	var light := _light_factor()
	for c in colonists:
		c.work_speed_modifier = light
	if time_manager.get_time_scale() > 0.0:
		day_time += delta * time_manager.get_time_scale() / DAY_LENGTH
		while day_time >= 1.0:
			day_time -= 1.0
			day_count += 1
	if canvas_mod != null:
		canvas_mod.color = _sky_color(day_time)
	if clock_label != null:
		var hh: int = int(day_time * 24.0)
		var mm: int = int(fmod(day_time * 24.0 * 60.0, 60.0))
		clock_label.text = "Gun %d  %02d:%02d" % [day_count, hh, mm]

	# FAZ 6: akin yonetmeni
	if time_manager.get_time_scale() > 0.0:
		if not raid_active:
			_raid_timer -= delta * time_manager.get_time_scale()
			if _raid_timer <= 0.0:
				_start_raid()
		else:
			raiders = raiders.filter(func(r): return is_instance_valid(r) and r.hp > 0)
			if raiders.size() == 0 or colonists.size() == 0:
				raid_active = false
				_raid_timer = RAID_PERIOD
				for r in raiders:
					if is_instance_valid(r):
						r.queue_free()
				raiders.clear()
				if autosave_label != null and colonists.size() > 0:
					autosave_label.text = "akin puskurtuldu!"
			else:
				_react_colonists_to_raid()

	# uzaktan komut dosyasi yoklamasi (SIRALI: her satir bitmeden digeri baslamaz)
	if _remote:
		_remote_timer -= delta
		if _remote_timer <= 0.0:
			_remote_timer = 0.25
			_remote_poll()


## Frame cizimi bitince kopya alir; aksi halde GL siyah dondurebiliyor.
func _take_shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_shot_path)
		print("[SHOT] kaydedildi: ", _shot_path)
	get_tree().quit()


# === UZAKTAN KUMANDA (QA) ===

func _remote_log(msg: String) -> void:
	var f := FileAccess.open(_remote_dir + "log.txt", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(_remote_dir + "log.txt", FileAccess.WRITE)
	else:
		f.seek_end()
	f.store_line("[t+%6.1f] %s" % [Time.get_ticks_msec() / 1000.0, msg])
	f.close()


func _remote_poll() -> void:
	var f := _remote_dir + "cmd.txt"
	if not FileAccess.file_exists(f):
		return
	var txt := FileAccess.get_file_as_string(f)
	DirAccess.remove_absolute(f)
	for line in txt.split("\n", false):
		await _remote_exec(line.strip_edges())   # sirali yurutme (TD-22)


func _remote_exec(line: String) -> void:
	await _remote_exec_inner(line)


## async: pressui icin layout oturmasini bekleyebilir.
func _remote_exec_inner(line: String) -> void:
	var p := line.split(" ")
	match p[0]:
		"mode":
			_set_input_mode(int(p[1]))
			_remote_log("mode=" + p[1])
		"sel":
			selected_building_id = StringName(p[1])
			_refresh_ui_state()
			_remote_log("secili bina=" + p[1])
		"harvest":
			var cell := Vector2i(int(p[1]), int(p[2]))
			if _has_tree_at(cell):
				designated_harvest_cells.append(cell)
				_confirm_harvest_designations()
				redraw_overlays()
				_remote_log("harvest emri: " + str(cell))
			else:
				_remote_log("harvest HATA: agac yok " + str(cell))
		"buildat":
			var before_cnt := job_manager.get_job_count()
			_create_build_job(Vector2i(int(p[1]), int(p[2])))
			_remote_log("insa tasari %s,%s secili=%s olusan=%s" % [
				p[1], p[2], selected_building_id,
				str(job_manager.get_job_count() > before_cnt)])
		"cancelat":
			_set_input_mode(3)
			_cancel_at(Vector2i(int(p[1]), int(p[2])))
			_set_input_mode(0)
			_remote_log("iptal: %s %s" % [p[1], p[2]])
		"harvestnear":
			var want := int(p[1])
			var cpos: Vector2 = colonists[0].global_position
			var candidates: Array = []
			for o in world_objects:
				if o.object_type == WorldObject.ObjectType.TREE:
					candidates.append(o)
			candidates.sort_custom(func(a, b):
				return (a as Node2D).global_position.distance_squared_to(cpos) \
					< (b as Node2D).global_position.distance_squared_to(cpos))
			var made := 0
			for o in candidates:
				if made >= want:
					break
				var before := job_manager.get_job_count()
				_create_harvest_job(o)
				if job_manager.get_job_count() > before:
					made += 1
					designated_harvest_cells.append((o as WorldObject).cell)
					_remote_log("harvestnear ok " + str((o as WorldObject).cell))
				else:
					_remote_log("harvestnear SKIP (ulasilamaz) " + str((o as WorldObject).cell))
			redraw_overlays()
			_remote_log("harvestnear sonuc=%d/%d" % [made, want])
		"move":
			var idx := int(p[1])
			if idx < colonists.size():
				_manual_move(colonists[idx], Vector2i(int(p[2]), int(p[3])))
				_remote_log("move kolonist[%d] -> %s,%s" % [idx, p[2], p[3]])
		"pressui":
			var btn := _find_ui_button(p[1])
			if btn != null:
				var b := btn as Button
				# yeni gorunen chip'lerde layout bir frame sonra oturur;
				# aksi halde rect (0,0)'a yiginir, YANLIS buton tiklenir.
				if not b.is_visible_in_tree():
					await get_tree().process_frame
					await get_tree().process_frame
				var rc := b.get_global_rect()
				_push_ui_click(rc.get_center())
				await get_tree().process_frame
				_remote_log("UI tiklandi: %s rect=%s mode=%d hiz=%.0f secili=%s" % [
					p[1], str(rc), input_mode, time_manager.get_time_scale(),
					str(selected_building_id)])
			else:
				_remote_log("UI buton BULUNAMADI: " + p[1])
		"shot":
			_remote_shot(p[1])
		"tileat":
			var tc := Vector2i(int(p[1]), int(p[2]))
			_remote_log("tile(%d,%d)=%d" % [tc.x, tc.y, world.get_cell_type(tc)])
		"save":
			save_game(p[1] if p.size() > 1 else "remote.json")
		"load":
			load_game(p[1] if p.size() > 1 else "remote.json")
		"dump":
			_dump_state()
		_:
			_remote_log("bilinmeyen komut: " + line)


func _remote_shot(rel_path: String) -> void:
	# Pencere arkada/minimize iken frame_post_draw askida kalabiliyor;
	# bunun yerine senkron cizim zorla ve hemen kopyala.
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(_remote_dir + rel_path)
		_remote_log("shot kaydedildi: " + rel_path)
	else:
		_remote_log("shot BASARISIZ: " + rel_path)


func _dump_state() -> void:
	var lines: Array[String] = []
	lines.append("seed=%d mode=%d hiz=%.1f secili_bina=%s" % [
		active_seed, input_mode, time_manager.get_time_scale(), str(selected_building_id)])
	lines.append("stockpile=" + str(stockpile.inventory))
	lines.append("jobs: pending=%d toplam=%d" % [job_manager.get_pending_count(), job_manager.get_job_count()])
	for j in job_manager.get_pending_jobs():
		lines.append("  is[P] tip=%d hedef=%s malzeme_bekler=%s" % [j.type, str(j.target_cell), str(j.needs_materials)])
	for c in colonists:
		if c.current_job != null:
			lines.append("  is[I] %s -> tip=%d hedef=%s" % [
				c.display_name, c.current_job.type, str(c.current_job.target_cell)])
	for i in range(colonists.size()):
		var c := colonists[i]
		var jt := -1
		if c.current_job != null:
			jt = c.current_job.type
		lines.append("kolonist[%d] %s pos=%s state=%d job_tip=%d tasiyor=%s wp=%d seg=%d" % [
			i, c.display_name, str(c.global_position.round()), c.state, jt,
			str(c.has_carried_item()), c._waypoints.size(), c._seg_index])
	lines.append("kesim_isaretleri=%s" % str(designated_harvest_cells))
	lines.append("insa_isaretleri=%s" % str(build_designation_cells))
	var agac: Array[String] = []
	var calı: Array[String] = []
	for o in world_objects:
		if o.object_type == WorldObject.ObjectType.TREE:
			agac.append(str(o.cell))
		elif o.object_type == WorldObject.ObjectType.BUSH:
			calı.append(str(o.cell))
	lines.append("agac_hucreleri=" + ",".join(agac))
	lines.append("cali_hucreleri=" + ",".join(calı))
	var f := FileAccess.open(_remote_dir + "state.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines))
		f.close()
		_remote_log("dump yazildi")


## Ekrandaki GERCEK butona sentetik tiklama (GUI katmani uzerinden).
func _find_ui_button(label: String) -> Button:
	var target := label.to_lower()
	var stack: Array[Node] = [mobile_hud]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is Button and ((n as Button).text.to_lower() == target
				or (n as Button).name.to_lower() == target):
			return n
	return null


func _push_ui_click(at_screen: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at_screen
	get_viewport().push_input(ev)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at_screen
	get_viewport().push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at_screen
	get_viewport().push_input(up)


## Depo icerigi paneli: her kaynak ayri satir, kaynak rengiyle.
func _update_resource_label() -> void:
	if res_panel == null:
		return
	for id: StringName in _res_rows:
		var row: Label = _res_rows[id]
		var amount := int(stockpile.inventory.get(id, 0))
		var def := ResourceDB.get_def(id)
		var nm := ResourceDB.display_name(id)
		if def != null and def.display_name_tr != "":
			nm = def.display_name_tr
		row.text = "%s: %d" % [nm, amount]
		row.add_theme_color_override(
			"font_color",
			Color(1, 1, 1, 0.55) if amount == 0 else Color(1, 0.98, 0.92)
		)


## Test/UI icin tek satir ozet.
func resource_summary_text() -> String:
	var parts: Array[String] = []
	for id: StringName in _res_rows:
		var row: Label = _res_rows[id]
		parts.append(row.text)
	return " | ".join(parts)


func _try_assign_idle_colonists() -> void:
	for c in colonists:
		if c.state != Colonist.State.IDLE or c.current_job != null:
			continue
		if _personal_intents.has(c):
			continue   # kisisel hareketi suruyor (depoya yurume vb.)
		if raid_active and (c.state == Colonist.State.FIGHTING or c.fleeing_until > _now_sec()):
			continue   # savas/kaç önceliği (Faz 6)
		if _try_start_personal_need(c):
			continue
		var job: Job = job_manager.try_assign_idle_colonist(c)
		if job != null:
			c.assign_job(job)


## Ihtiyac onceligi: true donerse bu frame normal is verilmez.
func _try_start_personal_need(c: Colonist) -> bool:
	if raid_active and raiders.size() > 0:
		return false   # akin sirasinda kisisel is durur; kac/savas oncelikli
	var action := c.request_personal_action(_is_night())
	match action:
		&"":
			return false
		&"eat":
			if not stockpile.has_resource(&"food"):
				# depoda yemek yok: ac kolonist icin en yakin caliyi OTO tasarlama.
				# Zincir: tasarim -> HARVEST -> yere duser -> HAUL -> depo ->
				# sonraki ihtiyac dongusunda yer. RimWorld tarzi tam otomasyon.
				_auto_designate_food_bush(c)
				return false
			var dest := stockpile.get_center_cell()
			if dest == Vector2i(-1, -1):
				return false
			if dest == world.world_to_cell(c.global_position):
				# zaten depoda: yerinde ye
				if stockpile.withdraw(&"food", 1) > 0:
					_personal_intents[c] = {"kind": &"eat"}
					c.start_eating(1.8)
					return true
				return false
			c.move_to_cell(dest)
			# B3: yemek YURUYUS BITINCE dusulur (atomik tuketim). Yol yuruyen
			# kolonist manuel emir/olum/load ile kesilirse depo etkilenmez;
			# eski kodda yoldan once dusulen yemek buharlasiyordu.
			if c.state == Colonist.State.MOVING:
				_personal_intents[c] = {"kind": &"eat"}
				return true
			return false
		&"sleep":
			# v1: yerinde uyur (yatak objesi sonraki faza)
			_personal_intents[c] = {"kind": &"sleep"}
			c.start_sleeping(4.0)
			return true
	return false


func _on_personal_action_finished(action: StringName, c: Colonist) -> void:
	_personal_intents.erase(c)


const MAX_AUTO_BUSH_DESIGNS := 2   # ayni anda kuyrukta bekleyen oto-yiyecek isi ustu

## Ac kolonist + bos depo: en yakin ulasilabilir caliyi oyuncu emri gibi tasarlar.
## Mekanizma yeniden kullanimi: HARVEST + HAUL zaten var; burada yalniz tetik var.
## Cift tasari engeli: mevcut tasarim listesi + is kuyrugu kontrolu.
func _auto_designate_food_bush(c: Colonist) -> void:
	var pending_harvest := 0
	for j in job_manager.get_pending_jobs():
		if j.type == Job.Type.HARVEST:
			pending_harvest += 1
	if pending_harvest >= MAX_AUTO_BUSH_DESIGNS:
		return   # yiyecek zinciri zaten calisiyor
	var cpos: Vector2 = c.global_position
	var bushes: Array = []
	for o in world_objects:
		if o.object_type == WorldObject.ObjectType.BUSH \
				and not (designated_harvest_cells as Array).has(o.cell) \
				and not _is_unreachable("harvest:" + str(o.cell)) \
				and job_manager.find_harvest_by_tree(o.cell) == null:
			bushes.append(o)
	bushes.sort_custom(func(a, b):
		return (a as Node2D).global_position.distance_squared_to(cpos) \
			< (b as Node2D).global_position.distance_squared_to(cpos))
	for o in bushes:
		var before := job_manager.get_job_count()
		_create_harvest_job(o)
		if job_manager.get_job_count() > before:
			designated_harvest_cells.append((o as WorldObject).cell)
			redraw_overlays()
			_remote_log("oto-forage: cali tasarim " + str((o as WorldObject).cell))
			return   # dongu basina bir tane: taskinligi onler


func _auto_create_haul_jobs() -> void:
	for item in world_items:
		var icell := world.world_to_cell(item.global_position)
		if _is_unreachable("haul:" + str(icell)):
			continue   # ulasilamaz esya: kisa sure boyunca is uretme (frame sikisi yok)
		var already_assigned := false
		for j in job_manager.get_pending_jobs():
			if j.type == Job.Type.HAUL and j.target_cell == icell:
				already_assigned = true
				break
		if not already_assigned:
			_create_haul_job(item)


# === CALLBACKS ===

func _on_colonist_arrived(c: Colonist) -> void:
	if c.current_job == null:
		# kisisel niyet varsa (depoya yemek icin yurume) burada tamamlanir.
		# B3: yemek VARINCA dusulur; depo bu arada bosaldiysa kimse zarar etmez.
		if _personal_intents.has(c) and (_personal_intents[c] as Dictionary).get("kind") == &"eat":
			_personal_intents.erase(c)
			if stockpile.withdraw(&"food", 1) > 0:
				c.start_eating(1.8)
			# yemek yok: niyet dustu, kolonist IDLE; sonraki dongude zincir yeniden kurulur
		return
	if c.current_job.type == Job.Type.MOVE:
		job_manager.complete_job(c.current_job)
		c.current_job = null
	elif c.current_job.type == Job.Type.HAUL:
		var haul_job: Job = c.current_job
		if not c.has_carried_item():
			# 1. durak: eşyanın yanına varıldı -> al, depoya yürü
			var ref: Variant = haul_job.haul_item_ref
			if ref != null and is_instance_valid(ref):
				var item := ref as WorldItem
				c.pickup_item(item.resource_id, item.amount)
				_remove_item(item)
				c.move_to_cell(haul_job.destination_cell)
			else:
				# eşya bu arada yok oldu: işi bırak, kilitlenme olmasın
				c.current_job = null
				job_manager.cancel_job(haul_job)
		else:
			# 2. durak: depoya varıldı -> teslim et (job_completed deposu yapar)
			c.current_job = null
			job_manager.complete_job(haul_job)
	else:
		# K1/B2: calisma SADECE hedefe gercekten ulasilmissa baslar. Kacis gibi
		# dis mudahaleler yol noktalarini ezer; artik mesafe dogrulanmadan
		# "uzaktan kesme/inşa/üretim" OLMAZ.
		var job_now := c.current_job
		var tcell: Vector2i = job_now.target_cell
		var ccell := world.world_to_cell(c.global_position)
		var near: bool = maxi(absi(tcell.x - ccell.x), absi(tcell.y - ccell.y)) <= 1
		if not near:
			c.current_job = null
			job_manager.cancel_job(job_now)   # rezerv iadesi sinyalde
			return
		if job_now.work_duration > 0.0:
			c.start_working()


func _on_colonist_work_done(c: Colonist) -> void:
	if c.current_job != null:
		var job: Job = c.current_job
		c.current_job = null
		if job.type == Job.Type.HARVEST:
			# TD-24: hedef bu arada silinmis olabilir (load/iptal) -> freed cast yasağı
			var tref: Variant = job.harvest_target
			if tref != null and is_instance_valid(tref):
				var obj := tref as WorldObject
				_spawn_item(job.output_resource_id, job.output_amount, obj.cell)
				_remove_object(obj)
				designated_harvest_cells.erase(obj.cell)
		elif job.type == Job.Type.BUILD:
			_complete_build(job.target_cell, job.building_id)
			build_designation_cells.erase(job.target_cell)
		elif job.type == Job.Type.PRODUCE:
			# rezerve girdiler harcandi; cikti depoya girer
			stockpile.deposit(job.produces_id, job.produces_amount)
		job_manager.complete_job(job)
		redraw_overlays()


func _on_job_completed(job: Job) -> void:
	if job.type == Job.Type.HAUL and job.assigned_colonist != null:
		var c: Colonist = job.assigned_colonist
		if c.has_carried_item():
			var item: Dictionary = c.drop_carried()
			# hedef hucreye yukle; doluysa genel havuza dagit
			var dest: Vector2i = job.destination_cell
			if dest == Vector2i(-1, -1) or not stockpile.deposit_to(dest, item["id"], int(item["amount"])):
				stockpile.deposit(item["id"], int(item["amount"]))


## Iptal edilen is rezerv yaptiysa depoya iade eder.
func _on_job_cancelled(job: Job) -> void:
	if job.reserved:
		for id: StringName in job.cost:
			stockpile.deposit(id, int(job.cost[id]))
		job.reserved = false


func _complete_build(cell: Vector2i, building_id: StringName) -> void:
	_apply_building(building_id, cell)
	built_buildings.append({"id": building_id, "cell": cell})   # Faz 4 kaydi


## Binanin dunya taraf etkileri (tile + kayit listeleri).
func _apply_building(building_id: StringName, cell: Vector2i) -> void:
	match building_id:
		&"floor":
			world.set_cell_type(cell, WorldGrid.TileType.WOOD_FLOOR)
		&"dam":
			world.set_cell_type(cell, WorldGrid.TileType.DAM)
		&"stairs":
			world.set_cell_type(cell, WorldGrid.TileType.STAIRS)
		&"workshop":
			world.set_cell_type(cell, WorldGrid.TileType.WORKSHOP)
			if cell not in workshop_cells:
				workshop_cells.append(cell)
		&"stockpile":
			# B5: "Depo" artik depolama ALANI acar; eski kod dal yoklugundan
			# default'a dusup tas duvar örüyordu.
			world.set_cell_type(cell, WorldGrid.TileType.WOOD_FLOOR)
			stockpile.add_cell(cell)
		_:
			world.set_cell_type(cell, WorldGrid.TileType.STONE_WALL)


func _on_speed_changed(_scale: float) -> void:
	_update_time_label()


func _update_time_label() -> void:
	if mobile_hud != null:
		mobile_hud.set_speed_ui(time_manager.get_speed())
	if time_label == null:
		return
	var label_text: String
	if time_manager.is_paused():
		label_text = "PAUSED"
	else:
		match time_manager.get_speed():
			TimeManager.Speed.X1: label_text = "1x"
			TimeManager.Speed.X2: label_text = "2x"
			TimeManager.Speed.X3: label_text = "3x"
			_: label_text = "1x"
	time_label.text = label_text


func _on_bar_clicked(c: Colonist) -> void:
	bar.click_colonist(c)


# === HUD CALLBACKS ===

func _on_hud_speed(speed: int) -> void:
	time_manager.set_speed(speed)
	_update_time_label()


func _on_hud_mode(mode: int) -> void:
	_set_input_mode(mode)


func _on_hud_building(building_id: StringName) -> void:
	selected_building_id = building_id
	_refresh_ui_state()


func _on_hud_save() -> void:
	save_game("manual.json")
	if autosave_label != null:
		autosave_label.text = "kaydedildi (manuel)"


func _on_hud_load() -> void:
	if load_game("manual.json"):
		if autosave_label != null:
			autosave_label.text = "yuklendi (manuel)"
	else:
		if autosave_label != null:
			autosave_label.text = "yuklenecek kayit yok"


# === SPAWN / REMOVE ===

func _spawn_item(resource_id: StringName, amount: int, cell: Vector2i) -> void:
	var item := WorldItem.new()
	item.setup(resource_id, amount, cell, world)
	item.set_display_color(ResourceDB.color_for(resource_id))   # TD-05: renk .tres'ten
	items_root.add_child(item)
	world_items.append(item)


func _remove_item(item: WorldItem) -> void:
	world_items.erase(item)
	item.queue_free()


func _remove_object(obj: WorldObject) -> void:
	world.set_cell_blocked(obj.cell, false)
	world_objects.erase(obj)
	removed_object_cells.append(obj.cell)   # Faz 4: fark kaydi (save)
	obj.queue_free()


func _current_selection() -> Variant:
	for c in colonists:
		if c.selected:
			return c
	return null


# === OVERLAY (en ust gorsel katman) ===

## Dunya uzeri isaretler OverlayLayer'da cizilir; game sadece veriyi tutar.
func redraw_overlays() -> void:
	if overlay != null:
		overlay.queue_redraw()


func drag_preview_start() -> Vector2:
	if _is_dragging:
		return _screen_to_world_pos(_drag_start)
	if _touch_rect_active:
		return _touch_rect_start_world
	return Vector2.ZERO


func drag_preview_end() -> Vector2:
	if _is_dragging:
		return get_global_mouse_position()
	if _touch_rect_active:
		return _touch_rect_cur_world
	return Vector2.ZERO


# === SAVE / LOAD (Faz 4) ===
# Felsefe: dunya seed ile DETERMINISTIK uretildigi icin harita kaydedilmez;
# yalnizca oyuncunun DEGISTIRDIKLERI + koloni durumu kaydedilir.
# Kesilen agaclar "removed_object_cells", yapilanlar "buildings".

## B7: rezerv edilmis (depodan dusulmus, isi hala suruyor) malzeme toplami.
func _sum_reserved_costs() -> Dictionary:
	var out: Dictionary = {}
	for j in job_manager.all_jobs():
		if j.reserved:
			for id: StringName in j.cost:
				out[id] = int(out.get(id, 0)) + int(j.cost[id])
	return out

func save_game(path: String) -> Dictionary:
	var data := {
		"save_version": SAVE_VERSION,
		"seed": active_seed,
		"time_speed": time_manager.get_speed(),
		# B7: dunya saati + periyot sayaçlari (yuklemede zaman atlamasin)
		"day_time": day_time,
		"day_count": day_count,
		"migration_timer": _migration_timer,
		"raid_timer": RAID_PERIOD if raid_active else _raid_timer,
		# B7: rezervli islerin malzemesi depodan dusulmus durumda; load'da
		# isler yeniden kurulup TEKRAR rezerve edecegi icin toplam kaydedilir.
		"reserved_materials": _sum_reserved_costs(),
		"colonists": [],
		"stockpile": stockpile.to_dict(),
		"removed_object_cells": [],
		"buildings": [],
		"resources_on_ground": [],
		"designations": {
			"harvest": [],
			"build": [],
		},
	}
	for c in colonists:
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
			"cell": [world.world_to_cell(c.global_position).x, world.world_to_cell(c.global_position).y],
			"body_color": c.body_color.to_html(false),
			"needs": c.needs.to_dict(),
			"carried": carr,
			"hp": c.hp,
			"brave": c.brave,
			"traits": trait_arr,
			"skills": c.skills.duplicate(true),
		})
	for cell in removed_object_cells:
		data["removed_object_cells"].append([cell.x, cell.y])
	for b in built_buildings:
		var bc: Vector2i = b["cell"]
		data["buildings"].append({"id": str(b["id"]), "cell": [bc.x, bc.y]})
	for it in world_items:
		var ic := world.world_to_cell(it.global_position)
		data["resources_on_ground"].append({
			"id": str(it.resource_id), "amount": it.amount, "cell": [ic.x, ic.y],
		})
	data["designations"]["harvest"] = _cells_to_arrays(designated_harvest_cells)
	data["designations"]["build"] = _cells_to_arrays(build_designation_cells)

	var abs_path := _save_dir_abs() + path if not path.is_absolute_path() else path
	var file := FileAccess.open(abs_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
		_remote_log("SAVE ok: %s" % abs_path)
	return data


## v1 -> v2 gecisi (A04): kolonist kimlik/saglik/karakterlik alanlari yoksa
## default ile doldurulur.
##  - id: kayitta yoktu -> sirali yeni kimlik (1..N)
##  - hp: kayitta yoktu -> tam saglik (v0.1'de hasar save arasinda tasinmiyordu)
##  - brave: kayitta yoktu -> DETERMINISTIK false (eski yuklemede rastgele zar
##    atiliyordu; TD-26 bunu hata sayar)
##  - traits/skills: gelecek sistemlerin bos slotlari
func _migrate_save_v1_to_v2(data: Dictionary) -> void:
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


func load_game(path: String) -> bool:
	var abs_path := _save_dir_abs() + path if not path.is_absolute_path() else path
	var file := FileAccess.open(abs_path, FileAccess.READ)
	if not file:
		_remote_log("LOAD HATA: dosya yok " + abs_path)
		return false
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	file.close()
	if err != OK:
		_remote_log("LOAD HATA: json parse")
		return false
	var data: Dictionary = json.data
	var ver := int(data.get("save_version", 0))
	if ver > SAVE_VERSION:
		_remote_log("LOAD HATA: dosya surumu yeni (%d)" % ver)
		return false
	# Eski surumler once guncel semaya tasinir (eksik alanlara default).
	if ver < SAVE_VERSION:
		match ver:
			1: _migrate_save_v1_to_v2(data)
			_:
				pass   # bilinmeyen eski surum: alan .get defaultlariyla devam

	_clear_dynamic_entities()

	# kimlik sayaci kayittaki en buyuk id'nin ustunden devam eder (TD-26)
	var max_id := 0

	# 1) dunyayi ayni seed ile yeniden uret (tepe/nehir/agac yerlesimi birebir)
	_generate_world(int(data.get("seed", -1)))

	# 2) kesilen dogal nesneleri kaldir
	for arr in data.get("removed_object_cells", []):
		var rc := Vector2i(int(arr[0]), int(arr[1]))
		var obj := _get_tree_at(rc)
		if obj == null:
			for o in world_objects:
				if (o as WorldObject).cell == rc:
					obj = o
					break
		if obj != null:
			_remove_object(obj)   # B8: hucre zaten burada listeye eklenir; cift append yok

	# 3) yapilan binalar
	for b in data.get("buildings", []):
		var bid := StringName(str(b["id"]))
		var bc := Vector2i(int(b["cell"][0]), int(b["cell"][1]))
		_apply_building(bid, bc)
		built_buildings.append({"id": bid, "cell": bc})

	# 4) depo (hucreler + doluluk + envanter)
	if data.has("stockpile"):
		stockpile = StockpileZone.new()
		stockpile.from_dict(data["stockpile"])
		redraw_overlays()

	# 4.5) B7: rezerv iadesi. Adim 7'de isaretler yeniden is kuracak ve kurulan
	# her is yeniden rezerve edecek; kayitta dusulmus malzemeyi simdi geri koyarak
	# cift odeme/buhasma engellenir.
	for rid: String in data.get("reserved_materials", {}):
		var ramt := int(data["reserved_materials"][rid])
		if ramt > 0:
			stockpile.deposit(StringName(rid), ramt)

	# 5) yerdeki esyalar
	for r in data.get("resources_on_ground", []):
		_spawn_item(
			StringName(str(r["id"])), int(r["amount"]),
			Vector2i(int(r["cell"][0]), int(r["cell"][1]))
		)

	# 6) kolonistler
	for cd in data.get("colonists", []):
		var cc: Array = cd["cell"]
		var col := _spawn_colonist(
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
			# B7/B4: tasiMA isi kaydedilmedigi icin zincir kopuk kalirdi; esya
			# kolonistin ayaklarina birakilir, normal HAUL zinciri devralir.
			_spawn_item(
				StringName(str(carr["id"])), int(carr["amount"]),
				Vector2i(int(cc[0]), int(cc[1]))
			)
	_next_colonist_id = max_id + 1

	# 7) tasarilar + islerin canlanmasi
	designated_harvest_cells.assign(_arrays_to_cells(data.get("designations", {}).get("harvest", [])))
	build_designation_cells.assign(_arrays_to_cells(data.get("designations", {}).get("build", [])))
	_confirm_harvest_designations()
	_confirm_build_designations()

	# 8) zaman + B7: dunya saati ve periyot sayaçlari geri yüklenir
	day_time = float(data.get("day_time", 0.35))
	day_count = int(data.get("day_count", 1))
	_migration_timer = float(data.get("migration_timer", MIGRATION_PERIOD))
	_raid_timer = float(data.get("raid_timer", RAID_FIRST))
	time_manager.set_speed(data.get("time_speed", TimeManager.Speed.X1))
	_update_time_label()
	camera.global_position = world.cell_to_world(world.world_to_cell(colonists[0].global_position)) \
		if colonists.size() > 0 else Vector2.ZERO
	redraw_overlays()
	_remote_log("LOAD ok: v%d seed=%d kolonist=%d" % [
		ver, active_seed, colonists.size()])
	return true


## Yukleme oncesi dinamik her seyi temizler (dunya haritasi haric).
func _clear_dynamic_entities() -> void:
	job_manager.reset()
	colonists.clear()
	for c in colonists_root.get_children():
		c.queue_free()
	world_objects.clear()
	for o in objects_root.get_children():
		o.queue_free()
	world_items.clear()
	for it in items_root.get_children():
		it.queue_free()
	designated_harvest_cells.clear()
	build_designation_cells.clear()
	removed_object_cells.clear()
	built_buildings.clear()
	workshop_cells.clear()
	_personal_intents.clear()
	_last_spawn_cell = Vector2i.ZERO
	bar.clear_all()


func _cells_to_arrays(cells: Array[Vector2i]) -> Array:
	var out: Array = []
	for c in cells:
		out.append([c.x, c.y])
	return out


func _arrays_to_cells(arr: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for a in arr:
		out.append(Vector2i(int(a[0]), int(a[1])))
	return out
