extends PanelContainer

const Fixture=preload("res://search_fixture.gd")
const Style=preload("res://factory/interface_finish.gd")
signal take_requested(box:Fixture,item:Fixture.Actor.Item)
var source:Fixture
var drag_item:Callable
var buttons: Dictionary[Fixture.Actor.Item, Button] = {}
var rows:=VBoxContainer.new()
var hover_style := Style.box(Style.Plate,Style.Edge,0,0)
var pressed_style := Style.box(Style.Accent,Style.Highlight,0,0)

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",Style.box(Color("#161c30f7"),Style.Edge,10,8))
	rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation",4)
	custom_minimum_size.x=242
	add_child(rows)
	hide()

func display(box:Fixture, header:Rect2)->void:
	if source != box:
		if source:
			source.item_taken.disconnect(_remove_item)
			source.restocked.disconnect(_rebuild)
		source = box
		if source:
			source.item_taken.connect(_remove_item)
			source.restocked.connect(_rebuild)
			_rebuild()
		else:
			_clear_rows()
		visible = source != null
	if source:
		position=header.end+Vector2(-size.x,6)

func _clear_rows() -> void:
	buttons.clear()
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()

func _rebuild() -> void:
	_clear_rows()
	rows.add_child(Style.label("%s · 箱内物品" % source.title(),16,Style.Highlight))
	rows.add_child(HSeparator.new())
	for item in source.loot:
		_add_item(item)
	_resize_list()

func _remove_item(item: Fixture.Actor.Item) -> void:
	var button := buttons[item]
	buttons.erase(item)
	rows.remove_child(button)
	button.queue_free()
	_resize_list()

func _resize_list() -> void:
	if source.loot.is_empty():
		rows.add_child(Style.label("空",15,Style.Paper))
	reset_size()

func _add_item(item: Fixture.Actor.Item) -> void:
	var button:=Button.new()
	button.flat=true
	button.focus_mode=Control.FOCUS_NONE
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var caption:=item.inventory_label()
	button.accessibility_name="拿取"+caption
	button.add_theme_stylebox_override("hover",hover_style)
	button.add_theme_stylebox_override("pressed",pressed_style)
	button.pressed.connect(take_requested.emit.bind(source,item))
	if drag_item.is_valid():
		button.set_drag_forwarding(drag_item.bind(button,source,item),Callable(),Callable())
	rows.add_child(button)
	buttons[item] = button
	var row := item_row(caption,item.icon,item.tier)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.custom_minimum_size=row.get_combined_minimum_size()

static func item_row(caption: String, art: Texture2D, tier: int, compact := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",8)
	var icon:=TextureRect.new()
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.texture=art
	icon.custom_minimum_size=Vector2(28,28)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var name_label:=Style.label(caption,15,Style.Paper)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if compact: name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	var tint: Color = [Style.Quiet,Style.Mint,Color("#c3b1ff"),Color("#ffd294")][clampi(tier,0,3)]
	row.add_child(Style.label("%d级" % tier,14,tint))
	return row
