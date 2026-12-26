extends "../windbell/bake.gd"

const STORES: Array[String] = ["forge", "supply", "herbs", "bakery", "tailor", "charts"]
const FURNITURE: Array[String] = ["forge_fire", "anvil", "goods", "sacks", "bottles", "plant", "oven", "bread", "dress", "rolls", "globe", "chart"]
const SIZES: Array[int] = [104, 52, 92, 52, 90, 56, 98, 50, 78, 62, 56, 96]


func _init() -> void:
	root_dir = OS.get_cmdline_user_args()[0] + "/"
	raw_dir = "docs/market/source/"
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/market/layout.json"))
	DirAccess.make_dir_recursive_absolute(root_dir + OUT + "market")
	for key: String in layout.expressions:
		portraits(key, layout.expressions[key])
	for page: String in layout.villagers:
		for person: String in layout.villagers[page]:
			field_sheet(person, page)
	for i: int in range(STORES.size()):
		write("market/" + STORES[i], cut(isolate("storefronts", i % 3, i / 3), 240, 240, 2))
	var houses: Array[String] = ["cottage", "inn", "pickle_shed"]
	for i: int in range(houses.size()):
		write("market/" + houses[i], cut(isolate("old_square", i, 0), 240, 240, 2))
	for i: int in range(FURNITURE.size()):
		write("market/" + FURNITURE[i], cut(isolate("interiors", i % 4, i / 4), SIZES[i], SIZES[i], 1))
	var furniture: Array[String] = ["fruit_stall", "flower_stall", "grill_stall", "sea_stall", "rack", "bellows", "quench", "armor", "loom", "sewing", "cauldron", "herb_line", "dough", "draft", "scope", "scale"]
	var sizes: Array[int] = [142, 142, 142, 142, 82, 66, 62, 82, 96, 84, 83, 80, 83, 86, 91, 74]
	for i: int in range(furniture.size()):
		var im: Image = cut(isolate("workshops", i % 4, i / 4), sizes[i], sizes[i], 1)
		if i < 4:
			im = stall(im)
		elif i in [9, 12, 13, 15]:
			im.resize(im.get_width(), 51, Image.INTERPOLATE_LANCZOS)
		write("market/" + furniture[i], im)
	for key: String in ["counter", "dining", "steps", "oak_panel", "oak_rail", "oak_post"]:
		var image: Image = Image.new()
		var err: Error = image.load_svg_from_string(FileAccess.get_file_as_string(root_dir + raw_dir + key + ".svg"))
		assert(err == OK)
		write("market/" + key, image)
	print("Market PNGs: ", written)
	quit()


func stall(im: Image) -> Image:
	var canvas: Image = blank(142, 142)
	var roof: Image = im.get_region(Rect2i(0, 0, 142, 56))
	var posts: Image = im.get_region(Rect2i(0, 56, 142, 19))
	var goods: Image = im.get_region(Rect2i(0, 75, 142, 67))
	roof.resize(142, 48, Image.INTERPOLATE_LANCZOS)
	posts.resize(142, 56, Image.INTERPOLATE_LANCZOS)
	goods.resize(142, 38, Image.INTERPOLATE_LANCZOS)
	paste(canvas, roof, 0, 0)
	paste(canvas, posts, 0, 48)
	paste(canvas, goods, 0, 104)
	return canvas
