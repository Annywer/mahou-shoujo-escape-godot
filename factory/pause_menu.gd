extends ColorRect

const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const Playfield := preload("res://factory/playfield.gd")
const Binding := preload("res://player/restraint.gd")

@onready var hud = get_parent()
@onready var inspector = hud.get_node("BodyInspector")
var panel := PanelContainer.new()
var heading: Label
var home := VBoxContainer.new()
var console: TabContainer
var practice: Button
var belt_color: Button
var navy_belts: CheckBox
var back: Button
var resume := Button.new()
var save_button := Button.new()
var load_button := Button.new()
var open_console: Button
var title_screen := Button.new()
var switches: Array[CheckBox] = []
var prior_focus: Control
var paused_trial: Control
var prior_pause := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#0c1023a8")
	z_index = 130
	hide()
	add_child(panel)
	panel.add_theme_stylebox_override("panel",Style.window())
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_theme_constant_override("separation",14)
	var header := Style.print_header(column)
	heading = Style.label("暂停",24,Style.Print,true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	column.add_child(home)
	home.add_theme_constant_override("separation",8)
	resume.text = "继续游戏"
	resume.theme_type_variation = &"PrimaryAction"
	save_button.text = "存档"
	load_button.text = "读档"
	save_button.pressed.connect(_open_saves.bind(true))
	load_button.pressed.connect(_open_saves.bind(false))
	title_screen.text = "返回标题"
	for button in [resume,save_button,load_button,title_screen]:
		button.custom_minimum_size.y = 38
		home.add_child(button)
		Device.bind_menu_accept(button)
	var resolution := preload("res://factory/display_options.gd").new()
	home.add_child(resolution)
	home.move_child(resolution, title_screen.get_index())
	var switch := preload("res://factory/marker_switch.gd").new()
	home.add_child(switch)
	home.move_child(switch, title_screen.get_index())
	switch.changed.connect(func(enabled: bool): hud.player.marker.use_pixels(enabled))
	resume.pressed.connect(_resume)
	title_screen.pressed.connect(_return_to_title)
	if preload("res://factory/build_mode.gd").allows_tools():
		_mount_console(column, header)
	resized.connect(_layout)
	panel.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	get_viewport().gui_focus_changed.connect(_keep_focus)

func _mount_console(column: VBoxContainer, header: HBoxContainer) -> void:
	console = TabContainer.new()
	practice = Button.new()
	belt_color = Button.new()
	navy_belts = CheckBox.new()
	back = Button.new()
	open_console = Button.new()
	open_console.text = "装备调试"
	open_console.custom_minimum_size.y = 38
	home.add_child(open_console)
	home.move_child(open_console,load_button.get_index()+1)
	Device.bind_menu_accept(open_console)
	open_console.pressed.connect(_console)
	var console_actions := HBoxContainer.new()
	console_actions.add_theme_constant_override("separation", 8)
	console_actions.add_child(belt_color)
	belt_color.pressed.connect(func(): inspector.body.apply_belt_preset(not inspector.body.belt_preset.black))
	Device.bind_menu_accept(belt_color)
	navy_belts.text = "强化皮带（蓝色）"
	console_actions.add_child(navy_belts)
	navy_belts.toggled.connect(func(on: bool): inspector.body.set_navy_belts(on))
	Device.bind_menu_accept(navy_belts)
	back.text = "返回"
	practice.text = "动作练习"
	console_actions.add_child(practice)
	practice.pressed.connect(_start_practice)
	header.add_child(back)
	back.pressed.connect(_home)
	Device.bind_menu_accept(practice)
	Device.bind_menu_accept(back)
	console.use_hidden_tabs_for_min_size = false
	console.tab_changed.connect(func(_tab: int): _layout.call_deferred())
	column.add_child(console)
	column.add_child(console_actions)
	console.visibility_changed.connect(func(): console_actions.visible = console.visible)
	console.add_theme_stylebox_override("panel",Style.box(Style.Inset,Style.Edge,10,12))
	for region in inspector.body.REGIONS:
		var grid := GridContainer.new()
		grid.name = region.name
		grid.columns = 2
		grid.add_theme_constant_override("h_separation",12)
		grid.add_theme_constant_override("v_separation",6)
		console.add_child(grid)
	for slot in inspector.points:
		for option in inspector.body.sample_options(slot):
			if option.advanced: continue # The preset button chooses the belt for these rows.
			var kind: int = option.kind
			var template: Dictionary = Binding.TYPES[kind]
			if template.has("gear") and slot != template.gear.covered[0]:
				continue
			var label: String = inspector.names_by_point[slot]
			if template.has("gear"):
				var covered := PackedStringArray()
				for point in template.gear.covered:
					covered.append(inspector.names_by_point[point])
				label = "／".join(covered)
			var check := CheckBox.new()
			check.text = "%s　%s" % [label, option.name]
			check.custom_minimum_size.y = 35
			check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			check.set_meta(&"slot",slot)
			check.set_meta(&"part_label",label)
			check.set_meta(&"kind",kind)
			check.set_meta(&"dildo_gag", option.dildo_gag)
			check.toggled.connect(func(on: bool): inspector.body.set_sample_worn(slot, on, kind, option.dildo_gag))
			console.get_tab_control(inspector.part_region[slot]).add_child(check)
			Device.bind_menu_accept(check)
			switches.append(check)
	inspector.body.equipment_changed.connect(_sync)

func _sync() -> void:
	if not visible or not console or not console.visible:
		return
	var advanced: bool = inspector.body.belt_preset.black
	belt_color.text = "换成普通皮带" if advanced else "换成高级皮带"
	navy_belts.set_pressed_no_signal(inspector.body.belt_preset.navy)
	for check in switches:
		var item = inspector.body.binding_at(check.get_meta(&"slot"))
		var kind: int = check.get_meta(&"kind")
		var worn: bool = item != null and item.kind == kind and item.dildo_gag == check.get_meta(&"dildo_gag")
		check.icon = Style.LockIcon if worn and item.has_lock else null
		check.tooltip_text = "已上锁" if check.icon else ""
		check.accessibility_description = check.tooltip_text
		if Binding.supports_advanced_belt(kind):
			var belt_name: String = item.display_name if worn else Binding.belt_name(kind, advanced, navy_belts.button_pressed)
			check.text = "%s　%s" % [check.get_meta(&"part_label"), belt_name]
		check.disabled = inspector.body.covered_by_armbinder(check.get_meta(&"slot")) or (check.get_meta(&"slot") == &"toes" and inspector.body.wearing_heels)
		check.set_pressed_no_signal(worn)

func _layout() -> void:
	if not visible: return
	panel.size = panel.get_combined_minimum_size().max(Vector2(540 if console and console.visible else 280,0))
	var area := Playfield.rect(size)
	panel.position = (area.get_center() - panel.size * 0.5).round()
	if console and console.visible:
		# Keep the tab strip under the pointer as the selected page changes height.
		panel.position.y = roundf(clampf(area.position.y + area.size.y * 0.27, area.position.y, maxf(area.position.y, area.end.y - panel.size.y)))

func _home() -> void:
	heading.text = "游戏暂停"
	if console:
		practice.hide()
		belt_color.hide()
		console.hide()
		back.hide()
	home.show()
	_layout()
	if open_console and open_console.visible: open_console.grab_focus()

func _console() -> void:
	if not console: return
	heading.text = "装备调试"
	practice.show()
	belt_color.show()
	practice.disabled = inspector.actor.locked
	home.hide()
	back.show()
	console.show()
	_sync()
	_layout()
	console.get_tab_bar().grab_focus()

func _start_practice() -> void:
	if not console: return
	var trial = hud.get_node("StruggleTrial")
	hide()
	if trial.start_practice():
		trial.practice_closed.connect(_return_from_practice, CONNECT_ONE_SHOT)
	else:
		_return_from_practice()

func _return_from_practice() -> void:
	show()
	_console()
	practice.grab_focus()

func _open_saves(saving: bool) -> void:
	panel.hide()
	var menu := preload("res://factory/save_menu.gd").new()
	menu.stage = get_tree().current_scene
	menu.saving = saving
	menu.closed.connect(func():
		panel.show()
		_layout()
		(save_button if saving else load_button).grab_focus()
	)
	add_child(menu)

func _return_to_title() -> void:
	var tree := get_tree()
	if tree.change_scene_to_file("res://factory/title_screen.tscn") == OK:
		tree.paused = false

func _resume() -> void:
	hide()
	get_tree().paused = prior_pause
	if paused_trial:
		hud.player.menu_paused = false
		paused_trial.process_mode = Node.PROCESS_MODE_ALWAYS
		paused_trial.resume_from_menu()
		paused_trial = null
	if is_instance_valid(prior_focus) and prior_focus.is_visible_in_tree():
		prior_focus.grab_focus()
	prior_focus = null

func _keep_focus(control: Control) -> void:
	if visible and not is_ancestor_of(control):
		if console and console.visible: back.grab_focus()
		else: resume.grab_focus()

func open_menu() -> bool:
	if get_tree().paused or inspector.backdrop.visible or hud.get_node("StruggleTrial").shade.visible:
		return false
	return _open(null)

func pause_trial(trial: Control) -> void:
	if visible: return
	_open(trial)

func _open(trial: Control) -> bool:
	prior_focus = get_viewport().gui_get_focus_owner()
	prior_pause = get_tree().paused
	paused_trial = trial
	if trial:
		trial.process_mode = Node.PROCESS_MODE_DISABLED
	if open_console:
		open_console.visible = trial == null
	hud.player.menu_paused = true
	get_tree().paused = true
	show()
	_home()
	resume.grab_focus()
	return true

func _input(event: InputEvent) -> void:
	if visible and not panel.visible: return
	var pad := event as InputEventJoypadButton
	var menu_press := pad and pad.pressed and (pad.button_index == JOY_BUTTON_START or (visible and pad.button_index == JOY_BUTTON_B))
	if not menu_press and not event.is_action_pressed("ui_cancel"): return
	if visible:
		if console and console.visible: _home()
		else: _resume()
	elif hud.get_node("MagicHUD").panel.visible or not open_menu():
		return
	hud.ui_sounds.click()
	get_viewport().set_input_as_handled()
