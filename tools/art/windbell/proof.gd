extends SceneTree

var folder: String
var board: Image = Image.create_empty(960, 646, false, Image.FORMAT_RGBA8)


func put(im: Image, center_x: int, center_y: int, size: int, pixel: bool = false) -> void:
	im.resize(size, size, Image.INTERPOLATE_NEAREST if pixel else Image.INTERPOLATE_LANCZOS)
	board.blend_rect(im, Rect2i(0, 0, size, size), Vector2i(center_x - size / 2, center_y - size / 2))


func sprite(path: String) -> Image:
	var im: Image = Image.load_from_file(folder + "/assets/sprites/" + path + ".png")
	im.convert(Image.FORMAT_RGBA8)
	return im


func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	board.fill(Color("151a28"))
	for i: int in range(2):
		var name: String = ["raine", "hilda"][i]
		var y: int = 122 + 224 * i
		board.fill_rect(Rect2i(18, y - 108, 924, 216), Color("26394a") if i == 0 else Color("42303a"))
		board.fill_rect(Rect2i(18, y - 108, 4, 216), Color("76d6cd") if i == 0 else Color("edaa73"))
		put(sprite("portraits/" + name), 128, y, 196)
		var field: Image = sprite("windbell/field/" + name)
		for d: int in range(3):
			put(field.get_region(Rect2i(0, d * 64, 64, 64)), 302 + d * 121, y - 10, 192, true)
		var action: Image = sprite("windbell/battle/" + name)
		put(action.get_region(Rect2i(0, 0, 192, 192)), 678, y, 192, true)
		put(action.get_region(Rect2i(384, 0, 192, 192)), 836, y, 192, true)
	for i: int in range(4):
		var name: String = ["uncle_ba", "roland", "mayor_barton", "postman_joe"][i]
		var x: int = 18 + 233 * i
		board.fill_rect(Rect2i(x, 468, 225, 162), Color("273143"))
		put(sprite("portraits/" + name), x + 74, 549, 128)
		put(sprite("windbell/field/" + name).get_region(Rect2i(0, 0, 64, 64)), x + 179, 542, 128, true)
	board.save_png(folder + "/docs/windbell/cast.png")
	quit()
