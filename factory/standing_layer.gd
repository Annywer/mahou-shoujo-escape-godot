extends TextureRect

const CANVAS := Vector2(662, 2410)
static var meshes: Dictionary = {}
var surface := MeshInstance2D.new()
var current: Texture2D

func _init() -> void:
	# The TextureRect still owns layout and the source art exposed to the action feed.
	self_modulate.a = 0.0
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(surface)
	resized.connect(_fit)

func _fit() -> void:
	var factor := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	surface.scale = Vector2.ONE * factor
	surface.position = (size - CANVAS * factor) * 0.5

static func _axis(start: float, stop: float, fine_start: int, fine_end: int) -> PackedFloat32Array:
	var points := PackedFloat32Array([start])
	var point := ceili(start / 24.0) * 24
	while point < stop:
		if point > start and (point < fine_start or point > fine_end):
			points.append(point)
		point += 24
	point = maxi(fine_start, ceili(start / 3.0) * 3)
	while point <= fine_end and point < stop:
		if point > start:
			points.append(point)
		point += 3
	points.append(stop)
	points.sort()
	return points

static func _build(source: Texture2D) -> ArrayMesh:
	var region := Rect2(Vector2.ZERO, CANVAS)
	var origin := Vector2.ZERO
	var atlas_size := CANVAS
	if source is AtlasTexture:
		region = source.region
		origin = source.margin.position
		atlas_size = source.atlas.get_size()
	var xs := _axis(origin.x, origin.x + region.size.x, 216, 456)
	var ys := _axis(origin.y, origin.y + region.size.y, 252, 348)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in ys.size():
		for x in xs.size():
			var p := Vector2(xs[x], ys[y])
			vertices.append(p)
			uv.append((region.position + p - origin) / atlas_size)
			if x > 0 and y > 0:
				var b := vertices.size() - 1
				var a := b - xs.size() - 1
				indices.append_array(PackedInt32Array([a, b - 1, a + 1, a + 1, b - 1, b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

func sync_art() -> void:
	if current == texture:
		return
	current = texture
	surface.visible = current != null
	if not current:
		surface.mesh = null
		surface.texture = null
		return
	if not meshes.has(current):
		meshes[current] = _build(current)
	surface.mesh = meshes[current]
	surface.texture = current.atlas if current is AtlasTexture else current
	_fit()
