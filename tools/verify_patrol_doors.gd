extends SceneTree

const Patrol := preload("res://factory/patrol.gd")
const Cloak := preload("res://player/invisible_spell.tres")
const HingedDoor := preload("res://factory/hinged_door.gd")

var failures := 0
var crossings := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Door navigation: " + label)

func check_return(enc, unit: Patrol, door: HingedDoor, start: Vector2, partial := false) -> void:
	var label := str(door.global_position, " ", unit.kind, " ", start)
	unit.set_physics_process(false)
	unit.position = door.to_global(start)
	await physics_frame
	unit._start = door.to_global(Vector2(-3, -signf(start.y) * 35))
	unit._distance = 0.0
	unit.mode = Patrol.Mode.RETURN
	unit.set_physics_process(true)
	if partial:
		door.open_for_enemy(enc.actor)
		check(door.angle > 0 and not door.opened, "partial opening " + label)
	var last := door.angle
	var closed_early := false
	var passed := false
	for tick in 240:
		await physics_frame
		if door.angle < last and not passed:
			closed_early = true
		passed = passed or door.to_local(unit.position).y * start.y < 0
		last = door.angle
		if unit.mode == Patrol.Mode.PATROL:
			# The first room waypoint is still in the leaf's sweep.
			if start.y < 0 and door.to_local(unit.position).y < 40:
				check(door.opened, "hold open through swing " + label)
				unit._start = door.to_global(Vector2(-3, 50))
				unit.mode = Patrol.Mode.RETURN
				continue
			break
	check(not closed_early, "premature closing " + label)
	check(passed and unit.mode == Patrol.Mode.PATROL, "return to circuit " + label)
	check(door.angle == 0, "close after crossing " + label)
	crossings += 1

func check_cloak(enc, unit: Patrol, door: Node2D) -> void:
	unit.set_physics_process(false)
	var actor = enc.actor
	var original: Vector2 = actor.global_position
	var side: float = enc._inside_side(door)
	var x: float = enc._passage_x(door)
	var goal := door.to_global(Vector2(x, side * 18.0))
	actor.global_position = goal
	unit.global_position = door.to_global(Vector2(x, -side * 35.0))
	unit.rotation = unit.global_position.angle_to_point(goal)
	unit.begin_chase()
	for tick in 80:
		unit._update_behavior(1.0 / 60)
		if door.to_local(unit.global_position).y * side >= -1.5: break
	var depth := door.to_local(unit.global_position).y * side
	check(door.opened and depth >= -1.5, "approach through open door before cloak")
	actor.mana = 100
	actor.cast_spell(Cloak)
	actor._advance_cast(10.0)
	check(actor.invisible_left > 0.0, "cloak at doorway")
	actor.global_position = door.to_global(Vector2(x, -side * 40.0))
	var clearance := unit.hull_radius + HingedDoor.FloorPlan.WALL * 0.5
	var reversed := false
	var swept := false
	for tick in 100:
		unit._update_behavior(1.0 / 60)
		var next := door.to_local(unit.global_position).y * side
		if next < depth - 0.01: reversed = true
		if unit._look_time > 0 and next <= clearance: swept = true
		depth = next
	var label := str(door.get_meta(&"room"), " ", unit.kind)
	check(unit.mode == Patrol.Mode.SEARCH and unit.last_seen == goal, "search last sighting " + label)
	check(not reversed and not swept and depth > clearance, "clear doorway before scanning " + label)
	check(unit._look_time > 0 and depth <= 18.1, "stop to search inside " + label)
	for tick in 21: unit._update_behavior(1.0 / 60)
	check(unit.mode == Patrol.Mode.RETURN, "resume patrol after search " + label)
	actor.advance_condition(15.0)
	actor.advance_condition(30.0)
	unit.global_position = door.to_global(Vector2(x, -side * 35.0))
	actor.global_position = original
	door.close_for_enemy(actor)

func check_door_chase(enc, unit: Patrol, south: HingedDoor) -> void:
	var actor = enc.actor
	var original: Vector2 = actor.global_position
	unit.set_physics_process(false)
	actor.inventory.confiscate()
	actor.global_position = south.to_global(Vector2(-6, 49))
	unit.global_position = south.to_global(Vector2(-3, -34))
	await physics_frame
	check(south.attach_grip(actor, 1), "hold closed hinged door")
	check(enc.door_waypoint(unit, actor.global_position) == Vector2.INF and south.is_gripped(), "held closed hinged door blocks pursuit")
	south.release_grip()
	south._turn_to(deg_to_rad(1.0), null, true)
	check(south.attach_grip(actor, 1), "hold barely open hinged door")
	enc.door_waypoint(unit, actor.global_position)
	check(south.opened and not south.is_gripped(), "drone opens one-degree held door")
	south.release_grip()
	south._turn_to(deg_to_rad(60.0), null, true)
	var east: Node2D = enc._doors_by_room["暂存间"][0]
	actor.global_position = east.to_global(Vector2(-4, 33))
	unit.global_position = south.to_global(Vector2(-8, -2))
	unit.rotation = unit.global_position.angle_to_point(actor.global_position)
	unit.begin_chase()
	await physics_frame
	check(enc._room_door(actor.global_position) != south, "player nearer second entrance")
	check(enc._door_path(unit.global_position, actor.global_position)[0][0] == south, "use entrance already reached")
	for tick in 50: unit._update_behavior(1.0 / 60)
	check(south.to_local(unit.global_position).y > 12, "enter staging room through nearby door")
	unit.disengage()
	unit.global_position = original
	south.close_for_enemy(actor)
	var door = enc._doors_by_room["机体装配间"][0]
	var side: float = enc._inside_side(door)
	actor.global_position = door.to_global(Vector2(-3, -side * 39))
	unit.global_position = door.to_global(Vector2(-3, side * 1))
	unit.rotation = unit.global_position.angle_to_point(actor.global_position)
	unit._start = door.to_global(Vector2(-3, side * 34))
	unit._distance = 0.0
	door.open_for_enemy(actor)
	await physics_frame
	check(unit.sees_actor(), "visible player across open threshold")
	for tick in 20: unit._update_behavior(1.0 / 60)
	check(unit.spotted_for > 0.3, "return steering does not erase sighting")
	actor.global_position = original
	unit._update_behavior(1.0 / 60)
	check(unit.spotted_for == 0.0, "lost sight resets spotting")
	actor.global_position = door.to_global(Vector2(-3, -side * 39))
	unit.rotation = unit.global_position.angle_to_point(actor.global_position)
	for tick in 47: unit._update_behavior(1.0 / 60)
	check(unit.mode != Patrol.Mode.CHASE, "no instant detection")
	unit._update_behavior(1.0 / 60)
	check(unit.mode == Patrol.Mode.CHASE, "acquire at doorway without provocation")
	unit.disengage()
	unit.global_position = original
	actor.global_position = original
	door.close_for_enemy(actor)

func check_inspection(enc, unit: Patrol) -> void:
	var actor = enc.actor
	var door = enc.cell
	door.unlock()
	actor.inventory.confiscate()
	actor.global_position = door.to_global(Vector2(-8, 15))
	unit.set_physics_process(false)
	unit.global_position = door.to_global(Vector2(6,-36))
	unit.mode = Patrol.Mode.RETURN
	await physics_frame
	check(door.attach_grip(actor, 1), "grip cell door")
	check(enc.door_waypoint(unit, actor.global_position) == Vector2.INF, "held closed slide blocks patrol")
	enc._scheduled_patrols = true
	enc._visitor = unit
	enc._visit_phase(enc.Visit.ARRIVING)
	for tick in 60:
		enc._physics_process(1.0 / 60)
	check(door.is_gripped() and is_zero_approx(door.slide) and enc._visit == enc.Visit.ARRIVING, "held closed slide blocks inspection")
	door._slide_by(0.5, actor)
	check(door.slide > 0 and not door.opened, "narrow slide opening")
	var scanned := false
	var regripped := false
	var interrupted := false
	for tick in 550:
		if enc._visit == enc.Visit.SCANNING:
			if not scanned: check(door.attach_grip(actor, 1), "pull again during scan")
			scanned = true
		elif scanned and enc._visit < enc.Visit.SCANNING:
			interrupted = true
		if enc._visit == enc.Visit.LEAVING and not regripped:
			regripped = door.attach_grip(actor, 1)
		enc._physics_process(1.0 / 60)
		if not enc._visitor: break
	check(scanned and not interrupted, "inspect player at held door")
	check(regripped and not enc._visitor and not door.is_gripped() and actor.inventory.handle_slot == -1, "finish visit after player grabs door again")
	enc._scheduled_patrols = false
	enc._physics_process(1.0 / 60)
	check(is_zero_approx(door.slide), "close once doorway clears")
	door.release_grip()
	enc._visitor = null

	actor.global_position = door.to_global(Vector2(2, -12))
	unit.global_position = door.to_global(Vector2(6, -36))
	await physics_frame
	door._slide_by(0.5, actor)
	check(door.attach_grip(actor, 1), "hold handle from corridor")
	enc._scheduled_patrols = true
	enc._visitor = unit
	enc._visit_phase(enc.Visit.ARRIVING)
	for tick in 90:
		enc._physics_process(1.0 / 60)
		if not enc._visitor: break
	check(not enc._visitor and unit.sees_actor() and not door.is_gripped(), "corridor blocker releases assignment")
	for tick in 47: unit._update_behavior(1.0 / 60)
	check(unit.mode != Patrol.Mode.CHASE, "blocked inspection does not skip spotting")
	unit._update_behavior(1.0 / 60)
	check(unit.mode == Patrol.Mode.CHASE, "spot corridor blocker")
	enc._scheduled_patrols = false

func check_room_circuits(enc) -> void:
	var rooms := ["监控室", "档案室"]
	var inside := [false, false]
	var laps := [0, 0]
	# Run the whole roster so traffic in front of a reader can interrupt a lap.
	for tick in 1300:
		for unit in enc.units: unit._update_behavior(0.05)
		enc._physics_process(0.05)
		for i in rooms.size():
			var door = enc._doors_by_room[rooms[i]][0]
			var depth: float = -door.to_local(enc.units[i].global_position).y
			if depth > 45.0: inside[i] = true
			if inside[i] and depth < -45.0 and door.is_closed() and not door.enemy_access:
				inside[i] = false
				laps[i] += 1
		if laps.min() >= 2: break
	for i in rooms.size():
		check(laps[i] >= 2, "enter, leave and secure reader twice: " + rooms[i])

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var enc = current_scene.get_node("PatrolEncounter")
	enc._scheduled_patrols = false
	var actor = enc.actor
	actor.build.points = Vector3i(4, 4, 4)
	actor.build.loadout.clear()
	actor.build.equip(Cloak, true)
	for slot in actor.body._worn.keys():
		actor.body._remove_binding(slot)
	for other in enc.enemies:
		other.set_physics_process(false)
	var south: HingedDoor
	for kind in [Patrol.Kind.DRONE, Patrol.Kind.BOX]:
		var unit: Patrol = enc._create_unit(kind)
		for room in enc._doors_by_room:
			for door in enc._doors_by_room[room]:
				if not door is HingedDoor:
					continue
				await check_return(enc, unit, door, Vector2(9.3, 36))
				await check_return(enc, unit, door, Vector2(-3, -35))
				if room == "暂存间" and absf(door.rotation) > 2:
					south = door
					await check_return(enc, unit, door, Vector2(5, 37), true)
		check_cloak(enc, unit, enc._doors_by_room["档案室"][0])
		if south: check_cloak(enc, unit, south)
		if kind == Patrol.Kind.DRONE and south:
			await check_door_chase(enc, unit, south)
		elif kind == Patrol.Kind.BOX:
			await check_inspection(enc, unit)
		unit.free()
	check(south != null, "staging room south door")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	check_room_circuits(current_scene.get_node("PatrolEncounter"))
	print("RESULT patrol crossings=", crossings, " failures=", failures)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit(int(failures > 0))
