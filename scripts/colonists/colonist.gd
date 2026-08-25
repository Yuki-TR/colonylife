class_name Colonist
extends Node2D

enum State {
	IDLE,
	MOVING,
	WORKING,
	EATING,
	SLEEPING,
	FIGHTING,
}

signal selected_changed(is_selected: bool, who: Node)
signal arrived_at_target()
signal move_failed()   # K1: yol bulunamadi; "vardi" ile karismasin diye ayri sinyal
signal work_completed()
signal personal_action_finished(action: StringName)
signal critical_need(kind: StringName)
signal died(who: Node)
signal damaged(who: Node, amount: float)   # B08: event bus icin sim sinyali

const SPRITE_IDLE: Texture2D = preload("res://assets/tiles/colonist_idle.png")
const SPRITE_WALK_0: Texture2D = preload("res://assets/tiles/colonist_walk_0.png")
const SPRITE_WALK_1: Texture2D = preload("res://assets/tiles/colonist_walk_1.png")
const ANIM_FRAME_TIME: float = 0.18
const WALK_BOB_PX: float = 2.0
const EAT_RATE: float = 25.0   # saniyede artan hunger
const SLEEP_RATE: float = 20.0  # saniyede artan rest

@export var move_speed: float = 96.0
@export var display_name: String = "Settler"
# TD-27/A05: simülasyon kalp atışı game'den gelir (TimeManager ölçekli dt; pause=0).
# Gece çarpanı ARTIK TEK ALANA bağlanmaz: yalnızca İŞ verimliliği yavaşlar;
# ihtiyaç/hareket/savaş gece tam hızda akar.
@export var simulation_delta: float = 0.0        # ölçekli dt (saniye)
@export var work_speed_modifier: float = 1.0     # gece ~0.7, şafak 0.85, gündüz 1.0
@export var move_speed_modifier: float = 1.0
@export var need_rate_modifier: float = 1.0
@export var body_color: Color = Color(0.95, 0.85, 0.80)
@export var outline_color: Color = Color(0.18, 0.18, 0.22)
@export var eye_color: Color = Color(0.05, 0.05, 0.05)
@export var selection_color: Color = Color(1.0, 0.85, 0.40, 0.95)
@export var body_size: float = 24.0
@export var click_radius: float = 18.0

var state: State = State.IDLE
var selected: bool = false
var current_job: Job = null
var needs: ColonistNeeds = ColonistNeeds.new()
var carried_item: Dictionary = {}  # {"id": StringName, "amount": int}

# Kalici kimlik (save v2): game'deki tekil sayactan alinir; save/load ve ilerideki
# aile/iliski sistemleri bu id uzerinden calisir (TD-26).
var colonist_id: int = 0

# Gelecek sistemler icin veri slotlari (save v2 tasiyor; simdilik etkisiz):
# - traits: J-milestone ozellikleri (&"hardworking" gibi)
# - skills: beceri_id -> {"level": int, "xp": float} (Milestone C is skorlamasi)
var traits: Array[StringName] = []
var skills: Dictionary = {}

# FAZ 6: savas
const HP_MAX := 100.0
var hp := HP_MAX
var brave := false            # raid'de kacmak yerine savasanlar
var fleeing_until := 0.0      # kacma kararının korundugu süre (game saati)
var _fight_target: Node = null
var _attack_cd := 0.0

var _world: WorldGrid
var _waypoints: PackedVector2Array = PackedVector2Array()
var _seg_index: int = 0
var _seg_progress: float = 0.0
var _anim_time: float = 0.0
var _walk_frame: int = 0


func initialize(world: WorldGrid, start_cell: Vector2i) -> void:
	_world = world
	global_position = world.cell_to_world(start_cell)


func post_init_name(default_name: String) -> void:
	if display_name == "" or display_name == "Settler":
		display_name = default_name


func select() -> void:
	if selected:
		return
	selected = true
	queue_redraw()
	selected_changed.emit(true, self)


func deselect() -> void:
	if not selected:
		return
	selected = false
	queue_redraw()
	selected_changed.emit(false, self)


func toggle_select() -> void:
	selected = not selected
	queue_redraw()
	selected_changed.emit(selected, self)


func contains_world_point(world_point: Vector2) -> bool:
	# cizim lift ile yukarida; hit-testi de gorsel konumda yap
	var lift := 0.0
	if _world != null:
		lift = _world.elev_lift_px(_world.world_to_cell(global_position))
	return (world_point - (global_position - Vector2(0, lift))).length() <= click_radius


func move_to_cell(target_cell: Vector2i) -> void:
	if _world == null:
		push_error("Colonist için WorldGrid ayarlanmamış.")
		return

	var start_cell := _world.world_to_cell(global_position)
	var smooth: PackedVector2Array = _world.get_smooth_path(start_cell, target_cell)
	if smooth.size() <= 1:
		# K1: yol yok -> move_failed; artik "vardin" sinyali SAHTE cikmaz.
		_stop_moving(false)
		return

	_waypoints = smooth
	var first: Vector2 = _waypoints[0]
	if global_position.distance_squared_to(first) < 1.0:
		_seg_index = 1
	else:
		_waypoints = PackedVector2Array([global_position]) + _waypoints
		_seg_index = 1
	_seg_progress = 0.0
	state = State.MOVING


func assign_job(job: Job) -> void:
	current_job = job
	job.start_work()
	move_to_cell(job.target_cell)


func start_working() -> void:
	state = State.WORKING


func finish_work() -> void:
	state = State.IDLE
	# ÖNEMLI: sinyal, isleyici current_job'i okuyabil diye null'lamadan ÖNCE.
	work_completed.emit()
	current_job = null


func cancel_current_job() -> void:
	current_job = null
	_stop_moving()


## Iptal modu gibi dis müdahaleler için: hasar al ve olüm kontrol et.
func take_damage(dmg: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - dmg)
	queue_redraw()
	damaged.emit(self, dmg)
	if hp <= 0.0:
		died.emit(self)


func start_fighting(target: Node) -> void:
	if hp <= 0.0 or current_job != null:
		return
	_fight_target = target
	state = State.FIGHTING
	queue_redraw()


## Manuel emir gibi dis mudahalelerde savas hedefini temizler (B11: oluyu referans artigi).
func clear_combat() -> void:
	_fight_target = null


func is_dead() -> bool:
	return hp <= 0.0


## Yaklasik bulundugu hucre (test/hedefleme icin).
func get_cell_approx() -> Vector2i:
	if _world != null:
		return _world.world_to_cell(global_position)
	return Vector2i.ZERO


func pickup_item(resource_id: StringName, amount: int) -> void:
	carried_item = {"id": resource_id, "amount": amount}


func drop_carried() -> Dictionary:
	var item := carried_item.duplicate()
	carried_item = {}
	return item


func has_carried_item() -> bool:
	return not carried_item.is_empty()


# === KİŞİSEL EYLEM (Job'sız yeme/uyuma) ===

var personal_action: StringName = &""   # &"", &"eat", &"sleep"
var _action_elapsed: float = 0.0
var _action_duration: float = 0.0


func _init() -> void:
	needs.critical_need.connect(
		func(kind: StringName) -> void: critical_need.emit(kind)
	)


## İhtiyaç eşiklerine gore oneri: kritikse once onlar.
## is_night: game gun/gece bilgisini parametreyle asagi gecirir (signal gerekmez).
func request_personal_action(is_night: bool = false) -> StringName:
	if needs.hunger < ColonistNeeds.THRESHOLD_CRITICAL:
		return &"eat"
	if needs.rest < ColonistNeeds.THRESHOLD_CRITICAL:
		return &"sleep"
	if needs.is_hungry():
		return &"eat"
	# FAZ 7: geceyse daha tok esikle uyku tercihi (oyuncu emri yine ustunlukte:
	# bu oneri yalniz IDLE koloniste, niyet sistemi uzerinden uygulanir)
	if is_night and needs.wants_night_sleep():
		return &"sleep"
	if needs.is_tired():
		return &"sleep"
	return &""


func start_eating(duration: float = 2.0) -> void:
	_begin_personal_action(&"eat", duration)


func start_sleeping(duration: float = 5.0) -> void:
	_begin_personal_action(&"sleep", duration)


## Yalnizca bos kolonist icin: is/moving/working sirasinda baslatilmaz.
func _begin_personal_action(action: StringName, duration: float) -> void:
	if current_job != null:
		return
	if state != State.IDLE:
		return
	personal_action = action
	_action_elapsed = 0.0
	_action_duration = max(duration, 0.01)
	state = State.EATING if action == &"eat" else State.SLEEPING
	queue_redraw()


func _finish_personal_action() -> void:
	var finished := personal_action
	personal_action = &""
	_action_elapsed = 0.0
	_action_duration = 0.0
	state = State.IDLE
	queue_redraw()
	personal_action_finished.emit(finished)


func _physics_process(delta: float) -> void:
	# TD-27: delta artık game_time_scale ile ÇARPILMAZ; ölçekli kalp atışı
	# simulation_delta olarak gelir. Modifier'lar yalnızca kendi alanına girer.
	var dt: float = simulation_delta
	if dt <= 0.0:
		return

	needs.tick(dt * need_rate_modifier)

	if state == State.WORKING:
		if current_job != null:
			var done := current_job.tick_work(dt * work_speed_modifier)
			queue_redraw()
			if done:
				finish_work()
		return

	if state == State.EATING or state == State.SLEEPING:
		_action_elapsed += dt
		if state == State.EATING:
			needs.eat(EAT_RATE * dt * need_rate_modifier)
		else:
			needs.sleep(SLEEP_RATE * dt * need_rate_modifier)
		queue_redraw()
		if _action_elapsed >= _action_duration:
			_finish_personal_action()
		return

	# FAZ 6: savas — hedefe yaklas ve vur
	if state == State.FIGHTING:
		_attack_cd -= dt
		var tref: Variant = _fight_target
		if tref == null or not is_instance_valid(tref):
			state = State.IDLE
			_fight_target = null
			return
		var tgt := tref as Node2D
		var dist := global_position.distance_to(tgt.global_position)
		if dist > 40.0:
			if _attack_cd <= 0.0 and _world != null:
				move_to_cell(_world.world_to_cell(tgt.global_position))
				_attack_cd = 0.45
		elif _attack_cd <= 0.0 and tgt.has_method("take_damage"):
			tgt.call("take_damage", 8.0)
			_attack_cd = 1.0
		return

	if state != State.MOVING:
		return

	if _seg_index >= _waypoints.size():
		_stop_moving()
		return

	var a: Vector2 = _waypoints[_seg_index - 1]
	var b: Vector2 = _waypoints[_seg_index]
	var seg_len: float = a.distance_to(b)
	if seg_len <= 0.001:
		_seg_index += 1
		_seg_progress = 0.0
		return

	var step: float = move_speed * dt * move_speed_modifier
	_seg_progress += step

	# yürüme animasyonu (2 kare zıplama)
	_anim_time += dt
	if _anim_time >= ANIM_FRAME_TIME:
		_anim_time = 0.0
		_walk_frame = (_walk_frame + 1) % 2
		queue_redraw()

	while _seg_progress >= seg_len and _seg_index < _waypoints.size() - 1:
		_seg_progress -= seg_len
		_seg_index += 1
		a = _waypoints[_seg_index - 1]
		b = _waypoints[_seg_index]
		seg_len = a.distance_to(b)
		if seg_len <= 0.001:
			_seg_index += 1
			_seg_progress = 0.0
			return

	var t: float = clamp(_seg_progress / max(seg_len, 0.001), 0.0, 1.0)
	global_position = a.lerp(b, t)

	if _seg_index >= _waypoints.size() - 1 and t >= 1.0:
		global_position = _waypoints[_waypoints.size() - 1]
		_stop_moving()


## reached=false yalnizca "yol bulunamadi/vazgecildi" demektir (K1).
func _stop_moving(reached: bool = true) -> void:
	state = State.IDLE
	_waypoints = PackedVector2Array()
	_seg_index = 0
	_seg_progress = 0.0
	_anim_time = 0.0
	queue_redraw()
	if reached:
		arrived_at_target.emit()
	else:
		move_failed.emit()


func _draw() -> void:
	# 2.5D: bulundugu hucre yuksekligi kadar yukari ciz (zemine otursun)
	if _world != null:
		draw_set_transform(Vector2(0, -_world.elev_lift_px(_world.world_to_cell(global_position))))
	if selected:
		draw_arc(
			Vector2.ZERO,
			click_radius + 2.0,
			0.0,
			TAU,
			32,
			selection_color,
			3.0,
			true
		)
		# secili kolonistin adi basinda
		var font := ThemeDB.fallback_font
		draw_string(
			font,
			Vector2(-40.0, -click_radius - 6.0),
			display_name,
			HORIZONTAL_ALIGNMENT_CENTER,
			80.0,
			10,
			Color(1, 1, 1, 0.95)
		)

	# FAZ 6: saglik barı (hasarli ise)
	if hp < HP_MAX:
		var bw := body_size
		var ratio: float = clamp(hp / HP_MAX, 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, -click_radius - 12.0, bw, 4.0), Color(0.15, 0.1, 0.08), true)
		draw_rect(Rect2(-bw * 0.5, -click_radius - 12.0, bw * ratio, 4.0),
			Color(0.85, 0.2, 0.15) if ratio < 0.35 else Color(0.3, 0.85, 0.3), true)

	var tex: Texture2D = SPRITE_IDLE
	if state == State.MOVING and _walk_frame == 1:
		tex = SPRITE_WALK_0

	var bob := -WALK_BOB_PX if (state == State.MOVING and _walk_frame == 0) else 0.0
	var offset := Vector2(
		-tex.get_width() * 0.5,
		-tex.get_height() * 0.5 + bob
	)
	draw_texture(tex, offset)

	if state == State.WORKING:
		draw_rect(Rect2(-body_size * 0.5, -body_size * 0.5 - 8.0, body_size, 3.0), outline_color, true)
		if current_job != null and current_job.work_duration > 0.0:
			var progress: float = clamp(
				current_job.work_elapsed / current_job.work_duration, 0.0, 1.0
			)
			draw_rect(
				Rect2(-body_size * 0.5, -body_size * 0.5 - 8.0, body_size * progress, 3.0),
				Color(0.3, 0.9, 0.4),
				true
			)
	elif state == State.EATING or state == State.SLEEPING:
		var col: Color = Color(0.95, 0.6, 0.25) if state == State.EATING else Color(0.35, 0.55, 0.9)
		draw_rect(Rect2(-body_size * 0.5, -body_size * 0.5 - 8.0, body_size, 3.0), outline_color, true)
		var prog: float = clamp(_action_elapsed / max(_action_duration, 0.001), 0.0, 1.0)
		draw_rect(
			Rect2(-body_size * 0.5, -body_size * 0.5 - 8.0, body_size * prog, 3.0),
			col,
			true
		)
