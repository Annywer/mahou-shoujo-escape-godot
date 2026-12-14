extends "res://tools/verify_touch.gd"

func press(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func place(stage, item):
	var drop = stage.GroundPickup.new()
	stage.get_node("GroundItems").add_child(drop)
	drop.global_position = stage.player.global_position
	drop.stock(item, stage.player.support_height_at)
	stage._register_ground(drop)
	return drop

func refresh() -> void:
	await process_frame
	await process_frame

func run() -> void:
	var slots = load("res://factory/save_slots.gd")
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var stage = current_scene
	var actor = stage.player
	var mouth = actor.Inventory.Slot.MOUTH
	var hud = stage.get_node("Overlay/Location")
	var list: ItemList = hud.pickup_list
	actor.apply_fitted_posture(actor.Posture.SUPINE, actor.global_position)
	actor.inventory.select(mouth)
	var card = place(stage, actor.inventory.remove_at(mouth))
	var scissors = place(stage, stage.Loot.tool(1))
	var oil = place(stage, stage.Loot.tool(3))
	await refresh()
	check(list.visible and list.item_count == 3, "all reachable drops listed")
	if list.item_count == 3:
		for i in 3:
			var drop = [card, scissors, oil][i]
			check(list.get_item_text(i) == drop.item.inventory_label() and list.get_item_icon(i) == drop.item.icon, "row matches item")
		var at := list.global_position + list.get_item_rect(1).get_center()
		finger(0, at, true)
		finger(0, at, false)
		await refresh()
		check(list.is_selected(1) and stage.interaction_target() == scissors, "tap picks second row")
		press(KEY_Z)
		press(KEY_Z, false)
		await refresh()
		check(list.is_selected(2) and stage.interaction_target() == oil, "cycle follows visible order")
		var event := InputEventMouseButton.new()
		event.position = root.get_final_transform() * at
		event.button_index = MOUSE_BUTTON_WHEEL_UP
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await refresh()
		check(list.is_selected(1) and stage.interaction_target() == scissors, "wheel over list")
		var selected = scissors.item
		press(KEY_E)
		press(KEY_E, false)
		await refresh()
		check(actor.inventory.remove_at(mouth) == selected and list.item_count == 2, "take selected item only")
		stage.select_pickup(oil)
		var moved = oil.item
		press(KEY_F)
		check(stage.hold_target == oil and not stage.cycle_pickup(), "nudge locks selection")
		stage._advance_hold(10.0)
		press(KEY_F, false)
		await refresh()
		var side = stage.get_node("GroundItems").get_child(-1)
		check(side.item == moved and side.global_position != card.global_position, "nudge moves selected item only")
		stage.select_pickup(side)
		side.global_position += Vector2(120, 0)
		await refresh()
		check(not list.visible and stage.interaction_target() == card and hud.door_prompt.text.contains(card.item.inventory_label()), "out of reach restores single prompt")
		var second = place(stage, stage.Loot.tool(1))
		var second_item = second.item
		await refresh()
		at = list.global_position + list.get_item_rect(1).get_center()
		finger(0, at, true)
		finger(0, at, false)
		tap(hud.door_prompt)
		await refresh()
		check(actor.inventory.remove_at(mouth) == second_item, "immediate tap takes newly selected drop")
		var last
		var count := ceili(hud.console.dock.position.y / 36.0) + 2
		for i in count:
			last = place(stage, stage.Loot.tool(1))
		await refresh()
		check(list.visible and list.item_count == count + 1 and hud.door_prompt.get_rect().end.y <= hud.console.dock.position.y, "long list fits playfield")
		stage.cycle_pickup(-1)
		await refresh()
		check(list.is_selected(count) and stage.interaction_target() == last and list.get_v_scroll_bar().value > 0, "wrap scrolls to final identical item")
		last.queue_free()
		await refresh()
		check(list.item_count == count and stage.interaction_target() == card, "deleted selection falls back")
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("PICKUPS ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
