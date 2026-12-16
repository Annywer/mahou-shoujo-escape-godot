extends Control

const Style := preload("res://factory/interface_finish.gd")

const GAUGE_LEFT := 34.0
const GAUGE_TOP := 22.0
const GAUGE_HEIGHT := 9.0
var caption: String
var color: Color
var reading := ""
var ratio := -1.0
var base_color: Color
var base_ratio := 0.0
var _last_value := -1.0
var _last_max := -1.0
var warning := false
var threshold: float
var glyph: int

func _init(title: String, kind: int, tone: Color, mark := -1.0) -> void:
	caption = title
	glyph = kind
	color = tone
	threshold = mark
	custom_minimum_size.y = 39
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_ALL
	accessibility_name = caption
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func display(current: float, maximum: float, alert := false, base := 0.0) -> void:
	var portion := clampf(base / maximum, 0.0, 1.0)
	if current == _last_value and maximum == _last_max and warning == alert and base_ratio == portion:
		return
	_last_value = current
	_last_max = maximum
	base_ratio = portion
	ratio = clampf(current / maximum, 0.0, 1.0)
	warning = alert
	reading = "%s / %s" % [String.num(current, 1).trim_suffix(".0"), String.num(maximum, 1).trim_suffix(".0")]
	accessibility_description = reading
	queue_redraw()

func _fill(rail: Rect2, fraction: float, tint: Color) -> void:
	var fill := Rect2(rail.position, Vector2(rail.size.x * fraction, rail.size.y))
	draw_rect(fill, tint)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1)), tint.lightened(.45))
	draw_rect(Rect2(fill.position + Vector2.DOWN * (fill.size.y - 2), Vector2(fill.size.x, 2)), tint.darkened(.22))

func _draw() -> void:
	var tint := Color("#f1a994") if warning else color
	var font := get_theme_default_font()
	var rail := Rect2(GAUGE_LEFT, GAUGE_TOP, size.x - GAUGE_LEFT, GAUGE_HEIGHT)
	var hovered := get_viewport().gui_get_hovered_control()
	var focus := get_viewport().gui_get_focus_owner()
	var selected := has_focus() or hovered == self or (hovered and is_ancestor_of(hovered)) or (focus and is_ancestor_of(focus))
	_draw_emblem(tint)
	var label_width := rail.size.x
	if warning or selected:
		var value := reading
		if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > rail.size.x:
			value = reading.replace(" / ", "/")
		var points := 16 if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= rail.size.x else 14
		label_width -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x + 6
		draw_string(font, Vector2(GAUGE_LEFT, 17), value, HORIZONTAL_ALIGNMENT_RIGHT, rail.size.x, points, Style.Print)
	if label_width >= font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x:
		draw_string(font, Vector2(GAUGE_LEFT, 17), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)
	if has_focus():
		draw_rect(Rect2(Vector2(-3,-3),size+Vector2(6,4)),Style.Print,false,1)
	draw_rect(rail, Color("#354359"))
	if ratio > 0:
		_fill(rail, ratio, tint)
	if base_ratio > 0:
		_fill(rail, base_ratio, base_color)
		if base_ratio < ratio:
			draw_rect(Rect2(rail.position.x + floorf(rail.size.x * base_ratio), rail.position.y, 1, rail.size.y), Style.Midnight)
	for i in range(1, 4):
		var x := rail.position.x + roundf(rail.size.x * i / 4)
		draw_line(Vector2(x + 2, rail.position.y), Vector2(x - 2, rail.end.y), Style.Midnight, 2, true)
	if threshold >= 0:
		var x := rail.position.x + roundf(rail.size.x * threshold)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4, rail.end.y + 6), Vector2(x, rail.end.y + 1), Vector2(x + 4, rail.end.y + 6)]), tint)

func _draw_emblem(tint: Color) -> void:
	draw_set_transform(Vector2(13, 19))
	match glyph:
		0:
			draw_colored_polygon(PackedVector2Array([Vector2(-2,-13),Vector2(9,-13),Vector2(2,-2),Vector2(10,-2),Vector2(-7,14),Vector2(-3,3),Vector2(-10,3)]), tint)
			draw_colored_polygon(PackedVector2Array([Vector2(-3,3),Vector2(10,-2),Vector2(-7,14)]), tint.darkened(.23))
		1:
			draw_polyline(PackedVector2Array([Vector2(0,-13),Vector2(10,0),Vector2(0,13),Vector2(-10,0),Vector2(0,-13)]), tint, 2, true)
			Style.spark(self, Vector2.ZERO, 8.5, tint)
		2:
			draw_colored_polygon(PackedVector2Array([Vector2(0,11),Vector2(-11,0),Vector2(-11,-6),Vector2(-7,-10),Vector2(-3,-10),Vector2(0,-7),Vector2(3,-10),Vector2(7,-10),Vector2(11,-6),Vector2(11,0)]), tint)
			draw_polyline(PackedVector2Array([Vector2(-11,-1),Vector2(-5,-1),Vector2(-2,-5),Vector2(1,3),Vector2(4,-1),Vector2(11,-1)]), Style.Midnight, 1.6, true)
		3:
			draw_circle(Vector2(7,-9), 3.3, tint, true, -1, true)
			draw_line(Vector2(4,-5), Vector2(-3,3), tint, 4, true)
			draw_polyline(PackedVector2Array([Vector2(-7,-9),Vector2(-3,-4),Vector2(3,-3),Vector2(10,2)]), tint, 2.5, true)
			draw_polyline(PackedVector2Array([Vector2(-12,0),Vector2(-8,4),Vector2(-3,3),Vector2(1,6),Vector2(8,6)]), tint, 3, true)
			draw_rect(Rect2(-11,10,22,2), tint)
	draw_set_transform(Vector2.ZERO)
