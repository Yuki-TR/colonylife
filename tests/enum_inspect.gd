extends SceneTree


func _init() -> void:
	print("=== ClassDB inspector ===")
	print("constant_list: ", ClassDB.class_get_integer_constant_list("AStarGrid2D", true))
	print("---")
	print("prop_list sample: ", ClassDB.class_get_property_list("AStarGrid2D", true).slice(0, 30))
	quit()
