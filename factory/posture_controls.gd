extends PanelContainer

const Actor := preload("res://player/player.gd")
const Options := [
	[Actor.Posture.STANDING, &"posture_stand", "站立", "↑"],
	[Actor.Posture.CROUCHING, &"posture_crouch", "蹲下", "↑"],
	[Actor.Posture.SITTING, &"posture_sit", "坐下", "←"],
	[Actor.Posture.SUPINE, &"posture_lie", "仰躺", "↓"],
]
const Highlight := Color("#b2b9fa")
const Dark := Color("#111c2a")
const Face := preload("res://factory/command_face.gd")
@onready var device = $"../../../InputDevice"

@export var player: Actor
var buttons: Dictionary[Actor.Posture, Button] = {}
var mode_button := Button.new()
var preparation := CheckButton.new()
var reverse_button := Button.new()
var transition_bar := ProgressBar.new()
var _movement_locked := false

func _ready() -> void:
	var housing := StyleBoxFlat.new()
	housing.bg_color = Dark
	housing.border_color = Color("#4c5671")
	housing.border_width_top = 0
	housing.border_width_bottom = 0
	housing.content_margin_top = 0
	housing.content_margin_bottom = 0
	add_theme_stylebox_override("panel", housing)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",4)
	add_child(stack)
	stack.add_child(row)
	var group := ButtonGroup.new()
	for option in Options:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		Face.new().mount(button, [&"stand",&"sit",&"lie",&"crouch"][option[0]], true)
		button.pressed.connect(_choose_posture.bind(option[0]))
		button.gui_input.connect(_blocked_input.bind(option[0]))
		row.add_child(button)
		buttons[option[0]] = button
	buttons[Actor.Posture.SITTING].add_child(transition_bar)
	transition_bar.show_percentage = false
	transition_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_bar.max_value = 1.0
	transition_bar.step = 0.0
	for part in ["background","fill"]:
		var stripe := StyleBoxFlat.new()
		stripe.bg_color = Highlight if part == "fill" else Color("#3a405a")
		transition_bar.add_theme_stylebox_override(part, stripe)
	transition_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	transition_bar.offset_left = 3
	transition_bar.offset_right = -3
	transition_bar.offset_top = -5
	transition_bar.offset_bottom = -2
	transition_bar.hide()
	process_physics_priority = 1
	mode_button.name = "StandingMode"
	Face.new().mount(mode_button, &"gait", true)
	mode_button.pressed.connect(player.toggle_gait)
	var gait := HBoxContainer.new()
	gait.add_theme_constant_override("separation",4)
	stack.add_child(gait)
	gait.add_child(mode_button)
	preparation.text = "跳跃预备"
	preparation.set_pressed_no_signal(player.jump_preparation)
	preparation.toggled.connect(func(on: bool): player.jump_preparation = on)
	preparation.add_theme_font_size_override("font_size",14)
	gait.add_child(preparation)
	reverse_button.toggle_mode = true
	Face.new().mount(reverse_button, &"reverse", true)
	reverse_button.pressed.connect(player.toggle_reverse_mode)
	gait.add_child(reverse_button)
	device.changed.connect(_labels)
	_labels()
	player.reverse_mode_changed.connect(_show_mode)
	player.gait_changed.connect(_show_mode)
	_show_mode()
	player.posture_changed.connect(_show_posture)
	_show_posture(player.posture)
	_refresh_actions()

func _pad_up_pose() -> Actor.Posture:
	return Actor.Posture.CROUCHING if player.posture == Actor.Posture.STANDING else Actor.Posture.STANDING

func _labels() -> void:
	for option in Options:
		var key: InputEventKey = InputMap.action_get_events(option[1])[0]
		var shortcut: String = option[3] if device.using_gamepad else OS.get_keycode_string(key.physical_keycode)
		var inactive_up: bool = device.using_gamepad and option[3] == "↑" and option[0] != _pad_up_pose()
		buttons[option[0]].text = option[2] if device.using_touch or inactive_up else "%s  %s" % [shortcut, option[2]]
	reverse_button.text = "后退" if device.using_gamepad or device.using_touch else "R  后退"
	preparation.tooltip_text = "同向拨两次，第二次保持。" if device.using_touch else "开启后连按两次同一移动键，第二次按住起跳。"
	_show_mode()

func _physics_process(_delta: float) -> void:
	_refresh_actions()

func _refresh_actions() -> void:
	if _movement_locked != player.movement_locked:
		_movement_locked = player.movement_locked
		_show_mode()
	for pose in buttons:
		buttons[pose].disabled = pose != player.posture and not player.can_request_posture(pose)
	transition_bar.visible = player.posture_target >= 0
	if transition_bar.visible:
		var button := buttons[player.posture_target as Actor.Posture]
		if transition_bar.get_parent() != button:
			transition_bar.reparent(button, false)
		transition_bar.value = player.posture_progress

func _show_mode() -> void:
	preparation.visible = player.uses_standing_hop()
	preparation.disabled = player.movement_locked
	reverse_button.disabled = player.movement_locked or player.uses_standing_hop()
	reverse_button.set_pressed_no_signal(player.reverse_mode and not reverse_button.disabled)
	mode_button.disabled = player.movement_locked or not player.can_switch_gait()
	mode_button.visible = player.posture == Actor.Posture.CROUCHING or player.uses_standing_hop() or not mode_button.disabled
	var mode := player.gait_label()
	mode_button.text = mode if mode_button.disabled or device.using_touch else "%s  %s" % ["Y" if device.using_gamepad else "Q",mode]
	mode_button.tooltip_text = "" if mode_button.disabled else "切换步态"

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if event.is_action_pressed("toggle_reverse") and not reverse_button.disabled:
		player.toggle_reverse_mode()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("switch_gait") and mode_button.is_visible_in_tree() and not mode_button.disabled:
		player.toggle_gait()
		get_viewport().set_input_as_handled()
		return
	for option in Options:
		if event.is_action_pressed(option[1]):
			player.set_posture(_pad_up_pose() if event is InputEventJoypadButton and option[0] == Actor.Posture.STANDING else option[0])
			get_viewport().set_input_as_handled()
			return

func _blocked_input(event: InputEvent, value: Actor.Posture) -> void:
	if buttons[value].disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not player.can_request_posture(value):
		player.set_posture(value)

func _choose_posture(value: Actor.Posture) -> void:
	player.set_posture(value)
	_show_posture(player.posture)

func _show_posture(value: Actor.Posture) -> void:
	if device.using_gamepad:
		_labels()
	for pose in buttons:
		buttons[pose].set_pressed_no_signal(pose == value)

