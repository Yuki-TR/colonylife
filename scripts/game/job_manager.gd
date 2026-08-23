class_name JobManager
extends Node

signal job_added(job: Job)
signal job_completed(job: Job)
signal job_cancelled(job: Job)

var _jobs: Array[Job] = []
var _next_id: int = 0


func add_job(job: Job) -> void:
	job.id = _next_id
	_next_id += 1
	_jobs.append(job)
	job_added.emit(job)


func get_pending_jobs() -> Array[Job]:
	var result: Array[Job] = []
	for j in _jobs:
		if j.is_available():
			result.append(j)
	return result


## Tum isler (save rezerv ozeti gibi tam tarama gerektiren okumalar icin).
func all_jobs() -> Array[Job]:
	return _jobs


func get_assigned_job(colonist: Colonist) -> Job:
	for j in _jobs:
		if j.assigned_colonist == colonist and j.status == Job.Status.IN_PROGRESS:
			return j
	return null


## Su anda bir kolonistte olan, verilen tipdeki is (varsa).
func get_in_progress_job_of_type(type: Job.Type) -> Job:
	for j in _jobs:
		if j.type == type and j.status == Job.Status.IN_PROGRESS:
			return j
	return null


## Verilen hucre + tipteki devam eden is (varsa).
func get_in_progress_job_of_type_at(cell: Vector2i, type: Job.Type) -> Job:
	for j in _jobs:
		if j.type == type and j.target_cell == cell and j.status == Job.Status.IN_PROGRESS:
			return j
	return null


func try_assign_idle_colonist(colonist: Colonist) -> Job:
	for j in _jobs:
		if j.is_available() and not j.needs_materials:
			j.assign(colonist)
			return j
	return null


func complete_job(job: Job) -> void:
	job.status = Job.Status.COMPLETED
	# Sinyal, dinleyiciler assigned_colonist'e bakabilsin diye temizlikten ÖNCE yayınlanır.
	job_completed.emit(job)
	if job.assigned_colonist != null:
		job.assigned_colonist = null
	_jobs.erase(job)


func cancel_job(job: Job) -> void:
	job.cancel()
	job_cancelled.emit(job)
	_jobs.erase(job)


func cancel_all_for_colonist(colonist: Colonist) -> void:
	var to_remove: Array[Job] = []
	for j in _jobs:
		if j.assigned_colonist == colonist:
			to_remove.append(j)
	for j in to_remove:
		cancel_job(j)


## Verilen hucredeki agaci hedefleyen aktif kesim isi (varsa).
func find_harvest_by_tree(tree_cell: Vector2i) -> Job:
	for j in _jobs:
		if j.type != Job.Type.HARVEST:
			continue
		if j.status != Job.Status.PENDING and j.status != Job.Status.IN_PROGRESS:
			continue
		var obj := j.harvest_target as WorldObject
		if obj != null and obj.cell == tree_cell:
			return j
	return null


## Verilen hucredeki insa isi (bekleyen veya devam eden).
func find_build_at(cell: Vector2i) -> Job:
	for j in _jobs:
		if j.type != Job.Type.BUILD:
			continue
		if j.status != Job.Status.PENDING and j.status != Job.Status.IN_PROGRESS:
			continue
		if j.target_cell == cell:
			return j
	return null


func reset() -> void:
	_jobs.clear()
	_next_id = 0


func tick(delta: float) -> void:
	var completed: Array[Job] = []
	for j in _jobs:
		if j.status == Job.Status.IN_PROGRESS:
			if j.tick_work(delta):
				completed.append(j)
	for j in completed:
		complete_job(j)


func get_job_count() -> int:
	return _jobs.size()


func get_pending_count() -> int:
	var count: int = 0
	for j in _jobs:
		if j.is_available():
			count += 1
	return count
