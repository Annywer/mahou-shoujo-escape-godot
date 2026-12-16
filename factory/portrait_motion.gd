extends MeshInstance2D

const StandingLayer := preload("res://factory/standing_layer.gd")
var shader_material := ShaderMaterial.new()
var canvas_size := Vector2.ZERO
var fps := 0.0
var last_frame := 0.0
var _frame := 0.0
var _lateral_gain := 1.0
var _travel := Vector2.ZERO

func _init() -> void:
	shader_material.shader = preload("res://factory/qte_motion.gdshader")
	material = shader_material
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if StandingLayer.Options.portrait_compat else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func set_clip(clip: ArrayMesh, atlas: Texture2D) -> void:
	# Baked clips have one indexed triangle surface. Keep the resource identity
	# and vertex order: VERTEX_ID addresses the animation atlas.
	if (OS.has_feature("android") or StandingLayer.Options.portrait_compat) and not (clip.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR):
		var arrays := clip.surface_get_arrays(0)
		StandingLayer.add_white_tint(arrays)
		clip.clear_surfaces()
		clip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = clip
	texture = atlas
	canvas_size = clip.get_meta(&"canvas")
	fps = clip.get_meta(&"fps")
	last_frame = clip.get_meta(&"frames") - 1
	shader_material.set_shader_parameter(&"vertex_count", clip.surface_get_array_len(0))
	shader_material.set_shader_parameter(&"poses", ImageTexture.create_from_image(clip.get_meta(&"poses")))
	_travel = clip.get_meta(&"travel")
	_lateral_gain = 1.0
	shader_material.set_shader_parameter(&"travel", _travel)
	seek(0.0)

func fit(area: Rect2) -> void:
	if mesh:
		scale = Vector2.ONE * minf(area.size.x / canvas_size.x, area.size.y / canvas_size.y)
		position = area.position + (area.size - canvas_size * scale) * 0.5

func seek(frame: float) -> void:
	_frame = clampf(frame, 0.0, last_frame)
	shader_material.set_shader_parameter(&"motion_frame", _frame)

func advance_loop(delta: float) -> void:
	seek(fmod(_frame + delta * fps, last_frame))

# Interpolate the same three Live2D vertices as the shader. Only this instance
# uses the trial's lateral travel. Keep a path per point until the clip changes.
func track_anchor(point: Vector2) -> PackedVector2Array:
	return clip_path(mesh, point)

static func clip_path(clip: ArrayMesh, point: Vector2) -> PackedVector2Array:
	var poses: Image = clip.get_meta(&"poses")
	var travel: Vector2 = clip.get_meta(&"travel")
	var arrays := clip.surface_get_arrays(0)
	var vertices: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var path := PackedVector2Array()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i+1]]
		var c := vertices[indices[i+2]]
		if not Geometry2D.point_is_inside_triangle(point, a, b, c):
			continue
		var local := Transform2D(b-a, c-a, a).affine_inverse() * point
		var weights := Vector3(1.0-local.x-local.y, local.x, local.y)
		for frame in int(clip.get_meta(&"frames")):
			var delta := Vector2.ZERO
			for corner in 3:
				var index := frame * vertices.size() + indices[i+corner]
				@warning_ignore("integer_division")
				var pixel := poses.get_pixel(index % poses.get_width(), index / poses.get_width())
				delta += (Vector2(pixel.r, pixel.g) * 255.0 - Vector2(128,128)) * weights[corner]
			path.append(delta * travel / 127.0)
		return path
	push_error("Live2D anchor outside mesh: " + str(point))
	return path

func set_lateral_gain(gain: float) -> void:
	if gain == _lateral_gain: return
	_lateral_gain = gain
	shader_material.set_shader_parameter(&"travel", Vector2(_travel.x * gain, _travel.y))

func anchor_delta(path: PackedVector2Array) -> Vector2:
	return sample_path(path, _frame, _lateral_gain)

static func sample_path(path: PackedVector2Array, frame: float, gain: float) -> Vector2:
	if path.is_empty(): return Vector2.ZERO
	var shift := path[floori(frame)].lerp(path[ceili(frame)], fmod(frame, 1.0))
	return Vector2(shift.x * gain, shift.y)
