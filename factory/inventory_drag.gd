extends Control

const Actor := preload("res://player/player.gd")
const WallCrevice := preload("res://factory/wall_crevice.gd")
const INVALID := -1
const GROUND := -2
const TARGET_COLOR := Color("#9fe3cc")

var actor: Actor
var source: Variant
var magic := false
var hover_rect := Rect2()
var item: Actor.Item
var panel: Control
var slots: Array[Button]
var hover_target := INVALID
var drop_label := Label.new()

func _init(player: Actor, slot: Variant, bounds: Control, buttons: Array[Button], controlled: Actor.Item = null) -> void:
	actor = player
	source = slot
	magic = controlled != null
	item = controlled if magic else actor.inventory.drag_item(slot)
	panel = bounds
	slots = buttons

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().focus_exited.connect(_cancel)

func make_preview() -> Control:
	var preview := TextureRect.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.texture = item.icon
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.size = Vector2(42, 42)
	preview.add_child(drop_label)
	drop_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_label.text = "丢弃"
	drop_label.position = Vector2(4, 39)
	drop_label.add_theme_font_size_override("font_size", 15)
	drop_label.add_theme_color_override("font_color", Color("#ffcfaa"))
	drop_label.add_theme_color_override("font_outline_color", Color("#241f29"))
	drop_label.add_theme_constant_override("outline_size", 5)
	if magic:
		drop_label.position = Vector2(-18, -26)
		drop_label.text = item.inventory_label()
	else:
		drop_label.hide()
	return preview

func _destination(at_position: Vector2, data: Variant) -> int:
	if data != item or actor.inventory.drag_item(source) != item or actor.locked or get_tree().paused:
		return INVALID
	var point := get_global_transform() * at_position
	for slot in slots.size():
		var button := slots[slot]
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			if maxi(slot, source) >= Actor.Inventory.Slot.size():
				return slot if actor.can_move_pocket(source, slot) else INVALID
			return slot if actor.transfer_targets(source) & (1 << slot) else INVALID
	if panel.get_global_rect().has_point(point) or not Rect2(Vector2.ZERO, size).has_point(at_position):
		return INVALID
	return GROUND if source < Actor.Inventory.Slot.size() else INVALID

func _magic_destination(at: Vector2) -> Variant:
	var hud = get_parent()
	var sheet = hud.get_node("BodyInspector")
	var screen := get_global_transform() * at
	for slot in slots.size():
		var button := slots[slot]
		if button.is_visible_in_tree() and button.get_global_rect().has_point(screen):
			hover_rect = button.get_global_rect()
			return slot
	if hud.console.gear_surface.get_global_rect().has_point(screen):
		hover_rect = hud.console.gear_surface.get_global_rect()
		return sheet.selected
	if hud.console.anatomy.get_global_rect().has_point(screen):
		for point: StringName in sheet.points:
			var button: Button = sheet.points[point]
			if button.is_visible_in_tree() and button.get_global_rect().has_point(screen):
				hover_rect = button.get_global_rect()
				return point
	if source is int:
		var survey = hud.factory.perception
		var detail = hud.get_node("MagicHUD").panel
		if detail.visible and detail.get_global_rect().has_point(screen) and survey.selected >= 0:
			var key = survey.findings[survey.selected].key
			if key is WallCrevice:
				hover_rect = detail.get_global_rect()
				return key
		var world: Vector2 = hud.factory.get_canvas_transform().affine_inverse() * screen
		for site in hud.factory.crevices:
			if site.contains_pointer(world):
				hover_rect = hud.factory.get_canvas_transform() * site.survey_bounds()
				return site
	return null

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if magic:
		if data != item or get_tree().paused: return false
		var previous := hover_rect
		hover_rect = Rect2()
		var destination: Variant = _magic_destination(at_position)
		var offer: Dictionary = actor.escape.telekinesis.offer(source, item, destination) if destination != null else {}
		var valid: bool = not offer.is_empty() and offer.reason.is_empty()
		if not valid: hover_rect = Rect2()
		if previous != hover_rect: queue_redraw()
		drop_label.text = offer.label if valid else offer.get("reason", item.inventory_label())
		drop_label.add_theme_color_override("font_color", Color("#cdc5ff") if valid or offer.is_empty() else Color("#ffb9a4"))
		return valid
	var target := _destination(at_position, data)
	if hover_target != target:
		hover_target = target
		drop_label.visible = target == GROUND
		queue_redraw()
	return target != INVALID

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if magic:
		if data == item and not get_tree().paused:
			actor.escape.telekinesis.use(source, item, _magic_destination(at_position))
		return
	var target := _destination(at_position, data)
	if target == GROUND:
		actor.discard_slot(source)
	elif target >= 0 and maxi(source, target) >= Actor.Inventory.Slot.size():
		actor.move_pocket(source, target)
	elif target >= 0:
		actor.transfer_item(source, target)

func _draw() -> void:
	if magic and hover_rect.has_area():
		draw_rect(get_global_transform().affine_inverse() * hover_rect.grow(-2), Color("#c8bbff"), false, 2)
	if hover_target >= 0:
		var bounds := slots[hover_target].get_global_rect()
		draw_rect(get_global_transform().affine_inverse() * bounds.grow(-2), TARGET_COLOR, false, 2)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()

func _cancel() -> void:
	if visible and get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		hide()
		queue_free()
	elif what == NOTIFICATION_PAUSED:
		_cancel()
