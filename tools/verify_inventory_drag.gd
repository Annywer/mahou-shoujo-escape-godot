extends "res://tools/verify_telekinesis.gd"

const Inventory := preload("res://player/inventory.gd")
const Drag := preload("res://factory/inventory_drag.gd")
const Left := Inventory.Slot.LEFT_HAND
const Right := Inventory.Slot.RIGHT_HAND

func run() -> void:
	var stage = load(preload("res://factory/save_slots.gd").DEBUG_MAP).instantiate()
	var actor = stage.get_node("Player")
	actor.build.points = Vector3i(4, 3, 5)
	root.add_child(stage)
	current_scene = stage
	var hud = stage.get_node("Overlay/Location")
	var bar = hud.get_node("InventoryBar")
	var bag: Inventory = actor.inventory
	var knife = stage.Loot.tool(4)
	knife.uses_spent = 7
	check(bag.receive(knife, Left, actor.held_height(Left), actor.held_height(Left)), "held item fixture")
	bag.select(Left)
	await refresh()
	check(bar.caption.text.contains(knife.wear_label()), "held tool shows remaining uses")
	var held: Vector2 = bar.buttons[Left].get_global_rect().get_center()
	var pocket: int = Inventory.Slot.size()
	var store: Vector2 = bar.buttons[pocket].get_global_rect().get_center()
	var mana: float = actor.mana
	var side: Vector2 = hud.console.side.get_global_rect().get_center()
	await mouse_drag(held, side)
	check(bag.item_at(Left) == knife, "releasing over the side panel never drops to ground")
	await swipe(held, hud.console.dock.get_global_rect().get_center())
	check(bag.item_at(Left) == knife, "swipe over action bar cancels")
	await swipe(held, stage.minimap.get_global_rect().get_center())
	check(bag.item_at(Left) == knife, "minimap is not a discard target")
	await swipe(held, store)
	check(bag.pockets[0] == knife and not bag.item_at(Left) and actor.mana == mana - actor.POCKET_COST, "touch stores item and pays once")
	actor.mana = 0
	await swipe(store, held)
	check(bag.pockets[0] == knife and not bag.item_at(Left), "insufficient mana preserves pocket contents")
	actor.mana = actor.POCKET_COST
	await mouse_drag(store, held)
	check(bag.item_at(Left) == knife and not bag.pockets[0] and actor.mana == 0, "mouse withdraws at exact mana cost")
	var drag := Drag.new(actor, Left, bar.panel_bounds, bar.buttons)
	hud.add_child(drag)
	var preview := drag.make_preview()
	check(not drag._can_drop_data(store, knife) and drag.drop_label.visible, "blocked deposit gives feedback")
	check(not drag._can_drop_data(held, knife) and not drag.drop_label.visible, "return to source clears feedback")
	var right: Vector2 = bar.buttons[Right].get_global_rect().get_center()
	check(drag._can_drop_data(right, knife) and drag.hover_valid and drag.drop_label.visible, "ordinary transfer highlights destination")
	check(not drag._can_drop_data(hud.console.map_header.get_global_rect().get_center(), knife), "status header is not a discard target")
	check(not drag._can_drop_data(stage.mission.get_global_rect().get_center(), knife), "mission is not a discard target")
	var ground := Vector2(360, 380)
	check(drag._can_drop_data(ground, knife) and drag.drop_label.visible, "field discard has preview")
	bag.remove_at(Left)
	var oil = stage.Loot.tool(3)
	bag.receive(oil, Left, actor.held_height(Left), actor.held_height(Left))
	drag._drop_data(ground, knife)
	check(bag.item_at(Left) == oil, "stale drag cannot discard a replacement")
	preview.free()
	drag.queue_free()
	await refresh()
	await swipe(held, ground)
	check(not bag.item_at(Left), "ordinary ground drop remains available")
	unload_current_scene()
	await create_timer(0.55).timeout
	print("Inventory drag checks ", checks, " errors ", errors)
	quit(int(errors > 0))
