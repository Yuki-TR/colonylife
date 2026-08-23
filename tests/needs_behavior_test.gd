extends SceneTree

# Ihtiyac davranisi cekirdek testi (Faz 2):
# kritik ihtiya sinyali, kisisel yeme/uyuma eylemleri, karar yardimi, pause.

## TD-27: kolonist artik delta parametresini DEGIL simulation_delta'yi okur;
## elle surulen testlerde kalp atisini once yazariz.
func _tick(c: Colonist, dt: float) -> void:
	c.simulation_delta = dt
	c._physics_process(dt)

func _init() -> void:
	print("=== Ihtiyac davranisi testi ===")

	# 1) critical_need: esige ilk iniste BIR KEZ emit
	var needs := ColonistNeeds.new()
	var emitted := {"hunger": 0, "rest": 0}
	needs.critical_need.connect(func(kind: StringName) -> void:
		emitted[kind] = emitted.get(kind, 0) + 1
	)
	for i in range(120):
		needs.tick(0.5)
		if needs.hunger <= 0.0:
			break
	assert(needs.hunger < ColonistNeeds.THRESHOLD_CRITICAL, "tick sonrasi hunger kritik olmali")
	assert(emitted["hunger"] == 1, "hunger kritigi TAM 1 kez emit edilmeli, oldu: %d" % emitted["hunger"])
	# esik altinda kalmaya devam -> tekrar emit YOK
	needs.tick(1.0)
	needs.tick(1.0)
	assert(emitted["hunger"] == 1, "esik altindayken tekrar emit edilmemeli")
	# toparlanma -> bayrak sifirlanir; yeniden inis -> yeni emit
	needs.eat(200.0)
	needs.tick(60.0)
	assert(emitted["hunger"] == 2, "toparlanip yeniden iniste 2. emit gelmeli")
	print("[OK] critical_need bir-kez mantigi")

	# 2) from_dict sonrasi yanlis tetikleme olmamali
	var needs2 := ColonistNeeds.new()
	var emitted2 := {"count": 0}
	needs2.critical_need.connect(func(_k: StringName) -> void:
		emitted2["count"] += 1
	)
	needs2.from_dict({"hunger": 5.0, "rest": 5.0, "mood": 50.0})
	needs2.tick(0.1)
	assert(emitted2["count"] == 0, "yukleme sonrasi hemen emit gelmemeli")
	print("[OK] from_dict kritik bayrak kurulumu")

	# 3) request_personal_action matrisi
	var c := Colonist.new()
	c.needs.hunger = 100.0
	c.needs.rest = 100.0
	assert(c.request_personal_action() == &"", "tok ve dinlenmis -> aksiyon yok")
	c.needs.hunger = 5.0
	assert(c.request_personal_action() == &"eat", "kritik aclik -> eat")
	c.needs.hunger = 50.0
	c.needs.rest = 5.0
	assert(c.request_personal_action() == &"sleep", "kritik yorgunluk -> sleep")
	c.needs.rest = 50.0
	c.needs.hunger = 20.0
	assert(c.request_personal_action() == &"eat", "dusuk (kritik degil) hunger -> eat")
	print("[OK] request_personal_action oncelikleri")

	# 4) start_eating: sure dolmadan artis, dolunca IDLE + sinyal
	var finished_actions: Array = []
	c.personal_action_finished.connect(func(a: StringName) -> void:
		finished_actions.append(a)
	)
	c.needs.hunger = 40.0
	c.start_eating(1.0)
	assert(c.state == Colonist.State.EATING, "start_eating sonrasi EATING")
	var before_h := c.needs.hunger
	_tick(c, 0.5)
	assert(c.state == Colonist.State.EATING, "0.5s'de henuz bitmemeli")
	assert(c.needs.hunger > before_h, "yemek yerken hunger ARTMALI")
	_tick(c, 0.6)
	assert(c.state == Colonist.State.IDLE, "sure dolunca IDLE")
	assert(finished_actions.size() == 1 and finished_actions[0] == &"eat", "personal_action_finished(&eat) 1 kez")
	print("[OK] yeme eylemi dongusu")

	# 5) start_sleeping: rest artisi
	c.needs.rest = 30.0
	c.start_sleeping(1.0)
	assert(c.state == Colonist.State.SLEEPING, "start_sleeping sonrasi SLEEPING")
	var before_r := c.needs.rest
	_tick(c, 1.2)
	assert(c.state == Colonist.State.IDLE, "uyku suresi dolunca IDLE")
	assert(c.needs.rest > before_r, "uyurken rest ARTMALI")
	assert(finished_actions.size() == 2 and finished_actions[1] == &"sleep", "sleep bitis sinyali")
	print("[OK] uyku eylemi dongusu")

	# 6) pause (simulation_delta=0) eylemleri dondurur
	# Uretim semantiği: game her frame simulation_delta YAZAR (pause'ta 0);
	# kolonist _physics_process'i yine de calisir ama dt=0'da hicbir sey yapmaz.
	c.simulation_delta = 0.0
	c.needs.rest = 10.0
	c.start_sleeping(1.0)
	for i in range(20):
		c._physics_process(0.05)
	assert(c.state == Colonist.State.SLEEPING, "pause'da eylem ilerlememeli")
	assert(is_equal_approx(c._action_elapsed, 0.0), "pause'da timer sabit")
	c.simulation_delta = 1.0
	print("[OK] pause kilitli eylemleri donduruyor")

	# 7) mesgul kolonistte kisisel eylem BASLAMAZ
	var world := WorldGrid.new()
	world.map_size = Vector2i(16, 16)
	root.add_child(world)
	await physics_frame
	c.initialize(world, Vector2i(2, 2))
	c.cancel_current_job()
	c.assign_job(Job.new(Job.Type.MOVE, Vector2i(3, 3)))
	assert(c.state == Colonist.State.MOVING, "hareket durumu")
	c.start_eating(1.0)
	assert(c.state != Colonist.State.EATING, "moving sirasinda yeme baslamamali")
	print("[OK] kisisel eylem sadece bos kolonistte")

	print("=== TUM IHTIYAC TESTLERI GECTI ===")
	quit()
