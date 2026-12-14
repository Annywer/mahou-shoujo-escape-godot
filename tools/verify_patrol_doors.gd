extends SceneTree

const Patrol := preload("res://factory/patrol.gd")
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
			break
	check(not closed_early, "premature closing " + label)
	check(passed and unit.mode == Patrol.Mode.PATROL, "return to circuit " + label)
	check(door.angle == 0, "close after crossing " + label)
	crossings += 1

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var enc = current_scene.get_node("PatrolEncounter")
	enc._scheduled_patrols = false
	for other in enc.patrols.get_children():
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
		unit.free()
	check(south != null, "staging room south door")
	print("RESULT patrol crossings=", crossings, " failures=", failures)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit(int(failures > 0))
