extends Control

const STEEL := Color("#26394c")
const INK := Color("#101d30")
const BRASS := Color("#d5a765")
const LIGHT := Color("#ffe7a9")
const MINT := Color("#77f8d4")
var total := 0
var hits := 0
var lift := 0.0
var glow := 0.0
var shake := 0.0

func animate(flash: float, success: bool, opened: bool) -> void:
	if flash <= 0 and glow == 0 and shake == 0: return
	glow = minf(1, flash * 4) if success else 0.0
	shake = sin(flash * 78) * 9 * minf(1, flash * 4) if not success else 0.0
	lift = smoothstep(0, 0.34, 0.56 - flash) if opened else 0.0
	queue_redraw()

func _plate(c: Vector2, w: float, h: float, bevel: float, top: Color, bottom: Color) -> void:
	var x := w / 2
	var y := h / 2
	var b := bevel
	var pts := PackedVector2Array([
		c + Vector2(-x+b,-y),c + Vector2(x-b,-y),c + Vector2(x,-y+b),c + Vector2(x,y-b),
		c + Vector2(x-b,y),c + Vector2(-x+b,y),c + Vector2(-x,y-b),c + Vector2(-x,-y+b)])
	draw_polygon(pts,PackedColorArray([top,top,top,bottom,bottom,bottom,bottom,top]))

func _shackle(c: Vector2, width: float, ink: Color) -> void:
	var pts := PackedVector2Array([c+Vector2(-88,126)])
	for i in 65:
		pts.append(c+Vector2.RIGHT.rotated(PI+PI*i/64.0)*88)
	pts.append(c+Vector2(88,67))
	draw_polyline(pts,ink,width,true)

func _gem(c: Vector2, radius: float, ink: Color) -> void:
	var p := PackedVector2Array([c+Vector2.UP*radius,c+Vector2.RIGHT*radius,c+Vector2.DOWN*radius,c+Vector2.LEFT*radius])
	draw_polygon(p,PackedColorArray([ink.lightened(0.45),ink,ink.darkened(0.35),ink]))

func _dial() -> void:
	var c := Vector2(0,8)
	for radius in [202,225,232]:
		draw_arc(c,radius,0,TAU,240,Color("#c0dded30"),1.2,true)
	for i in 120:
		var v := Vector2.RIGHT.rotated(i * TAU / 120)
		var major := i % 5 == 0
		draw_line(c+v*207,c+v*(222 if major else 213),Color("#bbdeef70" if major else "#bbdeef38"),2 if major else 1,true)
	for i in 8:
		var v := Vector2.RIGHT.rotated(i*PI/4)
		_gem(c+v*232,5,Color("#b2d3e5"))
		draw_arc(c,237,i*PI/4+0.12,i*PI/4+0.65,30,Color("#f3daa04d"),1.3,true)
	for i in 12:
		draw_circle(c,198-i*7,Color(0.48,0.78,0.97,0.018 + glow*0.015),true,-1,true)

func _draw() -> void:
	_dial()
	draw_set_transform(Vector2(shake,0))
	var shackle := Vector2(0,-69-lift*72)
	_shackle(shackle+Vector2(0,4),49,INK)
	_shackle(shackle,44,Color("#795837"))
	_shackle(shackle,40,Color("#e2b875"))
	_shackle(shackle+Vector2(0,-2),34,Color("#9b7247"))
	_shackle(shackle+Vector2(0,-3),26,Color("#ebc985"))
	_shackle(shackle+Vector2(-2,-5),12,Color("#ffeab7"))
	_shackle(shackle+Vector2(-4,-6),4,Color("#fff6d7"))
	for sign_x in [-1,1]:
		var ferrule := Vector2(sign_x*88,-35)
		_plate(ferrule,61,30,6,INK,STEEL)
		_plate(ferrule,57,25,5,LIGHT,BRASS)
		_plate(ferrule,52,17,4,STEEL,INK)
	var center := Vector2(0,56)
	_plate(center+Vector2(0,9),334,197,34,INK,Color("#101b29"))
	_plate(center,330,194,32,LIGHT,Color("#835535"))
	_plate(center,320,184,29,Color("#f6d695"),BRASS)
	_plate(center,312,176,26,Color("#162437"),Color("#5b8194"))
	_plate(center,305,167,23,Color("#415f76"),Color("#192a40"))
	_plate(center,289,151,18,Color("#8f815d"),Color("#64583f"))
	_plate(center,286,148,17,Color("#324c65"),Color("#142239"))
	for side in [-1,1]:
		for row in [-1,1]:
			var screw := center + Vector2(side*129,row*58)
			draw_circle(screw,6,INK,true,-1,true)
			draw_circle(screw,4.3,BRASS,true,-1,true)
			draw_line(screw-Vector2(2,2),screw+Vector2(2,2),STEEL,1.6,true)
			var v := Vector2(side,row)
			for i in 3:
				var start := center + Vector2(114-i*10,15+i*9)*v
				draw_polyline(PackedVector2Array([start, start+Vector2(-20,0)*v,center+Vector2(49,47+i*7)*v]),Color("#dfc48591"),1.6,true)
		_gem(center+Vector2(side*120,0),10,BRASS)
		_gem(center+Vector2(side*120,0),6,MINT if lift>0 else LIGHT)
	var hub := center-Vector2(0,8)
	for pair in [[68,INK],[65,BRASS],[61,LIGHT],[58,Color("#705541")],[54,Color("#21354c")],[46,INK],[43,Color("#dfb775")],[39,Color("#ffe4a1")]]:
		draw_circle(hub,pair[0],pair[1],true,-1,true)
	for i in 36:
		var v := Vector2.RIGHT.rotated(i*TAU/36)
		draw_line(hub+v*48,hub+v*53,Color("#aeb8b6"),1.6,true)
	draw_circle(hub+Vector2(0,-7),14,INK,true,-1,true)
	draw_colored_polygon(PackedVector2Array([hub+Vector2(-5,-7),hub+Vector2(5,-7),hub+Vector2(11,22),hub+Vector2(-11,22)]),INK)
	for i in total:
		var gem := center + Vector2((i-(total-1)*0.5)*29,78)
		_gem(gem,12,INK)
		_gem(gem,9,LIGHT if i<hits else Color("#8c846d"))
		_gem(gem,7,MINT if i<hits else Color("#293c50"))
		if i<hits: draw_circle(gem,13,Color(MINT,0.12+glow*0.14),true,-1,true)
