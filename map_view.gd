extends Control

const ActorMarker := preload("res://player/marker.gd")
const MapFloor := preload("res://search_floor.gd")
const Memory := preload("res://factory/explored_map.gd")
const Fog := preload("res://factory/map_visibility.gdshader")
const FontFace := preload("res://factory/art/fonts/body.otf")
const Gold := Color("#ffca77")
const Mint := Color("#70e2cf")
const Ink := Color("#121826")
const Paper := Color("#e2ecf6")
const MiniSize := Vector2(176, 134)

signal dismissed
signal expand_requested
var layout: Dictionary
var memory: Memory
var reveal_all := false
var compact := false
var player_point := Vector2.INF
var heading := 0.0
var posture := 0
var _extent := Rect2()
var _geometry := Node2D.new()
var _marks := Node2D.new()
var _pressed := false
const Device := preload("res://factory/input_device.gd")
var device: Device

func configure(plan: Dictionary, explored: Memory, debug: bool, mini: bool, input_device: Device) -> void:
	device = input_device
	device.changed.connect(_marks.queue_redraw if mini else queue_redraw)
	layout = plan
	memory = explored
	reveal_all = debug
	compact = mini
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "放大地图" if compact else "收起地图"
	if compact:
		size = MiniSize
		mouse_entered.connect(_marks.queue_redraw)
		mouse_exited.connect(_marks.queue_redraw)
	for f in layout.floors:
		var area := Rect2(f[0], f[1], f[2], f[3])
		_extent = _extent.merge(area) if _extent.has_area() else area
	if not debug:
		var mask := ShaderMaterial.new()
		mask.shader = Fog
		var bounds := _to_plan(memory.bounds)
		mask.set_shader_parameter("plan_bounds", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
		mask.set_shader_parameter("explored", memory.texture)
		_geometry.material = mask
	add_child(_geometry)
	_geometry.draw.connect(_paint_plan)
	add_child(_marks)
	_marks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_marks.draw.connect(_paint_marks)
	resized.connect(_frame)

func _to_plan(world: Rect2) -> Rect2:
	return Rect2((world.position - MapFloor.OFFSET) / MapFloor.PLAN_SCALE, world.size / MapFloor.PLAN_SCALE)

func follow(world: Vector2, angle: float, pose := 0) -> void:
	posture = pose
	var point := (world - MapFloor.OFFSET) / MapFloor.PLAN_SCALE
	if compact and player_point == point:
		if heading != angle:
			heading = angle
			_marks.queue_redraw()
		return
	player_point = point
	heading = angle
	_frame()

func _frame() -> void:
	if player_point == Vector2.INF: return
	var scale_factor := 0.62
	var center := player_point
	if not compact:
		var area := _extent if reveal_all else _to_plan(memory.explored_bounds).intersection(_extent)
		if not area.has_area(): area = Rect2(player_point, Vector2.ONE)
		area = area.expand(player_point).grow(16)
		center = area.get_center()
		scale_factor = minf(4.5, minf((size.x - 112) / area.size.x, (size.y - 152) / area.size.y))
	_geometry.scale = Vector2.ONE * scale_factor
	_geometry.position = size * 0.5 - center * scale_factor
	_marks.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
	accept_event()
	if event.pressed:
		_pressed = true
		return
	var clicked := _pressed and Rect2(Vector2.ZERO, size).has_point(event.position)
	_pressed = false
	if not clicked: return
	if compact: expand_requested.emit()
	else: dismissed.emit()

func _input(event: InputEvent) -> void:
	if compact or not visible or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode in [KEY_M, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		dismissed.emit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#111725ed") if compact else Ink)
	var step := 18 if compact else 40
	for x in range(0, int(size.x), step):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color("#829bc311"))
	for y in range(0, int(size.y), step):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#829bc311"))
	if not compact:
		var title := "工厂平面图" if reveal_all else "探索地图"
		draw_string(FontFace, Vector2(32, 44), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Paper)
		draw_string(FontFace, Vector2(32, size.y - 23), "角色　当前位置　　 箭头　朝向　　 金线　门", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#afbdd1"))
		draw_string(FontFace, Vector2(size.x - 250, 42), "点按收起" if device.using_touch else "点击收起　 M / Esc", HORIZONTAL_ALIGNMENT_RIGHT, 216, 17, Paper)

# Static geometry stays in plan coordinates. Only its transform and the shared exploration texture change.
func _paint_plan() -> void:
	for f in layout.floors:
		var fill := Color("#354655") if f[4] == "环廊" else Color("#435b67")
		_geometry.draw_rect(Rect2(f[0], f[1], f[2], f[3]), fill)
	for wall in layout.walls:
		_geometry.draw_line(Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), Color("#a2b9c5"), 3.0 if compact else 1.4)
	for door in layout.doors:
		var p := Vector2(door[0], door[1])
		var axis := Vector2.DOWN if door[2] else Vector2.RIGHT
		_geometry.draw_line(p - axis * 10, p + axis * 10, Gold, 5 if compact else 3)

func _known(point: Vector2) -> bool:
	return reveal_all or memory.knows(MapFloor.world(point.x, point.y))

func _paint_marks() -> void:
	if player_point == Vector2.INF: return
	var t := _geometry.transform
	var p := t * player_point
	if not compact:
		var labeled := {}
		for f in layout.floors:
			var room: String = f[4]
			if room == "环廊" or labeled.has(room): continue
			var center := Vector2(f[0] + f[2] * 0.5, f[1] + f[3] * 0.5)
			if not _known(center): continue
			labeled[room] = true
			var at := t * center
			if absf(at.x - p.x) < 76 and absf(at.y - p.y) < 52:
				at.y = p.y + (52 if at.y > p.y else -52)
			var label := "东侧大门" if room == "东侧出口" else room
			var baseline := at + Vector2(-70, 5)
			_marks.draw_string_outline(FontFace, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, 140, 15, 4, Ink)
			_marks.draw_string(FontFace, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, 140, 15, Paper)
	else:
		var hover := get_viewport().gui_get_hovered_control() == self
		_marks.draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Mint if hover else Color("#687893"), false, 2)
		for corner in [Vector2(1,1), Vector2(-1,1), Vector2(1,-1), Vector2(-1,-1)]:
			var origin: Vector2 = size * 0.5 - (size * 0.5 - Vector2.ONE) * corner
			_marks.draw_polyline(PackedVector2Array([origin + Vector2(10 * corner.x,0), origin, origin + Vector2(0,10 * corner.y)]), Mint, 2)
		_marks.draw_rect(Rect2(size.x - 26, size.y - 24, 21, 19), Ink)
		_marks.draw_string(FontFace, size - Vector2(26, 9), "＋" if device.using_touch else "M", HORIZONTAL_ALIGNMENT_CENTER, 21, 13, Paper)
	var arrow := PackedVector2Array([Vector2(0,-9), Vector2(6,6), Vector2(0,3), Vector2(-6,6)])
	if compact:
		_marks.draw_circle(p, 10, Color("#121826de"))
		_marks.draw_colored_polygon(Transform2D(heading, p) * arrow, Gold)
		return
	_marks.draw_circle(p, 24, Ink, true, -1, true)
	_marks.draw_arc(p, 23, 0, TAU, 64, Gold, 2, true)
	var tip := p + Vector2.UP.rotated(heading) * 29
	_marks.draw_colored_polygon(Transform2D(heading, tip).scaled_local(Vector2.ONE * 1.35) * arrow, Ink)
	_marks.draw_colored_polygon(Transform2D(heading, tip) * arrow, Gold)
	ActorMarker.draw_actor(_marks, posture, heading, p.round(), 1.0)
