extends ColorRect

const Style := preload("res://factory/interface_finish.gd")
const Studio := preload("res://factory/exhibit_view.gd")
const Remote := preload("res://items/remote.gd")
const Item := preload("res://items/item.gd")
@onready var hud = get_parent()
var title := Style.label("",31,Style.Paper,true)
var description := Style.label("",17,Style.Paper)
var section := Style.label("",16,Style.Mint)
var value := Style.label("",18)
var height_badge := preload("res://factory/height_badge.gd").new()
var marks := Control.new()
var exhibit := Studio.new()
var photo := TextureRect.new()
var photo_icon := TextureRect.new()
var photo_frame := PanelContainer.new()
var close_button := Button.new()
var item: Item
var pager := HBoxContainer.new()
var counter := Style.label("", 17, Style.Quiet)
var tiles: Array[Button] = []
var _items: Array[Item] = []
var _locations: Dictionary[Item, String] = {}
var _height := 0
var _index := 0
var _first := 0
var origin: Control
var panel := PanelContainer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	color = Color("#0c1022cc")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel",Style.window())
	panel.custom_minimum_size = Vector2(928,418)
	center.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",12)
	panel.add_child(page)
	var heading := Style.print_header(page)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(title)
	heading.add_child(counter)
	counter.hide()
	close_button.text = "关闭"
	close_button.tooltip_text = "关闭" if OS.has_feature("mobile") else "Esc"
	heading.add_child(close_button)
	close_button.pressed.connect(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",24)
	page.add_child(row)
	exhibit.custom_minimum_size = Vector2(492,320)
	row.add_child(exhibit)
	photo_frame.custom_minimum_size = Vector2(492,320)
	photo_frame.add_theme_stylebox_override("panel",Style.box(Style.Inset,Color("#576582"),6,6))
	row.add_child(photo_frame)
	photo_frame.add_child(photo)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.add_child(photo_icon)
	photo_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation",12)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	copy.add_child(section)
	copy.add_child(description)
	var stats := HBoxContainer.new()
	copy.add_child(stats)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(value)
	stats.add_child(height_badge)
	copy.add_child(marks)
	description.custom_minimum_size.x = 280
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	marks.custom_minimum_size.y = 12
	marks.draw.connect(_wear)
	_build_pager(copy)
	hide()

func _build_pager(copy: VBoxContainer) -> void:
	pager.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	pager.add_theme_constant_override("separation", 6)
	copy.add_child(pager)
	pager.hide()
	_arrow(-1)
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation", 6)
	pager.add_child(strip)
	var chosen := Style.box(Color("#214247"), Style.Mint, 3, 3)
	chosen.border_width_bottom = 3
	for i in 5:
		var tile := Button.new()
		tile.custom_minimum_size = Vector2(48, 56)
		tile.theme_type_variation = &"SpellSlot"
		tile.add_theme_constant_override("icon_max_width", 36)
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.expand_icon = true
		tile.toggle_mode = true
		for state in ["pressed", "hover_pressed"]:
			tile.add_theme_stylebox_override(state, chosen)
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.pressed.connect(func(): _browse(_first + i))
		tile.draw.connect(_tile_wear.bind(tile, i))
		strip.add_child(tile)
		tiles.append(tile)
	_arrow(1)

func _tile_wear(tile: Button, i: int) -> void:
	var tool := _items[_first + i]
	if tool.maximum_uses > 1 and not tool.stackable() and not tool.reusable:
		Style.wear_marks(tile, Rect2(5, tile.size.y - 9, tile.size.x - 10, 3), tool, 1)

func _arrow(step: int) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(46, 56)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.accessibility_name = "上一件" if step < 0 else "下一件"
	button.tooltip_text = button.accessibility_name
	if not OS.has_feature("mobile"):
		button.tooltip_text += "  PgUp" if step < 0 else "  PgDn"
	button.draw.connect(func():
		var center := (button.size * .5).round()
		var tip := center + Vector2(4 * step, 0)
		button.draw_polyline(PackedVector2Array([center - Vector2(4 * step, 8), tip, center + Vector2(-4 * step, 8)]), Style.Paper, 2.5, true)
	)
	button.pressed.connect(func(): _browse(_index + step))
	pager.add_child(button)

static func mount_lens(heading: Control, action: Callable, inline := false) -> Button:
	var lens := Button.new()
	heading.add_child(lens)
	lens.tooltip_text = "查看详情"
	lens.accessibility_name = lens.tooltip_text
	if inline:
		lens.flat = true
		lens.focus_mode = Control.FOCUS_NONE
		lens.custom_minimum_size = Vector2(44, 40)
	else:
		lens.custom_minimum_size = Vector2(36, 29)
		lens.add_theme_stylebox_override("normal",Style.box(Color("#20253de5"),Color("#8998b9"),6,2))
	lens.draw.connect(func():
		if inline:
			lens.draw_line(Vector2(0, 9), Vector2(0, lens.size.y - 9), Style.Edge)
		var center := (lens.size * .5).round() - Vector2(2,2)
		lens.draw_arc(center, 6.5, 0, TAU, 24, Style.Paper, 2, true)
		lens.draw_line(center + Vector2(5,5), center + Vector2(11,11), Style.Paper, 3, true)
	)
	lens.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lens.pressed.connect(action)
	return lens

func _item_note(summary: String) -> String:
	if summary: return summary
	if item.document_id: return "每份资料撤离经验 +%d。" % item.tier
	if item.inspection_note: return item.inspection_note
	if item.recording_id: return "带出录像带可学习或升级同名技能。"
	match item.use_method:
		Item.Binding.Method.CUT: return "切割降低拘束具的挣扎耐久上限。"
		Item.Binding.Method.OIL: return "润滑油降低滑脱耐久上限，随后 3 次有效滑脱的伤害翻倍。"
		Item.Binding.Method.PICK: return "撬机械锁每次消耗 1 点耐久。"
		Item.Binding.Method.KEY:
			if String(item.key_for).begins_with("access_"): return "将钥匙卡贴近对应门禁的读卡器。"
			return "这把钥匙只能打开对应的保险柜。" if String(item.key_for).begins_with("safe_") else "这把钥匙只能打开对应的房门。"
	return ""

func show_items(thing: Item, locations: Dictionary[Item, String], launcher: Control, height := 0) -> void:
	if not locations.has(thing) or not _begin(launcher):
		return
	# Snapshot the visible order once. Browsing never changes the interaction target.
	_locations = locations
	_items.assign(locations.keys())
	_height = height
	pager.visible = _items.size() > 1
	counter.visible = pager.visible
	_browse(_items.find(thing))

func _browse(index: int) -> void:
	_index = posmod(index, _items.size())
	if pager.visible:
		counter.text = "%d / %d" % [_index + 1, _items.size()]
		_first = clampi(_index - (tiles.size() >> 1), 0, maxi(0, _items.size() - tiles.size()))
		for i in tiles.size():
			var tile := tiles[i]
			var at := _first + i
			tile.visible = at < _items.size()
			if not tile.visible: continue
			var other := _items[at]
			var face := Style.stack_face(other)
			tile.icon = face.icon
			tile.add_theme_stylebox_override("normal",Style.quality_tile(face.rarity))
			tile.tooltip_text = other.inventory_label()
			if not other.reusable and not other.stackable(): tile.tooltip_text += "　" + other.wear_label()
			tile.queue_redraw()
			tile.accessibility_name = tile.tooltip_text
			tile.set_pressed_no_signal(at == _index)
	if item == _items[_index]: return
	item = _items[_index]
	exhibit.dragging = false
	var summary := item.document_summary()
	section.text = "%s　%s" % [_locations[item],item.category_label()]
	if not summary: section.text += " · "+item.rarity_label()
	var cover := Style.stack_face(item)
	var grade := cover.rarity
	title.add_theme_color_override("font_color",Style.QualityInk[grade])
	photo_frame.add_theme_stylebox_override("panel",Style.box(Style.QualityBase[grade],Style.QualityEdge[grade],6,6))
	title.text = item.stack_name()
	description.text = _item_note(summary)
	value.text = ("数量　%d" % item.quantity) if item.stackable() else "耐久　" + item.wear_label()
	if item is Remote: value.text = "冷却　%d 秒" % Remote.COOLDOWN
	value.show()
	height_badge.set_range(_height if _height else item.height)
	photo_icon.hide()
	marks.visible = not item.reusable and not item.stackable()
	marks.queue_redraw()
	exhibit.visible = item.inspect_model != null
	photo_frame.visible = item.inspect_model == null
	exhibit.show_model(item.inspect_model,item.display_upright,item.pixel_inspection)
	if exhibit.visible:
		exhibit.grab_focus()
	else:
		close_button.grab_focus()
		photo.size_flags_horizontal = Control.SIZE_FILL
		photo.size_flags_vertical = Control.SIZE_FILL
		photo.texture = cover.icon
		photo.custom_minimum_size = Vector2(110,110)

func show_facility(info: Array, show_contents: bool, launcher: Control, site: Node2D) -> void:
	if info.is_empty() or not _begin(launcher):
		return
	item = null
	title.add_theme_color_override("font_color",Style.Paper)
	photo_frame.add_theme_stylebox_override("panel",Style.box(Style.Inset,Color("#576582"),6,6))
	section.text = hud.room
	title.text = info[0]
	description.text = info[1]
	value.text = "门型　" + str(info[3]) if info.size()>3 and info[3]!="" else ""
	value.visible = not value.text.is_empty()
	height_badge.present(info)
	marks.hide()
	# Compact HUD marks follow the optional model fields.
	var fields := info.size() - int(info.back() is Dictionary)
	if fields==5:
		photo_frame.hide()
		exhibit.show()
		exhibit.show_model(load(info[4]), false, true)
		exhibit.grab_focus()
		return
	if fields>=6:
		photo_frame.hide()
		exhibit.show()
		exhibit.show_model(load(info[4]),true)
		exhibit.model.position.y=-float(info[5])*.5
		exhibit._render()
		exhibit.grab_focus()
		return
	exhibit.hide()
	var picture: Texture2D = hud.detail_texture(info[2])
	photo_frame.visible = picture != null
	photo.texture = picture
	photo_icon.hide()
	if picture:
		# Fit the contents overlay to the actual photograph, excluding letterbox margins.
		var fit: Vector2 = picture.get_size() * minf(480.0/picture.get_width(),308.0/picture.get_height())
		photo.custom_minimum_size = fit
		photo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		photo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hud.show_contents(photo_icon,info[2],show_contents,site)
	close_button.grab_focus()

func _begin(launcher: Control) -> bool:
	if get_tree().paused or hud.player.locked or hud.player.restraint_controls:
		return false
	origin = launcher
	get_tree().paused = true
	show()
	Style.reveal(panel)
	return true

func close() -> void:
	if not visible:
		return
	hide()
	item = null
	_items.clear()
	_locations = {}
	pager.hide()
	counter.hide()
	exhibit.dragging = false
	get_tree().paused = false
	if is_instance_valid(origin) and origin.is_visible_in_tree() and origin.focus_mode != Control.FOCUS_NONE:
		origin.grab_focus()
	origin = null

func _wear() -> void:
	if not item or item.reusable:
		return
	Style.wear_marks(marks, Rect2(0, 2, marks.size.x, 7), item)

func _input(event: InputEvent) -> void:
	if not visible: return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("inspect_body"):
		close()
		get_viewport().set_input_as_handled()
		return
	if not pager.visible or not event.is_pressed() or event.is_echo(): return
	var step := 0
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: step = -1
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: step = 1
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: step = -1
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER: step = 1
	elif event.is_action_pressed("ui_page_up"): step = -1
	elif event.is_action_pressed("ui_page_down"): step = 1
	if step:
		_browse(_index + step)
		get_viewport().set_input_as_handled()
