extends Node2D

enum Cue { CATCH, SLIDE, SNAP }
const SECONDS := [0.28, 0.36, 0.52]
const INK := Color("#192130")
const MINT := Color("#88efda")
const GOLD := Color("#ffb352")
const HOT := Color("#fff3c7")

var cue: Cue
var age := 0.0
var span: float

func play(kind: Cue, offset: Vector2) -> void:
	cue = kind
	age = 0.0
	rotation = offset.angle()
	# Keep the slider between the hook and the edge of the character marker.
	span = clampf(offset.length() - 5.0, 6.0, 11.0)
	z_index = 5
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if age >= SECONDS[cue]:
		hide()
		set_process(false)
	else:
		queue_redraw()

func _stroke(a: Vector2, b: Vector2, tint: Color, width: float) -> void:
	draw_line(a, b, Color(INK, tint.a * 0.8), width + 0.65, true)
	draw_line(a, b, tint, width, true)

func _draw() -> void:
	var t: float = age / SECONDS[cue]
	var fade := 1.0 - smoothstep(0.35, 1.0, t)
	if cue == Cue.CATCH:
		# Two jaws close around the actual attachment point.
		var radius := 3.0 + 6.0 * (1.0 - smoothstep(0.0, 0.55, t))
		for angle: float in [0.0, PI]:
			draw_arc(Vector2.ZERO, radius, angle-1.1, angle+1.1, 18, Color(INK, fade), 1.6, true)
			draw_arc(Vector2.ZERO, radius, angle-1.1, angle+1.1, 18, Color(MINT, fade), 0.85, true)
		draw_circle(Vector2.ZERO, 1.6 * fade, Color(Color.WHITE, fade), true, -1, true)
		return

	var snap := cue == Cue.SNAP
	var out := 1.0 - pow(1.0 - t, 3)
	var front := minf(1.0, t * (6.0 if snap else 1.5))
	var center := Vector2(span * 0.38, 0)
	if snap:
		_burst(center, out, fade)
	# Stagger the two rows of teeth. A steady pull opens them in sequence.
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var f := (i + (0.7 if side > 0 else 0.3)) / 5.0
			var spread := smoothstep(f - 0.15, f + 0.35, front)
			var at := Vector2(f * span, side * (0.55 + spread * (1.0 - f) * 4.0))
			var axis := Vector2.DOWN
			if snap:
				var travel := Vector2((i - 2.0) * 4.9 + side * 1.4, side * (7.0 + (i * 5 % 7)))
				at += travel * out + Vector2.DOWN.rotated(-global_rotation) * 7.0 * t * t
				axis = axis.rotated(side * (i * 4 + 3) * t)
			var tint := HOT if snap else MINT.lerp(Color.WHITE, spread)
			_stroke(at - axis * 0.65, at + axis * 0.65, Color(tint, fade), 0.85)
	if not snap:
		var tab := Vector2(front * span, 0)
		_stroke(tab - Vector2(2.6,0), tab, Color(HOT, fade), 1.8)

func _burst(center: Vector2, out: float, fade: float) -> void:
	var flash := 1.0 - smoothstep(0.0, 0.18, age)
	for side: float in [-1.0, 1.0]:
		var angle := side * PI / 2.0
		draw_arc(center, 2.0 + 12.0 * out, angle - 0.73, angle + 0.73, 18, Color(GOLD, fade * (1.0 - out)), 1.1, true)
		for i in 5:
			var ray := Vector2.from_angle(angle + (i - 2) * 0.49)
			var tip := center + ray * (3.0 + out * (21.0 if i % 2 == 0 else 15.0))
			draw_line(tip - ray * (1.0 - out) * 7.0, tip, Color(GOLD, fade), 0.85, true)
	if flash > 0:
		draw_circle(center, 6.0 * flash, Color(GOLD, flash * 0.38), true, -1, true)
		for axis in [Vector2(4, 0), Vector2(0, 9)]:
			draw_line(center - axis * flash, center + axis * flash, Color(HOT, flash), 2.1 * flash, true)
		draw_circle(center, 2.4 * flash, Color(Color.WHITE, flash), true, -1, true)
