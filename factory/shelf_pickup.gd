extends "res://factory/item_pickup.gd"

func stock(template: Item, height: Item.Height) -> void:
	item = template.duplicate()
	item.height = height
	refresh()

func refresh() -> void:
	visible = get_parent().opened and item != null
	queue_redraw()

func contains_pointer(point: Vector2) -> bool:
	var locker := get_parent()
	return locker.pick_bounds.has_point(locker.to_local(point))

func hand_contact() -> Vector2:
	var locker = get_parent()
	var front_y: float = locker.FOOTPRINT.y * 0.5
	return locker.to_global(Vector2(position.x, front_y))

func _within_reach(actor: Actor) -> bool:
	var locker := get_parent()
	if not locker.opened:
		return false
	var pos: Vector2 = locker.to_local(actor.global_position)
	var half: Vector2 = locker.FOOTPRINT * 0.5
	return absf(pos.x) <= half.x - 2.0 and pos.y >= half.y and pos.y - half.y <= locker.HAND_REACH

func _draw() -> void:
	if item:
		item.icon.draw_rect(get_canvas_item(), Rect2(-9, -9, 18, 18), false)
