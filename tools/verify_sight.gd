extends SceneTree

const Patrol := preload("res://factory/patrol.gd")
const HingedDoor := preload("res://factory/hinged_door.gd")

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Sight: " + label)

func check_beam(unit: Patrol, label: String) -> void:
	unit._sync_beam()
	check(unit._visible_sector == unit.field_of_view(), label)

func check_view(room, eye: Vector2) -> void:
	room.actor.global_position = eye
	room.sync(Rect2(eye - Vector2(120,90), Vector2(240,180)))
	check(room.exposed.size() == room.exposed_bounds.size(), "one bound per fragment")
	for poly in room.exposed:
		for point in poly:
			check(room.contains_exposed_point(point), "visible boundary at " + str(point))
	for span in [12, 96, 97, 240, 650]:
		var area := Rect2(eye, Vector2(span, span / 2.0))
		var candidates: Array = room._indices_for(area)
		for i in room._solid_bounds.size():
			if room._solid_bounds[i].intersects(area, true):
				check(i in candidates, "missing solid at span " + str(span))

func run() -> void:
	seed(12538)
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var scene = current_scene
	var room = scene.get_node("RoomSight")
	var encounter = scene.get_node("PatrolEncounter")
	var unit: Patrol = encounter._create_unit(Patrol.Kind.DRONE)
	check(encounter.units == encounter.patrols.get_children(), "arrival order")
	check_view(room, scene.player.global_position)
	var door: HingedDoor
	for node in scene.get_node("Doors").get_children():
		if node is HingedDoor and not node.opened:
			door = node
			break
	check(door != null, "closed door fixture")
	if door:
		unit.global_position = door.to_global(Vector2(0, -34))
		unit.look_at(door.global_position)
		check_view(room, unit.global_position)
		check_beam(unit, "initial cone")
		var original := unit._visible_sector
		room.actor.position.x += 2.0
		room.sync()
		unit._sync_beam()
		check(is_same(original, unit._visible_sector), "stationary patrol reuses cone")
		var revision: int = room.cover_revision
		door.open_for_enemy(scene.player)
		check(room.cover_revision > revision, "door invalidation")
		check_beam(unit, "door moved")
		check(not is_same(original, unit._visible_sector), "rebuild after door movement")
		unit.rotation += 0.5
		check_beam(unit, "rotation")
		unit.position.x += 10
		check_beam(unit, "movement")
		unit.flight_height = Patrol.Item.Height.MEDIUM
		check_beam(unit, "flight height")
		unit.take_hit(0, true)
		check(unit._visible_sector.is_empty(), "down")
		unit.down_left = 0.0
		check_beam(unit, "recovery")
	unit.free()
	check(encounter.units == encounter.patrols.get_children(), "removal order")
	print("RESULT sight failures=", failures)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit(int(failures > 0))
