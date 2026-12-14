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
var anatomy := Panel.new()
var anatomy_list := VBoxContainer.new()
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
var proficiency_value := Label.new()
var room_plate := PanelContainer.new()
var shift_home := MarginContainer.new()
var map_header := Control.new()
var meters := HBoxContainer.new()
var endurance := Vital.new("体力", 0, Color("#70e2c1"), 0.5)
var mana := preload("res://factory/mana_meter.gd").new("魔力", 1, Color("#b7a2ff"))
var pleasure := Vital.new("快感", 2, Color("#f8a5bb"), 0.5)
var fall := Vital.new("摔倒积蓄", 3, Color("#ffbd77"))
var eq_heading := HBoxContainer.new()
var first_worn: StringName
var equipment_meta := Label.new()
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
	node.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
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
	status_home = sheet.effects.get_parent()
	sheet.selection_changed.connect(_sync_selection)
	_surface(anatomy, Style.Midnight)
	_surface(gear_surface, Style.Ocean)
	anatomy.add_child(anatomy_list)
	side.add_child(shift_home)
	map_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_header)
	map_header.draw.connect(_draw_map_header)
	map_header.add_child(meters)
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
		_text(label, entry[0], 14, Muted)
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
	_text(selected_heading,"",18,Style.Gold)
	selected_heading.add_theme_font_override("font", DisplayFont)
	selected_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	selected_heading.mouse_filter = Control.MOUSE_FILTER_PASS
	title_stack.add_child(selected_heading)
	_text(equipment_meta,"",14,Style.Quiet)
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
	room_plate.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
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
	_text(location, "", 16, Paper)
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
		_text(text,entry[0],14,color)
		bar.add_child(text)
		_place(text,15,0,40,20)
		bars.append(bar)
	bag.panel_bounds = bars[2]
	bag.caption.clip_text = true
	bag.caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bag.caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.get_child(0).alignment = BoxContainer.ALIGNMENT_END
	bag.get_child(1).alignment = BoxContainer.ALIGNMENT_BEGIN
	bag.alignment = BoxContainer.ALIGNMENT_CENTER
	moves.add_theme_constant_override("separation", 5)
	spells.actions.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	attrs.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	meters.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	bag.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	anatomy_list.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	operations.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	resized.connect(_layout)
	_layout()
	_actions_location()
	actor.body.equipment_changed.connect(_equipment_changed)
	actor.body.nipple_rings_changed.connect(portrait.show_equipment.bind(actor.body).unbind(1))
	actor.inventory.changed.connect(_refresh_actions)
	actor.posture_changed.connect(func(_p): _refresh_actions())
	actor.stamina_changed.connect(_sync_endurance)
	mana.bind(actor)
	actor.pleasure.value_changed.connect(_sync_pleasure)
	actor.pleasure.value_changed.connect(portrait.refresh_expression.bind(actor.body).unbind(1))
	actor.pleasure.changed.connect(portrait.refresh_expression.bind(actor.body))
	_sync_endurance()
	_sync_pleasure()
	_sync_fall()
	_equipment_changed()

func _actions_location() -> void:
	var in_sheet: bool = sheet.backdrop.visible
	sheet.tracks.vertical = in_sheet
	var status_parent := status_home if in_sheet else anatomy_list
	if sheet.effects.get_parent() != status_parent:
		sheet.effects.reparent(status_parent,false)
		sheet.effects.set_sidebar(not in_sheet)
	var list_host: Control = sheet.region_home if in_sheet else anatomy_list
	if sheet.part_index.get_parent() != list_host:
		sheet.part_index.reparent(list_host,false)
		sheet.part_index.size_flags_vertical = Control.SIZE_EXPAND_FILL if in_sheet else Control.SIZE_FILL
		if not in_sheet: list_host.move_child(sheet.part_index,0)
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
	first_worn = &""
	for point in sheet.points:
		if actor.body.is_worn(point):
			first_worn = point
			break
	portrait.show_equipment(actor.body)
	if first_worn != &"" and not actor.body.binding_at(sheet.selected) and not sheet.backdrop.visible and not sheet.field_read:
		sheet._select(first_worn)
	else:
		_sync_selection()

func _sync_selection() -> void:
	side_scroll.scroll_vertical = 0
	var selected_item: Binding = sheet.body.binding_at(sheet.selected)
	portrait.show_armbinder(selected_item != null and (selected_item.is_sleeve or selected_item.kind in [Binding.Kind.SHOULDER_STRAP, Binding.Kind.REINFORCEMENT_BELT]))
	var part: String = sheet.names_by_point[sheet.selected]
	if selected_item:
		selected_heading.text = selected_item.display_name
		var facts := PackedStringArray([part])
		if selected_item.level > 0: facts.append("%d 级" % selected_item.level)
		if selected_item.has_lock: facts.append("已锁")
		equipment_meta.text = " · ".join(facts)
	else:
		selected_heading.text = part if first_worn != &"" else "未穿戴装备"
		equipment_meta.text = "空位" if first_worn != &"" else ""
	selected_heading.tooltip_text = selected_heading.text
	equipment_meta.visible = not equipment_meta.text.is_empty()
	_layout()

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

func _layout() -> void:
	var field := Playfield.rect(size)
	var width := field.size.x
	var remainder := size.x - width
	var stats_height := ceilf(meters.get_combined_minimum_size().y) + 20.0
	var has_item: bool = sheet.body.is_worn(sheet.selected)
	var head_height := 52.0 if has_item else 36.0
	var actions_top := head_height + 14.0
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
	# For long names, use the free space before the history button first.
	var room_end := room_plate.get_combined_minimum_size().x + 26
	var meter_width := minf(720, minf(width - 360, map_header.size.x - room_end - 60))
	var meter_x := maxf(room_end, roundf((map_header.size.x - meter_width) * .5))
	_place(meters, meter_x, 10, meter_width, stats_height-20)
	var body_height := gear_top - stats_height
	_place(portrait, width, (stats_height + rail_top - portrait_h) * 0.5, portrait_w, portrait_h)
	portrait.figure.offset_bottom = -12
	_place(anatomy, width + portrait_w, stats_height, column_w, body_height)
	var attrs_height := attrs.get_combined_minimum_size().y
	var attrs_top := 5.0
	_place(attrs, 10, attrs_top, column_w-20, attrs_height)
	_place(attribute_rule, 10, attrs_height+10, column_w-20, 1)
	_place(anatomy_list, 10, attrs_height+17, column_w-20,body_height-attrs_height-30)
	_place(gear_surface, width + portrait_w, gear_top, column_w, gear_height)
	var inset := 10.0
	_place(eq_heading, inset, 4, column_w - inset*2, head_height)
	if model_column.visible:
		_place(side_scroll, inset, actions_top, column_w - inset*2, gear_height-actions_top-10.0)
	gear_surface.queue_redraw()
	# Keep the rightmost tray anchored below the equipment it can affect.
	var motion_w := 318.0
	var magic_w: float = spells.fit_row(width - motion_w - 132 - 48)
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
	bar.draw_line(Vector2(51,10),Vector2(bar.size.x-4,10),Color(tint,.25))
	for i in 3:
		var end := Vector2(bar.size.x-2-i*5,7)
		bar.draw_line(end-Vector2(3,-6),end,Color(tint,.75-i*.18),1.5,true)

func _draw_equipment_header() -> void:
	var height := eq_heading.position.y + eq_heading.size.y + 3.0
	gear_surface.draw_rect(Rect2(0,0,gear_surface.size.x,height),Color("#223346"))
	gear_surface.draw_rect(Rect2(0,10,3,height-20),Style.Gold)

func _sync_endurance() -> void:
	endurance.display(actor.stamina, actor.stamina_limit, actor.exhausted)

func _sync_pleasure(_change := 0.0) -> void:
	pleasure.display(actor.pleasure.value, actor.pleasure.MAXIMUM)

func _sync_fall() -> void:
	var base: float = actor.fall_baseline()
	var maximum: float = actor.fall_limit()
	fall.display(minf(base + actor.balance.added, maximum), maximum, actor.balance.checking(), base)

func _process(_delta: float) -> void:
	# Temporary dexterity changes can move the limit even with no new jumps.
	_sync_fall()
	strength_readout.display(actor.current_strength, actor.strength, sheet.effects.environment_bonus)
	var dexterity: int = actor.dexterity_at(sheet.selected)
	var binding = actor.body.binding_at(sheet.selected)
	if binding: dexterity = binding.action_dexterity(dexterity)
	if dexterity != _shown_dexterity:
		_shown_dexterity = dexterity
		dexterity_value.text = str(dexterity)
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


