class_name WeatherLayer
extends CanvasLayer

## FAZ 7: Hava atmosfer katmani — YALNIZCA gorsel (roadmap: tarim oncusu degil,
## ihtiyac/is hizina ETKISI YOK; hicbir mekanik okumaz).
##
## Katman sirasi: CanvasLayer layer=0 -> normal canvas ogelerinin (dunya,
## OverlayLayer) ustunde, HUD CanvasLayer'inin (layer=1) altinda cizer.
##
## Butce notu (mobil hedef, GDD 7.2 ruhunda): damla basina node YOK; tum
## damlalar iki Packed dizide yasar ve her frame TEK queue_redraw ile cizilir.
## Damla sayisi MAX_DROPS ile sinirli (<=200), yeni doku olusturulmaz.
##
## Dongu: seeded RNG ile acik hava (90-180 sn) <-> yagmur (40-80 sn) devri.
## Yogunluk FADE_SEC icinde rampalanir (gorsel pop yok). force_weather test/
## debug icin donguyu kisa bir pencere boyunca elinde tutar.

signal weather_changed(raining: bool)

enum WeatherState { CLEAR, RAIN }

const LAYER_INDEX := 0          # HUD=1'in alti; dunya varsayilan canvas'in ustu
const CLEAR_MIN_SEC := 90.0
const CLEAR_MAX_SEC := 180.0
const RAIN_MIN_SEC := 40.0
const RAIN_MAX_SEC := 80.0
const FADE_SEC := 3.0           # yogunluk 0..1 tam rampa suresi
const FORCE_HOLD_SEC := 10.0    # force_weather sonrasi manuel dongu penceresi

var is_raining: bool = false
var intensity: float = 0.0      # 0 = acik hava, 1 = saganak (test gorunur alan)
var _rng := RandomNumberGenerator.new()
var _state_left := 0.0
var _manual_hold := 0.0
var _field: RainField = null


func setup(seed_value: int) -> void:
	# Dunya seed'i ile deterministik baslangic; add_child'ten ONCE cagrilir.
	layer = LAYER_INDEX   # HUD(layer=1) alti; dunya canvas'inin ustu
	_rng.seed = seed_value
	is_raining = false
	intensity = 0.0
	_manual_hold = 0.0
	_state_left = _pick_duration(false)
	if _field == null:
		_field = RainField.new()
		_field.rain_seed = seed_value + 1
		add_child(_field)


## Test/debug: hava durumunu el ile sabitle; FORCE_HOLD_SEC sonra rastgele
## dongu kendiliginden devam eder (en basit testlenebilir tasarim).
func force_weather(raining: bool) -> void:
	_set_raining(raining)
	_state_left = _pick_duration(raining)
	_manual_hold = FORCE_HOLD_SEC


func _process(delta: float) -> void:
	_advance(delta)


## Tek noktadan durum makinesi ilerleyisi; testler dogrudan da cagirabilir.
func _advance(delta: float) -> void:
	if _manual_hold > 0.0:
		_manual_hold -= delta   # manuel pencere: rastgele donus askida
	else:
		_state_left -= delta
		if _state_left <= 0.0:
			_set_raining(not is_raining)
			_state_left = _pick_duration(is_raining)

	var target := 1.0 if is_raining else 0.0
	intensity = move_toward(intensity, target, delta / FADE_SEC)
	if _field != null:
		_field.set_intensity(intensity)


func _set_raining(raining: bool) -> void:
	if raining == is_raining:
		return
	is_raining = raining
	weather_changed.emit(raining)


func _pick_duration(raining: bool) -> float:
	if raining:
		return _rng.randf_range(RAIN_MIN_SEC, RAIN_MAX_SEC)
	return _rng.randf_range(CLEAR_MIN_SEC, CLEAR_MAX_SEC)


## Damla alani: node'suz yagmur. Tum damlalar Packed dizilerde; her frame tek
## draw cagrisi. CanvasLayer kendi koordinat uzayinda oldugu icin yagmur
## kameradan bagimsiz ekran-alaninda yagar (dogal ve ucuz).
class RainField extends Node2D:

	const MAX_DROPS := 180         # <=200 mobil butcesi: tek draw_line dongusu
	const DROP_SPEED_MIN := 420.0  # px/s dikey dusus
	const DROP_SPEED_MAX := 640.0
	const DROP_LEN_MIN := 10.0     # iz uzunlugu (px)
	const DROP_LEN_MAX := 18.0
	const DROP_SLANT_X := 90.0     # hafif yan ruzgar (px/s)
	const STROKE_WIDTH := 1.2
	const RAIN_COLOR := Color(0.75, 0.82, 0.95)
	const RAIN_ALPHA := 0.38

	var rain_seed: int = 0
	var intensity: float = 0.0

	var _rng := RandomNumberGenerator.new()
	var _pos := PackedVector2Array()
	var _speed := PackedFloat32Array()
	var _len := PackedFloat32Array()
	var _extent := Vector2.ZERO


	func set_intensity(v: float) -> void:
		intensity = v


	func _ready() -> void:
		_extent = get_viewport_rect().size
		_rng.seed = rain_seed
		_pos.resize(MAX_DROPS)
		_speed.resize(MAX_DROPS)
		_len.resize(MAX_DROPS)
		for i in range(MAX_DROPS):
			_pos[i] = Vector2(
				_rng.randf_range(0.0, maxf(1.0, _extent.x)),
				_rng.randf_range(0.0, maxf(1.0, _extent.y)))
			_speed[i] = _rng.randf_range(DROP_SPEED_MIN, DROP_SPEED_MAX)
			_len[i] = _rng.randf_range(DROP_LEN_MIN, DROP_LEN_MAX)


	func _process(delta: float) -> void:
		if intensity <= 0.0:
			visible = false
			return
		visible = true
		var span_y := _extent.y + DROP_LEN_MAX
		var span_x := _extent.x + DROP_LEN_MAX
		for i in range(MAX_DROPS):
			var p := _pos[i]
			p.y += _speed[i] * delta
			p.x += DROP_SLANT_X * delta
			if p.y > span_y:
				p.y -= span_y
			p.x = fposmod(p.x, span_x)
			_pos[i] = p
		queue_redraw()


	func _draw() -> void:
		var n := int(MAX_DROPS * clampf(intensity, 0.0, 1.0))
		if n <= 0:
			return
		var col := RAIN_COLOR
		col.a = RAIN_ALPHA * intensity
		for i in range(n):
			# izler hiz vektoru yonunde: dogal egik yagmur
			var dir := Vector2(DROP_SLANT_X, _speed[i]).normalized()
			draw_line(_pos[i], _pos[i] + dir * _len[i], col, STROKE_WIDTH)
