@tool
extends StaticBody2D

@export_enum("货箱", "滚筒输送线", "装配机械臂", "冷却泵", "机柜", "操作台", "单人床") var kind: int = 0:
	set(value):
		kind = value
		queue_redraw()
@export var footprint := Vector2(80, 52):
	set(value):
		footprint = value
		queue_redraw()

var overhead_art:Texture2D

const CrateArt := preload("res://factory/art/case.webp")
const RackArt := preload("res://factory/art/rack.webp")
const CotArt := preload("res://factory/art/cot.webp")
const Footprints := preload("res://factory/art/prop_footprints.tres")
const MODELS := {0: CrateArt, 4: RackArt, 6: CotArt}
const Shadow := preload("res://factory/ground_shadow.gd")
const DARK := Color("#283936")
const STEEL := Color("#6c7a76")
const LIGHT := Color("#b0b9af")
const AMBER := Color("#dba852")
const RUBBER := Color("#44514d")
const TEAL := Color("#93cbc2")

func _enter_tree() -> void:
	add_to_group(&"survey_fixtures")

func survey_bounds() -> Rect2:
	return global_transform * Rect2(-footprint * 0.5, footprint)

func _ready() -> void:
	if not Engine.is_editor_hint():
		var solid := CollisionShape2D.new()
		if MODELS.has(kind):
			solid.shape = Footprints.shape_for(MODELS[kind], footprint)
		else:
			var shape := RectangleShape2D.new()
			shape.size = footprint
			solid.shape = shape
		add_child(solid)

func _box(rect: Rect2, fill: Color, border: Color = DARK, weight := 2.0) -> void:
	draw_rect(rect, fill)
	draw_rect(rect, border, false, weight)

func _draw() -> void:
	var r := Rect2(-footprint / 2.0, footprint)
	if overhead_art:
		if kind==6:
			draw_set_transform(Vector2.ZERO,PI*0.5)
			var rotated_size:=Vector2(footprint.y,footprint.x)
			draw_texture_rect(overhead_art,Rect2(-rotated_size*0.5,rotated_size),false)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect(overhead_art,r,false)
		return
	Shadow.paint(self, r.grow(-0.8), 0.65 if kind == 6 else 1.0)
	if MODELS.has(kind):
		draw_texture_rect(MODELS[kind], r, false)
		return
	match kind:
		1: _conveyor(r)
		2: _arm(r)
		3: _pump(r)
		5: _console(r)

func _conveyor(r: Rect2) -> void:
	_box(r, STEEL)
	_box(r.grow(-6), RUBBER)
	for x in range(int(r.position.x) + 12, int(r.end.x) - 6, 10):
		draw_line(Vector2(x, r.position.y + 8), Vector2(x, r.end.y - 8), LIGHT, 3)
	for y in [r.position.y + 2, r.end.y - 3]:
		draw_line(Vector2(r.position.x + 4,y), Vector2(r.end.x - 4,y), AMBER, 2)
	# An unfinished chassis sits on the rollers; it is a static production prop.
	var hubs := [Vector2(-20,-11), Vector2(20,-11), Vector2(-20,11), Vector2(20,11)]
	for hub: Vector2 in hubs:
		draw_line(Vector2.ZERO, hub, DARK, 6, true)
		draw_circle(hub, 6, DARK, true, -1, true)
		draw_circle(hub, 3, STEEL, true, -1, true)
	_box(Rect2(-12,-8,24,16), LIGHT)

func _arm(r: Rect2) -> void:
	_box(r, RUBBER)
	_box(r.grow(-5), STEEL, LIGHT, 1.4)
	var base := Vector2(-r.size.x * 0.25, r.size.y * 0.19)
	var elbow := Vector2(-r.size.x * 0.11, -r.size.y * 0.23)
	var wrist := Vector2(r.size.x * 0.22, -r.size.y * 0.13)
	draw_circle(base,14,DARK,true,-1,true)
	for joint in [[base,elbow,12.0],[elbow,wrist,9.0]]:
		draw_line(joint[0],joint[1],DARK,joint[2]+4,true)
		draw_line(joint[0],joint[1],AMBER,joint[2],true)
	for pivot in [base,elbow,wrist]:
		draw_circle(pivot, 5, DARK, true, -1, true)
		draw_circle(pivot, 2, LIGHT, true, -1, true)
	draw_polyline(PackedVector2Array([wrist + Vector2(-4,11), wrist, wrist + Vector2(6,8)]), DARK, 3, true)

func _pump(r: Rect2) -> void:
	_box(r, RUBBER)
	for t in [-0.24, 0.24]:
		var center := Vector2(t * r.size.x, 0)
		var radius := minf(r.size.y * 0.4, r.size.x * 0.21)
		draw_circle(center, radius, DARK, true, -1, true)
		draw_circle(center, radius - 3, STEEL, true, -1, true)
		for j in range(6):
			var spoke := Vector2.RIGHT.rotated(TAU * j / 6.0)
			draw_line(center + spoke * 6, center + spoke.rotated(0.4) * (radius - 5), LIGHT, 4, true)
		draw_circle(center, 5, RUBBER, true, -1, true)

func _console(r: Rect2) -> void:
	_box(r, RUBBER)
	_box(r.grow(-4), LIGHT, STEEL)
	var screen := Rect2(r.position + Vector2(9,8), Vector2(r.size.x*0.54, r.size.y-17))
	_box(screen, DARK, STEEL)
	draw_line(screen.get_center() - Vector2(screen.size.x*0.3,0), screen.get_center() + Vector2(screen.size.x*0.25,0), TEAL, 2)
	for j in range(3):
		draw_circle(Vector2(r.end.x-12, r.position.y+12+7*j), 2.5, AMBER if j == 0 else STEEL, true,-1,true)
