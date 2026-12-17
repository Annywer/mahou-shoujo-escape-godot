extends SceneTree

const Memory := preload("res://factory/explored_map.gd")
const Shapes := preload("res://factory/sight_geometry.gd")
const Hinged := preload("res://factory/hinged_door.gd")
const Slide := preload("res://factory/door.gd")
const Patrol := preload("res://factory/patrol.gd")
var failures := 0
var checked := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Map: " + label)

func check_memory() -> void:
	var mem := Memory.new()
	mem.setup(Rect2i(0, 0, 80, 40))
	var left := Shapes.rectangle(Rect2(0, 0, 16, 16))
	var right := Shapes.rectangle(Rect2(20, 0, 16, 16))
	var gap := Shapes.rectangle(Rect2(16, 0, 4, 16))
	mem.remember(right)
	mem.remember(left)
	check(mem._rows[0] == PackedInt32Array([0,12,15,27]), "sorted disjoint runs")
	check(mem.anchor(gap) == Vector2.INF and not mem.knows(Vector2(16,0)), "half-open end")
	check(mem.anchor(right) != Vector2.INF and mem.knows(Vector2(20,0)), "inclusive start")
	var rows := mem._rows.duplicate(true)
	var area := mem.explored_bounds
	var span := Shapes.rectangle(Rect2(0, 0, 36, 16))
	mem.remember(span)
	check(mem._rows[0] == PackedInt32Array([0,27]), "bridge a gap")
	mem.restore(rows, area)
	check(mem.anchor(gap) == Vector2.INF and not mem.knows(Vector2(17,5)), "restore gap")
	mem.remember(left)
	check(not mem._dirty, "no upload for revisited area")
	mem.remember(gap)
	check(mem._dirty and mem.knows(Vector2(17,5)) and mem._rows[0] == PackedInt32Array([0,27]), "join both neighbors")

func snapshot(grid, area: Rect2i) -> PackedByteArray:
	var bits := PackedByteArray()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			bits.append(int(grid.is_point_solid(Vector2i(x,y))))
	return bits

func check_grid(grid, area: Rect2i, label: String) -> void:
	var result := snapshot(grid, area)
	grid._scan(area)
	check(result == snapshot(grid, area), "full physics scan for " + label)
	checked += result.size()

func run() -> void:
	check_memory()
	seed(12538)
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var scene = current_scene
	var encounter = scene.get_node("PatrolEncounter")
	var unit: Patrol = encounter._create_unit(Patrol.Kind.BOX)
	var grid = encounter.grid_for(unit)
	# Exercise both radii and flight layers, including corners split across batches.
	for candidate in encounter._grids.values():
		while not candidate.build_rows(24):
			pass
		check_grid(candidate, candidate.region, str(candidate.query.shape.radius, "/", candidate.query.collision_mask))
	var slides := 0
	var hinges := 0
	for door in scene.openables:
		if not (door is Slide or door is Hinged):
			continue
		for fraction in [0.5, 1.0, 0.0]:
			if door is Slide:
				door._slide_by(fraction * door.TRAVEL - door.slide, scene.player, true)
			else:
				door._turn_to(fraction * door.OPEN_ANGLE, null, true)
			if grid.dirty.is_empty():
				continue
			if door is Slide: slides += 1
			else: hinges += 1
			var areas: Array = grid.dirty.keys()
			grid.sync()
			for area in areas:
				check_grid(grid, area, str(door.name, " ", fraction))
	check(slides > 0 and hinges > 0, "both door types moved")
	print("RESULT grid cells=", checked, " failures=", failures)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit(int(failures > 0))
