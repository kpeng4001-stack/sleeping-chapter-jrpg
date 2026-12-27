extends "bake.gd"


func _init() -> void:
	var source: Image = Image.load_from_file(_library().path_join("docs/windbell/family.png"))
	if source == null or source.is_empty() or source.get_size() != Vector2i(1774, 887):
		quit(1)
		return
	var edges: Array[int] = [0, 846, source.get_width()]
	for i: int in 2:
		var face: Image = source.get_region(Rect2i(edges[i], 0, edges[i + 1] - edges[i], source.get_height()))
		var square: Image = cut(face, 360, 360, 6)
		var key: String = "young_raine" if i == 0 else "father"
		if square.save_png("res://assets/sprites/portraits/%s.png" % key) != OK:
			quit(1)
			return
	quit()
