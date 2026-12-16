extends SceneTree

var checks := 0
var failures := 0
var stage
var encounter
var slots

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func bind_stage() -> void:
	stage = current_scene
	encounter = stage.get_node("PatrolEncounter")
	stage.player.invisible_left = 60.0

func grab(match_item: Callable):
	for box in stage.containers:
		for item in box.loot:
			if match_item.call(item):
				box.loot.erase(item)
				return item
	return null

func place(item, at: Vector2):
	var ground = stage.GroundPickup.new()
	stage.get_node("GroundItems").add_child(ground)
	ground.global_position = at
	ground._support_height = stage.player.support_height_at
	ground.item = item
	ground._settle()
	stage._register_ground(ground)
	return ground

func check_ownership() -> void:
	var all_items := []
	for box in stage.containers: all_items.append_array(box.loot)
	for site in stage.crevices: all_items.append(site.item)
	for ground in stage.get_node("GroundItems").get_children(): all_items.append(ground.item)
	for unit in encounter.units: all_items.append_array(unit.cargo)
	all_items.append_array(stage.player.inventory._contents)
	all_items.append_array(stage.player.inventory.pockets)
	var objects := {}
	var codes := {}
	for item in all_items:
		if item == null: continue
		if item.is_room_key(): codes[item.key_for] = codes.get(item.key_for,0)+1
		for part in [item]+item.stack_members:
			objects[part] = objects.get(part,0)+1
	for door in stage.new_doors:
		var code = door.access_code if "access_code" in door else door.lock_kind
		check(codes.get(code) == 1,"credential count for " + str(code))
	for box in stage.containers:
		for item in stage._initial_stock[box]:
			check(objects.get(item) == 1,"original ownership " + item.display_name)

func check_keys() -> void:
	var master = stage.Loot.master_key()
	check(master.opens_lock(&"restraint") and master.opens_lock(&"room_旧工具间") and master.opens_lock(&"safe_试制间_1"),"master lock targets")
	check(not master.opens_lock(stage.exit_gate.access_code) and not master.reusable,"card gate rejects master")
	master.use_once()
	check(not master.usable() and not master.opens_lock(&"restraint"),"single use")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2706
	var count := 0
	for i in 2000:
		var key = stage.Loot.enemy_key(rng)
		if key.key_for == &"": count += 1
		elif key.key_for != &"restraint": check(false,"bonus created room credential")
	check(count >= 340 and count <= 460,"master key frequency: %d" % count)

func check_confiscation() -> void:
	var old = stage.get_node("Equipment/WallCrevice")
	var site = stage.crevices.filter(func(c): return c != old)[0]
	var ordinary = func(it): return not it.is_room_key() and it.installable
	var paper = func(it): return it.document_id != &""
	old.item = grab(ordinary)
	var other = grab(ordinary)
	site.item = other
	var pocket = grab(paper)
	if not pocket: pocket = stage.Loot.document(0)
	var second = grab(paper)
	stage.player.inventory._merge_stack(pocket,second if second else stage.Loot.document(1))
	stage.player.inventory.pockets[0] = pocket
	var saved = grab(ordinary)
	var guard = encounter.units[0]
	guard.cargo.append(saved)
	var held = grab(func(it):return String(it.key_for).begins_with("room_"))
	var slot = stage.player.Inventory.Slot.RIGHT_HAND
	stage.player.inventory._contents[slot] = held
	var dropped = place(grab(ordinary),stage.player.global_position)
	for door in stage.new_doors:
		if door.starts_locked: door.has_lock = false
	check(stage.cell_gate.open_for_enemy(stage.player),"open cell before custody")
	check(stage.exit_gate.open_for_enemy(stage.player),"open reader door before custody")
	for box in stage.containers:
		if box.kind == "safe": box.door.has_lock = false
	encounter._carrier = encounter.units[1]
	for cycle in 2:
		stage.reset_after_custody()
		if cycle == 0:
			check(stage.cell_gate.opened and stage.cell_gate in stage._pending_closures,"escort needs open cell")
			encounter._carrier = null
			stage._close_after_custody()
		check(not stage.cell_gate.opened and stage.cell_gate.has_lock and not stage.exit_gate.enemy_access and not stage.exit_gate.opened,"secure cell and reader")
		check(not old.item and site.item == other,"crevice persistence")
		check(guard.cargo.has(saved) and stage.player.inventory.pockets[0] == pocket and pocket.quantity == 2,"protected items")
		check(not dropped.item and stage.player.inventory._contents[slot] == null,"confiscation")
		check(stage.get_node("GroundItems").get_children().any(func(g):return g.item == held),"held key left for pickup")
		check(stage.containers.any(func(b):return b.loot != stage._initial_stock[b]),"restock changed")
		for door in stage.openables:
			if door.starts_locked: check(door.has_lock or door in stage._pending_closures,"relock")
		check_ownership()

func check_patrol() -> void:
	var guard = encounter.units[0]
	var other = encounter.units[1]
	var corner: Vector2 = stage.get_node("Floor").active_plan.junction
	var point: Vector2 = stage.MapFloor.world(corner.x-94,corner.y)
	guard.global_position = point
	guard.rotation = 0
	guard.mode = guard.Mode.PATROL
	other.global_position = point + Vector2(60,0)
	other.mode = other.Mode.PATROL
	encounter._dispatch = other
	var loot = grab(func(it): return not it.is_room_key())
	var ground = place(loot,point - Vector2(40,0))
	for unit in encounter.units.slice(2): unit.mode = unit.Mode.RETURN
	stage._scan_drops(0.25)
	check(not guard.pickup_target,"unseen ordinary item ignored")
	ground.global_position = point + Vector2(40,0)
	stage._scan_drops(0.25)
	check(guard.pickup_target == ground,"visible ordinary pickup")
	var card = grab(func(it):return it.key_for == stage.exit_gate.access_code)
	var drop = place(card,point + Vector2(50,0))
	guard.rotation = PI
	stage._scan_drops(0.25)
	check(guard.pickup_target == drop and not other.pickup_target and drop.item == card,"nearest available guard walks to card")
	encounter._dispatch = null
	guard._update_behavior(1.0/60)
	check(guard.global_position != point and drop.item == card,"no remote transfer")
	var hand = stage.player.Inventory.Slot.LEFT_HAND
	var height = stage.player.held_height(hand)
	check(stage.player.inventory.receive(drop.item,hand,height,height),"player takes card")
	drop.finish_remote_pickup()
	guard._update_behavior(1.0/60)
	check(not guard.cargo.has(card) and not guard.pickup_target,"player wins race")
	guard.mode = guard.Mode.PATROL
	guard.rotation = 0
	stage._scan_drops(0.25)
	for i in 160:
		if not ground.item: break
		guard._update_behavior(1.0/60)
	check(guard.cargo.has(loot) and not ground.item,"guard reached loot")
	guard.cargo.append(stage.Loot.master_key())
	check_confiscation()
	var ground_key = stage.get_node("GroundItems").get_children().filter(func(g): return g.item == card)[0]
	guard.global_position = point
	ground_key.global_position = point + Vector2(40,0)
	other.global_position = point + Vector2(120,0)
	encounter.assign_pickup(ground_key)
	check(guard.pickup_target == ground_key,"confiscated card reserved")
	var snapshot = stage.RunState.capture(stage)
	check(slots._can_restore(snapshot),"valid cargo save")
	var broken = snapshot.duplicate(true)
	broken.shift.units[0].cargo.append(broken.shift.units[0].cargo[0])
	check(not slots._can_restore(broken),"reject duplicate cargo")
	check(slots.load_run(self,bytes_to_var(var_to_bytes(snapshot))),"start reload")
	await scene_changed
	await physics_frame
	bind_stage()
	guard = encounter.units[0]
	check(guard.cargo.size() == 3 and guard.cargo[1].opens_lock(&"restraint") and not guard.cargo[1].reusable,"restore master key and other cargo")
	check(guard.mode == guard.Mode.COLLECT and guard.pickup_target and guard.pickup_target.item.key_for == stage.exit_gate.access_code,"restore route")
	for i in 160:
		if not guard.pickup_target: break
		guard._update_behavior(1.0/60)
	check(guard.cargo.size() == 4,"complete after reload")
	check_ownership()
	var cargo = guard.cargo.duplicate()
	var before = stage.get_node("GroundItems").get_child_count()
	guard.take_hit(guard.health,false)
	var nodes = stage.get_node("GroundItems").get_children().slice(before)
	check(nodes.size() == cargo.size()+1 and guard.cargo.is_empty(),"drop cargo and one bonus")
	for item in cargo:
		check(nodes.any(func(n):return n.item == item),"return exact object")
	check(not nodes.back().item.is_room_key(),"no new door keys")
	for node in nodes:
		for frame in 100:
			if node.settled: break
			node._physics_process(1.0/60)
		check(node.settled and node.patrol_delay > 0.0,"loot landing and pickup window")
	check_ownership()
	stage.reset_after_custody()
	check_ownership()

func run() -> void:
	slots = load("res://factory/save_slots.gd")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	bind_stage()
	check_ownership()
	check_keys()
	await check_patrol()
	unload_current_scene()
	if ResourceLoader.exists(slots.DEBUG_MAP):
		change_scene_to_file(slots.DEBUG_MAP)
		await scene_changed
		await physics_frame
		bind_stage()
		check_ownership()
		unload_current_scene()
	await create_timer(1.0).timeout
	print("PATROL_LOOT ",checks," checks ",failures," failures")
	quit(int(failures > 0))
