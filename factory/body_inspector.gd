extends Control

const Body := preload("res://player/body_parts.gd")
const Actor := preload("res://player/player.gd")
const Binding := Body.Binding
const CommandFace := preload("res://factory/command_face.gd")
const SpellReadout := preload("res://factory/spell_readout.gd")
const RestraintMeter := preload("res://factory/restraint_meter.gd")
@export var body: Body
@onready var actor: Actor = body.get_parent()

const Paper := Style.Paper
const Muted := Style.Quiet
const Highlight := Style.Highlight
const Line := Style.Edge

const Style := preload("res://factory/interface_finish.gd")
const Models := {
	Binding.Kind.BELT:preload("res://items/models/belt.glb"),
	Binding.Kind.FINE_BELT:preload("res://items/models/fine_belt.glb"),
	Binding.Kind.HANDCUFFS:preload("res://items/models/handcuffs.glb"),
	Binding.Kind.HIGH_HEELS:preload("res://items/models/high_heels.glb"),
	Binding.Kind.TOE_CUFFS:preload("res://items/models/toe_cuffs.glb"),
	Binding.Kind.LEATHER_ANKLE_CUFFS:preload("res://items/models/leather_ankle_cuffs.glb"),
	Binding.Kind.BLINDFOLD:preload("res://items/models/blindfold.glb"),
	Binding.Kind.BALL_GAG:preload("res://items/models/ball_gag.glb"),
	Binding.Kind.HARNESS_GAG:preload("res://items/models/harness_gag.glb"),
	Binding.Kind.COLLAR:preload("res://items/models/collar.glb"),
	Binding.Kind.CROTCH_BELT:preload("res://items/models/crotch_belt.glb")
}
var studio := preload("res://factory/exhibit_view.gd").new()
var preview_lock := TextureRect.new()
var displayed_strength := -1
var displayed_dexterity := -1
var sheet := PanelContainer.new()
var regions: Array[VBoxContainer] = []
var region_buttons: Array[Button] = []
var occupied_regions := 0
var removable_regions := 0
var part_region: Dictionary[StringName,int] = {}
signal selection_changed
var part_index := VBoxContainer.new()
var region_tabs := HBoxContainer.new()
var region_home := PanelContainer.new()
var selection_by_region: Dictionary[int,StringName] = {}
var launcher := Button.new()
var backdrop := ColorRect.new()
var close_button := Button.new()
var return_focus: Control
var field_read := false
var effects := preload("res://factory/status_strip.gd").new()
var points: Dictionary[StringName, Button] = {}
var point_heights: Dictionary[StringName, int] = {}
var last_support := 0
var sensitivity_labels: Dictionary[StringName, Label] = {}
var full_names_by_point: Dictionary[StringName, String] = {}
var names_by_point: Dictionary[StringName, String] = {}
var selected := &"ankle"
var trial: CheckButton
var trying: bool:
	get: return trial != null and trial.button_pressed
var selected_name := Label.new()
var detail := Label.new()
var notes := Label.new()
var tracks := BoxContainer.new()
var struggle_meter := RestraintMeter.new(Binding.Method.STRUGGLE)
var slip_meter := RestraintMeter.new(Binding.Method.SLIP)
var energy := Label.new()
var stats := Label.new()
var strength_readout := preload("res://factory/strength_readout.gd").new(16)
var sensitivity := Label.new()
var nipple_rings := CheckButton.new()
var effort_buttons := HBoxContainer.new()
var struggle := Button.new()
var slip := Button.new()
var untie := Button.new()
var tool_row := HBoxContainer.new()
var lock_row := HBoxContainer.new()
var tool_buttons: Dictionary[int, Button] = {}
var removable_points: Dictionary[StringName, bool] = {}
const TOOL_NAMES := {Binding.Method.CUT: "切割", Binding.Method.OIL: "涂油", Binding.Method.KEY: "钥匙", Binding.Method.PICK: "撬锁"}
var finish_bar := ProgressBar.new()
var cancel := Button.new()
var equip: Button
var sample_type: OptionButton
var add_lock: Button
var blade := Button.new()
var unlock_spell := Button.new()

func _ready() -> void:
	add_child(launcher)
	launcher.name = "OpenBody"
	launcher.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	launcher.offset_left = -149
	launcher.offset_right = -20
	launcher.offset_top = 20
	launcher.offset_bottom = 63
	_style_button(launcher)
	launcher.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	launcher.pressed.connect(_open)

	add_child(backdrop)
	backdrop.name = "BodySheet"
	backdrop.top_level = true
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("#0c1022d5")
	backdrop.hide()
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.add_theme_stylebox_override("panel", Style.window())
	sheet.custom_minimum_size.x = 944
	center.add_child(sheet)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	sheet.add_child(page)

	var heading := Style.print_header(page)
	var title := _label("部位详情", 27, Style.Print)
	title.add_theme_font_override("font", preload("res://factory/art/fonts/display.otf"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	if preload("res://factory/build_mode.gd").allows_tools():
		trial = CheckButton.new()
		trial.text = "试装"
		var check_idle := Style.box(Style.Plate,Color.TRANSPARENT,7,4,0)
		var check_hover := Style.box(Color("#414960"),Color.TRANSPARENT,7,4,0)
		for key in ["normal","pressed"]:
			trial.add_theme_stylebox_override(key,check_idle)
		for key in ["hover","hover_pressed"]:
			trial.add_theme_stylebox_override(key,check_hover)
		for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
			trial.add_theme_color_override(state,Style.Print)
		heading.add_child(trial)
		trial.toggled.connect(func(_enabled: bool) -> void:
			_cancel_action()
			_refresh_selected()
		)
	heading.add_child(close_button)
	close_button.name = "CloseBody"
	close_button.text = "关闭"
	close_button.tooltip_text = "关闭" if OS.has_feature("mobile") else "Esc"
	_style_button(close_button)
	close_button.pressed.connect(_close)

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 20)
	page.add_child(layout)
	var overview := VBoxContainer.new()
	overview.add_theme_constant_override("separation", 12)
	layout.add_child(overview)
	region_home.custom_minimum_size.x = 396
	region_home.add_theme_stylebox_override("panel",Style.box(Style.Inset,Line,12,12))
	overview.add_child(region_home)
	region_home.add_child(part_index)
	part_index.add_theme_constant_override("separation",7)
	region_tabs.add_theme_constant_override("separation",2)
	part_index.add_child(region_tabs)
	var tab_idle := Style.box(Color.TRANSPARENT,Color.TRANSPARENT,3,4,0)
	var tab_selected := Style.box(Style.GoldWash,Style.Gold,3,4,4)
	tab_selected.set_border_width_all(0)
	tab_selected.border_width_bottom = 2
	var tab_hover := Style.box(Color("#39415c"),Color.TRANSPARENT,3,4,2)
	for i in body.REGIONS.size():
		var tab := Button.new()
		tab.text = body.REGIONS[i].name
		tab.toggle_mode = true
		tab.custom_minimum_size.y = 40
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size",16)
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.add_theme_color_override("font_color",Muted)
		tab.add_theme_color_override("font_hover_pressed_color",Style.Print)
		tab.add_theme_stylebox_override("hover",tab_hover)
		tab.add_theme_stylebox_override("normal",tab_idle)
		tab.add_theme_stylebox_override("pressed",tab_selected)
		tab.add_theme_stylebox_override("hover_pressed",tab_selected)
		tab.add_theme_color_override("font_pressed_color",Style.Gold)
		tab.draw.connect(_draw_region_mark.bind(i))
		tab.pressed.connect(_pick_region.bind(i))
		region_tabs.add_child(tab)
		region_buttons.append(tab)
		var region_page := VBoxContainer.new()
		region_page.add_theme_constant_override("separation",7)
		part_index.add_child(region_page)
		regions.append(region_page)
		_build_region(i,region_page)
	var inspect_scroll := ScrollContainer.new()
	inspect_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inspect_scroll.follow_focus = true
	inspect_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(inspect_scroll)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",8)
	inspect_scroll.add_child(info)
	# Fit the usual equipment actions on opening and scroll longer equipment sheets.
	var fit_details := _fit_details.bind(inspect_scroll, info)
	info.minimum_size_changed.connect(fit_details, CONNECT_DEFERRED)
	inspect_scroll.visibility_changed.connect(fit_details, CONNECT_DEFERRED)
	studio.custom_minimum_size = Vector2(300,151)
	overview.add_child(studio)
	studio.add_child(preview_lock)
	preview_lock.texture = Style.LockIcon
	preview_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	preview_lock.offset_left = -28
	preview_lock.offset_right = -7
	preview_lock.offset_top = 6
	preview_lock.offset_bottom = 27
	selected_name.add_theme_font_size_override("font_size", 25)
	selected_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_name.add_theme_color_override("font_color", Paper)
	info.add_child(selected_name)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var part_facts := HBoxContainer.new()
	info.add_child(part_facts)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	part_facts.add_child(detail)
	sensitivity.add_theme_color_override("font_color", Color("#edb4ca"))
	part_facts.add_child(sensitivity)
	tracks.vertical = true
	info.add_child(tracks)
	tracks.add_theme_constant_override("separation", 6)
	for meter in [struggle_meter, slip_meter]:
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tracks.add_child(meter)
	info.add_child(effort_buttons)
	_add_action(effort_buttons, struggle, "挣扎", func() -> void: _act(Binding.Method.STRUGGLE))
	_add_action(effort_buttons, slip, "滑脱", func() -> void: _act(Binding.Method.SLIP))
	_add_action(effort_buttons, untie, "解开", func() -> void: _act(Binding.Method.UNTIE))
	Style.removal_action(untie)
	info.add_child(lock_row)
	info.add_child(tool_row)
	for source: int in [Actor.Inventory.Slot.LEFT_HAND, Actor.Inventory.Slot.RIGHT_HAND, Actor.EscapeActions.WALL_SOURCE]:
		var button := Button.new()
		tool_buttons[source] = button
		_add_action(tool_row, button, "", _use_tool.bind(source))
		_compact_action(button)
	_add_action(lock_row, unlock_spell, "", func(): actor.cast_spell(actor.unlock_spell(), selected))
	_add_action(tool_row, blade, "", _use_blade)
	for button: Button in [blade, unlock_spell]:
		_compact_action(button)
		button.add_theme_stylebox_override("normal", Style.box(Color("#363358"), Color("#867cc0"), 4, 3, 4))
		button.add_theme_color_override("font_color", Color("#e2ddff"))
	info.add_child(finish_bar)
	actor.blade_changed.connect(_refresh_selected)
	actor.mana_changed.connect(_refresh_spells.unbind(1))
	actor.spell_cast.connect(_cast_update)
	for button: Button in [unlock_spell, slip, untie, struggle, blade]:
		button.gui_input.connect(_disabled_action.bind(button))
	_add_action(info, cancel, "取消", func() -> void:
		_cancel_action()
		_refresh_selected()
	)
	if trial:
		sample_type = OptionButton.new()
		equip = Button.new()
		add_lock = Button.new()
		info.add_child(sample_type)
		sample_type.item_selected.connect(func(_index): _refresh_selected())
		_add_action(info, equip, "", func() -> void:
			if sample_type.selected >= 0 and not body.is_worn(selected):
				var option: Dictionary = sample_type.get_item_metadata(sample_type.selected)
				body.set_sample_worn(selected, true, option.kind, option.dildo_gag, option.advanced)
			else:
				body.set_sample_worn(selected, not body.is_worn(selected))
		)
		_add_action(info, add_lock, "上锁", func(): body.add_lock(selected))
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.add_theme_color_override("font_color", Muted)
	info.add_child(notes)
	info.add_child(HSeparator.new())
	var attributes := HBoxContainer.new()
	info.add_child(attributes)
	attributes.add_child(Style.label("力量", 16, Muted))
	attributes.add_child(strength_readout)
	attributes.add_child(stats)
	stats.add_theme_color_override("font_color", Muted)
	info.add_child(energy)
	info.add_child(preload("res://factory/pleasure_meter.gd").new(actor.pleasure))
	info.add_child(effects)
	effects.setup(self)
	finish_bar.show_percentage = false
	finish_bar.max_value = 1.0
	finish_bar.step = 0.001
	finish_bar.add_theme_stylebox_override("background",Style.box(Style.Ink,Line,0,0,7))
	finish_bar.add_theme_stylebox_override("fill",Style.box(Style.Mint,Style.Mint,0,0,7))
	finish_bar.custom_minimum_size.y = 16
	body.equipment_changed.connect(_refresh_equipment)
	actor.posture_changed.connect(_refresh_heights.unbind(1))
	body.durability_changed.connect(_durability_changed)
	body.sensitivity_changed.connect(_refresh_sensitivity)
	_refresh_sensitivity()
	actor.pleasure.changed.connect(_condition_changed)
	actor.stamina_changed.connect(func() -> void:
		if is_visible_in_tree():
			_refresh_energy()
	)
	points[selected].set_pressed_no_signal(true)
	_show_region(part_region[selected])
	_fill_sample_options(selected)
	_refresh_equipment()

func _fit_details(scroll: ScrollContainer, info: VBoxContainer) -> void:
	scroll.custom_minimum_size.y = minf(info.get_combined_minimum_size().y, 490.0)

func _add_action(parent: Container, button: Button, caption: String, action: Callable) -> void:
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(button)
	button.pressed.connect(action)
	parent.add_child(button)

func _compact_action(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_constant_override("icon_max_width", 18)
	button.add_theme_constant_override("h_separation", 3)
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color("#30364e") if state == "normal" else Color("#424c68")
		if state == "disabled": tint = Style.Inset
		button.add_theme_stylebox_override(state, Style.box(tint, Line, 4, 3, 4))

func _draw_region_mark(index: int) -> void:
	var tab := region_buttons[index]
	if occupied_regions & (1 << index):
		var tint := Style.Gold if removable_regions & (1 << index) else Style.Quiet
		Style.spark(tab, (Vector2(tab.size.x/2,6)).round(), 5.5, tint)

func _refresh_equipment() -> void:
	var reinforced := body.binding_at(&"armbinder")
	points[&"armbinder_upper_band"].get_parent().get_parent().visible = reinforced != null and reinforced.kind == Binding.Kind.REINFORCED_ARMBINDER
	_refresh_heights()
	_refresh_selected()

func _refresh_heights() -> void:
	last_support = actor.support_height()
	var occupied := 0
	var removable := 0
	for slot in points:
		_refresh_slot(slot)
		var bit := 1 << part_region[slot]
		if body.is_worn(slot): occupied |= bit
		if removable_points.get(slot, false): removable |= bit
	if occupied != occupied_regions or removable != removable_regions:
		occupied_regions = occupied
		removable_regions = removable
		for i in region_buttons.size():
			var tab := region_buttons[i]
			tab.tooltip_text = "有装备" if occupied & (1 << i) else ""
			if removable & (1 << i): tab.tooltip_text = "有可解开的装备"
			tab.queue_redraw()

func _refresh_slot(slot: StringName) -> void:
	var item := body.binding_at(slot)
	var button := points[slot]
	if body.sensitivity(slot) > 0:
		button.theme_type_variation = &"SensitiveWornBodySlot" if item else &"SensitiveBodySlot"
	else:
		button.theme_type_variation = &"WornBodySlot" if item else &"BodySlot"
	button.icon = (Style.LockIcon if item.has_lock else Style.WornIcon) if item else null
	button.tooltip_text = (item.display_name + (" · 已锁" if item.has_lock else "")) if item else ""
	if body.covered_by_armbinder(slot):
		button.tooltip_text += " · 单手套覆盖" if item else "单手套覆盖"
	var heights := actor.part_heights(slot)
	if heights:
		if not button.tooltip_text.is_empty():
			button.tooltip_text += "\n"
		button.tooltip_text += "高度　" + Actor.Item.format_heights(heights)
	var removable := actor.escape.can_untie(slot)
	if removable:
		button.tooltip_text += "\n" + ("可取下" if item.family == Binding.Family.COLLAR else "可解开")
	if removable_points.get(slot, false) != removable:
		removable_points[slot] = removable
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			if removable: button.add_theme_color_override(state, Style.Gold)
			else: button.remove_theme_color_override(state)
		button.queue_redraw()
	button.accessibility_description = button.tooltip_text
	if point_heights.get(slot, -1) != heights:
		point_heights[slot] = heights
		button.queue_redraw()

# The height marks share the slot edge with the selection underline, leaving icons and numbers clear.
func _draw_heights(slot: StringName) -> void:
	var button := points[slot]
	if removable_points.get(slot, false):
		button.draw_rect(Rect2(6, 1, button.size.x - 8, 2), Style.Gold)
	var heights: int = point_heights.get(slot, 0)
	var band := floorf((button.size.y - 8.0) / 3.0)
	for i in 3:
		var level := 1 << i
		if heights & level:
			var color: Color = Style.HeightColors[level]
			var y := 4.0 + (2 - i) * band
			if heights == level and not button.button_pressed:
				button.draw_rect(Rect2(0, 0, button.size.x, button.size.y - 1), Color(color, 0.045))
			if button.button_pressed:
				button.draw_rect(Rect2(0,y-1,5,band+1),Style.Midnight)
			button.draw_rect(Rect2(1, y, 3, band - 1), color)

func _durability_changed() -> void:
	if not is_visible_in_tree():
		return
	if field_read and actor.escape.target:
		struggle_meter.display(actor.escape.target)
		if actor.escape.target.has_slip_track:
			slip_meter.display(actor.escape.target)
	else:
		_refresh_selected()

func _condition_changed() -> void:
	if backdrop.is_visible_in_tree():
		_refresh_selected()

func _refresh_sensitivity() -> void:
	for slot in sensitivity_labels:
		var value := body.sensitivity(slot)
		sensitivity_labels[slot].visible = value > 0
		sensitivity_labels[slot].text = str(value) if value > 0 else ""
		points[slot].accessibility_name = "%s，敏感度 %d" % [names_by_point[slot], value] if value > 0 else names_by_point[slot]
		_refresh_slot(slot)
	if sensitivity_labels.has(selected):
		_condition_changed()

func _end_field_read() -> void:
	if field_read:
		field_read = false
		set_live_action(false)

func set_live_action(active: bool) -> void:
	get_parent().set_restraint_controls(active)
	# Browsing the sheet owns a pause. Lend the world clock back for the action.
	if backdrop.visible:
		get_tree().paused = not active

func _cancel_action() -> void:
	_end_field_read()
	actor.escape.cancel()
	if actor.casting_equipment_spell():
		actor.cancel_cast()

func _cast_update(spell: Actor.Spell, result: int, _method: int) -> void:
	if spell != actor.unlock_spell() and spell != Actor.Talents.BLADE:
		return
	if result == Actor.Spell.Result.STARTED and backdrop.visible and actor.casting_equipment_spell():
		_dismiss_sheet()
	_refresh_selected()

func _fill_sample_options(slot: StringName) -> void:
	if not trial: return
	sample_type.clear()
	for option in body.sample_options(slot):
		sample_type.add_item(option.name)
		sample_type.set_item_metadata(sample_type.item_count - 1, option)
		if option.advanced and body.belt_preset.black and option.kind == Binding.kind_for(slot):
			sample_type.select(sample_type.item_count - 1)

func _select(slot: StringName) -> void:
	if (field_read or actor.casting_equipment_spell()) and slot != selected:
		points[slot].set_pressed_no_signal(false)
		return
	if body.covered_by_armbinder(slot) and not body.is_worn(slot):
		points[slot].set_pressed_no_signal(false)
		slot = &"armbinder"
	if slot != selected:
		_cancel_action()
		points[selected].set_pressed_no_signal(false)
		_fill_sample_options(slot)
	selected = slot
	_show_region(part_region[slot])
	points[selected].set_pressed_no_signal(true)
	_refresh_selected()
	selection_changed.emit()

func _refresh_selected() -> void:
	var item := body.binding_at(selected)
	preview_lock.visible = item != null and item.has_lock
	var kind := item.kind if item else Binding.kind_for(selected)
	var name_text: String = item.display_name if item else Binding.TYPES[kind].name
	var dildo_gag := item != null and item.dildo_gag
	var level: int = item.level if item else Binding.TYPES[kind].level
	if trying and not item and sample_type.item_count > 1:
		var option: Dictionary = sample_type.get_item_metadata(sample_type.selected)
		kind = option.kind
		name_text = option.name
		dildo_gag = option.dildo_gag
		level = Binding.ADVANCED_BELT_LEVEL if option.advanced else Binding.TYPES[kind].level
		if Binding.supports_advanced_belt(kind) and body.belt_preset.navy:
			name_text = Binding.belt_name(kind, option.advanced, true)
			level = 4
	var template: Dictionary = Binding.TYPES[kind]
	studio.visible = item != null or (trying and selected != &"vagina_inner")
	if studio.is_visible_in_tree():
		var show_sleeve := kind in [Binding.Kind.ARMBINDER, Binding.Kind.REINFORCED_ARMBINDER, Binding.Kind.SHOULDER_STRAP, Binding.Kind.REINFORCEMENT_BELT]
		if backdrop.visible:
			studio.custom_minimum_size.y = 270 if show_sleeve else 151
		if show_sleeve:
			var fitted := body.is_worn(&"armbinder")
			studio.show_armbinder(body.is_worn(&"shoulder_left") if fitted else true,
				body.is_worn(&"armbinder_upper_band") if fitted else kind == Binding.Kind.REINFORCED_ARMBINDER,
				body.is_worn(&"armbinder_wrist_band") if fitted else kind == Binding.Kind.REINFORCED_ARMBINDER)
		else:
			studio.show_equipment(Models[kind],kind,level,dildo_gag)
	selected_name.text = names_by_point[selected]
	detail.text = "未穿戴"
	notes.text = ""
	if item or trying:
		selected_name.text = name_text
		detail.text = names_by_point[selected]
		if level > 0:
			detail.text += "　%d 级" % level
		if item and item.has_lock:
			detail.text += "　已锁"
		if kind in [Binding.Kind.ARMBINDER, Binding.Kind.REINFORCED_ARMBINDER]:
			notes.text += "\n从大臂中部包到指尖。滑脱前先卸下肩带。肩带或单手套即将失效时可跳过这一步。"
			if kind == Binding.Kind.REINFORCED_ARMBINDER:
				notes.text += "\n受加固带限制，滑脱耐久最低为 %s%%" % String.num(100 * item.slip_floor_ratio(), 1).trim_suffix(".0") if item else "\n大臂和手腕各有一条加固带。"
		elif kind == Binding.Kind.REINFORCEMENT_BELT:
			notes.text += "\n滑脱时灵巧按 0 计算。此处挣扎伤害减半。"
		elif kind == Binding.Kind.SHOULDER_STRAP:
			notes.text += "\n滑脱或切断一侧肩带，另一侧也会脱落。单手套仍需单独取下。"
		elif kind == Binding.Kind.HIGH_HEELS:
			notes.text += "\n无法用脚拿道具。跳跃距离减半，换姿势的时间和每跳积累的摔倒值翻倍。"
		elif kind == Binding.Kind.HARNESS_GAG:
			notes.text += "\n戴上后，主动滑脱眼罩的效果减半。"
		elif item and body.harness_secures_blindfold(item):
			notes.text += "\n马具口球固定了眼罩，主动滑脱效果减半。"
		elif item and item.family == Binding.Family.COLLAR:
			notes.text += "\n%s · 行动消耗的体力 +%d%%" % [Binding.STATE_NAMES[item.state()], roundi((body.stamina_cost_factor - 1.0) * 100)]
		if dildo_gag:
			notes.text += "\n挣扎或滑脱达到「松脱」后可用嘴施法，基础成功率 25%。"
	if body.covered_by_armbinder(selected):
		notes.text += "\n单手套遮住了这里，无法使用道具或借力。"
	detail.modulate = Highlight if item and item.has_lock else Color.WHITE
	if selected == &"vagina_inner" and not item:
		selected_name.text = names_by_point[selected]
		detail.text = "未穿戴"
	elif template.has("gear") and (item or trying):
		notes.text += "\n装备 · " + Binding.SensitiveEquipment.TRIGGER_NAMES[template.gear.trigger]
	notes.text = notes.text.strip_edges()
	notes.visible = not notes.text.is_empty()
	tracks.visible = item != null
	struggle_meter.visible = item != null and item.family != Binding.Family.CUFF
	if item:
		if struggle_meter.visible:
			struggle_meter.display(item)
		if item.has_slip_track:
			slip_meter.display(item)
	slip_meter.visible = item != null and item.has_slip_track
	var strength := actor.strength_at(selected)
	displayed_strength = strength
	strength_readout.display(actor.current_strength, actor.strength, strength - actor.current_strength)
	displayed_dexterity = actor.dexterity_at(selected)
	var dex := item.action_dexterity(displayed_dexterity) if item else displayed_dexterity
	stats.text = "　灵巧 %d　法力 %d" % [dex, actor.magic_proficiency]
	sensitivity.visible = body.sensitivity(selected) > 0
	if sensitivity.visible:
		sensitivity.text = "敏感度　%d" % body.sensitivity(selected)
	var casting := actor.casting_equipment_spell()
	var reading := casting or (actor.escape.target != null and actor.escape.balance == null and actor.escape.slip_round == null)
	if trial:
		sample_type.visible = trying and sample_type.item_count > 1 and not item
		add_lock.visible = trying and not body.covered_by_armbinder(selected) and item != null and item.lockable and not item.has_lock
		equip.visible = trying and (sample_type.item_count > 0 or item != null)
		equip.disabled = body.covered_by_armbinder(selected) or (selected == &"toes" and body.wearing_heels)
		equip.text = "取下" if item else "戴上"
	var show_actions := item != null and not trying and not reading
	var hand_removal := actor.escape.can_untie(selected)
	untie.visible = hand_removal
	untie.disabled = not actor.escape.can_start(selected, Binding.Method.UNTIE)
	untie.tooltip_text = ""
	untie.text = "取下" if item and item.family == Binding.Family.COLLAR else "解开"
	struggle.visible = item != null and item.allows(Binding.Method.STRUGGLE)
	struggle.text = "挣扎 ×%d" % Actor.Body.HAND_ASSIST_MULTIPLIER if hand_removal else "挣扎"
	struggle.tooltip_text = ""
	if struggle.visible and item.has_lock:
		var limit := item.struggle_damage_limit(actor.struggle_strength_at(selected))
		if is_finite(limit):
			struggle.tooltip_text = "还能靠挣扎降低 %s 点耐久" % RestraintMeter.format_amount(limit) if limit > 0.0 else "力量不足，无法继续挣扎"
			if limit <= 0.0:
				struggle.text = "挣扎 · 力量不足"
	slip.visible = item != null and item.has_slip_track
	effort_buttons.visible = show_actions and (struggle.visible or slip.visible or untie.visible)
	_refresh_tools(item if show_actions else null)
	finish_bar.visible = reading
	cancel.visible = reading
	if reading:
		var continuous := not casting and actor.escape.method in [Binding.Method.STRUGGLE, Binding.Method.SLIP]
		cancel.text = ("停止挣扎" if actor.escape.method == Binding.Method.STRUGGLE else "停止滑脱") if continuous else "取消"
		finish_bar.value = actor.cast_progress if casting else actor.escape.progress
	var threshold := roundi(100 * Binding.slip_threshold(dex))
	slip.tooltip_text = "挣扎或滑脱耐久不超过 %d%% 时可滑脱" % threshold
	if item and item.is_sleeve and not body.sleeve_allows_slip_attempt(item):
		slip.tooltip_text = "先卸下肩带。肩带或单手套即将失效时可跳过这一步"
	elif item and item.slip_floor_ratio() > 0.0 and item.slip_room() <= 0.000001:
		slip.tooltip_text = "先松开加固带，再脱下单手套"
	if item and item.kind == Binding.Kind.HIGH_HEELS and item.has_lock:
		slip.tooltip_text = "开锁后可滑脱"
	_refresh_energy()

func _refresh_energy() -> void:
	energy.text = "体力　" + actor.stamina_label()
	struggle.disabled = not actor.escape.can_start(selected, Binding.Method.STRUGGLE)
	slip.disabled = not actor.escape.can_start(selected, Binding.Method.SLIP)

func _refresh_tools(item: Binding) -> void:
	var available: Dictionary = actor.escape.tool_sources(selected) if item else {}
	var locks := 0
	var tools := 0
	for source in tool_buttons:
		var button := tool_buttons[source]
		var tool: Actor.Item = available.get(source)
		button.visible = tool != null
		if not tool:
			if button.has_meta(&"tool"): button.remove_meta(&"tool")
			continue
		var is_lock := tool.use_method in [Binding.Method.PICK, Binding.Method.KEY]
		var row := lock_row if is_lock else tool_row
		if button.get_parent() != row:
			button.reparent(row, false)
		row.move_child(button, locks if is_lock else tools)
		if is_lock: locks += 1
		else: tools += 1
		var place := "墙缝" if source == Actor.EscapeActions.WALL_SOURCE else actor.inventory.slot_label(source)
		var repeated := false
		for other in available:
			if source != other and available[other].use_method == tool.use_method:
				repeated = true
				break
		button.icon = tool.icon
		button.text = (place if repeated else "") + TOOL_NAMES[tool.use_method]
		button.tooltip_text = "%s · %s　%s" % [place, tool.display_name, tool.wear_label()]
		button.accessibility_description = button.tooltip_text
		button.set_meta(&"tool", tool)
	unlock_spell.visible = item != null and item.has_lock
	blade.visible = item != null and item.allows(Binding.Method.CUT) and (actor.blade_uses > 0 or Actor.Talents.BLADE in actor.build.loadout)
	lock_row.visible = locks > 0 or unlock_spell.visible
	tool_row.visible = tools > 0 or blade.visible
	lock_row.move_child(unlock_spell, locks)
	tool_row.move_child(blade, tools)
	for source in available:
		var button := tool_buttons[source]
		var row_count := locks if button.get_parent() == lock_row else tools
		if row_count == 3 or button.text.length() > 2:
			button.icon = null
		button.add_theme_font_size_override("font_size", 12 if row_count == 3 else 14)
	_refresh_spells()

func _use_tool(source: int) -> void:
	var tool := actor.escape.tool_at(selected, source)
	if tool and tool == tool_buttons[source].get_meta(&"tool", null):
		_act(tool.use_method, source)
	else:
		_refresh_selected()

func _use_blade() -> void:
	if actor.blade_uses > 0:
		actor.cut_with_blade(selected)
	else:
		actor.cast_spell(Actor.Talents.BLADE, selected)

func _disabled_action(event: InputEvent, button: Button) -> void:
	if not button.disabled or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if not actor.busy_for_spell() and (button == unlock_spell or (button == blade and actor.blade_uses == 0)):
		$"../MagicHUD".report_unavailable(actor.unlock_spell() if button == unlock_spell else Actor.Talents.BLADE)
		return
	var reason := "当前动作尚未结束"
	if not actor.busy_for_spell():
		if actor.stamina <= 0.0: reason = "体力不足"
		elif button == struggle and not struggle.tooltip_text.is_empty(): reason = struggle.tooltip_text
		elif button == slip: reason = slip.tooltip_text
		else: reason = "现在无法挣扎"
	actor.action_reported.emit(reason, &"blocked")

func _act(method: Binding.Method, source := -1) -> void:
	if not field_read and not trying and actor.escape.start(selected, method, source):
		if (actor.escape.target or backdrop.visible) and not actor.escape.balance and not actor.escape.slip_round:
			begin_field_read()
		_refresh_selected()

func begin_field_read() -> void:
	field_read = true
	set_live_action(true)

func _refresh_spell(button: Button, spell: Actor.Spell) -> void:
	button.icon = CommandFace.spell_texture(spell)
	var alone := button.get_index() == 0
	var caption := "魔力切割" if button == blade else spell.resource_name
	if button.get_index() >= 2 and spell == Actor.Talents.REMOTE: caption = "开锁术"
	var crowded := button.get_index() == 3
	button.add_theme_font_size_override("font_size", 12 if crowded else 14)
	if crowded:
		button.icon = null
		if button == blade: caption = spell.resource_name
	if button == blade and actor.blade_uses > 0:
		button.text = "%s %d/%d" % [caption, actor.blade_uses, Actor.BLADE_USES]
		button.tooltip_text = "魔力刃 · 消耗 1 次切割，不耗魔力"
		button.disabled = actor.busy_for_spell()
	else:
		var readout: SpellReadout = $"../MagicHUD".spell_readout(spell)
		var blocked := readout.method == Actor.Spell.Method.NONE
		var reason := ""
		if blocked: reason = "施法部位受限"
		elif actor.mana < spell.mana_cost: reason = "魔力不足"
		button.text = "%s %d MP" % [caption, spell.mana_cost]
		if alone:
			button.text = "%s　%s" % [caption, readout.summary_text if not reason else reason]
		button.tooltip_text = "%s　%s\n%s" % [spell.resource_name, readout.summary_text, readout.parts_hint(spell)]
		if button == blade: button.tooltip_text += "\n施法成功后立即切割，剩余 %d 次" % (Actor.BLADE_USES - 1)
		if reason: button.tooltip_text += "\n" + reason
		button.disabled = actor.busy_for_spell() or not reason.is_empty()
	button.accessibility_description = button.tooltip_text

func _refresh_spells() -> void:
	if unlock_spell.visible: _refresh_spell(unlock_spell, actor.unlock_spell())
	if blade.visible: _refresh_spell(blade, Actor.Talents.BLADE)

func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if last_support != actor.support_height():
		_refresh_heights()
	if actor.strength_at(selected) != displayed_strength or actor.dexterity_at(selected) != displayed_dexterity:
		_refresh_selected()
	elif backdrop.visible:
		strength_readout.display(actor.current_strength, actor.strength, displayed_strength - actor.current_strength)
	if field_read:
		if get_tree().paused:
			return
		if actor.casting_equipment_spell():
			finish_bar.value = actor.cast_progress
			return
		actor.escape.advance(delta)
		if actor.escape.target:
			finish_bar.value = actor.escape.progress
		else:
			_end_field_read()
			_refresh_selected()
	elif backdrop.visible:
		if actor.advance_condition(delta):
			actor.recover_stamina(delta)
	elif actor.casting_equipment_spell():
		finish_bar.value = actor.cast_progress

func _pick_region(index: int) -> void:
	if actor.escape.target or actor.casting_equipment_spell():
		_show_region(part_region[selected])
		return
	if selection_by_region.has(index):
		_select(selection_by_region[index])
		return
	var first: StringName
	for point in part_region:
		if part_region[point] == index:
			if first == &"": first = point
			if body.is_worn(point):
				first = point
				break
	_select(first)

func _show_region(index: int) -> void:
	for i in regions.size():
		regions[i].visible = i == index
		region_buttons[i].set_pressed_no_signal(i == index)
	selection_by_region[index] = selected

func _build_region(index: int, page: VBoxContainer) -> void:
	var region: Dictionary = body.REGIONS[index]
	for group in region.groups:
		var singles: Array = []
		for part in group.parts:
			if part.size() == 2:
				singles.append(part)
				continue
			if not singles.is_empty():
				_part_row(page,group.name,singles,index)
				singles = []
			_part_row(page,part[1],part[2],index)
		if not singles.is_empty():
			_part_row(page,group.name,singles,index)

	if part_region.get(&"nipples", -1) == index:
		nipple_rings.text = "佩戴乳环"
		nipple_rings.custom_minimum_size.y = 36
		nipple_rings.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		nipple_rings.set_pressed_no_signal(body.nipple_rings)
		nipple_rings.toggled.connect(func(worn: bool): body.nipple_rings = worn)
		body.nipple_rings_changed.connect(nipple_rings.set_pressed_no_signal)
		page.add_child(nipple_rings)

func _part_row(page: VBoxContainer, title: String, parts: Array, index: int) -> void:
	var available := parts.filter(func(part: Array) -> bool: return body.standard_slot(part[0]))
	if available.is_empty():
		return
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation",3)
	page.add_child(group)
	if not title.is_empty():
		var heading := Style.label(title,14,Color("#a9c0cf"))
		heading.custom_minimum_size.x = 35
		var heading_row := HBoxContainer.new()
		heading_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(heading_row)
		heading_row.add_child(heading)
		var rule := HSeparator.new()
		rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading_row.add_child(rule)
	var row := GridContainer.new()
	var sensitive := available.any(func(part: Array) -> bool: return body.has_sensitivity(part[0]))
	row.columns = mini(2 if sensitive else 3, available.size())
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(row)
	for part in available:
		var slot: StringName = part[0]
		var button := Button.new()
		button.name = slot
		button.text = part[1]
		if available.size()>=3 and button.text.length()>=4:
			button.add_theme_font_size_override("font_size",15)
		button.toggle_mode = true
		button.custom_minimum_size.y = 36
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select.bind(slot))
		button.draw.connect(_draw_heights.bind(slot))
		row.add_child(button)
		part_region[slot] = index
		points[slot] = button
		names_by_point[slot] = "双臂" if slot == &"armbinder" else part[1]
		if body.has_sensitivity(slot):
			var value_label := Label.new()
			value_label.theme_type_variation = &"SensitivityValue"
			value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			button.add_child(value_label)
			value_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			value_label.offset_left = -35
			value_label.offset_right = -5
			value_label.offset_top = -13
			value_label.offset_bottom = 13
			sensitivity_labels[slot] = value_label
		var group_name: String = body.REGIONS[index].name if title.is_empty() else title
		full_names_by_point[slot] = names_by_point[slot] if slot == &"armbinder" else "%s · %s" % [group_name, part[1]]

func _label(caption: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label

func _box(tint: Color, horizontal: int, vertical: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(4)
	style.set_border_width_all(1)
	style.border_color = Line
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style

func _style_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _box(Color("#30364e"), 12, 5))
	button.add_theme_stylebox_override("hover", _box(Color("#3d4663"), 12, 5))
	button.add_theme_stylebox_override("pressed", _box(Color("#4d4873"), 12, 5))
	button.add_theme_color_override("font_color", Paper)

func _input(event: InputEvent) -> void:
	if actor.menu_paused or not is_visible_in_tree():
		return
	if event.is_action_pressed("inspect_body"):
		if backdrop.visible:
			_close()
		else:
			_open()
	elif backdrop.visible and event.is_action_pressed("ui_cancel"):
		_close()
	else:
		return
	get_viewport().set_input_as_handled()

func reset_trial() -> void:
	if trial: trial.set_pressed_no_signal(false)

func _open() -> void:
	if get_tree().paused or backdrop.visible or actor.locked or actor.restraint_controls:
		return
	return_focus = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	reset_trial()
	launcher.hide()
	backdrop.show()
	_show_region(part_region[selected])
	_refresh_selected()
	Style.reveal(sheet)
	close_button.grab_focus()

func _close() -> void:
	_cancel_action()
	_dismiss_sheet()

func _dismiss_sheet() -> void:
	backdrop.hide()
	launcher.show()
	get_tree().paused = false
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree() and not (return_focus is BaseButton and return_focus.disabled):
		return_focus.grab_focus()
	else:
		launcher.grab_focus()
	return_focus = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not actor.menu_paused and is_visible_in_tree() and (backdrop.visible or field_read):
		_cancel_action()
		_refresh_selected()
