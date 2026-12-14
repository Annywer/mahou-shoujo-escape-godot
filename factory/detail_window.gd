extends ColorRect

const Style := preload("res://factory/interface_finish.gd")
const Studio := preload("res://factory/exhibit_view.gd")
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
	for line in [section,description,value,marks,height_badge]:
		copy.add_child(line)
	description.custom_minimum_size.x = 280
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	marks.custom_minimum_size.y = 12
	marks.draw.connect(_wear)
	hide()

func mount_lens(heading: Container, action: Callable) -> Button:
	var lens := Button.new()
	heading.add_child(lens)
	lens.tooltip_text = "查看详情"
	lens.accessibility_name = lens.tooltip_text
	lens.custom_minimum_size = Vector2(36, 29)
	lens.draw.connect(func():
		var center := (lens.size * .5).round() - Vector2(2,2)
		lens.draw_arc(center, 6.5, 0, TAU, 24, Style.Paper, 2, true)
		lens.draw_line(center + Vector2(5,5), center + Vector2(11,11), Style.Paper, 3, true)
	)
	lens.add_theme_font_size_override("font_size",15)
	lens.add_theme_stylebox_override("normal",Style.box(Color("#20253de5"),Color("#8998b9"),6,2))
	lens.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lens.pressed.connect(action)
	return lens

func show_item(thing: Item, location: String, launcher: Control) -> void:
	if not thing or not _begin(launcher):
		return
	item = thing
	var category := "文件" if item.document_id else ("钥匙" if item.use_method==Item.Binding.Method.KEY else "工具")
	var summary := item.document_summary()
	section.text = location if summary else "%s　%s · %d级" % [location,category,item.tier]
	title.text = item.stack_name()
	description.text = summary if summary else item.inspection_note
	value.text = ("数量　%d" % item.quantity) if item.document_id else "耐久　" + item.wear_label()
	value.show()
	height_badge.set_range(item.height)
	marks.visible = not item.reusable and not item.document_id
	marks.queue_redraw()
	exhibit.visible = item.inspect_model != null
	photo_frame.visible = item.inspect_model == null
	exhibit.show_model(item.inspect_model,item.display_upright,item.pixel_inspection)
	if exhibit.visible:
		exhibit.grab_focus()
	else:
		photo.texture = item.icon
		photo.custom_minimum_size = Vector2(110,110)

func show_facility(info: Array, show_contents: bool, launcher: Control, site: Node2D) -> void:
	if info.is_empty() or not _begin(launcher):
		return
	item = null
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
	get_tree().paused = false
	if is_instance_valid(origin) and origin.is_visible_in_tree() and origin.focus_mode != Control.FOCUS_NONE:
		origin.grab_focus()
	origin = null

func _wear() -> void:
	if not item or item.reusable:
		return
	var count := maxi(1,item.maximum_uses)
	var width := (marks.size.x - (count-1)*4) / count
	for i in count:
		marks.draw_rect(Rect2(i*(width+4),2,width,7),Style.Mint if i < item.remaining_uses else Style.Edge)

func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("inspect_body")):
		close()
		get_viewport().set_input_as_handled()
