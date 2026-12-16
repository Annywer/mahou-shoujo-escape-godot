extends SceneTree

const Marks := preload("res://factory/map_landmarks.gd")
const Slots := preload("res://factory/save_slots.gd")
const State := preload("res://factory/run_state.gd")
var failures := 0
var checks := 0
var changes := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Map landmarks: " + label)

func touch(at: Vector2, pressed: bool) -> void:
	var finger := InputEventScreenTouch.new()
	finger.position = root.get_final_transform() * at
	finger.pressed = pressed
	Input.parse_input_event(finger)
	Input.flush_buffered_events()

func tap(at: Vector2) -> void:
	touch(at, true)
	touch(at, false)

func check_tracking(stage) -> void:
	var map = stage.overview
	var marks = stage.landmarks
	var mini = stage.minimap
	var edge: Vector2 = mini._bearing_point(Rect2(Vector2.ZERO, mini.size), Vector2(1,0.7).normalized())
	check(edge.x < mini.size.x - 28 or edge.y < mini.size.y - 26, "direction avoids expand button")
	await process_frame
	await process_frame
	check(map._spots.size() >= 2, "known icons displayed")
	if map._spots.size() < 2: return
	var spots: Dictionary = map._spots.duplicate()
	var site = spots.keys()[0]
	var pos: Vector2 = spots[site]
	tap(pos)
	await process_frame
	check(map.visible and paused and marks.tracked == site, "touch selects without closing")
	check(map._target.visible and map._target_text == Marks.description(site), "selected landmark details")
	check(map._spots == spots, "selection preserves icon positions")
	tap(pos)
	check(not map._target.visible and marks.tracked == null and paused, "repeat tap clears selection")
	var second = spots.keys()[1]
	tap(spots[second])
	check(marks.tracked == second, "select another icon")
	tap(pos)
	check(marks.tracked == site, "switch destination directly")
	touch(pos,true)
	var drag := InputEventScreenDrag.new()
	var finish := pos + Vector2(24,18)
	drag.position = root.get_final_transform() * finish
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	touch(finish,false)
	check(marks.tracked == site and paused and map.visible, "drag from icon keeps destination")
	tap(map._target.get_global_rect().get_center())
	await process_frame
	check(map._zoom == 1 and map._spots.has(site), "focus selected landmark")
	tap(map._locate.get_global_rect().get_center())
	await process_frame
	var player: Vector2 = map._geometry.transform * map.player_point
	check(map._zoom == 1 and Rect2(Vector2.ZERO,map.size).grow(-map.BarHeight).has_point(player), "locate player keeps zoom")
	map.dismissed.emit()
	await process_frame
	check(not paused and mini._spots.has(site), "minimap retains destination")
	stage.open_map()
	tap(map._clear.get_global_rect().get_center())
	check(not map._clear.visible and marks.tracked == null and paused, "clear without closing")

func run() -> void:
	seed(721)
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	await process_frame
	await process_frame
	var stage = current_scene
	var marks = stage.landmarks
	check(stage.minimap.landmarks == marks, "shared minimap discovery")
	var known := 0
	var hidden := 0
	for box in stage.containers:
		check(marks.sites.has(box) == stage.perception.known.has(box), "container discovery")
		if marks.sites.has(box): known += 1
		else: hidden += 1
	check(known > 0 and hidden > 0, "partial exploration")
	var box = stage.containers.filter(func(b): return not b.door.has_lock and not b.loot.is_empty() and not b.door.opened).front()
	var safe = stage.containers.filter(func(b): return b.door.has_lock and not b.searched).front()
	stage.perception.observe(box)
	stage.perception.observe(safe)
	marks.changed.connect(func(): changes += 1)
	stage.perception.observe(box)
	check(changes == 0 and Marks.kind(box) == Marks.Kind.CLOSED, "repeat discovery")
	check(Marks.kind(safe) == Marks.Kind.LOCKED, "locked safe")
	safe.door.unlock()
	check(changes == 1 and Marks.kind(safe) == Marks.Kind.CLOSED, "unlock redraw")
	box.door.opened = true
	check(changes == 2 and Marks.kind(box) == Marks.Kind.OPEN, "open redraw")
	box.door.opened = false
	check(changes == 3 and Marks.kind(box) == Marks.Kind.CLOSED, "close redraw")
	box.door.opened = true
	while not box.loot.is_empty():
		var before := changes
		stage.finish_box_pickup(box,box.loot.front(),true)
		check(changes > before, "item redraw")
		if not box.loot.is_empty(): check(Marks.kind(box) == Marks.Kind.OPEN, "partially searched")
	check(Marks.kind(box) == Marks.Kind.EMPTY, "empty box")
	var spring = stage.mana_springs.front()
	stage.perception.observe(spring)
	stage.player.mana = 0
	stage.player.mana_stored = 0
	spring.absorb(stage.player, 1.0)
	check(Marks.kind(spring) == Marks.Kind.MANA and Marks.description(spring).ends_with(str(ceili(spring.remaining))), "remaining mana")
	marks.toggle_tracking(spring)
	check(marks.tracked == spring, "track active spring")
	var before := changes
	spring.absorb(stage.player, 20.0)
	check(changes > before and Marks.kind(spring) == Marks.Kind.NONE, "depletion redraw")
	check(marks.tracked == null, "depletion clears destination")
	var hook = stage.player.hook_sources.back()
	before = changes
	marks.toggle_tracking(spring)
	marks.toggle_tracking(hook)
	check(marks.tracked == null and changes == before, "depleted and unknown destinations rejected")
	check(not marks.sites.has(hook), "hidden hook")
	stage.perception.observe(hook)
	check(marks.sites.has(hook) and Marks.kind(hook) == Marks.Kind.HOOK, "discover hook")
	for site in stage.ducts:
		stage.perception.observe(site)
		check(marks.sites.has(site) and Marks.kind(site) == Marks.Kind.VENT, "vent")
	for site in stage.crevices:
		stage.perception.observe(site)
		check(marks.sites.has(site) and Marks.kind(site) == Marks.Kind.CRACK, "crevice")
	var index: int = stage.containers.find(box)
	marks.toggle_tracking(hook)
	var snapshot := State.capture(stage)
	check(Slots.load_run(self,snapshot), "load map state")
	if failures == 0:
		await scene_changed
		await process_frame
		stage = current_scene
		marks = stage.landmarks
		hook = stage.player.hook_sources.back()
		box = stage.containers[index]
		spring = stage.mana_springs.front()
		check(marks.sites.has(hook), "remember remote hook")
		check(marks.tracked == null, "load clears temporary destination")
		check(marks.sites.has(box) and Marks.kind(box) == Marks.Kind.EMPTY, "remember empty box")
		check(Marks.kind(spring) == Marks.Kind.NONE, "remember depletion")
		check(not marks.sites.has(stage.mana_springs.back()), "keep unexplored sites hidden")
		stage.open_map()
		check(stage.overview.landmarks == marks, "shared overview discovery")
		await check_tracking(stage)
		stage.overview.dismissed.emit()
		marks.changed.connect(func(): changes += 1)
		before = changes
		stage.reset_after_custody()
		check(changes > before and Marks.kind(spring) == Marks.Kind.NONE, "restock redraw keeps depletion")
	unload_current_scene()
	await create_timer(0.5).timeout
	print("RESULT landmarks ", checks, " checks ", failures, " errors")
	quit(1 if failures else 0)
