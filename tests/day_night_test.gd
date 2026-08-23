extends SceneTree

# Faz 7 Environment testi:
# 1) gun ilerleyisi (TimeManager olcegiyle) + pause kilidi + gun sarmali
# 2) gokyuzu rengi cipalari (ogle/gece) + sureklilik (sicrama yok)
# 3) gece is faktoru (ogle 1.0, gece < 1.0)
# 4) gece uyku tercihi: esik mantigi (unit) + niyet sistemi uzerinden davranis
# 5) hava sistemi: zorla yagmur/kuraklik, alpha rampasi, uzun donem dongu sagligi
# 6) sahne dumani: yagmur + gece altinda 60 frame, kolonist durumlar gecerli

const NIGHT_TIME := 0.95   # _is_night() araliginda (>= 0.88)
const NOON_TIME := 0.50
const DAY_TIME_DEFAULT := 0.35
const REST_JUST_UNDER_NIGHT := 54.0   # REST_NIGHT_THRESHOLD(55) hemen alti
const REST_JUST_OVER_NIGHT := 56.0    # esik hemen ustu
const REST_MID := 45.0                # 30 ile 55 arasi: gunduz uyumaz, gece uyur


func _wait_state(c: Colonist, target: int, max_frames: int) -> bool:
	var i := 0
	while c.state != target and i < max_frames:
		await physics_frame
		i += 1
	return c.state == target


## Color'un length()'i yoktur; RGB uzakligini elle hesaplar.
func _color_dist(a: Color, b: Color) -> float:
	var dr := a.r - b.r
	var dg := a.g - b.g
	var db := a.b - b.b
	return sqrt(dr * dr + dg * dg + db * db)


func _ensure_idle(c: Colonist, max_frames: int = 300) -> void:
	var i := 0
	while c.state != Colonist.State.IDLE and i < max_frames:
		await physics_frame
		i += 1
	assert(c.state == Colonist.State.IDLE, "kolonist IDLE olmali")


func _init() -> void:
	print("=== Gun/gece + hava testi ===")

	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	# --- 0) kurulum: hava katmani var, katman sirasi korunuyor ---
	assert(game.weather_layer != null, "WeatherLayer kurulmus olmali")
	assert(game.weather_layer.layer == 0, "hava katmani layer 0 olmali (HUD alti)")
	assert(game.overlay.get_index() == game.get_child_count() - 1,
		"overlay son cocuk kalmali")
	assert(not game.weather_layer.is_raining, "kurulum acik havada baslamali")
	print("[OK] hava katmani kurulumu + katman sirasi")

	# --- 1) gun ilerleyisi TimeManager olcegiyle ---
	game.time_manager.set_speed(TimeManager.Speed.X3)
	game.day_time = 0.30
	var t0: float = game.day_time
	var i := 0
	while game.day_time < t0 + 0.02 and i < 2000:
		await physics_frame
		i += 1
	assert(game.day_time >= t0 + 0.02, "gun zamani 3x hizda ilerlemeli")
	print("[OK] gun ilerleyisi (zaman olcegine bagli)")

	game.time_manager.set_speed(TimeManager.Speed.PAUSE)
	var frozen: float = game.day_time
	i = 0
	while i < 60:
		await physics_frame
		i += 1
	assert(is_equal_approx(game.day_time, frozen), "pause'ta gun DONMALI")
	game.time_manager.set_speed(TimeManager.Speed.X3)
	print("[OK] pause gun ilerisini kilitliyor")

	game.day_time = 0.995
	var gun_onceki: int = game.day_count
	i = 0
	while game.day_count == gun_onceki and i < 2000:
		await physics_frame
		i += 1
	assert(game.day_count == gun_onceki + 1, "gun sarmali day_count ARTIRMALI")
	assert(game.day_time < 0.05, "sarmal sonrasi gun basina donmeli")
	print("[OK] gun sarmali: day_count artiyor")

	# --- 2) gokyuzu rengi cipalari + sureklilik ---
	var noon: Color = game._sky_color(NOON_TIME)
	assert(noon.r > 0.9, "ogle beyazimsi olmali")
	var midnight: Color = game._sky_color(0.0)
	assert(midnight.b > midnight.r, "gece mavimsi olmali (b > r)")
	var prev: Color = game._sky_color(0.0)
	for k in range(1, 1001):
		var tt := float(k) / 1000.0
		var cur: Color = game._sky_color(tt)
		var jump: float = _color_dist(cur, prev)
		assert(jump < 0.01, "gokyuzu surekli olmali: t=%.3f sicrama=%.4f" % [tt, jump])
		prev = cur
	print("[OK] gokyuzu cipalari + sureklilik")

	# --- 3) gece is faktoru ---
	game.day_time = NOON_TIME
	assert(is_equal_approx(game._light_factor(), 1.0), "oglede is faktoru 1.0")
	game.day_time = 0.0
	assert(game._light_factor() < 1.0, "gecede is faktoru 1.0'dan kucuk")
	game.day_time = DAY_TIME_DEFAULT
	print("[OK] gece is faktoru (is hizi yavaslamasi)")

	# --- 4a) gece uyku tercihi: esik matrisi (unit) ---
	var cx: Colonist = game.colonists[2]
	cx.needs.hunger = 100.0
	cx.needs.rest = REST_JUST_UNDER_NIGHT
	assert(cx.request_personal_action(true) == &"sleep", "gece + rest<esik -> sleep")
	cx.needs.rest = REST_JUST_OVER_NIGHT
	assert(cx.request_personal_action(true) == &"", "gece ama rest>esik -> aksiyon yok")
	cx.needs.rest = REST_MID
	assert(cx.request_personal_action(false) == &"", "gunduz rest=45 -> gece uykusu YOK")
	assert(cx.request_personal_action(true) == &"sleep", "ayni deger gece -> sleep")
	cx.needs.rest = 100.0
	print("[OK] gece uyku esigi matrisi (REST_NIGHT_THRESHOLD)")

	# --- 4b) gunduz, rest esik-alti-ama-yorgun-degil: UYUMAZ ---
	game.time_manager.set_speed(TimeManager.Speed.X1)
	var cn: Colonist = game.colonists[2]
	await _ensure_idle(cn)
	cn.needs.hunger = 90.0
	cn.needs.rest = REST_MID
	i = 0
	while i < 120:
		game.day_time = NOON_TIME
		await physics_frame
		assert(cn.state != Colonist.State.SLEEPING, "oglece gece-uykusu BASLAMAMALI")
		i += 1
	cn.needs.rest = 100.0
	print("[OK] gunduz orta-restli kolonist uyumuyor")

	# --- 4c) gece, dinlenmis kolonist: UYUMAZ ---
	var cb: Colonist = game.colonists[1]
	await _ensure_idle(cb)
	cb.needs.hunger = 90.0
	cb.needs.rest = 85.0
	i = 0
	while i < 120:
		game.day_time = NIGHT_TIME
		await physics_frame
		assert(cb.state != Colonist.State.SLEEPING, "dinlenmis kolonist gecede UYUMAMALI")
		i += 1
	cb.needs.rest = 100.0
	print("[OK] gecede dinlenmis kolonist uyumuyor")

	# --- 4d) gece, esik-hemen-alti: niyet sistemiyle UYUR ---
	var ca: Colonist = game.colonists[0]
	await _ensure_idle(ca)
	ca.needs.hunger = 100.0
	ca.needs.rest = REST_JUST_UNDER_NIGHT
	game.day_time = NIGHT_TIME
	var uyudu := await _wait_state(ca, Colonist.State.SLEEPING, 300)
	assert(uyudu, "gece + rest<esik -> kolonist SLEEPING'e gecmeli")
	assert(game._personal_intents.has(ca), "uyku niyeti kaydedilmeli")
	assert((game._personal_intents[ca] as Dictionary).get("kind") == &"sleep",
		"niyet turu sleep olmali")
	print("[OK] gece uyku tercihi davranisi tetiklendi")
	game.day_time = DAY_TIME_DEFAULT
	ca.needs.rest = 100.0

	# --- 5a) hava: force + alpha rampasi (gercek frame'lerle) ---
	print("--- hava sistemi ---")
	var signals := {"count": 0}
	var wl := WeatherLayer.new()
	wl.setup(12345)
	root.add_child(wl)
	wl.weather_changed.connect(func(_r: bool) -> void: signals["count"] += 1)

	wl.force_weather(true)
	assert(wl.is_raining, "force_weather(true) -> yagmur acik")
	assert(signals["count"] == 1, "weather_changed TAM 1 kez")
	i = 0
	while i < 12:
		await physics_frame
		i += 1
	var ramp_dusuk: float = wl.intensity
	assert(ramp_dusuk > 0.0, "yogunluk artmaya baslamali")
	i = 0
	while i < 60:
		await physics_frame
		i += 1
	var ramp_yuksek: float = wl.intensity
	assert(ramp_yuksek > ramp_dusuk + 0.1,
		"alpha/yogunluk rampalamali (%.3f -> %.3f)" % [ramp_dusuk, ramp_yuksek])
	print("[OK] yagmus zorlandi, yogunluk rampali")

	wl.force_weather(false)
	assert(not wl.is_raining, "force_weather(false) -> acik hava")
	assert(signals["count"] == 2, "donus sinyali toplam 2 kez")
	i = 0
	while i < 90:
		await physics_frame
		i += 1
	assert(wl.intensity < ramp_yuksek, "yagmur soldurerek azalmali")
	wl.queue_free()
	await physics_frame
	print("[OK] acik havaya donus, alpha dusuyor")

	# --- 5b) uzun donem dongu sagligi (agactan bagimsiz, elle ilerletme) ---
	var wc := WeatherLayer.new()
	wc.setup(777)
	var yagmur_gordu := false
	var acik_gordu := false
	for k in range(7200):
		wc._advance(0.05)   # 360 oyun-saniyesi simulasyonu
		yagmur_gordu = yagmur_gordu or wc.is_raining
		acik_gordu = acik_gordu or not wc.is_raining
		assert(wc.intensity >= 0.0 and wc.intensity <= 1.0001, "yogunluk sinirlarda")
	assert(yagmur_gordu and acik_gordu, "uzun donemde iki durum da gorulmeli")
	wc.free()
	print("[OK] 360 sn hava dongusu: cokme yok, iki durum da donebiliyor")

	# --- 6) sahne dumani: yagmur + gece birlikte 60 frame ---
	game.weather_layer.force_weather(true)
	game.day_time = 0.92
	i = 0
	while i < 60:
		await physics_frame
		i += 1
	assert(game.weather_layer.is_raining, "oyun icinde yagmur aktif")
	assert(game.weather_layer.intensity > 0.0, "oyun ici yagmur gorunur olmali")
	assert(game.overlay.get_index() == game.get_child_count() - 1,
		"yagmur sonrasi overlay hala son cocuk")
	for c in game.colonists:
		assert(is_instance_valid(c), "kolonist yasali olmali")
		assert(c.state >= Colonist.State.IDLE and c.state <= Colonist.State.FIGHTING,
			"kolonist gecerli durumda olmali")
	print("[OK] sahne dumani: yagmur + gece, durumlar gecerli")

	print("=== TUM ENVIRONMENT TESTLERI GECTI ===")
	quit()
