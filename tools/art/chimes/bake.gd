extends "../windbell/bake.gd"

const PEOPLE: Array[String] = ["lina", "tov", "mira", "finn"]


func _init() -> void:
	root_dir = OS.get_cmdline_user_args()[0] + "/"
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/windbell/layout.json"))
	portraits("pasture_faces", layout.expressions.pasture_faces)
	for person: String in PEOPLE:
		if person in GUESTS:
			portraits(person + "_faces", MOODS, person)
		field_sheet(person, "pasture_map")
	monsters(true)
	print("Baked %d PNGs" % written)
	quit()
