extends ColorRect

signal closed

const Mix := preload("res://factory/audio_mix.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const Dial := preload("res://factory/art/alert_dial.svg")
const SAMPLES := {
	&"Voice": [preload("res://factory/audio/albion/field/sense/1-01.wav"), -5.0],
	&"Motor": [preload("res://player/vibration/a1.wav"), -12.0],
	&"Effects": [preload("res://factory/audio/field/unlock.wav"), -10.0],
	&"Interface": [preload("res://factory/audio/ui_success.wav"), -9.0]
}

var preview := AudioStreamPlayer.new()
var cutoff := Timer.new()
var commit := Timer.new()
var sliders := {}
var mutes := {}
var tests := {}
var dirty := false

func _ready() -> void:
	name = "AudioMenu"
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color.TRANSPARENT if get_parent() is ColorRect else Color("#0c1023ad")
	theme = Style.make_theme(preload("res://factory/art/fonts/body.otf"), 18)
	Mix.route(&"Master")
	add_child(preview)
	for timer in [cutoff, commit]:
		timer.one_shot = true
		add_child(timer)
	cutoff.timeout.connect(preview.stop)
	commit.timeout.connect(_save)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.window())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var header := Style.print_header(column)
	var title := Style.label("音量设置", 26, Style.Print, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	_button(header, "返回", 90).pressed.connect(_back)
	for key: StringName in Mix.CHANNELS:
		_row(column, key)
		if key == &"Master": column.add_child(HSeparator.new())
	_refresh_tests()
	sliders[&"Master"].grab_focus()

static func speaker(button: Button, at: Vector2, silent: bool, ink: Color) -> void:
	var shape := PackedVector2Array()
	for p in [Vector2(-12,-5),Vector2(-7,-5),Vector2(0,-11),Vector2(0,11),Vector2(-7,5),Vector2(-12,5)]:
		shape.append(at + p)
	button.draw_colored_polygon(shape, ink)
	if silent:
		for side in [-1,1]:
			button.draw_line(at+Vector2(4,side*4),at+Vector2(12,-side*4),ink,2,true)
	else:
		for radius in [7,12]: button.draw_arc(at, radius, -0.82, 0.82, 18, ink, 2, true)

func _button(row: Container, caption: String, width: int, audition := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(width, 46)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if audition: button.set_meta(&"audio_preview", true)
	Device.bind_menu_accept(button)
	row.add_child(button)
	return button

func _row(column: Container, key: StringName) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 15)
	column.add_child(row)
	var pair: Array = Mix.levels[key]
	var caption: String = Mix.CHANNELS[key]
	var tone := Style.Gold if key == &"Master" else Style.Highlight
	var mute := _button(row, "", 50)
	mutes[key] = mute
	mute.toggle_mode = true
	mute.button_pressed = pair[1]
	var title := Style.label(caption, 20, tone if key == &"Master" else Style.Print)
	title.custom_minimum_size.x = 86
	row.add_child(title)
	var slider := HSlider.new()
	sliders[key] = slider
	slider.accessibility_name = caption
	slider.custom_minimum_size = Vector2(286, 46)
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	slider.value = pair[0]
	for state in ["grabber", "grabber_highlight"]:
		slider.add_theme_icon_override(state, Dial)
	slider.add_theme_stylebox_override("slider", Style.box(Style.Rim, Color.TRANSPARENT, 0, 4, 4))
	for state in ["grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state, Style.box(tone, Color.TRANSPARENT, 0, 4, 4))
	row.add_child(slider)
	var label := Style.label("", 19, Style.Print)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = 60
	row.add_child(label)
	mute.draw.connect(func():
		var silent := mute.button_pressed or slider.value == 0
		speaker(mute, mute.size * 0.5, silent, Style.Quiet if silent else tone)
	)
	var refresh := func():
		var silent := mute.button_pressed or slider.value == 0
		mute.tooltip_text = ("取消静音" if silent else "静音") + " · " + caption
		mute.accessibility_name = mute.tooltip_text
		mute.queue_redraw()
		slider.modulate.a = 0.52 if silent else 1.0
		label.text = "静音" if mute.button_pressed else "%d%%" % slider.value
		label.add_theme_color_override("font_color", Style.Quiet if silent else tone)
	refresh.call()
	slider.value_changed.connect(func(_amount: float):
		mute.set_pressed_no_signal(false)
		refresh.call()
		_change(key)
	)
	mute.toggled.connect(func(_on: bool):
		if slider.value == 0:
			slider.value = 100
			return
		refresh.call()
		_change(key)
	)
	if key == &"Master":
		var reset := _button(row, "重置", 80)
		reset.tooltip_text = "恢复全部音量"
		reset.pressed.connect(_reset)
	else:
		var test := _button(row, "试听", 80, true)
		test.accessibility_name = "试听" + caption
		test.pressed.connect(_listen.bind(key))
		tests[key] = test

func _change(key: StringName) -> void:
	Mix.adjust(key, int(sliders[key].value), mutes[key].button_pressed)
	_refresh_tests()
	dirty = true
	commit.start(0.35)

func _refresh_tests() -> void:
	var muted := AudioServer.is_bus_mute(0)
	for key in tests:
		tests[key].disabled = muted or AudioServer.is_bus_mute(AudioServer.get_bus_index(key))

func _listen(key: StringName) -> void:
	preview.stop()
	preview.bus = key
	preview.stream = SAMPLES[key][0]
	preview.volume_db = SAMPLES[key][1]
	preview.play()
	cutoff.start(2.5)

func _reset() -> void:
	for key in sliders:
		mutes[key].button_pressed = false
		sliders[key].value = 100

func _save() -> void:
	if not dirty: return
	dirty = not Mix.save()
	if dirty: push_warning("Could not save volume settings.")

func _exit_tree() -> void:
	_save()

func _back() -> void:
	preview.stop()
	hide()
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]):
		get_viewport().set_input_as_handled()
		_back()
