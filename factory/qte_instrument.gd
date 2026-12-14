extends RefCounted

const Style := preload("res://factory/interface_finish.gd")
const Line := Color("#425664")

static func key_origin(width: float, top: float, side: int) -> Vector2:
	return Vector2(width * (0.26 if side == 0 else 0.74), top)

static func keycap(c: Control, center: Vector2, label: String, active: bool, down: bool) -> void:
	var fill := Style.Accent if active else Color("#393f5b")
	var ink := Style.Paper if active else Style.Print
	var y := center.y + (2 if down else 0)
	var direction := -1 if center.x < c.size.x * 0.5 else 1
	var transform := Transform2D(0,Vector2(center.x,y)).scaled_local(Vector2(direction,1))
	var shape := transform * PackedVector2Array([Vector2(-34,0),Vector2(24,0),
		Vector2(39,16),Vector2(24,32),Vector2(-34,32)])
	c.draw_colored_polygon(shape,fill.darkened(0.11) if down else fill)
	shape.append(shape[0])
	c.draw_polyline(shape,Style.Highlight if active else Color("#687590"),1.3,true)
	c.draw_string(c.get_theme_default_font(),Vector2(center.x-32,y+23),label,HORIZONTAL_ALIGNMENT_CENTER,64,18,ink)

static func shuttle(c: Control, x: float, y: float, ink: Color) -> void:
	var center := Vector2(x,y)
	var face := PackedVector2Array()
	for p in [Vector2(-10,-13),Vector2(-6,-18),Vector2(6,-18),Vector2(10,-13),Vector2(10,13),Vector2(5,18),Vector2(-6,18),Vector2(-10,13)]:
		face.append(center+p)
	c.draw_colored_polygon(face,Color("#273541"))
	for i in face.size():
		c.draw_line(face[i],face[(i+1)%face.size()],ink if i<4 else ink.darkened(.4),2,true)
	for k in [-6,0,6]:
		c.draw_line(center+Vector2(-5,k),center+Vector2(5,k),ink,2,true)
	c.draw_colored_polygon(PackedVector2Array([center+Vector2(-3,21),center+Vector2(3,21),center+Vector2(0,24)]),ink)

static func dial(c: Control, center: Vector2, radius: float, value: float, tint: Color) -> void:
	c.draw_arc(center,radius,0,TAU,48,Line,2,true)
	if value>0:
		c.draw_arc(center,radius,-PI/2,-PI/2+TAU*minf(value,1.0),48,tint,3,true)
	c.draw_circle(center,2,tint,true,-1,true)
