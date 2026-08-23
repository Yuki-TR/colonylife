extends SceneTree


func _init() -> void:
	print("=== Camera controller smoke ===")
	var root := get_root()

	var cc_script: GDScript = load("res://scripts/camera_controller.gd")
	if cc_script == null:
		print("[FAIL] CameraController script yüklenmedi")
		quit(1)
		return

	var cc: Node = cc_script.new()
	root.add_child(cc)
	await physics_frame

	print("[OK] CameraController oluşturuldu")

	var gd_script: GDScript = load("res://scripts/world/world_grid.gd")
	var world_node: Node2D = gd_script.new()
	root.add_child(world_node)
	await physics_frame
	print("[OK] WorldGrid oluşturuldu, size=", world_node.map_size)

	print("[OK] Tum smoke gecti")
	quit()
