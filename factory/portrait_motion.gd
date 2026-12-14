extends MeshInstance2D

var shader_material := ShaderMaterial.new()
var canvas_size := Vector2.ZERO
var fps := 0.0
var last_frame := 0.0

func _init() -> void:
	shader_material.shader = preload("res://factory/qte_motion.gdshader")
	material = shader_material
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func set_clip(clip: ArrayMesh, atlas: Texture2D) -> void:
	mesh = clip
	texture = atlas
	canvas_size = clip.get_meta(&"canvas")
	fps = clip.get_meta(&"fps")
	last_frame = clip.get_meta(&"frames") - 1
	shader_material.set_shader_parameter(&"vertex_count", clip.surface_get_array_len(0))
	shader_material.set_shader_parameter(&"poses", ImageTexture.create_from_image(clip.get_meta(&"poses")))
	shader_material.set_shader_parameter(&"travel", clip.get_meta(&"travel"))
	seek(0.0)

func fit(area: Rect2) -> void:
	if mesh:
		scale = Vector2.ONE * minf(area.size.x / canvas_size.x, area.size.y / canvas_size.y)
		position = area.position + (area.size - canvas_size * scale) * 0.5

func seek(frame: float) -> void:
	shader_material.set_shader_parameter(&"motion_frame", clampf(frame, 0.0, last_frame))
