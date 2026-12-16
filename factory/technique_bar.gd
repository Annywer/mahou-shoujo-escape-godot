extends HBoxContainer

const Actor := preload("res://player/player.gd")
const Move := Actor.Techniques.Move
@onready var actor: Actor = $"../../../Player"
@onready var device = $"../../../InputDevice"
var punch := Button.new()
var kick := Button.new()
var cooldown := ProgressBar.new()
var wave_cd: ProgressBar
var mode := Button.new()
var boost := Button.new()
var switches := VBoxContainer.new()
var _kick_down := false
var _pointer_punch := false
var _key_punch := false

func _ready() -> void:
	for button in [punch, kick]:
		button.focus_mode = Control.FOCUS_NONE
		button.gui_input.connect(_blocked_input.bind(Move.PUNCH if button == punch else Move.KICK))
		add_child(button)
		preload("res://factory/command_face.gd").new().mount(button, &"punch" if button == punch else &"kick")
	punch.button_down.connect(_mouse_punch.bind(true))
	punch.button_up.connect(_mouse_punch.bind(false))
	kick.button_down.connect(func(): actor.techniques.kick_requested = true)
	cooldown.show_percentage = false
	cooldown.max_value = 1.0
	cooldown.step = 0.0
	cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kick.add_child(cooldown)
	cooldown.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cooldown.offset_left = 3
	cooldown.offset_right = -3
	cooldown.offset_top = -5
	cooldown.offset_bottom = -2
	for part in ["background", "fill"]:
		var stripe := StyleBoxFlat.new()
		stripe.bg_color = Color("#95d7ce") if part == "fill" else Color("#354451")
		cooldown.add_theme_stylebox_override(part, stripe)
	if actor.techniques.wave_rank:
		punch.custom_minimum_size.x = 56
		add_child(switches)
		move_child(switches,1)
		for button: Button in [mode,boost]:
			button.focus_mode = Control.FOCUS_NONE
			button.toggle_mode = true
			button.custom_minimum_size.x = 65
			button.size_flags_vertical = Control.SIZE_EXPAND_FILL
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.add_theme_font_size_override("font_size",15)
			for state in ["normal","hover","pressed","hover_pressed"]:
				var selected: bool = state.contains("pressed")
				var box := StyleBoxFlat.new()
				box.bg_color = Color("#335772") if selected else Color("#2a314a")
				box.border_color = Color("#93ecfa") if selected or state=="hover" else Color("#445271")
				box.set_border_width_all(1)
				box.set_corner_radius_all(3)
				button.add_theme_stylebox_override(state,box)
			switches.add_child(button)
		mode.tooltip_text = "切换近战与远程。远程向面朝方向发射，冷却 %s 秒。" % str(actor.skill_cooldown(Actor.Techniques.WAVE_COOLDOWN))
		boost.tooltip_text = "魔力强化 · 每拳 5 魔力，伤害 +50%，击退更远。"
		boost.visible = actor.techniques.wave_rank >= 3
		mode.toggled.connect(func(on): actor.techniques.ranged = on)
		boost.toggled.connect(func(on): actor.techniques.empowered = on)
		wave_cd = cooldown.duplicate()
		punch.add_child(wave_cd)
	else:
		mode.free()
		boost.free()
		switches.free()
	device.changed.connect(_labels)
	_labels()
	_refresh()

func _labels() -> void:
	var title := "波动拳" if actor.techniques.wave_rank else "近身打"
	punch.text = title if device.using_touch else "%s  %s" % ["LT" if device.using_gamepad else "J",title]
	kick.text = "飞踢" if device.using_touch else "%s  飞踢" % ("RT" if device.using_gamepad else "K")
	punch.tooltip_text = "近战自动瞄准，远程朝前发射。按住连续出拳。" if actor.techniques.wave_rank else "自动瞄准最近的敌人，按住连打"
	kick.tooltip_text = "自动瞄准最近的敌人。附近没有目标时向前踢。"

func _blocked_input(event: InputEvent, move: Move) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_report_attempt(move)

func _report_attempt(move: Move) -> void:
	if actor.techniques.ready_for(move): return
	var label := ("波动拳" if actor.techniques.wave_rank else "近身打") if move == Move.PUNCH else "飞踢"
	var reason := "当前动作尚未结束"
	if not actor.techniques.allowed(move):
		reason = "需要站立" if move == Move.PUNCH and actor.posture != Actor.Posture.STANDING else "行动受限"
		if actor.posture == Actor.Posture.SUPINE and move == Move.KICK: reason = "先坐起来"
	elif actor.inventory.handle_slot >= 0:
		reason = "先松开把手"
	elif move == Move.PUNCH and actor.techniques.strong_wave and actor.mana < Actor.Techniques.WAVE_MANA:
		reason = "魔力不足，关闭强化可继续出拳"
	elif move == Move.PUNCH and actor.techniques.ranged_wave and actor.techniques.wave_left > 0.0:
		reason = "还在冷却"
	elif move == Move.KICK and actor.techniques.kick_left > 0.0:
		reason = "还在冷却"
	elif actor.exhausted or actor.stamina_budget() < (Actor.Techniques.KICK_COST if move == Move.KICK else Actor.Techniques.PUNCH_DRAIN * actor.techniques.punch_interval()):
		reason = "体力不足"
	actor.action_reported.emit("%s · %s" % [label, reason], &"blocked")

func _mouse_punch(down: bool) -> void:
	_pointer_punch = down
	actor.techniques.punch_held = down or _key_punch

func _input(event: InputEvent) -> void:
	if event.is_action("punch"):
		if not _key_punch and event.is_action_pressed("punch"): _report_attempt(Move.PUNCH)
		_key_punch = event.is_action_pressed("punch", true)
		actor.techniques.punch_held = _key_punch or _pointer_punch
		get_viewport().set_input_as_handled()
	elif event.is_action("kick"):
		var down := event.is_action_pressed("kick", true)
		if down and not _kick_down:
			_report_attempt(Move.KICK)
			actor.techniques.kick_requested = true
		_kick_down = down
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_DISABLED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_key_punch = false
		_pointer_punch = false
		_kick_down = false
		if is_node_ready():
			actor.techniques.cancel_input()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	if wave_cd:
		var moves := actor.techniques
		mode.set_pressed_no_signal(moves.ranged)
		boost.set_pressed_no_signal(moves.empowered)
		mode.text = "远程" if moves.ranged else "近战"
		boost.text = "强化开" if moves.empowered else "强化关"
		wave_cd.visible = moves.wave_left > 0.0
		if wave_cd.visible: wave_cd.value = 1.0 - moves.wave_left / actor.skill_cooldown(moves.WAVE_COOLDOWN)
	punch.disabled = not actor.techniques.ready_for(Move.PUNCH)
	kick.disabled = not actor.techniques.ready_for(Move.KICK)
	cooldown.visible = actor.techniques.kick_left > 0.0
	if cooldown.visible:
		cooldown.value = 1.0 - actor.techniques.kick_left / actor.techniques.kick_duration
