# After rendering render_factory.py, run Godot with --headless --path <game> --script <absolute path to this file> -- <render directory>.
extends SceneTree

const SURFACES := ["cell_floor", "storage_floor", "passage_floor", "service_void", "wall_cap", "slide_panel", "brass_handle", "cot", "rack", "case", "locker", "locker_shelf", "locker_leaf"]
const DETAILS := ["01_cot", "02_wall", "03_closed_gate", "04_open_gate", "05_closed_locker", "06_open_locker"]
const TILE := Vector2i(480, 240)
const ART := "res://factory/art/"
const PropFootprint := preload("res://factory/prop_footprint.gd")
const SOLID_PROPS := ["cot", "case", "rack", "locker", "locker_leaf", "slide_panel"]

# Bake in authoring so a playable room never reads pixels back from the GPU.
static func bake_footprints(folder: String) -> Error:
	var shapes := PropFootprint.new()
	for model in SOLID_PROPS:
		var art := Image.load_from_file(folder.path_join(model + ".png"))
		if art == null or art.is_empty():
			return ERR_FILE_CORRUPT
		var bitmap := BitMap.new()
		bitmap.create_from_image_alpha(art, 0.5)
		var pixels := art.get_size()
		var points := PackedVector2Array()
		for contour in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, pixels), 2.0):
			points.append_array(contour)
		var hull := Geometry2D.convex_hull(points)
		if hull.size() < 4:
			return ERR_INVALID_DATA
		hull.resize(hull.size() - 1)
		for i in hull.size():
			hull[i] = hull[i] / Vector2(pixels) - Vector2(0.5, 0.5)
		shapes.outlines[model] = hull
	return ResourceSaver.save(shapes, ART + "prop_footprints.tres")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass the directory containing the rendered Blender plates.")
		quit(1)
		return
	var folder := args[0]
	var outputs := {}
	for asset in SURFACES:
		outputs[ART + asset + ".webp"] = Image.load_from_file(folder.path_join(asset + ".png"))
	var atlas := Image.create_empty(3 * TILE.x, 2 * TILE.y, false, Image.FORMAT_RGBA8)
	for i in DETAILS.size():
		var tile := Image.load_from_file(folder.path_join(DETAILS[i] + ".png"))
		if tile == null or tile.get_size() != TILE:
			printerr("Invalid facility view: ", DETAILS[i])
			quit(2)
			return
		tile.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % 3, floori(i / 3.0)) * TILE)
	outputs[ART + "fixture_details.webp"] = atlas
	outputs["res://items/knife.png"] = Image.load_from_file(folder.path_join("knife.png"))
	for file in outputs:
		var pic: Image = outputs[file]
		if pic == null or pic.is_empty():
			printerr("Missing source for ", file)
			quit(3)
			return
	for file: String in outputs:
		var pic: Image = outputs[file]
		var output := ProjectSettings.globalize_path(file)
		var result := pic.save_webp(output, true, 0.94) if file.ends_with(".webp") else pic.save_png(output)
		if result != OK:
			printerr("Cannot write ", file)
			quit(4)
			return
	if bake_footprints(folder) != OK:
		printerr("Cannot bake solid prop footprints.")
		quit(5)
		return
	print("Installed ", outputs.size(), " model-rendered textures and solid prop footprints.")
	quit()
