extends ColorRect

const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const Binding := preload("res://player/restraint.gd")
const RopePage := preload("res://factory/upper_rope_console.gd")

@onready var hud = get_parent()
@onready var inspector = hud.get_node("BodyInspector")
var panel := PanelContainer.new()
var heading: Label
var home := VBoxContainer.new()
var console: TabContainer
var practice: Button
var sample_grades: Array[Button] = []
var back: Button
var resume := Button.new()
var save_button := Button.new()
var load_button := Button.new()
var open_console: Button
var abandon := Button.new()
var confirmation := VBoxContainer.new()
var cancel_abandon := Button.new()
var confirm_abandon := Button.new()
var switches: Array[CheckBox] = []
var rope_page: RopePage
var fit_list: VBoxContainer
var fit_empty: Label
var fit_rows := {}
var egg_count: Label
var egg_buttons: Dictionary[StringName, Button] = {}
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
	abandon.text = "放弃本局"
	for button in [resume,save_button,load_button,abandon]:
		button.custom_minimum_size.y = 38
		home.add_child(button)
		Device.bind_menu_accept(button)
	var audio := Button.new()
	audio.name = "Audio"
	audio.text = "音量设置"
	audio.custom_minimum_size.y = 38
	home.add_child(audio)
	home.move_child(audio, abandon.get_index())
	Device.bind_menu_accept(audio)
	audio.pressed.connect(_open_audio.bind(audio))
	var resolution := preload("res://factory/display_options.gd").new()
	home.add_child(resolution)
	home.move_child(resolution, abandon.get_index())
	var switch := preload("res://factory/marker_switch.gd").new()
	home.add_child(switch)
	home.move_child(switch, abandon.get_index())
	switch.changed.connect(func(enabled: bool): hud.player.marker.use_pixels(enabled))
	resume.pressed.connect(_resume)
	abandon.pressed.connect(_ask_abandon)
	column.add_child(confirmation)
	confirmation.hide()
	confirmation.add_theme_constant_override("separation",14)
	confirmation.add_child(Style.label("返回标题，本局不结算。已有存档会保留。",18,Style.Print))
	var actions := HBoxContainer.new()
	confirmation.add_child(actions)
	actions.add_theme_constant_override("separation",12)
	cancel_abandon.text = "取消"
	confirm_abandon.text = "确认放弃"
	cancel_abandon.theme_type_variation = &"PrimaryAction"
	cancel_abandon.pressed.connect(_cancel_abandon)
	confirm_abandon.pressed.connect(_return_to_title)
	for action in [cancel_abandon,confirm_abandon]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.custom_minimum_size.y = 42
		Device.bind_menu_accept(action)
		actions.add_child(action)
	if preload("res://factory/build_mode.gd").allows_tools():
		_mount_console(column, header)
	resized.connect(_layout)
	panel.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	get_viewport().gui_focus_changed.connect(_keep_focus)

func _mount_console(column: VBoxContainer, header: HBoxContainer) -> void:
	console = TabContainer.new()
	practice = Button.new()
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
	var grades := []
	for i in Binding.BELT_GRADES.size():
		grades.append("%d 级 · %s" % [i + 2, Binding.BELT_GRADES[i]])
	sample_grades = RopePage.choices(console_actions, "单件款式", grades)
	for i in sample_grades.size():
		var button := sample_grades[i]
		button.custom_minimum_size.x = 110
		button.tooltip_text = "统一切换皮带、单件绳索、皮革项圈和皮革踝铐"
		button.pressed.connect(inspector.body.apply_belt_preset.bind(i == 1, i == 2))
	back.text = "返回"
	practice.text = "动作练习"
	console_actions.add_spacer(false)
	console_actions.add_child(practice)
	practice.pressed.connect(_start_practice)
	header.add_child(back)
	back.pressed.connect(_home)
	Device.bind_menu_accept(practice)
	Device.bind_menu_accept(back)
	# Keep the centered tab strip stationary when pages have different heights.
	console.use_hidden_tabs_for_min_size = true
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
	var cuffs: CheckBox
	for slot in inspector.points:
		# The chest piece follows its layer when rings are added or removed.
		if slot in [&"nipples_outer", Binding.SUIT_BACK, Binding.TAPE_HANDS[1]]: continue
		for option in inspector.body.sample_options(slot, true):
			if option.advanced: continue # The preset button chooses the belt for these rows.
			var kind: int = option.kind
			var template: Dictionary = Binding.TYPES[kind]
			if template.has("gear") and slot != template.gear.covered[0]:
				continue
			var label: String = inspector.names_by_point[slot]
			if kind == Binding.Kind.TAPE_SEPARATE: label = "双手"
			if template.has("gear"):
				var covered := PackedStringArray()
				for point in template.gear.covered:
					covered.append(inspector.names_by_point[point])
				label = "／".join(covered)
			var check := _sample_switch(slot, label, option)
			console.get_tab_control(inspector.part_region[slot]).add_child(check)
			switches.append(check)
			if kind == Binding.Kind.HANDCUFFS:
				cuffs = _sample_switch(slot, label, option)
	rope_page = RopePage.new(inspector.body, inspector.names_by_point, cuffs)
	console.add_child(rope_page)
	# A site can hold multiple units, so a worn/not-worn switch cannot represent it.
	var grid := console.get_tab_control(inspector.part_region[Binding.EGG_SLOTS[0]])
	for site: StringName in Binding.EGG_SITES:
		_egg_button(grid, site, "+ 跳蛋 · " + Binding.EGG_SITES[site])
	egg_count = Style.label("", 16, Style.Print)
	grid.add_child(egg_count)
	for slot: StringName in Binding.EGG_SLOTS:
		_egg_button(grid, slot, "")
	var fits := ScrollContainer.new()
	fits.name = "松紧"
	fits.custom_minimum_size = Vector2(646, 300)
	fits.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fits.follow_focus = true
	console.add_child(fits)
	fit_list = VBoxContainer.new()
	fit_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fit_list.add_theme_constant_override("separation", 8)
	fits.add_child(fit_list)
	fit_empty = Style.label("没有可调松紧的装备", 16, Style.Quiet)
	fit_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fit_list.add_child(fit_empty)
	inspector.body.equipment_changed.connect(_sync)
	inspector.body.durability_changed.connect(_sync_fit)

func _sample_switch(slot: StringName, label: String, option: Dictionary) -> CheckBox:
	var check := CheckBox.new()
	check.text = "%s　%s" % [label, option.name]
	check.custom_minimum_size.y = 35
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	check.set_meta(&"slot", slot)
	check.set_meta(&"part_label", label)
	check.set_meta(&"kind", option.kind)
	check.set_meta(&"dildo_gag", option.dildo_gag)
	check.toggled.connect(_toggle_sample.bind(check))
	Device.bind_menu_accept(check)
	return check

func _sample_slot(check: CheckBox) -> StringName:
	var slot: StringName = check.get_meta(&"slot")
	if slot == &"nipples" and check.get_meta(&"kind") not in Binding.RINGS:
		return inspector.body.chest_belt_slot()
	return slot

func _toggle_sample(on: bool, check: CheckBox) -> void:
	if not on and check.get_meta(&"kind") == Binding.Kind.TAPE_SEPARATE:
		inspector.body.remove_sample_tape_pair()
		return
	inspector.body.set_sample_worn(_sample_slot(check), on, check.get_meta(&"kind"), check.get_meta(&"dildo_gag"))

func _fit_row(slot: StringName) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size.y = 40
	fit_list.add_child(row)
	var caption := Style.label("", 16, Style.Print)
	caption.custom_minimum_size.x = 236
	caption.clip_text = true
	row.add_child(caption)
	var state := Style.label("", 15, Style.Gold)
	state.custom_minimum_size.x = 64
	row.add_child(state)
	var slider := HSlider.new()
	slider.min_value = 1
	slider.max_value = Binding.MAX_TIGHTEN_RATIO * 100
	slider.step = 1
	slider.scrollable = false
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.accessibility_name = inspector.names_by_point[slot] + "松紧"
	row.add_child(slider)
	var percent := SpinBox.new()
	percent.suffix = "%"
	percent.custom_minimum_size.x = 112
	percent.accessibility_name = slider.accessibility_name
	row.add_child(percent)
	slider.share(percent)
	slider.value_changed.connect(func(value: float): inspector.body.set_sample_fit(slot, roundi(value)))
	return {"row": row, "caption": caption, "state": state, "slider": slider, "percent": percent}

func _sync_fit() -> void:
	if not visible or not console or not console.visible: return
	var empty := true
	for slot: StringName in inspector.points:
		var item: Binding = inspector.body.binding_at(slot)
		if not item or item.is_accessory or slot in Binding.SUIT_ZIPS or inspector.body.covered_by_suit(slot) or inspector.body.covered_by_tape(slot) or (item.gear and slot != item.gear.covered[0]):
			if fit_rows.has(slot): fit_rows[slot].row.hide()
			continue
		empty = false
		if not fit_rows.has(slot): fit_rows[slot] = _fit_row(slot)
		var controls: Dictionary = fit_rows[slot]
		controls.row.show()
		controls.caption.text = inspector.names_by_point[slot] + "　" + item.display_name
		controls.caption.tooltip_text = controls.caption.text
		controls.state.text = Binding.STATE_NAMES[item.state()]
		controls.slider.set_value_no_signal(roundi(item.state_ratio(Binding.Method.STRUGGLE) * 100))
	fit_empty.visible = empty

func _egg_button(grid: Control, point: StringName, caption: String) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 35
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(inspector.body.set_sample_worn.bind(point, point in Binding.EGG_SITES))
	Device.bind_menu_accept(button)
	egg_buttons[point] = button
	grid.add_child(button)

func _sync(opening := false) -> void:
	if not visible or not console or not console.visible:
		return
	_sync_fit()
	rope_page.sync(opening)
	var advanced: bool = inspector.body.belt_preset.black
	var navy: bool = inspector.body.belt_preset.navy
	sample_grades[2 if navy else int(advanced)].button_pressed = true
	var count: int = inspector.body.egg_slots().size()
	egg_count.text = "跳蛋　%d / %d" % [count, Binding.EGG_SLOTS.size()]
	for site in Binding.EGG_SITES:
		egg_buttons[site].disabled = inspector.body.covered_by_suit(site) or count >= Binding.EGG_SLOTS.size()
	for i in Binding.EGG_SLOTS.size():
		var slot: StringName = Binding.EGG_SLOTS[i]
		var unit = inspector.body.binding_at(slot)
		egg_buttons[slot].disabled = unit == null or inspector.body.covered_by_suit(slot)
		egg_buttons[slot].text = "取下 %d · %s" % [i+1, Binding.EGG_SITES[unit.egg_site]] if unit else "%d · 空" % (i+1)
	# The console keeps its rows while a rope set changes which samples can be added.
	var available := {}
	for check in switches + [rope_page.cuffs]:
		var slot := _sample_slot(check)
		if not available.has(slot): available[slot] = inspector.body.sample_kinds(slot)
		var item = inspector.body.binding_at(slot)
		var kind: int = check.get_meta(&"kind")
		var worn: bool = item != null and item.kind == kind and item.dildo_gag == check.get_meta(&"dildo_gag")
		if kind == Binding.Kind.TAPE_SEPARATE:
			var other: bool = inspector.body.is_worn(Binding.TAPE_HANDS[1])
			var label := "双手" if worn == other else ("左手" if worn else "右手")
			check.text = "%s　%s" % [label, Binding.TYPES[kind].name]
			worn = worn or other
		check.icon = Style.LockIcon if worn and item and item.has_lock else null
		check.tooltip_text = "已上锁" if check.icon else ""
		if Binding.supports_advanced_belt(kind):
			var belt_name: String = item.display_name if worn else Binding.belt_name(kind, advanced, navy, slot)
			var part: String = inspector.names_by_point[slot] if slot in Binding.CHEST_SLOTS else check.get_meta(&"part_label")
			check.text = "%s　%s" % [part, belt_name]
		var blocked := ""
		if inspector.body.covered_by_suit(slot):
			blocked = "先脱下拘束衣"
		elif slot == Binding.SUIT_FRONT and not worn and not inspector.body.can_wear_suit():
			blocked = "后背只能用直臂缚"
		elif inspector.body.covered_by_armbinder(slot):
			blocked = "先取下单手套"
		elif inspector.body.covered_by_tape(slot):
			blocked = "先取下外层胶带"
		elif kind == Binding.Kind.TAPE_SEPARATE and not worn and kind not in available[slot]:
			blocked = "先取下手掌和手指上的装备"
		elif Binding.is_chest_rope_at(slot, kind) and not worn and kind not in available[slot]:
			blocked = "先穿戴正面绳缚的大臂上侧和手肘上方两段"
		elif slot == &"toes" and inspector.body.wearing_heels:
			blocked = "先脱下高跟鞋"
		elif not worn and kind not in available[slot]:
			blocked = "当前绑法下无法加装"
		elif kind in Binding.RINGS and not worn and not inspector.body.can_fit_ring(kind):
			blocked = "先取下" + item.display_name
		check.disabled = not blocked.is_empty()
		if check.disabled: check.tooltip_text = blocked
		check.accessibility_description = check.tooltip_text
		check.set_pressed_no_signal(worn)

func _layout() -> void:
	if not visible: return
	panel.size = panel.get_combined_minimum_size().max(Vector2(540 if console and console.visible else 280,0))
	panel.position = ((size - panel.size) * 0.5).round()

func _home() -> void:
	confirmation.hide()
	var hardcore: bool = hud.factory.hardcore
	heading.text = "游戏暂停 · 硬核模式" if hardcore else "游戏暂停"
	save_button.disabled = hardcore
	save_button.text = "无法存档" if hardcore else "存档"
	if console:
		practice.hide()
		console.hide()
		back.hide()
	home.show()
	_layout()
	if open_console and open_console.visible: open_console.grab_focus()

func _console() -> void:
	if not console: return
	heading.text = "装备调试"
	practice.show()
	practice.disabled = inspector.actor.locked
	home.hide()
	back.show()
	console.show()
	_sync(true)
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

func _open_audio(origin: Button) -> void:
	panel.hide()
	var menu := preload("res://factory/audio_menu.gd").new()
	menu.closed.connect(func():
		panel.show()
		_layout()
		origin.grab_focus()
	)
	add_child(menu)

func _open_saves(saving: bool) -> void:
	if saving and hud.factory.hardcore: return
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

func _ask_abandon() -> void:
	heading.text = "放弃本局？"
	home.hide()
	confirmation.show()
	_layout()
	cancel_abandon.grab_focus()

func _cancel_abandon() -> void:
	_home()
	abandon.grab_focus()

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
		if confirmation.visible: cancel_abandon.grab_focus()
		elif console and console.visible: back.grab_focus()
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
		if confirmation.visible: _cancel_abandon()
		elif console and console.visible: _home()
		else: _resume()
	elif not menu_press and (hud.event_log.expanded or hud.factory.aimed_spell):
		return
	elif hud.get_node("MagicHUD").panel.visible or not open_menu():
		return
	hud.ui_sounds.click()
	get_viewport().set_input_as_handled()
