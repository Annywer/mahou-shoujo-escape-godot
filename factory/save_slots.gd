extends RefCounted

const BuildMode := preload("res://factory/build_mode.gd")

const Binding := preload("res://player/restraint.gd")
const PickTrial := preload("res://factory/lockpick_trial.gd")
const PULL := ["phase","strength","dexterity","other_region_levels","result_damage","total_pairs","completed",
	"active_side","second_side","zones","hold_factor","_base_hold","held","ends","dwell","extension","_strokes",
	"_final_starts","_single_near","_single_span","_single_width","_single_hold","_tension"]
const SLIDE := ["dexterity","lead","held","phase","pose","origin","return_to","released_in_margin","reset_required",
	"feedback","last_grade","displayed_durability","exhausted","_zone_stage","green","safe","dwell","hold_factor","_base_hold"]

const VERSION := 1
const COUNT := 3
const MAGIC := "MGSV"
const PENDING := &"pending_run"
const DEBUG_MAP := "res://pixel_top/debug_factory.tscn"

static func path(slot: int) -> String:
	return "user://run_%d.sav" % slot

static func _hash(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()

# Version 1 keys consumed unconditionally when reconstructing a scene.
const REQUIRED := {
	"build":["points","sensitivity","spells"],
	"actor":["position","heading","posture","bed","values","effects","wear","balance","cooldowns","rng"],
	"items":["held","pockets","selected","ground","sites","records"],
	"world":["boxes","doors","springs","vents","total","traps","spent","previous","closing"],
	"shift":["alert","timers","rng","loadout","visitor","dispatch","passages","safes","units"],
	"survey":["rows","bounds","restored","known","sensed","order"]
}

static func _has_target(wear: Dictionary, slot: StringName) -> bool:
	if wear.has(slot): return true
	# Multi-slot items are stored once at their primary slot.
	for row in wear.values():
		var gear = Binding.TYPES[row.kind].get("gear")
		if gear and slot in gear.covered: return true
	return false

static func _can_restore(data: Dictionary) -> bool:
	for section in REQUIRED:
		if not data.get(section) is Dictionary or not data[section].has_all(REQUIRED[section]):
			return false
	var a: Dictionary = data.actor
	var w: Dictionary = data.world
	var items: Dictionary = data.items
	if not data.prior is Array or not data.build.points is Vector3i or not data.build.sensitivity is Dictionary or not data.build.spells is Array:
		return false
	if not a.position is Vector2 or not a.position.is_finite() or not a.rng is Array or a.rng.size() != 3 or a.posture not in [0,1,2,3]:
		return false
	if not w.boxes is Array or w.boxes.is_empty() or not w.doors is Array or not w.springs is Array or not w.vents is Array:
		return false
	for door in w.doors:
		if not door is Dictionary or not door.has_all(["lock","open","offset"]):
			return false
	if not data.survey.rows is Array or not data.shift.units is Array or not items.records is Array:
		return false
	if not items.held is Array or items.held.size() != 4 or not items.pockets is Array or items.pockets.size() != 2:
		return false
	for id in items.held + items.pockets:
		if not id is int or id < 0 or id > items.records.size():
			return false
	if data.has("crouch_pickup"):
		var request = data.crouch_pickup
		if not request is Dictionary or not request.get("item") is int or request.item < 1 or request.item > items.records.size():
			return false
		if request.get("slot") not in [1,2] or a.posture != 0 or a.get("motion",{}).get("posture_target") != 3:
			return false
	if data.has("action"):
		var action = data.action
		if not action is Dictionary or not action.get("slot") is StringName or not _has_target(a.wear,action.slot):
			return false
		if action.has("tool") and (not action.tool is int or action.tool < 1 or action.tool > items.records.size()):
			return false
	if data.has("trial"):
		var trial = data.trial
		if data.has("pick") or not trial is Dictionary or not trial.has_all(["slot","sheet","slip","start","rng","state","sources","released"]):
			return false
		if not trial.state is Dictionary or not trial.state.has_all(SLIDE if trial.slip else PULL):
			return false
		for pair in [trial.state.held,trial.sources,trial.released]:
			if not pair is Array or pair.size() != 2:
				return false
		if not trial.sources[0] is Dictionary or not trial.sources[1] is Dictionary or not trial.rng is int:
			return false
		if data.has("action"):
			if data.action.slot != trial.slot or trial.has("removed"):
				return false
		elif trial.slip or not trial.slot is StringName:
			return false
		elif trial.has("removed"):
			if not trial.removed is Dictionary or not trial.removed.has_all(["kind","level","advanced"]):
				return false
		elif not _has_target(a.wear,trial.slot):
			return false
	if data.has("pick"):
		var pick = data.pick
		if not pick is Dictionary or not pick.has_all(PickTrial.FIELDS) or not pick.zones is Array or pick.zones.is_empty():
			return false
		if not pick.door_index is int or pick.door_index < -1 or pick.door_index >= w.doors.size():
			return false
		if pick.door_index >= 0:
			return pick.tool_slot is int and pick.tool_slot >= 0 and pick.tool_slot < items.held.size() and items.held[pick.tool_slot] > 0
		return data.has("action") and data.action.has("tool") and data.action.method == Binding.Method.PICK
	return true

static func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var f := FileAccess.open(file, FileAccess.READ)
	if not f or f.get_length() < 41 or f.get_length() > 16777216 or f.get_buffer(4).get_string_from_ascii() != MAGIC:
		return {"error":"存档损坏"}
	var version := f.get_32()
	if version != VERSION:
		return {"error":"存档版本不兼容","incompatible":true}
	var digest := f.get_buffer(32)
	var bytes := f.get_buffer(f.get_length() - f.get_position())
	if digest != _hash(bytes):
		return {"error":"存档损坏"}
	var data = bytes_to_var(bytes)
	if not data is Dictionary or not data.has_all(["id","debug","time","room","seed","prior"]):
		return {"error":"存档不完整"}
	if not data.id is String or data.id.length() != 32 or not data.time is String or not data.room is String:
		return {"error":"存档信息异常"}
	if not data.debug is bool or not data.seed is int or not _can_restore(data):
		return {"error":"存档数据异常"}
	if data.debug and not BuildMode.allows_tools():
		return {"error":"无法读取调试存档"}
	return {"data":data,"digest":digest}

static func read(slot: int) -> Dictionary:
	var main := _read(path(slot))
	if main.has("data") or main.get("incompatible",false):
		return main
	var previous := _read(path(slot) + ".bak")
	if previous.has("data"):
		previous.backup = true
		return previous
	return previous if main.is_empty() else main

static func same_revision(a: Dictionary, b: Dictionary) -> bool:
	# Two saves from the same run can share a timestamp.
	return a.get("digest") == b.get("digest") and a.get("backup") == b.get("backup") and a.get("error") == b.get("error")

static func write(slot: int, data: Dictionary, expected = null) -> bool:
	var file := path(slot)
	var temp := file + ".%d.tmp" % OS.get_process_id()
	var ok := _write_temp(temp,data)
	if ok:
		var current := read(slot)
		ok = (expected == null or same_revision(expected,current)) and _replace(file,temp,current)
	if not ok and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return ok

static func _write_temp(temp: String, data: Dictionary) -> bool:
	var bytes := var_to_bytes(data)
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(VERSION)
	f.store_buffer(_hash(bytes))
	f.store_buffer(bytes)
	f.flush()
	f.close()
	return _read(temp).has("data")

static func _replace(file: String, temp: String, current: Dictionary) -> bool:
	# Only a verified primary may replace the previous backup.
	var primary := current.has("data") and not current.has("backup")
	var old := file + ".bak" if primary else file + ".bad.%d.%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if FileAccess.file_exists(file) and DirAccess.rename_absolute(file, old) != OK:
		return false
	if DirAccess.rename_absolute(temp, file) == OK:
		return true
	if primary and not FileAccess.file_exists(file):
		DirAccess.rename_absolute(old, file)
	return false

static func load_run(tree: SceneTree, data: Dictionary) -> bool:
	if data.debug and not BuildMode.allows_tools(): return false
	tree.set_meta(PENDING, data)
	var scene: String = DEBUG_MAP if data.debug else ProjectSettings.get_setting_with_override("application/run/play_scene")
	if tree.change_scene_to_file(scene) != OK:
		tree.remove_meta(PENDING)
		return false
	tree.paused = false
	return true
