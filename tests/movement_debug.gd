extends SceneTree


func _init() -> void:
	print("=== Movement debug ===")
	var world_script: GDScript = load("res://scripts/world/world_grid.gd")
	var world: WorldGrid = world_script.new()
	world.map_size = Vector2i(50, 50)
	root.add_child(world)
	# ready çağrılana kadar bir frame bekle
	await create_timer(0.05).timeout

	var col_script: GDScript = load("res://scripts/colonists/colonist.gd")
	var colonist: Colonist = col_script.new()
	root.add_child(colonist)
	colonist.initialize(world, Vector2i(10, 10))
	await create_timer(0.05).timeout

	print("[INFO] world pos before move: ", colonist.global_position)
	print("[INFO] start cell: ", world.world_to_cell(colonist.global_position))

	colonist.move_to_cell(Vector2i(30, 25))
	await create_timer(0.05).timeout

	print("[INFO] waypoints.size: ", colonist._waypoints.size(), " seg_index=", colonist._seg_index)
	print("[INFO] state: ", colonist.state)
	print("[INFO] world pos after move: ", colonist.global_position)
	print("[INFO] expected (30,25) world:", world.cell_to_world(Vector2i(30, 25)))

	for i in range(20):
		await create_timer(0.02).timeout
	print("[INFO] world pos after 20x50ms waits: ", colonist.global_position)
	print("[INFO] state: ", colonist.state)

	quit()
