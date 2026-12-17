extends Control

const Playfield := preload("res://factory/playfield.gd")
const Portrait := preload("res://factory/portrait_panel.gd")
const Vital := preload("res://factory/vital_meter.gd")
const Binding := preload("res://player/restraint.gd")
const DisplayFont := preload("res://factory/art/fonts/display.otf")
const Style := preload("res://factory/interface_finish.gd")
const Ink := Style.Ink
const Surface := Style.Enamel
const Line := Style.Edge
const Paper := Style.Paper
const Muted := Style.Quiet
const Highlight := Style.Highlight

@onready var hud = get_parent()
@onready var actor = hud.player
@onready var sheet = hud.get_node("BodyInspector")
@onready var practice = hud.get_node("StruggleTrial")
@onready var spells = hud.get_node("MagicHUD")
@onready var bag = hud.get_node("InventoryBar")
@onready var moves = hud.get_node("TechniqueBar")
var dock := Panel.new()
var item_dock := Panel.new()
var side := Panel.new()
var portrait := Portrait.new()
var portrait_flip := Button.new()
var portrait_facing := Portrait.Facing.AUTO
var portrait_back_slot: StringName
var _before_preview_slot: StringName
var _before_preview_facing := Portrait.Facing.AUTO
var anatomy := Panel.new()
var anatomy_list := VBoxContainer.new()
var region_scroll := ScrollContainer.new()
var gear_surface := Panel.new()
var model_home: Control
var selected_heading := Label.new()
var model_column := HBoxContainer.new()
var operations := VBoxContainer.new()
var location := Label.new()
var pause_button := Button.new()
var status_home: Control
var attrs := HBoxContainer.new()
var attribute_rule := HSeparator.new()
const RAIL_HEIGHT := 76.0
const TRAY_HEIGHT := 112.0
const PORTRAIT_ASPECT := 0.30
var strength_readout := preload("res://factory/strength_readout.gd").new()
var dexterity_value := Label.new()
var _shown_dexterity := -1
var _layout_pending := false
var proficiency_value := Label.new()
var room_plate := PanelContainer.new()
var shift_home := MarginContainer.new()
var map_header := Control.new()
var run_clock := Label.new()
var _shown_seconds := -1
var meters := HBoxContainer.new()
var endurance := Vital.new("体力", 0, Color("#70e2c1"), 0.5)
var mana := preload("res://factory/mana_meter.gd").new("魔力", 1, Color("#b7a2ff"))
var pleasure := Vital.new("快感", 2, Color("#f8a5bb"), 0.5)
var fall := Vital.new("摔倒积蓄", 3, Color("#ffbd77"))
var eq_heading := HBoxContainer.new()
var first_worn: StringName
var _before_suit: StringName
var equipment_meta := Label.new()
var reach_hint := Label.new()
var reach_tint := Style.Mint
var action_box := VBoxContainer.new()
var action_home: Control
var action_nodes: Array[Control] = []
var action_indices: Array[int] = []
var bars: Array[Panel] = []
var side_scroll := ScrollContainer.new()
var scene_info := VBoxContainer.new()
var observed_item: Object
var last_tool_state: Array = []

func _skin(bg: Color, edge := Line, margin := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	for which in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(which, margin)
	return style

func _surface(node: Panel, bg: Color) -> void:
	add_child(node)
	var style := _skin(bg)
	style.set_corner_radius_all(0)
	style.set_border_width_all(0)
	style.border_width_top = 1 if node == dock or node == item_dock or node == gear_surface else 0
	node.add_theme_stylebox_override("panel", style)

func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	# Keep the final offsets when a second layout pass places an unchanged control.
	if node.anchors_preset != Control.PRESET_TOP_LEFT:
		node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)

func _text(node: Label, value: String, points: int, color := Paper) -> void:
	node.text = value
	node.add_theme_font_size_override("font_size", points)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _button(b: Button, label: String) -> void:
	b.text = label
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _skin(Style.Enamel, Line, 6))
	b.add_theme_stylebox_override("hover", _skin(Color("#3e4663"), Style.Quiet, 6))
	b.add_theme_stylebox_override("pressed", _skin(Color("#403e62"), Highlight, 6))
	b.add_theme_stylebox_override("hover_pressed", _skin(Color("#4d4873"), Highlight, 6))
	b.add_theme_color_override("font_color", Paper)
	b.add_theme_color_override("font_pressed_color", Highlight)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface(dock, Style.Midnight)
	_surface(item_dock, Style.Midnight)
	_surface(side, Style.Ocean)
	add_child(portrait)
	add_child(portrait_flip)
	_button(portrait_flip, "")
	portrait_flip.hide()
	portrait_flip.pressed.connect(_flip_portrait)
	status_home = sheet.effects.get_parent()
	sheet.selection_changed.connect(_sync_selection)
	sheet.rope_preview_changed.connect(_show_rope_preview)
	_surface(anatomy, Style.Midnight)
	_surface(gear_surface, Style.Ocean)
	anatomy.add_child(anatomy_list)
	region_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	region_scroll.follow_focus = true
	anatomy_list.add_child(region_scroll)
	sheet.selection_changed.connect(_reveal_selection, CONNECT_DEFERRED)
	region_scroll.resized.connect(_reveal_selection, CONNECT_DEFERRED)
	sheet.part_index.resized.connect(_reveal_selection, CONNECT_DEFERRED)
	side.add_child(shift_home)
	map_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_header)
	map_header.draw.connect(_draw_map_header)
	map_header.add_child(meters)
	map_header.add_child(run_clock)
	_text(run_clock, "", 18, Style.Print)
	run_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	run_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	run_clock.accessibility_name = "本局用时"
	_sync_clock()
	meters.item_rect_changed.connect(map_header.queue_redraw)
	meters.add_theme_constant_override("separation", 16)
	fall.base_color = pleasure.color
	for meter in [endurance, mana, pleasure, fall]:
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meters.add_child(meter)
	anatomy.add_child(attribute_rule)
	anatomy.add_child(attrs)
	attrs.add_theme_constant_override("separation", 6)
	for entry: Array in [["力量", strength_readout], ["灵巧", dexterity_value], ["法力", proficiency_value]]:
		var column := HBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",4)
		attrs.add_child(column)
		var label := Label.new()
		_text(label, entry[0], 16, Style.Print)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		var value: Control = entry[1]
		if value is Label:
			_text(value, "", 18, Paper)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(value)
	proficiency_value.text = str(actor.magic_proficiency)
	gear_surface.draw.connect(_draw_equipment_header)
	gear_surface.add_child(eq_heading)
	eq_heading.add_child(model_column)
	eq_heading.add_theme_constant_override("separation", 7)
	gear_surface.add_child(reach_hint)
	_text(reach_hint, "", 15, Style.Mint)
	reach_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reach_hint.hide()
	gear_surface.add_child(side_scroll)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.follow_focus = true
	side_scroll.add_child(operations)
	operations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	operations.add_theme_constant_override("separation",4)
	model_home = sheet.studio.get_parent()
	var title_stack := VBoxContainer.new()
	title_stack.add_theme_constant_override("separation", 0)
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eq_heading.add_child(title_stack)
	_text(selected_heading,"",20,Style.Gold)
	selected_heading.add_theme_font_override("font", DisplayFont)
	selected_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	selected_heading.mouse_filter = Control.MOUSE_FILTER_PASS
	selected_heading.resized.connect(_fit_equipment_title)
	title_stack.add_child(selected_heading)
	_text(equipment_meta,"",16,Style.Print)
	equipment_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	equipment_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_child(equipment_meta)
	sheet.launcher.reparent(eq_heading, false)
	_button(sheet.launcher, "详情")
	sheet.launcher.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sheet.launcher.tooltip_text = "查看部位与装备" if OS.has_feature("mobile") else "查看部位与装备（B）"
	anatomy_list.add_theme_constant_override("separation",9)
	operations.add_child(action_box)
	action_box.add_theme_constant_override("separation", 4)
	action_nodes.assign([sheet.tracks, sheet.effort_buttons, sheet.lock_row, sheet.tool_row, sheet.finish_bar, sheet.cancel])
	action_home = sheet.tracks.get_parent()
	for node in action_nodes:
		action_indices.append(node.get_index())
	sheet.backdrop.visibility_changed.connect(_actions_location)
	practice.shade.visibility_changed.connect(_modal_changed)
	add_child(scene_info)
	room_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	room_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	scene_info.add_child(room_plate)
	var room_row := HBoxContainer.new()
	room_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_plate.add_child(room_row)
	room_row.add_theme_constant_override("separation",4)
	var room_mark := Control.new()
	room_mark.custom_minimum_size = Vector2(34, 30)
	room_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_row.add_child(room_mark)
	room_mark.draw.connect(func():
		Style.draw_key(room_mark,Vector2(12,18),6,-0.65,Style.Gold)
	)
	room_row.add_child(location)
	pause_button.flat = true
	pause_button.custom_minimum_size = Vector2(34,32)
	pause_button.accessibility_name = "暂停游戏"
	pause_button.draw.connect(func():
		var center := (pause_button.size * 0.5).round()
		for offset in [-5, 2]:
			pause_button.draw_rect(Rect2(center + Vector2(offset,-6),Vector2(3,12)), Paper)
	)
	pause_button.tooltip_text = "暂停游戏" if OS.has_feature("mobile") else "暂停游戏（Esc）"
	pause_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	room_row.add_child(pause_button)
	_text(location, "", 18, Paper)
	location.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = 0
	location.add_theme_stylebox_override("normal", inset)
	scene_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene_info.add_theme_constant_override("separation",20)
	hud.info_panel.reparent(scene_info,false)
	spells.panel.reparent(scene_info,false)
	spells.panel.custom_minimum_size.x = 0
	spells.panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var scene_skin := _skin(Color("#142134f7"),Style.Rim,9)
	scene_skin.border_width_left = 2
	hud.info_panel.add_theme_stylebox_override("panel",scene_skin)
	spells.panel.add_theme_stylebox_override("panel",scene_skin)
	for entry in [["体技",Color("#f3c590")],["魔法",Color("#c4afff")],["道具",Style.Mint],["姿势",Style.Gold]]:
		var bar := Panel.new()
		var color: Color = entry[1]
		add_child(bar)
		bar.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		bar.draw.connect(_draw_group.bind(bar,color))
		var text := Label.new()
		_text(text,entry[0],16,color)
		bar.add_child(text)
		_place(text,15,0,40,22)
		bars.append(bar)
	_text(spells.context, "", 16)
	spells.context.hide()
	spells.context.clip_text = true
	spells.context.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bars[1].add_child(spells.context)
	spells.context.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spells.context.offset_left = 58
	spells.context.offset_right = -22
	spells.context.offset_bottom = -76
	spells.context.visibility_changed.connect(bars[1].queue_redraw)
	bag.panel_bounds = bars[2]
	bag.caption.clip_text = true
	bag.caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bag.caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.get_child(0).alignment = BoxContainer.ALIGNMENT_END
	bag.get_child(1).alignment = BoxContainer.ALIGNMENT_BEGIN
	bag.alignment = BoxContainer.ALIGNMENT_CENTER
	moves.add_theme_constant_override("separation", 5)
	for control: Control in [sheet.part_index, room_plate, spells.actions, moves, attrs, meters, bag, anatomy_list, operations]:
		control.minimum_size_changed.connect(_queue_layout)
	resized.connect(_layout)
	_layout()
	_actions_location()
	actor.body.equipment_changed.connect(_equipment_changed)
	actor.inventory.changed.connect(_refresh_actions)
	actor.posture_changed.connect(func(_p):
		_refresh_actions()
		_sync_equipment_label()
	)
	actor.stamina_changed.connect(_sync_endurance)
	mana.bind(actor)
	actor.pleasure.value_changed.connect(_sync_pleasure)
	actor.pleasure.value_changed.connect(portrait.refresh_expression.bind(actor.body).unbind(1))
	actor.pleasure.changed.connect(portrait.refresh_expression.bind(actor.body))
	_sync_endurance()
	_sync_pleasure()
	_sync_fall()
	_equipment_changed()

func _reveal_selection() -> void:
	if region_scroll.is_visible_in_tree() and sheet.selected in sheet.points:
		region_scroll.ensure_control_visible(sheet.points[sheet.selected])

func _actions_location() -> void:
	var in_sheet: bool = sheet.backdrop.visible
	sheet.tracks.vertical = in_sheet
	var status_parent := status_home if in_sheet else anatomy_list
	if sheet.effects.get_parent() != status_parent:
		sheet.effects.reparent(status_parent,false)
		sheet.effects.set_sidebar(not in_sheet)
	region_scroll.visible = not in_sheet
	var list_host: Control = sheet.region_home if in_sheet else region_scroll
	if sheet.part_index.get_parent() != list_host:
		sheet.part_index.reparent(list_host,false)
		sheet.part_index.size_flags_vertical = Control.SIZE_EXPAND_FILL if in_sheet else Control.SIZE_FILL
		sheet.part_index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tabs_host: Control = sheet.part_index if in_sheet else anatomy_list
		sheet.region_tabs.reparent(tabs_host,false)
		tabs_host.move_child(sheet.region_tabs,0)
	var model_host: Control = model_home if in_sheet else model_column
	if sheet.studio.get_parent() != model_host:
		sheet.studio.reparent(model_host,false)
		sheet.studio.custom_minimum_size = Vector2(300,151) if in_sheet else Vector2(56,52)
		sheet.studio.size_flags_horizontal = Control.SIZE_EXPAND_FILL if in_sheet else Control.SIZE_SHRINK_END
		sheet.studio.size_flags_vertical = Control.SIZE_FILL if in_sheet else Control.SIZE_SHRINK_BEGIN
		if in_sheet: model_host.move_child(sheet.studio,1)
	for i in action_nodes.size():
		var node := action_nodes[i]
		var parent := action_home if in_sheet else action_box
		if node.get_parent() != parent:
			node.reparent(parent, false)
			if in_sheet:
				parent.move_child(node, action_indices[i])
	if not in_sheet:
		sheet.reset_trial()
		sheet._refresh_selected()
	_sync_selection()

func _modal_changed() -> void:
	if not practice.shade.visible:
		_refresh_actions()

func _equipment_changed() -> void:
	var was_suited := first_worn == Binding.SUIT_FRONT
	first_worn = &""
	var suited: bool = actor.body.is_worn(Binding.SUIT_FRONT)
	var just_suited := suited and not was_suited
	if just_suited: _before_suit = sheet.selected
	if suited:
		first_worn = Binding.SUIT_FRONT
	else:
		for point in sheet.points:
			if actor.body.is_worn(point) and not actor.body.covered_by_tape(point):
				first_worn = point
				break
	portrait.show_equipment(actor.body, sheet.rope_preview)
	# Accessories do not move focus away from a deliberately selected empty site.
	var fallback: bool = first_worn != &"" and not actor.body.binding_at(sheet.selected) and not actor.body.binding_at(first_worn).is_accessory
	if (fallback or (just_suited and actor.body.covered_by_suit(sheet.selected))) and not sheet.backdrop.visible and not sheet.field_read and not actor.casting_equipment_spell():
		var lost_band: bool = sheet.selected in actor.body.BAND_SITES and actor.body.is_worn(&"armbinder")
		if was_suited and not suited and sheet.selected in Binding.SUIT_ZIPS and actor.body.is_worn(_before_suit):
			sheet._select(_before_suit)
		else:
			sheet._select(&"armbinder" if lost_band else first_worn)
	else:
		_sync_selection()

func _flip_portrait() -> void:
	portrait_facing = Portrait.Facing.BACK if portrait.figure.visible else Portrait.Facing.FRONT
	_sync_portrait()

func _show_rope_preview() -> void:
	portrait.show_equipment(actor.body, sheet.rope_preview)
	_sync_portrait()
	_layout()

func _sync_portrait() -> void:
	var slot := Portrait.back_slot(sheet.body, portrait.upper_rope)
	if slot != portrait_back_slot:
		# A temporary fitting must not undo a pinned view of unchanged equipment.
		if slot == &"rope_upper":
			_before_preview_slot = portrait_back_slot
			_before_preview_facing = portrait_facing
		var restore := portrait_back_slot == &"rope_upper" and slot == _before_preview_slot
		portrait_facing = _before_preview_facing if restore else Portrait.Facing.AUTO
		portrait_back_slot = slot
	if sheet.rope_home:
		# Keep a single live portrait, including its facing and animation clock.
		sheet.rope_home.visible = sheet.trying and slot == &"rope_upper"
		var host: Control = sheet.rope_home if sheet.rope_home.visible else self
		if portrait.get_parent() != host:
			portrait.reparent(host, false)
			portrait_flip.reparent(host, false)
	portrait_flip.visible = slot != &""
	portrait.show_facing(sheet.body, sheet.selected, portrait_facing)
	portrait_flip.text = "显示背后立绘" if portrait.figure.visible else "显示正面立绘"

func _sync_selection() -> void:
	side_scroll.scroll_vertical = 0
	_sync_portrait()
	_sync_equipment_label()
	_layout()

func _fit_equipment_title() -> void:
	var label_width := DisplayFont.get_string_size(selected_heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	var points := 20 if label_width <= selected_heading.size.x else 17
	if selected_heading.get_theme_font_size("font_size") != points:
		selected_heading.add_theme_font_size_override("font_size",points)

func _sync_equipment_label() -> void:
	var selected_item: Binding = sheet.body.binding_at(sheet.selected)
	var part: String = sheet.names_by_point[sheet.selected]
	if selected_item:
		var combo := selected_item.upper_rope
		if combo:
			selected_heading.text = Binding.Upper.FRONT_NAMES[combo.front] if sheet.selected in Binding.Upper.FRONT_SLOTS else Binding.Upper.BACK_NAMES[combo.back]
		else:
			selected_heading.text = selected_item.display_name
		var facts := PackedStringArray([part])
		if selected_item.level > 0: facts.append("%d 级" % selected_item.level)
		elif selected_item.kind in Binding.SHACKLES: facts.append("无等级")
		if sheet.body.covered_by_suit(sheet.selected): facts.append("拘束衣覆盖")
		elif sheet.body.covered_by_tape(sheet.selected): facts.append("胶带覆盖")
		elif selected_item.locked_at(sheet.selected): facts.append("已锁")
		equipment_meta.text = " · ".join(facts)
	else:
		selected_heading.text = part if first_worn != &"" else "未穿戴装备"
		equipment_meta.text = "空位" if first_worn != &"" else ""
	selected_heading.tooltip_text = selected_item.display_name if selected_item else selected_heading.text
	equipment_meta.visible = not equipment_meta.text.is_empty()
	equipment_meta.tooltip_text = equipment_meta.text
	_fit_equipment_title()
	var show_reach: bool = selected_item != null and not sheet.backdrop.visible and actor.escape.has_reach_hint(sheet.selected)
	var changed := show_reach != reach_hint.visible
	reach_hint.visible = show_reach
	if show_reach:
		var removable: bool = actor.escape.can_untie(sheet.selected)
		reach_tint = Style.Gold if removable else Style.Mint
		reach_hint.text = sheet.hand_hint(sheet.selected)
		reach_hint.add_theme_color_override("font_color", reach_tint)
		gear_surface.queue_redraw()
	if changed: _queue_layout()

func _refresh_actions() -> void:
	if not sheet.backdrop.visible and not practice.shade.visible:
		sheet._refresh_selected()

func _draw_map_header() -> void:
	var bar := Rect2(-12, 0, map_header.size.x + 24, map_header.size.y)
	map_header.draw_rect(bar, Style.Midnight)
	map_header.draw_line(Vector2(bar.position.x, bar.end.y - 1), bar.end - Vector2.DOWN, Style.Rim)
	for x in [meters.position.x - 14, meters.get_rect().end.x + 14]:
		var center := Vector2(x, floorf(bar.size.y * .5))
		map_header.draw_line(center + Vector2.UP * 14, center + Vector2.DOWN * 14, Style.Rim)
		Style.spark(map_header, center, 4, Style.Edge)

# A single equipment change can resize several trays in the same frame.
func _queue_layout() -> void:
	if _layout_pending: return
	_layout_pending = true
	_flush_layout.call_deferred()

func _flush_layout() -> void:
	if _layout_pending: _layout()

func _layout() -> void:
	_layout_pending = false
	var field := Playfield.rect(size)
	var width := field.size.x
	var remainder := size.x - width
	var stats_height := ceilf(meters.get_combined_minimum_size().y) + 20.0
	var has_item: bool = sheet.body.is_worn(sheet.selected)
	var head_height := 52.0 if has_item else 36.0
	var hint_height := 30.0 if reach_hint.visible else 0.0
	var actions_top := head_height + 14.0 + hint_height
	var gear_height := 46.0
	if has_item:
		gear_height = clampf(actions_top + operations.get_combined_minimum_size().y + 10.0, 145.0, 240.0)
	var rail_top := size.y - TRAY_HEIGHT
	var portrait_h := minf(rail_top - stats_height, remainder * 0.42 / PORTRAIT_ASPECT)
	var portrait_w := portrait_h * PORTRAIT_ASPECT
	var column_w := remainder - portrait_w
	var gear_top := rail_top - gear_height
	model_column.visible = has_item and not sheet.backdrop.visible
	side_scroll.visible = model_column.visible
	_place(scene_info, 12, floorf((stats_height - 32) * .5), minf(306,width*0.34), 0)
	_place(dock, 0, rail_top, width, TRAY_HEIGHT)
	_place(item_dock, width, rail_top, remainder, TRAY_HEIGHT)
	_place(side, width, 0, remainder, rail_top)
	_place(shift_home, 0, 0, remainder, stats_height)
	_place(map_header, 12, 0, width-24, stats_height)
	# Leave the clock and history button in place even before the first event.
	var clock_right: float = map_header.size.x - hud.event_log.ToggleSize - 6.0
	_place(run_clock, clock_right - 94.0, 0, 94.0, stats_height)
	var room_end := room_plate.get_combined_minimum_size().x + 26
	var meter_end := run_clock.position.x - 26.0
	var meter_width := minf(720, minf(width - 360, meter_end - room_end))
	var meter_x := clampf(roundf((map_header.size.x - meter_width) * .5), room_end, meter_end - meter_width)
	_place(meters, meter_x, 10, meter_width, stats_height-20)
	var body_height := gear_top - stats_height
	# Keep the equipment column fixed and use any spare height before shrinking the art.
	var flip_h := maxf(40.0, portrait_flip.get_combined_minimum_size().y) if portrait_flip.visible else 0.0
	portrait_h = minf(portrait_h, rail_top - stats_height - flip_h)
	if portrait.get_parent() == self:
		_place(portrait, width, (stats_height + rail_top - portrait_h - flip_h) * 0.5, portrait_w, portrait_h)
		if portrait_flip.visible:
			_place(portrait_flip, width, portrait.get_rect().end.y, portrait_w, flip_h)
	else:
		var frame: Vector2 = sheet.rope_home.custom_minimum_size
		_place(portrait, 0, 40, frame.x, frame.y - flip_h - 40)
		_place(portrait_flip, 0, frame.y - flip_h, frame.x, flip_h)
	portrait.figure.offset_bottom = -12
	_place(anatomy, width + portrait_w, stats_height, column_w, body_height)
	var attrs_height := attrs.get_combined_minimum_size().y
	var attrs_top := 5.0
	_place(attrs, 10, attrs_top, column_w-20, attrs_height)
	_place(attribute_rule, 10, attrs_height+10, column_w-20, 1)
	var list_h := body_height - attrs_height - 25.0
	if sheet.part_index.get_parent() == region_scroll:
		# Pin the tabs and leave a row for status icons below long lists.
		var free: float = list_h - sheet.region_tabs.get_combined_minimum_size().y - 2 * anatomy_list.get_theme_constant("separation")
		region_scroll.custom_minimum_size.y = minf(sheet.part_index.get_combined_minimum_size().y, maxf(0, free - 48))
	_place(anatomy_list, 10, attrs_height+17, column_w-20,list_h)
	_place(gear_surface, width + portrait_w, gear_top, column_w, gear_height)
	var inset := 10.0
	_place(eq_heading, inset, 4, column_w - inset*2, head_height)
	if reach_hint.visible:
		_place(reach_hint, inset + 25, head_height + 7, column_w - inset * 2 - 25, hint_height)
	if model_column.visible:
		_place(side_scroll, inset, actions_top, column_w - inset*2, gear_height-actions_top-10.0)
	gear_surface.queue_redraw()
	# Keep the rightmost tray anchored below the equipment it can affect.
	var tech_min: float = moves.get_combined_minimum_size().x
	var motion_w := clampf(width - 48 - tech_min - spells.minimum_row_width(), 292, 318)
	var magic_w: float = spells.fit_row(width - motion_w - maxf(132,tech_min) - 48)
	var tech_x := 24.0 + motion_w
	var tech_w := width - motion_w - magic_w - 48
	var magic_x := tech_x + tech_w + 12
	var top := rail_top + 4
	var y := top + 24
	_place(bars[3],12,top,motion_w,100)
	_place(bars[0],tech_x,top,tech_w,100)
	_place(bars[1],magic_x,top,magic_w,100)
	_place(bars[2],width+12,top,remainder-24,100)
	_place(hud.get_node("PostureControls"),12,y,motion_w,RAIL_HEIGHT)
	_place(moves,tech_x,y,tech_w,RAIL_HEIGHT)
	_place(spells.actions,magic_x,y,magic_w,RAIL_HEIGHT)
	_place(bag,width+12,y,remainder-24,RAIL_HEIGHT)

func _draw_group(bar: Panel, tint: Color) -> void:
	Style.spark(bar,Vector2(6,10),7,tint)
	if bar.size.x < 88: return
	if bar != bars[1] or not spells.context.visible:
		bar.draw_line(Vector2(54,10),Vector2(bar.size.x-20,10),Color(tint,.25))
	for i in 3:
		var end := Vector2(bar.size.x-2-i*5,7)
		bar.draw_line(end-Vector2(3,-6),end,Color(tint,.75-i*.18),1.5,true)

func _draw_equipment_header() -> void:
	var height := eq_heading.position.y + eq_heading.size.y + 3.0
	gear_surface.draw_rect(Rect2(0,0,gear_surface.size.x,height),Color("#223346"))
	gear_surface.draw_rect(Rect2(0,10,3,height-20),Style.Gold)
	if reach_hint.visible:
		var row := Rect2(0, height, gear_surface.size.x, reach_hint.size.y)
		gear_surface.draw_rect(row, Color(reach_tint, 0.10))
		var icon := Rect2(10, row.get_center().y - 10, 20, 20)
		gear_surface.draw_texture_rect(sheet.CommandFace.symbol_texture(&"hands"), icon, false, reach_tint)

func _sync_endurance() -> void:
	endurance.display(actor.stamina, actor.stamina_limit, actor.exhausted)

func _sync_pleasure(_change := 0.0) -> void:
	pleasure.display(actor.pleasure.value, actor.pleasure.maximum)

func _sync_fall() -> void:
	var base: float = actor.fall_baseline()
	var maximum: float = actor.fall_limit()
	fall.display(minf(base + actor.balance.added, maximum), maximum, actor.balance.checking(), base)

func _sync_clock() -> void:
	var seconds := floori(hud.factory.run_seconds + 0.000001)
	if seconds == _shown_seconds: return
	_shown_seconds = seconds
	run_clock.text = "%02d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]

func _process(_delta: float) -> void:
	_sync_clock()
	# Temporary dexterity changes can move the limit even with no new jumps.
	_sync_fall()
	strength_readout.display(actor.personal_strength_at(sheet.selected), actor.strength, sheet.effects.environment_bonus)
	var dexterity: int = actor.dexterity_at(sheet.selected)
	var binding = actor.body.binding_at(sheet.selected)
	if binding: dexterity = binding.action_dexterity(dexterity)
	if dexterity != _shown_dexterity:
		_sync_equipment_label()
		_shown_dexterity = dexterity
		dexterity_value.text = str(dexterity)
		dexterity_value.add_theme_color_override("font_color", Style.PrintedGreen if dexterity > actor.dexterity else Paper)
	if not sheet.backdrop.visible and not practice.shade.visible:
		var fixture = hud.factory.nearby_crevice()
		var installed = fixture.item if fixture else null
		var state := [actor.locked, actor.busy_for_spell(), actor.stamina <= 0.0, dexterity, actor.escape.target, actor.casting, sheet.selected]
		if installed:
			state.append_array([actor.position, actor.marker.rotation, actor.posture])
		if observed_item != installed or state != last_tool_state:
			observed_item = installed
			last_tool_state = state
			_refresh_actions()


