extends SceneTree

# Run after bake_qte_motion.cjs with --script <this file> -- <baked binary> <output .res>.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0], FileAccess.READ)
	var vertices := file.get_32()
	var indices := file.get_32()
	var canvas := Vector2(file.get_32(), file.get_32())
	var width := file.get_32()
	var height := file.get_32()
	var frames := file.get_32()
	var fps := file.get_32()
	var travel := Vector2(file.get_float(), file.get_float())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(vertices * 8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(vertices * 8).to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(indices * 4).to_int32_array()
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGB8, file.get_buffer(width * height * 3))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta(&"canvas", canvas)
	mesh.set_meta(&"poses", image)
	mesh.set_meta(&"travel", travel)
	mesh.set_meta(&"frames", frames)
	mesh.set_meta(&"fps", fps)
	quit(ResourceSaver.save(mesh, args[1], ResourceSaver.FLAG_COMPRESS))
