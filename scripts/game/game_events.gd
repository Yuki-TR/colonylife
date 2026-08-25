class_name GameEvents
extends Node

# Milestone B / B08: sim -> presentation koprusu (event bus).
# Simulasyon tarafindaki anlamli olaylar buradan yayinlanir; HUD/kayit/QA gibi
# sunum katmanlari sim kodunu ADRESLEMEK yerine bu sinyallere abone olur.
# Bus'in kendisi durum tutmaz; yalniz yeniden yayin dagiticisidir.

signal building_completed(building_id: StringName, cell: Vector2i)
signal colonist_damaged(who: Node, amount: float)
signal colonist_died(who: Node)
signal job_started(job: Job, colonist: Node)
signal job_completed(job: Job)
signal item_picked(resource_id: StringName, amount: int, by: Node)
signal item_dropped(resource_id: StringName, amount: int, cell: Vector2i)
signal crop_harvested(resource_id: StringName, amount: int, cell: Vector2i)
signal raid_started(count: int)
