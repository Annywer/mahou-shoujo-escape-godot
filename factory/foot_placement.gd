extends Control

const Feet := preload("res://factory/raised_feet.gd")
const DURATION := 1.65
var motion: Feet
var _grip: PackedVector2Array
var _icon: Sprite2D
var _elapsed := 0.0
var _player

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)
	hide()
	set_process(false)

func present(item, player) -> void:
	if not motion:
		motion = Feet.new()
		_grip = motion.track_anchor(Feet.toe_grip)
		add_child(motion)
		_icon = Sprite2D.new()
		add_child(_icon)
	_player = player
	motion.show_equipment(player.body)
	motion.seek(0.0)
	_icon.texture = item.icon
	_elapsed = 0.0
	move_to_front()
	show()
	set_process(true)
	_process(0.0)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION or _player.restraint_controls or _player.being_escorted:
		hide()
		set_process(false)
		return
	motion.advance_loop(delta)
	modulate.a = smoothstep(0.0, 0.12, _elapsed) * (1.0 - smoothstep(DURATION - 0.24, DURATION, _elapsed))
	# Keep the cut-in inside the map, behind messages and the control dock.
	var panel = get_parent().console
	var top: float = panel.map_header.size.y
	var area := Vector2(panel.dock.size.x, panel.dock.position.y - top)
	var zoom := minf(area.x * 0.32 / 1488.0, area.y * 0.71 / 2208.0)
	size = (motion.canvas_size * zoom).ceil()
	var slide := (1.0 - modulate.a) * size.x * 0.24
	position = Vector2(area.x - size.x, top + (area.y - size.y) * 0.52).round()
	motion.scale = Vector2.ONE * zoom
	motion.position = Vector2(slide,0)
	var at := motion.transform * (Feet.toe_grip + motion.anchor_delta(_grip))
	var drop := smoothstep(0.48,1.20,_elapsed)
	_icon.position = at + Vector2(-size.x * 0.15 * drop, size.y * 0.28 * drop * drop)
	_icon.modulate.a = 1.0 - smoothstep(0.65,1.0,drop)
	if _icon.texture:
		var extent := _icon.texture.get_size()
		_icon.scale = Vector2.ONE * size.x * 0.16 / maxf(extent.x, extent.y)

func _draw() -> void:
	var a := Vector2(0, size.y * 0.15)
	var b := Vector2(size.x, 0)
	var c := Vector2(size.x, size.y * 0.84)
	var d := Vector2(0, size.y * 0.99)
	draw_polygon(PackedVector2Array([a,b,c,d]), PackedColorArray([
		Color("#12223500"), Color("#142238e8"), Color("#142238e8"), Color("#12223500")]))
	for edge in [[a,b],[d,c]]:
		var end: Vector2 = edge[1]
		draw_line(end.lerp(edge[0],0.7),end,Color("#97d5e68c"),1.5,true)
		draw_line(end.lerp(edge[0],0.16),end,Color("#a7f1dc"),3.0,true)
