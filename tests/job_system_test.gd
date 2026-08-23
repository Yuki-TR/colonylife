extends SceneTree

func _init() -> void:
	print("=== Job Sistemi Testi ===")

	# 1) Job oluşturma ve durum geçişleri
	var job := Job.new(Job.Type.HARVEST, Vector2i(10, 10))
	assert(job.type == Job.Type.HARVEST, "Job type yanlış")
	assert(job.status == Job.Status.PENDING, "Başlangıç durumu PENDING olmalı")
	assert(job.is_available(), "Yeni job available olmalı")
	print("[OK] Job oluşturma ve başlangıç durumu")

	# 2) Assign
	var world := WorldGrid.new()
	world.map_size = Vector2i(50, 50)
	root.add_child(world)
	await physics_frame

	var colonist := Colonist.new()
	colonist.initialize(world, Vector2i(5, 5))
	root.add_child(colonist)
	await physics_frame

	job.assign(colonist)
	assert(job.status == Job.Status.ASSIGNED, "Assign sonrası ASSIGNED olmalı")
	assert(job.assigned_colonist == colonist, "assigned_colonist doğru olmalı")
	assert(not job.is_available(), "Assigned job available olmamalı")
	print("[OK] Job assign")

	# 3) Start work + tick
	job.work_duration = 2.0
	job.start_work()
	assert(job.status == Job.Status.IN_PROGRESS, "start_work sonrası IN_PROGRESS")

	var done: bool = job.tick_work(0.5)
	assert(not done, "0.5s sonra tamamlanmamalı")
	assert(job.work_elapsed == 0.5, "work_elapsed 0.5 olmalı")

	done = job.tick_work(1.5)
	assert(done, "2.0s sonra tamamlanmalı")
	assert(job.status == Job.Status.COMPLETED, "Tamamlanınca COMPLETED")
	print("[OK] Job work tick ve tamamlanma")

	# 4) Cancel
	var job2 := Job.new(Job.Type.MOVE, Vector2i(20, 20))
	job2.assign(colonist)
	job2.cancel()
	assert(job2.status == Job.Status.CANCELLED, "Cancel sonrası CANCELLED")
	assert(job2.assigned_colonist == null, "Cancel sonrası assigned_colonist null")
	print("[OK] Job cancel")

	# 5) JobManager ekleme ve pending filtreleme
	var jm := JobManager.new()
	root.add_child(jm)

	var j1 := Job.new(Job.Type.MOVE, Vector2i(1, 1))
	var j2 := Job.new(Job.Type.HARVEST, Vector2i(2, 2))
	var j3 := Job.new(Job.Type.MOVE, Vector2i(3, 3))
	jm.add_job(j1)
	jm.add_job(j2)
	jm.add_job(j3)
	assert(jm.get_job_count() == 3, "3 job eklenmiş olmalı")
	assert(jm.get_pending_count() == 3, "Hepsi pending")

	j1.assign(colonist)
	assert(jm.get_pending_count() == 2, "1 assign sonrası 2 pending")

	var pending := jm.get_pending_jobs()
	assert(pending.size() == 2, "get_pending_jobs 2 dönmeli")
	print("[OK] JobManager ekleme ve pending filtreleme")

	# 6) try_assign_idle_colonist
	var colonist2 := Colonist.new()
	colonist2.initialize(world, Vector2i(8, 8))
	root.add_child(colonist2)
	await physics_frame

	var assigned_job := jm.try_assign_idle_colonist(colonist2)
	assert(assigned_job != null, "Boşta koloniste job atanmalı")
	assert(assigned_job.assigned_colonist == colonist2, "Doğru koloniste atanmalı")
	assert(jm.get_pending_count() == 1, "Atama sonrası 1 pending")
	print("[OK] JobManager try_assign_idle_colonist")

	# 7) complete_job
	jm.complete_job(j1)
	assert(jm.get_job_count() == 2, "complete sonrası job sayısı azalmalı")
	print("[OK] JobManager complete_job")

	# 8) Harvest target referansı
	var hjob := Job.new(Job.Type.HARVEST, Vector2i(15, 15))
	var dummy_obj := Node.new()
	hjob.harvest_target = dummy_obj
	assert(hjob.harvest_target == dummy_obj, "harvest_target saklanmalı")
	print("[OK] Job harvest_target referansı")

	print("=== TÜM JOB TESTLERİ BAŞARILI ===")
	quit()
