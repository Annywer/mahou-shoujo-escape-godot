extends VBoxContainer

const Actor := preload("res://player/player.gd")
const Remote := preload("res://items/remote.gd")
const Inventory := preload("res://player/inventory.gd")
const HandleIcon := preload("res://factory/art/brass_handle.webp")
const Style := preload("res://factory/interface_finish.gd")
const SlotPlate := preload("res://factory/slot_plate.gd")
const ItemDrag := preload("res://factory/inventory_drag.gd")
const Dark := Color("#1e2236ed")
const Edge := Color("#55607c")
const Highlight := Color("#b2b9fa")
@onready var player: Actor = $"../../../Player"
@onready var inventory: Inventory = player.inventory
@onready var device = $"../../../InputDevice"
var shortcut := Button.new()
signal examine_requested(item: Actor.Item, locations: Dictionary[Actor.Item, String], launcher: Button)
var caption := Button.new()
var item_row := HBoxContainer.new()
var discard := Button.new()
var equip := Button.new()
var thigh_label := Label.new()
var throw_button := Button.new()
var remote_button := Button.new()
var _shown_remote: Remote
var _remote_seconds := -1
var _remote_touch := false
var transfer := MenuButton.new()
var cancel_transfer := Button.new()
var transfer_bar := ProgressBar.new()
var _can_offer := false
var _offered_slots := 0
var _source_slot := -1
var _source_item: Inventory.Item
var slot_labels: Array[Label] = []
var locks: Array[Label] = []
var icons: Array[TextureRect] = []
var empty_plates: Array[StyleBox] = []
var quality_plates := [null,Style.quality_tile(1),Style.quality_tile(2),Style.quality_tile(3)]
var buttons: Array[Button] = []
var panel_bounds: Control
var manipulate := Button.new()
@onready var hud = get_parent()
@onready var survey = $"../../../Perception"

func _ready() -> void:
	caption.alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.tooltip_text = "查看持有道具"
	caption.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	caption.pressed.connect(func(): _inspect(inventory.selected, caption))
	caption.set_drag_forwarding(_begin_drag.bind(caption, -1), Callable(), Callable())
	caption.add_theme_stylebox_override("normal", _box(Dark, Edge))
	caption.draw.connect(_draw_wear.bind(caption, -1))
	caption.add_theme_font_size_override("font_size", 16)
	caption.size_flags_horizontal = Control.SIZE_SHRINK_END
	item_row.custom_minimum_size.y = 27
	item_row.alignment = BoxContainer.ALIGNMENT_END
	item_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	manipulate.name = "Telekinesis"
	manipulate.toggle_mode = true
	manipulate.focus_mode = Control.FOCUS_NONE
	manipulate.text = "控物"
	manipulate.accessibility_name = "魔力控物"
	manipulate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	manipulate.add_theme_font_size_override("font_size", 14)
	manipulate.add_theme_constant_override("icon_max_width", 22)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state.contains("pressed")
		manipulate.add_theme_stylebox_override(state, _box(Color("#524c85") if active else Dark, Highlight if active or state == "hover" else Edge))
	item_row.add_child(manipulate)
	# Keep the toggle at the left edge when the selected slot becomes empty.
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_row.add_child(spacer)
	caption.visibility_changed.connect(func(): spacer.visible = not caption.visible)
	spacer.visible = not caption.visible
	player.body.equipment_changed.connect(_sync_control)
	_sync_control()
	hud.pickup_list.set_drag_forwarding(_drag_row, Callable(), Callable())
	$"../MagicHUD".panel.set_drag_forwarding(_drag_detail, Callable(), Callable())
	item_row.add_child(caption)
	equip.text = "佩戴"
	equip.focus_mode = Control.FOCUS_NONE
	equip.add_theme_font_size_override("font_size", 15)
	equip.add_theme_stylebox_override("normal", _box(Color("#1e454c"), Color("#80d6cc")))
	equip.pressed.connect(player.equip_garter)
	item_row.add_child(equip)
	throw_button.text = "投掷"
	throw_button.focus_mode = Control.FOCUS_NONE
	throw_button.toggle_mode = true
	throw_button.custom_minimum_size.x = 54
	throw_button.add_theme_font_size_override("font_size", 16)
	throw_button.add_theme_stylebox_override("normal", _box(Color("#1e454c"), Color("#80d6cc")))
	throw_button.add_theme_stylebox_override("pressed", _box(Color("#644744"), Color("#ffba93")))
	throw_button.add_theme_stylebox_override("hover_pressed", throw_button.get_theme_stylebox("pressed"))
	throw_button.toggled.connect(func(active): throw_button.text = "取消" if active else "投掷")
	item_row.add_child(throw_button)
	remote_button.name = "UseRemote"
	remote_button.visible = false
	remote_button.focus_mode = Control.FOCUS_NONE
	remote_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	remote_button.add_theme_font_size_override("font_size", 14)
	remote_button.add_theme_constant_override("icon_max_width", 21)
	remote_button.add_theme_stylebox_override("normal", _box(Color("#1e454c"), Color("#80d6cc")))
	remote_button.add_theme_stylebox_override("hover", _box(Color("#295861"), Highlight))
	remote_button.visibility_changed.connect(_sync_transfer.bind(true))
	item_row.add_child(remote_button)
	transfer.focus_mode = Control.FOCUS_NONE
	transfer.add_theme_font_size_override("font_size", 15)
	transfer.add_theme_stylebox_override("normal", _box(Dark, Edge))
	transfer.about_to_popup.connect(_offer_transfer)
	transfer.get_popup().id_pressed.connect(_choose_destination)
	transfer.get_popup().window_input.connect(_transfer_menu_input)
	item_row.add_child(transfer)
	cancel_transfer.focus_mode = Control.FOCUS_NONE
	cancel_transfer.add_theme_font_size_override("font_size", 15)
	cancel_transfer.add_theme_stylebox_override("normal", _box(Dark, Edge))
	cancel_transfer.pressed.connect(player.cancel_transfer)
	item_row.add_child(cancel_transfer)
	discard.focus_mode = Control.FOCUS_NONE
	discard.add_theme_font_size_override("font_size", 15)
	discard.add_theme_stylebox_override("normal", _box(Dark, Edge))
	discard.pressed.connect(player.discard_selected)
	item_row.add_child(discard)
	add_child(item_row)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	shortcut.focus_mode = Control.FOCUS_NONE
	shortcut.tooltip_text = "切换道具栏"
	shortcut.add_theme_font_size_override("font_size", 15)
	shortcut.add_theme_stylebox_override("normal", _box(Dark, Edge))
	shortcut.pressed.connect(_cycle)
	row.add_child(shortcut)
	var selection := ButtonGroup.new()
	for slot in Inventory.Slot.values():
		var button := Button.new()
		button.button_group = selection
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(75, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("normal",SlotPlate.new())
		button.add_theme_stylebox_override("hover",SlotPlate.new(false,true))
		button.add_theme_stylebox_override("pressed",SlotPlate.new(true))
		button.add_theme_stylebox_override("hover_pressed",SlotPlate.new(true,true))
		button.add_theme_stylebox_override("disabled",SlotPlate.new(false,false,true))
		button.pressed.connect(_select_slot.bind(slot))
		button.set_drag_forwarding(_begin_drag.bind(button, slot), Callable(), Callable())
		var group := HBoxContainer.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.alignment = BoxContainer.ALIGNMENT_CENTER
		button.add_child(group)
		group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var label := Label.new()
		label.text = Inventory.LABELS[slot]
		slot_labels.append(label)
		label.add_theme_font_size_override("font_size", 16)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(label)
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = Vector2(31,31)
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		group.add_child(cell)
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icons.append(icon)
		cell.draw.connect(_draw_socket.bind(cell,slot))
		var lock_mark := Label.new()
		lock_mark.text = "×"
		lock_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(lock_mark)
		lock_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		locks.append(lock_mark)
		row.add_child(button)
		buttons.append(button)
	transfer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transfer_bar.show_percentage = false
	transfer_bar.max_value = 1.0
	transfer_bar.step = 0.0
	var track := StyleBoxFlat.new()
	track.bg_color = Edge
	var fill := StyleBoxFlat.new()
	fill.bg_color = Highlight
	transfer_bar.add_theme_stylebox_override("background", track)
	transfer_bar.add_theme_stylebox_override("fill", fill)
	buttons[0].add_child(transfer_bar)
	transfer_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	transfer_bar.offset_left = 3
	transfer_bar.offset_right = -3
	transfer_bar.offset_top = -6
	transfer_bar.offset_bottom = -2
	thigh_label.text = "大腿根"
	thigh_label.add_theme_font_size_override("font_size", 13)
	thigh_label.add_theme_color_override("font_color",Color("#93daca"))
	row.add_child(thigh_label)
	# Keep drag indices stable even when the magic pockets are unavailable.
	for slot in range(Inventory.Slot.size(), Inventory.THIGH_START + inventory.thighs.size()):
		var thigh := Inventory.is_thigh(slot)
		var pocket := Button.new()
		pocket.custom_minimum_size = Vector2(36,38) if thigh else Vector2(42,32)
		pocket.add_theme_stylebox_override("normal", _box(Color("#1c303a"),Color("#528e89")) if thigh else Style.box(Color("#272540"), Color("#706c9a"), 4, 2))
		pocket.add_theme_stylebox_override("hover", Style.box(Color("#39365a"), Highlight, 4, 2))
		empty_plates.append(pocket.get_theme_stylebox("normal"))
		pocket.draw.connect(_draw_wear.bind(pocket, slot))
		pocket.add_theme_constant_override("icon_max_width", 23)
		if thigh:
			pocket.pressed.connect(_thigh_pressed.bind(slot))
			row.add_child(pocket)
		else:
			pocket.visible = player.magic_proficiency >= 5
			pocket.pressed.connect(_pocket_pressed.bind(slot))
			item_row.add_child(pocket)
		pocket.set_drag_forwarding(_begin_drag.bind(pocket, slot), Callable(), Callable())
		buttons.append(pocket)
	inventory.changed.connect(_refresh)
	player.body.equipment_changed.connect(_refresh)
	player.posture_changed.connect(_sync_transfer.bind(true).unbind(1))
	device.changed.connect(_show_shortcut)
	_show_shortcut()
	_refresh()

func _sync_control() -> void:
	var blind := player.body.blindfold_level > 0
	manipulate.disabled = blind
	if blind: manipulate.button_pressed = false
	manipulate.icon = preload("res://factory/command_face.gd").symbol_texture(&"eyes_blocked" if blind else &"telekinesis")
	manipulate.tooltip_text = "眼部受限，无法控物" if blind else "魔力控物\n将物品拖到道具栏，或把工具拖到对应部位或装备上。"

func _magic_drag(source: Variant, item: Actor.Item, origin: Control) -> Variant:
	if not manipulate.button_pressed or not item or player.locked or player.restraint_controls or get_tree().paused:
		return null
	var drag := ItemDrag.new(player, source, panel_bounds, buttons, item)
	drag.touch = device.using_touch
	hud.add_child(drag)
	if origin:
		origin.set_drag_preview(drag.make_preview())
	else:
		hud.force_drag(item, drag.make_preview())
	return item

func _drag_row(at: Vector2) -> Variant:
	var index: int = hud.pickup_list.get_item_at_position(at, true)
	if index < 0 or index >= hud.listed_pickups.size(): return null
	var pickup = hud.listed_pickups[index]
	return _magic_drag(pickup, pickup.item, hud.pickup_list) if is_instance_valid(pickup) else null

func _drag_detail(_at: Vector2) -> Variant:
	if survey.selected < 0: return null
	var entry: Dictionary = survey.findings[survey.selected]
	if not entry.key is Actor.Item: return null
	return _magic_drag(entry.box if entry.box else survey.pickup_for(entry), entry.key, $"../MagicHUD".panel)

func drag_container_item(_at: Vector2, button: Button, box: Node2D, item: Actor.Item) -> Variant:
	return _magic_drag(box, item, button)

func drag_world_item(screen: Vector2) -> bool:
	if not manipulate.button_pressed or get_viewport().gui_is_dragging(): return false
	var stage = survey.factory
	var world: Vector2 = stage.get_canvas_transform().affine_inverse() * screen
	var index: int = survey.tag_at(screen)
	var pickup = survey.pickup_for(survey.findings[index]) if index >= 0 else null
	if index < 0:
		# A selected pile member takes precedence over other sprites at the same pixel.
		var selected = stage._chosen_pickup
		if is_instance_valid(selected) and selected.item and selected.contains_pointer(world):
			pickup = selected
		else:
			index = survey.scene_at(world)
			if index >= 0: pickup = survey.pickup_for(survey.findings[index])
	if not pickup and index < 0:
		# Unscanned ground objects still have a visible sprite.
		for candidate in stage.pickups:
			if candidate.item and candidate.is_visible_in_tree() and candidate.contains_pointer(world):
				pickup = candidate
				break
	if not pickup or not survey.sight.can_see(pickup.interaction_point(), false, true): return false
	return _magic_drag(pickup, pickup.item, null) != null

func _pocket_pressed(slot: int) -> void:
	if inventory.drag_item(slot):
		_inspect(slot, buttons[slot])
	elif device.using_touch and inventory.item_at(inventory.selected):
		if not player.move_pocket(inventory.selected, slot) and player.mana < Actor.POCKET_COST:
			player.action_reported.emit("魔力不足", &"blocked")

func _thigh_pressed(slot: int) -> void:
	if inventory.drag_item(slot):
		player.take_from_thigh(slot)
	else:
		player.move_thigh(inventory.selected,slot)

func _inspect(slot: int, launcher: Button) -> void:
	var item := inventory.drag_item(slot)
	if not item: return
	var locations: Dictionary[Actor.Item, String] = {}
	for i in buttons.size():
		var other := inventory.drag_item(i)
		if other and buttons[i].visible:
			locations[other] = inventory.slot_label(i) if i < Inventory.Slot.size() else ("大腿根" if Inventory.is_thigh(i) else "空间背包")
	examine_requested.emit(item, locations, launcher)

func _begin_drag(_at_position: Vector2, origin: Control, slot: int) -> Variant:
	var source := inventory.selected if slot < 0 else slot
	if player.locked or not inventory.drag_item(source):
		return null
	if manipulate.button_pressed and not Inventory.is_thigh(source):
		return _magic_drag(source, inventory.drag_item(source), origin)
	var drag := ItemDrag.new(player, source, panel_bounds, buttons)
	drag.touch = device.using_touch
	hud.add_child(drag)
	origin.set_drag_preview(drag.make_preview())
	return drag.item

func _draw_wear(control: Button, slot: int) -> void:
	var item := inventory.drag_item(inventory.selected if slot < 0 else slot)
	if not item:
		if slot < 0: return
		var center := (control.size * 0.5).round()
		if Inventory.is_thigh(slot):
			control.draw_texture_rect(preload("res://items/garter.svg"), Rect2(center-Vector2(13,13),Vector2(26,26)),false,Color(1,1,1,0.55))
			return
		var ink := Color("#b5b1ea")
		control.draw_arc(center + Vector2.UP * 5, 4, PI, TAU, 12, ink, 1.5, true)
		control.draw_rect(Rect2(center - Vector2(10, 5), Vector2(20, 14)), ink, false, 1.5)
		Style.spark(control, center + Vector2.DOWN * 2, 4, ink)
	elif item.maximum_uses > 1 and not item.stackable() and not item.reusable:
		var area := Rect2(5, control.size.y - 5, control.size.x - 10, 3)
		var gap := 1.0 if slot >= 0 else 2.0
		if area.size.x >= item.maximum_uses * (gap + 1.0):
			Style.wear_marks(control, area, item, gap)

func _draw_socket(cell: Control, slot: int) -> void:
	var point := (cell.size*0.5).round()
	var edge := Color("#aab6d2")
	if not inventory.slot_enabled(slot):
		return
	var item := inventory.item_at(slot)
	if item and inventory.handle_slot == slot:
		cell.draw_texture_rect(HandleIcon, Rect2(point.x-11,0,22,8), false)
	if not item and inventory.handle_slot != slot:
		cell.draw_arc(point,9,2.4,3.9,10,edge,1,true)
		cell.draw_arc(point,9,-0.74,0.74,10,edge,1,true)
		cell.draw_circle(point,1.5,Color("#a1acca"),true,-1,true)
	elif item and not item.stackable() and not item.reusable:
		var origin := Vector2(5,cell.size.y-1)
		var end := Vector2(cell.size.x-5,origin.y)
		cell.draw_line(origin,end,Color("#3e4964"),2)
		cell.draw_line(origin,origin.lerp(end,float(item.remaining_uses)/item.maximum_uses),Color("#94c5b6"),2)

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	if border == Highlight:
		style.border_width_bottom = 2
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style

func _refresh() -> void:
	thigh_label.visible = player.body.thigh_storage_site() != &""
	var held_item := inventory.item_at(inventory.selected)
	equip.visible = held_item != null and held_item.is_garter
	for i in range(Inventory.Slot.size(), buttons.size()):
		var item := inventory.drag_item(i)
		var face := Style.stack_face(item)
		buttons[i].icon = face.icon if face else null
		var plate: StyleBox = quality_plates[face.rarity] if face else empty_plates[i-Inventory.Slot.size()]
		if buttons[i].get_theme_stylebox("normal") != plate:
			buttons[i].add_theme_stylebox_override("normal",plate)
		buttons[i].text = "×%d" % item.quantity if item and item.stackable() else ""
		buttons[i].icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if not buttons[i].text.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
		buttons[i].mouse_default_cursor_shape = Control.CURSOR_DRAG if item else Control.CURSOR_ARROW
		buttons[i].queue_redraw()
		var summary := item.document_summary() if item else ""
		buttons[i].tooltip_text = "空间背包 · %s · 存取 %d 魔力" % [item.inventory_label() if item else "空位", Actor.POCKET_COST]
		if Inventory.is_thigh(i):
			buttons[i].visible = thigh_label.visible
			buttons[i].modulate = Color.WHITE if player.body.arm_grade <= 1 else Color("#888ca0")
			buttons[i].tooltip_text = "大腿根 · " + (item.inventory_label() + " · 取出" if item else "从手中放入")
			if player.body.arm_grade > 1: buttons[i].tooltip_text = "双手受限"
		buttons[i].accessibility_name = buttons[i].tooltip_text
		if summary:
			buttons[i].tooltip_text += "\n" + summary
	for slot in Inventory.Slot.values():
		var enabled := inventory.slot_enabled(slot)
		buttons[slot].visible = slot != Inventory.Slot.RIGHT_HAND or inventory.hand_capacity == 2
		slot_labels[slot].text = inventory.slot_label(slot)
		locks[slot].visible = not enabled
		buttons[slot].disabled = not enabled
		buttons[slot].modulate = Color.WHITE if enabled else Color("#adb6cb")
		buttons[slot].set_pressed_no_signal(enabled and slot == inventory.selected)
		var item := inventory.item_at(slot)
		var held: bool = inventory.handle_slot == slot
		var face := Style.stack_face(item)
		var grade := int(face.rarity) if face else 0
		for state in [&"normal",&"hover",&"pressed",&"hover_pressed",&"disabled"]:
			var plate: SlotPlate = buttons[slot].get_theme_stylebox(state)
			plate.grade = grade
		buttons[slot].queue_redraw()
		icons[slot].texture = face.icon if face else (HandleIcon if held else null)
		icons[slot].offset_top = 8 if held and item else 0
		icons[slot].get_parent().queue_redraw()
		var line := item.description() if item else ""
		if held:
			line = "握住把手\n" + line if item else "把手"
		buttons[slot].tooltip_text = line
		if slot == inventory.selected:
			caption.add_theme_color_override("font_color",Style.QualityInk[grade])
			caption.text = item.inventory_label() if item else line
			if item and item.maximum_uses > 1 and not item.stackable() and not item.reusable:
				caption.text += "　" + item.wear_label()
			caption.queue_redraw()
			caption.disabled = item == null
			caption.visible = not line.is_empty()
			discard.visible = item != null
	var popup := transfer.get_popup()
	if popup.visible:
		for index in popup.item_count:
			if not _offer_matches(index):
				popup.hide()
				break
	_sync_transfer(true)

var _control_clock := 0

func _physics_process(_delta: float) -> void:
	var tenths := ceili(player.control_left() * 10.0)
	if _control_clock != tenths:
		_control_clock = tenths
		manipulate.text = "%.1fs" % (tenths / 10.0) if tenths else "控物"
	_sync_transfer()

func show_remote(remote: Remote, now: float) -> void:
	var seconds := remote.cooldown_left(now) if remote else 0
	if remote == _shown_remote and seconds == _remote_seconds and device.using_touch == _remote_touch: return
	_shown_remote = remote
	_remote_seconds = seconds
	_remote_touch = device.using_touch
	remote_button.visible = remote != null
	if not remote: return
	remote_button.disabled = seconds > 0
	remote_button.icon = remote.icon
	remote_button.add_theme_color_override("font_color",Style.QualityInk[remote.rarity])
	remote_button.tooltip_text = remote.display_name + " · " + remote.rarity_label()
	var action := "使用" if _remote_touch else "U 使用"
	remote_button.text = remote.rarity_label() + " " + ("%d秒" % seconds if seconds else action)

func _sync_transfer(refresh_targets := false) -> void:
	var destination := player.transfer_destination
	var active := destination >= 0
	if transfer_bar.visible != active:
		cancel_transfer.visible = active
		transfer_bar.visible = active
	if active:
		if transfer_bar.get_parent() != buttons[destination]:
			transfer_bar.reparent(buttons[destination], false)
		transfer_bar.value = player.transfer_progress
	# Inventory, equipment and pose changes refresh the choices. Only temporary locks and progress need polling.
	if equip.visible:
		equip.disabled = not player.can_equip_garter()
		equip.tooltip_text = "大腿根已占用" if player.body.is_worn(&"thigh_root") else ("需要用手佩戴" if equip.disabled else "佩戴腿环")
	var eligible := player.can_start_transfer(inventory.selected)
	if not refresh_targets and eligible == _can_offer:
		return
	_can_offer = eligible
	var slots := player.transfer_targets(inventory.selected) if eligible else 0
	transfer.visible = slots != 0
	# Keep the sockets centered until there is an action or a pocket to show.
	item_row.visible = remote_button.visible or caption.visible or transfer.visible or cancel_transfer.visible or player.magic_proficiency >= 5
	for slot in Inventory.Slot.values():
		buttons[slot].custom_minimum_size.y = 38 if item_row.visible else 54
	var popup := transfer.get_popup()
	if popup.visible and slots != _offered_slots:
		popup.hide()

func _offer_transfer() -> void:
	_source_slot = inventory.selected
	_source_item = inventory.item_at(_source_slot)
	_offered_slots = player.transfer_targets(_source_slot)
	var popup := transfer.get_popup()
	popup.clear()
	for slot: int in Inventory.Slot.values():
		if (_offered_slots & (1 << slot)) == 0:
			continue
		var item := inventory.item_at(slot)
		var label := item.inventory_label() if item else "空位"
		popup.add_item("%s　　%s" % [inventory.slot_label(slot), label], slot)
		var index := popup.item_count - 1
		popup.set_item_metadata(index, [item, item.quantity if item else 0])
		if item:
			popup.set_item_icon(index, Style.stack_face(item).icon)
			popup.set_item_icon_max_width(index, 36)
			popup.set_item_tooltip(index, label)
	if popup.item_count > 0:
		popup.set_focused_item(0)

func _transfer_menu_input(event: InputEvent) -> void:
	var popup := transfer.get_popup()
	if event.is_action_pressed("transfer_item") and popup.get_focused_item() >= 0:
		var slot := popup.get_item_id(popup.get_focused_item())
		popup.set_input_as_handled()
		popup.hide()
		_choose_destination(slot)
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		popup.set_input_as_handled()
		popup.hide()

func _offer_matches(index: int) -> bool:
	var popup := transfer.get_popup()
	if index < 0 or _source_slot != inventory.selected or _source_item != inventory.item_at(_source_slot):
		return false
	var item := inventory.item_at(popup.get_item_id(index))
	return popup.get_item_metadata(index) == [item, item.quantity if item else 0]

func _choose_destination(slot: int) -> void:
	if _offer_matches(transfer.get_popup().get_item_index(slot)):
		player.transfer_item(_source_slot, slot)

func _show_shortcut() -> void:
	if device.using_touch:
		shortcut.text = "切换"
		cancel_transfer.text = "取消"
		transfer.text = "换位"
		discard.text = "丢弃"
		return
	shortcut.text = "LB" if device.using_gamepad else "Tab"
	cancel_transfer.text = "A  取消" if device.using_gamepad else "T  取消"
	transfer.text = "A  换位" if device.using_gamepad else "T  换位"
	discard.text = "R3  丢弃" if device.using_gamepad else "G  丢弃"

func _cycle() -> void:
	if not player.locked:
		inventory.select_next()

func _select_slot(slot: int) -> void:
	if player.locked:
		_refresh()
	else:
		inventory.select(slot)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("transfer_item"):
		if player.transfer_destination >= 0:
			player.cancel_transfer()
		else:
			_sync_transfer()
			if not transfer.visible:
				return
			transfer.show_popup()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("discard_item") and discard.visible:
		player.discard_selected()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cycle_item_slot"):
		_cycle()
		get_viewport().set_input_as_handled()
