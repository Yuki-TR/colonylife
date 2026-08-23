class_name Job
extends RefCounted

enum Type {
	MOVE,
	HARVEST,
	HAUL,
	BUILD,
	PRODUCE,
}

enum Status {
	PENDING,
	ASSIGNED,
	IN_PROGRESS,
	COMPLETED,
	CANCELLED,
}

var id: int = -1
var type: Type
var status: Status = Status.PENDING
var target_cell: Vector2i
var assigned_colonist: Colonist = null

# Harvest-specific
var work_duration: float = 0.0
var work_elapsed: float = 0.0
var output_resource_id: StringName = &""
var output_amount: int = 0

# Haul-specific
var item_id: StringName = &""
var item_amount: int = 0
var destination_cell: Vector2i = Vector2i(-1, -1)

# Build-specific
var building_id: StringName = &""

# Ekonomi (Faz 3): maliyet rezervasyonu
# cost: {resource_id: amount}; needs_materials=true iken is atanmaz,
# depo yeterli hale gelince game maliyeti dusup bayragi kaldirir.
var cost: Dictionary = {}
var needs_materials: bool = false
var reserved: bool = false

# Produce-specific
var produces_id: StringName = &""
var produces_amount: int = 0

# Harvest-specific: hedef obje referansı
var harvest_target: Node = null

# Haul-specific: yerdeki eşya referansı
var haul_item_ref: Node = null


func _init(p_type: Type, p_target: Vector2i) -> void:
	type = p_type
	target_cell = p_target


func is_available() -> bool:
	return status == Status.PENDING


func assign(colonist: Colonist) -> void:
	assigned_colonist = colonist
	status = Status.ASSIGNED


func start_work() -> void:
	status = Status.IN_PROGRESS
	work_elapsed = 0.0


func tick_work(delta: float) -> bool:
	if status != Status.IN_PROGRESS:
		return false
	work_elapsed += delta
	if work_elapsed >= work_duration:
		status = Status.COMPLETED
		return true
	return false


func cancel() -> void:
	status = Status.CANCELLED
	assigned_colonist = null
