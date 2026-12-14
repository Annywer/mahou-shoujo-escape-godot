extends Node2D

const Mask := preload("res://factory/blindfold.gdshader")
const Shapes := preload("res://factory/sight_geometry.gd")
const RADII := [0.0, 0.42, 0.32, 0.24, 0.17, 0.11]
const DARKNESS := [0.0, 0.62, 0.76, 0.85, 0.93, 0.985]
var restored: Array[PackedVector2Array] = []
var _restored_bounds: Array[Rect2] = []
var _near_restored: Array[int] = []
var _restored_area := Rect2()
var _recorded_level := -1
var _recorded_revision := -1
var _aperture := PackedVector2Array()
var _last_level := -1
var _last_revision := -1
var _material := ShaderMaterial.new()
@onready var actor = $"../Player"
@onready var room = $"../RoomSight"

func _ready() -> void:
	_material.shader = Mask
	material = _material

func view() -> Rect2:
	return room.view()

func _radius(rect: Rect2) -> float:
	return minf(rect.size.x, rect.size.y) * RADII[actor.body.blindfold_level]

func sync_exploration(viewport := view()) -> void:
	room.sync(viewport)
	var level: int = actor.body.blindfold_level
	if room.revision == _recorded_revision and level == _recorded_level:
		return
	_recorded_revision = room.revision
	_recorded_level = level
	_aperture.clear()
	if level > 0:
		var radius := _radius(viewport)
		for i in 64:
			_aperture.append(actor.global_position + Vector2.from_angle(TAU * i / 64.0) * radius)
	for exposed: PackedVector2Array in room.exposed:
		var seen := exposed if level == 0 else Shapes.intersection(exposed, _aperture)
		room.memory.remember(seen)
	room.refresh_known_walls()

func unrestored_parts(rect: Rect2) -> Array[PackedVector2Array]:
	sync_exploration()
	var pieces: Array[PackedVector2Array] = []
	var region := Shapes.rectangle(rect)
	for exposed: PackedVector2Array in room.exposed:
		var part := Shapes.intersection(exposed, region)
		if not part.is_empty():
			pieces.append(part)
	return _without_restored(pieces)

# Keep cast order for clipping and anchor selection. Reuse the list while the
# camera stays inside this margin, including when the viewport changes size.
func _nearby_restored(viewport: Rect2) -> Array[int]:
	if not _restored_area.encloses(viewport):
		_restored_area = viewport.grow(48.0)
		_near_restored.clear()
		for i in _restored_bounds.size():
			if _restored_area.intersects(_restored_bounds[i]):
				_near_restored.append(i)
	return _near_restored

func _without_restored(pieces: Array[PackedVector2Array], viewport := view()) -> Array[PackedVector2Array]:
	for i in _nearby_restored(viewport):
		if not viewport.intersects(_restored_bounds[i]):
			continue
		pieces = Shapes.subtract(pieces, restored[i])
		if pieces.is_empty():
			break
	return pieces

func restore(rect: Rect2) -> bool:
	var pieces := unrestored_parts(rect)
	if pieces.is_empty():
		return false
	# New pieces lie inside the view just queried by unrestored_parts.
	for part in pieces:
		_near_restored.append(restored.size())
		restored.append(part)
		# Include boundary points on the right and bottom edges of half-open rects.
		_restored_bounds.append(Shapes.bounds(part).grow(0.001))
		room.memory.remember(part)
	room.refresh_known_walls()
	queue_redraw()
	return true

func can_see(point: Vector2, ignore_blindfold := false, current_only := false) -> bool:
	var viewport := view()
	sync_exploration(viewport)
	return viewport.has_point(point) and _visible_in_view(point, viewport, ignore_blindfold, current_only)

func _visible_in_view(point: Vector2, viewport: Rect2, ignore_blindfold: bool, current_only: bool) -> bool:
	var exposed: bool = room.contains_exposed_point(point)
	if ignore_blindfold:
		return exposed
	if current_only and not exposed:
		return false
	if actor.body.blindfold_level == 0 or actor.global_position.distance_to(point) <= _radius(viewport):
		if exposed or room.memory.knows(point):
			return true
	for i in _nearby_restored(viewport):
		if _restored_bounds[i].has_point(point) and Geometry2D.is_point_in_polygon(point, restored[i]):
			return true
	return false

func visible_anchor(bounds: Rect2, outline := PackedVector2Array(), ignore_blindfold := false) -> Vector2:
	var viewport := view()
	var window := bounds.intersection(viewport)
	if not window.has_area():
		return Vector2.INF
	var center := window.get_center()
	var test_center := outline.is_empty() or Geometry2D.is_point_in_polygon(center, outline)
	if test_center:
		sync_exploration(viewport)
		if viewport.has_point(center) and _visible_in_view(center, viewport, ignore_blindfold, false):
			return center
	var shape := Shapes.rectangle(window)
	if not outline.is_empty():
		shape = Shapes.intersection(shape, outline)
		if shape.is_empty():
			return Vector2.INF
	if not test_center:
		sync_exploration(viewport)
	for exposed: PackedVector2Array in room.exposed:
		var part := Shapes.intersection(exposed, shape)
		if part.is_empty():
			continue
		if ignore_blindfold or actor.body.blindfold_level == 0:
			return Shapes.center(part)
		var nearest := Shapes.closest(part, actor.global_position)
		if actor.global_position.distance_to(nearest) <= _radius(viewport):
			return nearest
	if ignore_blindfold:
		return Vector2.INF
	if actor.body.blindfold_level == 0:
		return room.memory.anchor(shape)
	for i in _nearby_restored(viewport):
		if not window.intersects(_restored_bounds[i]):
			continue
		var lit := Shapes.intersection(shape, restored[i])
		if not lit.is_empty():
			return Shapes.center(lit)
	return room.memory.anchor(Shapes.intersection(shape, _aperture))

func _process(_delta: float) -> void:
	var viewport := view()
	sync_exploration(viewport)
	room.memory.upload()
	var level: int = actor.body.blindfold_level
	visible = level > 0
	if visible:
		if level != _last_level or room.revision != _last_revision:
			_material.set_shader_parameter("viewer", actor.global_position)
			_material.set_shader_parameter("radius", _radius(viewport))
			_material.set_shader_parameter("darkness", DARKNESS[level])
			_last_revision = room.revision
			queue_redraw()
	_last_level = level

func _draw() -> void:
	if not actor or not actor.body or actor.body.blindfold_level == 0:
		return
	draw_set_transform_matrix(global_transform.affine_inverse())
	# Darken the remembered map as well. Architectural fog is drawn above this layer.
	var viewport := view()
	var screen: Array[PackedVector2Array] = [Shapes.rectangle(viewport)]
	for part in _without_restored(screen, viewport):
		Shapes.paint(self, part, Color.WHITE)
