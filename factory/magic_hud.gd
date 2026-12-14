extends Control

const Actor := preload("res://player/player.gd")
const FacilityHUD := preload("res://factory/hud.gd")
const Spell := Actor.Spell
const SLOT_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const Readout := preload("res://factory/spell_readout.gd")
const SpellSlot := preload("res://factory/spell_slot.gd")
const ORDER_PATH := "user://spell_bar.cfg"
const CARD_WIDTH := 230.0
@onready var actor: Actor = $"../../../Player"
@onready var encounter = $"../../../PatrolEncounter"
@onready var survey = $"../../../Perception"
@onready var device = $"../../../InputDevice"
var cast := SpellSlot.new()
var unlock := SpellSlot.new()
var bolt := SpellSlot.new()
var order_profile := ""
var held_bolt_key: Key = KEY_NONE
var _disabled_press: Spell
var buttons: Dictionary[Spell, SpellSlot] = {}
var readouts: Dictionary[Spell, Readout] = {}
var last_cast_penalty := -1.0
var last_proficiency := -1
var last_availability := Vector3i(-1, -1, -1)
var last_cast: Spell
var last_speed := -1.0
var progress_bars: Dictionary[Spell, ProgressBar] = {}
const CommandFace := preload("res://factory/command_face.gd")
var panel := PanelContainer.new()
var finding_heading := HBoxContainer.new()
var title := Label.new()
var detail := Label.new()
var height_badge := preload("res://factory/height_badge.gd").new()
var fixture_marks := preload("res://factory/fixture_marks.gd").new()
var picture := TextureRect.new()
var facility_preview := preload("res://factory/facility_preview.gd").new()
var contents_icon := FacilityHUD.content_icon()

func _skin(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box

func _button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _skin(Color("#202b43"), Color("#6c678a")))
	button.add_theme_stylebox_override("hover", _skin(Color("#38435e"), Color("#cdbbff")))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

var actions := HFlowContainer.new()
const CompactWidth := 38.0
var _tile_width := 0.0

# Preserve button instances so charges, focus and drag order survive a layout change.
func fit_row(available: float) -> float:
	var gap := actions.get_theme_constant("h_separation") * (buttons.size()-1)
	var tile := clampf(floorf((available-gap)/buttons.size()),CompactWidth,144.0)
	if _tile_width != tile:
		_tile_width = tile
		for spell: Spell in buttons:
			var slot := buttons[spell]
			slot.custom_minimum_size.x = tile
			slot.add_theme_constant_override("icon_max_width",28 if tile < 80 else 36)
			readouts[spell].set_compact(tile < 80)
	return tile * buttons.size() + gap

func _add_spell(spell: Spell, button: SpellSlot) -> void:
	actions.add_child(button)
	button.swap_requested.connect(_swap_slots)
	button.gui_input.connect(_spell_input.bind(spell))
	button.icon = CommandFace.spell_texture(spell)
	button.theme_type_variation = &"SpellSlot"
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(84, 76)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.accessibility_name = spell.resource_name
	var readout := Readout.new()
	readout.spell_title = spell.resource_name
	button.add_child(readout)
	readouts[spell] = readout
	buttons[spell] = button
	var bar := ProgressBar.new()
	progress_bars[spell] = bar
	_mount_cast_bar(button, bar)

func _ready() -> void:
	add_child(actions)
	actions.add_theme_constant_override("h_separation", 4)
	actions.add_theme_constant_override("v_separation", 3)
	_add_spell(Actor.PERCEPTION, cast)
	_add_spell(Actor.BOLT, bolt)
	_add_spell(actor.unlock_spell(), unlock)
	for spell: Spell in actor.build.loadout:
		if spell != actor.unlock_spell():
			var button := SpellSlot.new()
			_add_spell(spell, button)
			button.pressed.connect(_optional_cast.bind(spell))
	cast.pressed.connect(func(): actor.cast_spell(Actor.PERCEPTION))
	bolt.charge_slot = true
	bolt.charge_started.connect(_start_bolt.bind(&"bolt_button"))
	bolt.charge_released.connect(actor.release_bolt.bind(&"bolt_button"))
	unlock.pressed.connect(_unlock)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -20 - CARD_WIDTH
	panel.offset_right = -20
	panel.offset_top = 70
	panel.custom_minimum_size.x = CARD_WIDTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", _skin(Color("#172137f5"), Color("#746e91")))
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(finding_heading)
	finding_heading.add_child(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("#d8c8ff"))
	title.add_theme_font_size_override("font_size", 15)
	var close := Button.new()
	_button(close)
	close.text = "×"
	close.tooltip_text = "收起详情"
	close.pressed.connect(survey.close_detail)
	finding_heading.add_child(close)
	picture.custom_minimum_size = Vector2(92,56)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(contents_icon)
	var preview := HBoxContainer.new()
	preview.add_theme_constant_override("separation",10)
	column.add_child(preview)
	preview.add_child(picture)
	facility_preview.custom_minimum_size = Vector2(92,64)
	facility_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview.add_child(facility_preview)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_theme_font_size_override("font_size", 14)
	var summary_column := VBoxContainer.new()
	summary_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview.add_child(summary_column)
	summary_column.add_child(detail)
	summary_column.add_child(height_badge)
	fixture_marks.mount(preview, column)
	panel.hide()
	actor.body.equipment_changed.connect(_labels)
	actor.body.durability_changed.connect(_labels)
	device.changed.connect(_number_slots)
	survey.survey_changed.connect(_survey_changed)
	survey.scanned.connect(_scan_feedback)
	_restore_order()
	_number_slots()

func _restore_order() -> void:
	var by_id := {}
	for spell: Spell in buttons:
		by_id[spell.resource_path.get_file().get_basename()] = buttons[spell]
	var ids := PackedStringArray(by_id.keys())
	ids.sort()
	order_profile = ",".join(ids)
	var config := ConfigFile.new()
	if config.load(ORDER_PATH) != OK:
		return
	var saved: Variant = config.get_value("slots", order_profile, PackedStringArray())
	if not saved is PackedStringArray or saved.size() != ids.size():
		return
	var sorted: PackedStringArray = saved.duplicate()
	sorted.sort()
	if sorted != ids:
		return
	for index in saved.size():
		actions.move_child(by_id[saved[index]], index)

func _swap_slots(source: Button, destination: Button) -> void:
	var previous := source.get_index()
	actions.move_child(source, destination.get_index())
	actions.move_child(destination, previous)
	_number_slots()
	var order := PackedStringArray()
	order.resize(buttons.size())
	for spell: Spell in buttons:
		order[buttons[spell].get_index()] = spell.resource_path.get_file().get_basename()
	var config := ConfigFile.new()
	var result := config.load(ORDER_PATH)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		push_warning("Could not read spell bar preferences.")
		return
	config.set_value("slots", order_profile, order)
	if config.save(ORDER_PATH) != OK:
		push_warning("Could not save spell bar preferences.")

func _number_slots() -> void:
	for spell: Spell in buttons:
		var index := buttons[spell].get_index()
		var numbered: bool = not device.using_touch and index < SLOT_KEYS.size()
		readouts[spell].shortcut.text = OS.get_keycode_string(SLOT_KEYS[index]) if numbered else ""
		readouts[spell].queue_redraw()
	_labels()

func _start_bolt(source: StringName) -> void:
	actor.cast_spell(Actor.BOLT, &"", null, source)

func _mount_cast_bar(button: Button, bar: ProgressBar) -> void:
	button.add_child(bar)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 2
	bar.offset_right = -2
	bar.offset_top = -5
	bar.offset_bottom = -2
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#14172b")
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#c3bbff")
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	bar.hide()

func _labels() -> void:
	last_availability.x = -1
	_refresh_stats(true)

func _refresh_stats(parts_changed := false) -> void:
	# The inspector can query before the HUD process tick, including while the scene is paused.
	var speed := actor.action_time_factor()
	var penalty := Spell.pleasure_penalty(actor.pleasure.value / Actor.Pleasure.MAXIMUM)
	if not parts_changed and last_cast_penalty == penalty and last_speed == speed and last_proficiency == actor.magic_proficiency:
		return
	last_cast_penalty = penalty
	last_proficiency = actor.magic_proficiency
	last_speed = speed
	for spell: Spell in buttons:
		var readout := readouts[spell]
		if parts_changed:
			readout.refresh_parts(spell, actor.body)
		if readout.refresh_stats(actor, spell) or parts_changed:
			_spell_hint(spell, readout)

func spell_readout(spell: Spell) -> Readout:
	_refresh_stats()
	return readouts[spell]

func _spell_hint(spell: Spell, readout: Readout) -> void:
	var button := buttons[spell]
	var lines := PackedStringArray([spell.resource_name])
	var index := button.get_index()
	if not device.using_touch and index < SLOT_KEYS.size():
		var key := OS.get_keycode_string(SLOT_KEYS[index])
		if spell == Actor.PERCEPTION:
			key += " / L3" if device.using_gamepad else " / V"
		elif spell == Actor.BOLT:
			key += " / View" if device.using_gamepad else " / L"
		lines[0] += "　[" + key + "]"
	lines.append("耗蓝 · 成功率 · 施法时间")
	lines.append(readout.summary_text)
	if spell.slot_cost > 0:
		lines.append(Actor.Talents.HINTS[Actor.Talents.OPTIONS.find(spell)])
	lines.append(readout.parts_hint(spell))
	if spell == Actor.BOLT:
		lines.append("按住图标蓄力，松开发射。")
	lines.append("从左上角拖到另一个法术上换位" if device.using_touch else "拖到其他法术上换位")
	button.tooltip_text = "\n".join(lines)
	button.accessibility_description = button.tooltip_text

func _unlock_target() -> Variant:
	var fixture = survey.hud.prompt_target
	if fixture and survey.factory.lock_in_reach(fixture):
		return fixture
	var point: StringName = $"../BodyInspector".selected
	var item := actor.body.binding_at(point)
	return point if item and item.has_lock else null

func _optional_cast(spell: Spell) -> void:
	if spell in [Actor.Talents.BURST, Actor.Talents.REMOTE]:
		survey.factory.aimed_spell = spell
		survey.hud.event_log.record("点选爆发位置" if spell == Actor.Talents.BURST else "点选视野内的锁", &"spell")
	else:
		survey.factory.aimed_spell = null
		actor.cast_spell(spell)

func _unlock() -> void:
	if actor.unlock_spell() == Actor.Talents.REMOTE:
		_optional_cast(Actor.Talents.REMOTE)
		return
	survey.factory.aimed_spell = null
	var target = _unlock_target()
	if target is Node2D:
		survey.factory.try_interact(target, &"mouth_nudge", true)
	elif target is StringName:
		actor.cast_spell(actor.unlock_spell(), target)
	else:
		report_unavailable(actor.unlock_spell())

func _process(_delta: float) -> void:
	_refresh_stats()
	var active := actor.casting
	var locked := actor.locked
	var has_target := not locked and actor.mana >= Actor.UNLOCK.mana_cost and buttons.has(Actor.UNLOCK) and _unlock_target() != null
	# Costs are whole numbers. Equipment and durability changes invalidate this snapshot in _labels.
	var state := Vector3i(floori(actor.mana), int(locked), int(has_target))
	if state != last_availability or active != last_cast:
		last_availability = state
		last_cast = active
		for spell: Spell in buttons:
			var unavailable := locked or actor.mana < spell.mana_cost or readouts[spell].method == Spell.Method.NONE
			if spell == Actor.UNLOCK and not has_target:
				unavailable = true
			# Keep the held bolt enabled until its release event.
			buttons[spell].disabled = unavailable and not (active == Actor.BOLT and spell == active)
			var bar := progress_bars[spell]
			if bar.visible and spell != active:
				readouts[spell].display_clock(actor, spell)
			bar.visible = spell == active
	if active and progress_bars.has(active):
		readouts[active].display_clock(actor, active)
		progress_bars[active].value = (actor.cast_progress + Actor.BOLT_CHARGE_CASTS * actor.bolt_charge) / (1.0 + Actor.BOLT_CHARGE_CASTS) if active == Actor.BOLT else actor.cast_progress
	# The cast bar temporarily owns the same edge when refreshing an effect.
	_remaining(Actor.Talents.DECOY, encounter.decoy_left, encounter.DecoyProjection.DURATION)
	_remaining(Actor.Talents.INVISIBLE, actor.invisible_left, Actor.INVISIBLE_SECONDS)
	_remaining(Actor.Talents.CALM, actor.pleasure.calm_left, Actor.Pleasure.CALM_SECONDS)
	_remaining(Actor.MUSCLE, actor.muscle_uses, Actor.MUSCLE_USES, true)
	_remaining(Actor.Talents.BLADE, actor.blade_uses, Actor.BLADE_USES, true)

func _remaining(spell: Spell, left: float, full: float, charges := false) -> void:
	if buttons.has(spell):
		buttons[spell].set_remaining(0.0 if spell == actor.casting else left, full, charges)

func _spell_input(event: InputEvent, spell: Spell) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
	var button := buttons[spell]
	if event.pressed:
		_disabled_press = spell if button.disabled else null
	else:
		# Disabled slots can still be dragged to rearrange the spell bar.
		if _disabled_press == spell and button.disabled and Rect2(Vector2.ZERO, button.size).has_point(event.position) and not get_viewport().gui_is_dragging():
			report_unavailable(spell)
		_disabled_press = null

func report_unavailable(spell: Spell) -> void:
	# Disabled slots must not start a cast or release an already charging bolt.
	if actor.locked:
		survey.hud.event_log.record("%s · 当前动作尚未结束" % spell.resource_name, &"blocked")
		return
	var result := Spell.Result.NO_TARGET
	if spell.best_method(actor.body) == Spell.Method.NONE:
		result = Spell.Result.NO_METHOD
	elif actor.mana < spell.mana_cost:
		result = Spell.Result.NO_MANA
	survey.hud.event_log.spell_result(spell, result, Spell.Method.NONE)

func _survey_changed() -> void:
	panel.visible = survey.selected >= 0
	if panel.visible:
		var entry: Dictionary = survey.findings[survey.selected]
		title.text = entry.title
		detail.text = entry.detail
		contents_icon.hide()
		var info: Array = []
		if entry.key is Actor.Item:
			picture.texture = entry.key.icon
			title.text = entry.key.inventory_label()
			if not entry.key.document_id and not entry.key.reusable:
				detail.text += "　耐久 " + entry.key.wear_label()
		elif entry.key is Node or entry.key is Rect2 or entry.key is StringName:
			info = survey.factory.describe_fixture(entry.key, false)
			title.text = info[0]
			detail.text = survey.fixture_summary(info)
			picture.texture = survey.hud.detail_texture(info[2])
			survey.hud.show_contents(contents_icon, info[2], false, survey.factory.crevice_for(entry.key))
		else:
			picture.texture = null
		detail.get_parent().visible = not fixture_marks.present(info)
		detail.visible = not detail.text.is_empty()
		if entry.key is Actor.Item:
			height_badge.set_range(entry.key.height)
		else:
			height_badge.present([] if fixture_marks.visible else info)
		if fixture_marks.visible:
			title.text = info.back().title
		var modeled := facility_preview.present_path(entry.key.inspect_model.resource_path) if entry.key is Actor.Item and entry.key.inspect_model else facility_preview.present(info)
		picture.visible = not modeled and picture.texture != null
		var icon_parent: Control = facility_preview if modeled else picture
		if contents_icon.get_parent() != icon_parent:
			contents_icon.reparent(icon_parent, false)
		var can_expand:bool = entry.key is Actor.Item or entry.key is Node or entry.key is Rect2 or (entry.key is StringName and not entry.detail.is_empty())
		detail.max_lines_visible = 3 if can_expand else -1
		if survey.hud.findings_lens:
			survey.hud.findings_lens.visible = can_expand
		panel.reset_size()

func _scan_feedback(count: int) -> void:
	var summary := "新发现 %d 项" % count if count > 0 else "没有新发现"
	if survey.restored_view:
		summary = "视野已恢复" + ("，" + summary if count > 0 else "")
	survey.hud.event_log.record("%s · %s" % [Actor.PERCEPTION.resource_name, summary], &"spell")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if code == held_bolt_key:
			held_bolt_key = KEY_NONE
			actor.release_bolt(&"bolt_digit")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed or event.meta_pressed:
		return
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	var index := SLOT_KEYS.find(code)
	if index < 0 or index >= actions.get_child_count():
		return
	var button := actions.get_child(index) as Button
	if button.is_visible_in_tree():
		if button.disabled:
			report_unavailable(buttons.find_key(button))
		elif button == bolt:
			held_bolt_key = code
			_start_bolt(&"bolt_digit")
		else:
			button.pressed.emit()
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and panel.visible:
		survey.close_detail()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cycle_findings") and not survey.findings.is_empty():
		survey.cycle()
		get_viewport().set_input_as_handled()
