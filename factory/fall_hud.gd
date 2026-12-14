extends Control

const Playfield := preload("res://factory/playfield.gd")
const WindowSkin := preload("res://factory/folded_page.gd")
var window_skin := WindowSkin.new()
const Actor := preload("res://player/player.gd")
const Marker := preload("res://player/marker.gd")
const DIRECTIONS := {JOY_BUTTON_DPAD_UP: KEY_W, JOY_BUTTON_DPAD_LEFT: KEY_A, JOY_BUTTON_DPAD_DOWN: KEY_S, JOY_BUTTON_DPAD_RIGHT: KEY_D}
const ARROWS := {KEY_W: "↑", KEY_A: "←", KEY_S: "↓", KEY_D: "→"}
const PAPER := Color("#e8eafa")
const HIGHLIGHT := Color("#b2b9fa")
const INK := Color("#202339f5")
const WarningFont := preload("res://factory/art/fonts/display.otf")
@onready var actor: Actor = $"../../Player"
@onready var hud = $"../Location"
@onready var device = $"../../InputDevice"
var intro := preload("res://factory/portrait_motion.gd").new()
var elapsed := 0.0
const TouchSticks := preload("res://factory/touch_sticks.gd")
var stick := TouchSticks.new(TouchSticks.Mode.DIRECTIONS)

func _ready() -> void:
	intro.hide()
	add_child(intro)
	add_child(stick)
	stick.changed.connect(_answer_touch)
	intro.set_clip(preload("res://factory/art/qte/fall_motion.res"), preload("res://factory/art/qte/fall_atlas.webp"))
	actor.balance.threshold_reached.connect(_start_intro)
	resized.connect(_fit_intro)
	_fit_intro()

func _fit_intro() -> void:
	var area := Playfield.rect(size)
	intro.fit(area.grow(-roundf(area.size.y * 0.04)))

func _start_intro() -> void:
	stick.clear()
	elapsed = 0.0
	intro.seek(0.0)
	intro.modulate.a = 0.0
	intro.show()
	# Keep the spoken warning legible over the intro dimmer.
	hud.action_feed.z_index = z_index + 1
	show()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	queue_redraw()

func _process(delta: float) -> void:
	if intro.visible:
		var duration := intro.last_frame / intro.fps
		elapsed += delta
		if elapsed >= duration or not actor.balance.checking():
			intro.hide()
			hud.action_feed.z_index = 0
			if actor.balance.checking():
				actor.balance.start_input_window()
			get_tree().paused = false
			process_mode = Node.PROCESS_MODE_INHERIT
		else:
			intro.seek(elapsed * intro.fps)
			intro.modulate.a = smoothstep(0.0, 0.12, elapsed) * smoothstep(0.0, 0.12, duration - elapsed)
	var active := actor.in_jump() or actor.balance.checking()
	if visible != active:
		visible = active
		if not active: stick.clear()
	if active:
		queue_redraw()

func _answer_touch(axis: Vector2) -> void:
	if axis == Vector2.ZERO: return
	var key := KEY_A if axis.x < 0 else KEY_D
	if axis.y != 0: key = KEY_W if axis.y < 0 else KEY_S
	actor.answer_balance(key)
	if not actor.balance.checking(): stick.clear()

func _input(event: InputEvent) -> void:
	if intro.visible:
		get_viewport().set_input_as_handled()
		return
	if not actor.balance.checking():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		stick.touch(event)
		get_viewport().set_input_as_handled()
		return
	var key := 0
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventJoypadButton and event.pressed:
		key = DIRECTIONS.get(event.button_index, 0)
	actor.answer_balance(key)
	get_viewport().set_input_as_handled()

func _draw() -> void:
	if intro.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.11, 0.58 * intro.modulate.a))
		_draw_intro_warning()
	elif actor.balance.remaining > 0.0:
		_draw_sequence()
	elif actor.in_jump():
		var transform := actor.get_global_transform_with_canvas()
		var center := transform.origin
		var marker := actor.marker as Marker
		var gap := 38.0
		if marker and marker.pixel_mode:
			gap = marker.jump_guide_radius() * transform.y.length() + 6.0
			if actor.dexterity >= 10: gap += 18.0
		var at := (center + Vector2(-51, gap)).clamp(Vector2(4, 4), Playfield.rect(size).end - Vector2(106, 14)).round()
		var maximum := actor.fall_limit()
		var base := clampf(actor.fall_baseline() / maximum, 0.0, 1.0)
		var total := clampf((actor.fall_baseline() + actor.balance.added) / maximum, 0.0, 1.0)
		draw_rect(Rect2(at, Vector2(102, 10)), INK)
		at += Vector2(3, 3)
		draw_rect(Rect2(at, Vector2(96, 4)), Color("#4d5673"))
		draw_rect(Rect2(at, Vector2(96 * total, 4)), HIGHLIGHT.lerp(Color("#fa826f"), total))
		draw_rect(Rect2(at, Vector2(96 * base, 4)), Color("#df98bc"))
		draw_line(at + Vector2(96, -2), at + Vector2(96, 6), PAPER, 2)
		if actor.dexterity >= 10:
			var text := "%d / %d" % [roundi(total * maximum), roundi(maximum)]
			var font := get_theme_default_font()
			draw_string_outline(font, at + Vector2(0, -6), text, HORIZONTAL_ALIGNMENT_RIGHT, 96, 14, 3, INK)
			draw_string(font, at + Vector2(0, -6), text, HORIZONTAL_ALIGNMENT_RIGHT, 96, 14, PAPER)

func _exit_tree() -> void:
	if intro.visible:
		get_tree().paused = false

func _draw_intro_warning() -> void:
	var field := Playfield.rect(size)
	var anchor := intro.position + intro.canvas_size * intro.scale * Vector2(0.73, 0.22)
	var pop := Tween.interpolate_value(0.75, 0.25, minf(elapsed, 0.24), 0.24, Tween.TRANS_BACK, Tween.EASE_OUT) as float
	var scale_factor := pop * minf(field.size.x / 936.0, field.size.y / 840.0)
	var alpha := intro.modulate.a
	draw_set_transform(anchor.round(), -0.12, Vector2.ONE * scale_factor)
	var accent := Color("#ffae7e", alpha)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 14), Vector2(8, 5), Vector2(2, 12)]), accent)
	draw_colored_polygon(PackedVector2Array([Vector2(160,-43), Vector2(176,-59), Vector2(169,-44)]), accent)
	draw_colored_polygon(PackedVector2Array([Vector2(169,-34), Vector2(189,-40), Vector2(174,-31)]), accent)
	_warning_word("要", Vector2(0, 0), 35, PAPER, alpha)
	_warning_word("摔倒", Vector2(35, 2), 51, Color("#ffcd90"), alpha)
	_warning_word("了", Vector2(138, 0), 38, PAPER, alpha)
	draw_set_transform(Vector2.ZERO)

func _warning_word(word: String, baseline: Vector2, points: int, fill: Color, alpha: float) -> void:
	var shadow := baseline + Vector2(2, 4)
	draw_string_outline(WarningFont, shadow, word, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 6, Color("#46243c", alpha))
	draw_string_outline(WarningFont, shadow, word, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, Color("#cb5866", alpha))
	draw_string_outline(WarningFont, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, Color("#3c2334", alpha))
	draw_string(WarningFont, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(fill, alpha))

func _draw_sequence() -> void:
	var board := actor.balance
	var field := Playfield.rect(size)
	# Scroll the preview inside the playfield without shortening the input sequence.
	var capacity := maxi(1, floori((field.size.x - 64.0) / 42.0))
	var visible_keys := mini(capacity, board.sequence.size() - board.cursor)
	var width := maxf(220, 32 + visible_keys * 42)
	var box := Rect2(Vector2((field.size.x - width) * 0.5, size.y * 0.26).round(), Vector2(width, 92))
	draw_style_box(window_skin, box)
	var at := box.position + Vector2(14, 24)
	draw_string(hud.ui_font, at, "按箭头滑动" if device.using_touch else "稳住", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	draw_string(hud.ui_font, at, "%d / %d" % [board.cursor, board.sequence.size()], HORIZONTAL_ALIGNMENT_RIGHT, width - 28, 13, PAPER)
	var x := box.get_center().x - visible_keys * 21.0
	for i in visible_keys:
		var rect := Rect2(Vector2(x + i * 42 + 3, at.y + 9), Vector2(36, 32))
		var key := board.sequence[board.cursor + i]
		draw_rect(rect, HIGHLIGHT if i == 0 else Color("#39465a"))
		var symbol := str(ARROWS[key]) if device.using_gamepad or device.using_touch else OS.get_keycode_string(key)
		draw_string(hud.ui_font, rect.position + Vector2(0, 23), symbol, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20, INK if i == 0 else PAPER)
	var bar := Rect2(box.position + Vector2(13, 76), Vector2(width - 26, 4))
	draw_rect(bar, Color("#48576b"))
	bar.size.x *= board.remaining / Actor.FallBalance.WINDOW
	draw_rect(bar, HIGHLIGHT)
