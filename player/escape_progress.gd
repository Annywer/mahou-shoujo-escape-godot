extends RefCounted

const Skills := preload("res://player/skills.gd")
const Inventory := preload("res://player/inventory.gd")
const INITIAL := 12
const ATTRIBUTE_CAP := 10
const MAXIMUM := 3 * ATTRIBUTE_CAP + Skills.MAX_EXTRA
const ESCAPE_XP := 1
# Store hundredths, so even a single low-tier file keeps its full alert bonus.
const PER_LEVEL := 1000
# Count only permanent purchases. Exchanged points can be refunded.
const MAX_LEVEL := 1 + MAXIMUM - INITIAL
const LIMIT := (MAX_LEVEL - 1) * PER_LEVEL
# Shared by permanent progress, talents and run slots. Keep across compatible releases.
const PROFILE_PREFIX := "user://g2_"
static var storage_path := PROFILE_PREFIX + "escape_progress.cfg"
var credit := 0
var run_id := ""
var _awards := {}
var tapes := {}
var _tape_awards := {}

func skill_level(id: StringName) -> int:
	return Skills.level(tapes.get(id,0),id)

func gains(carried: Dictionary) -> Dictionary:
	var prior: Dictionary = _tape_awards.get(run_id,{})
	var result := {}
	for id in carried:
		var count: int = carried[id] - prior.get(id,0)
		if count > 0: result[id] = count
	return result

# All slots from one run share the highest payout already credited.
func unclaimed(amount: int) -> int:
	return maxi(0, amount - _awards.get(run_id, 0))

var level: int:
	get: return level_at(credit)
var budget: int:
	get: return capacity(credit)

class Cargo:
	var recordings := {}
	var tiers := [0, 0, 0]
	var count := 0
	var score := 0
	var held_card := false
	var stored_card := false
	var thigh_card := false

	func _init(inventory: Inventory, exit_code: StringName) -> void:
		var hands := Inventory.Slot.size()
		for i in hands + inventory.pockets.size() + inventory.thighs.size():
			var item := inventory.drag_item(i)
			if not item: continue
			if item.key_for == exit_code:
				if i < hands: held_card = true
				elif Inventory.is_thigh(i): thigh_card = true
				else: stored_card = true
			if item.recording_id:
				for tape in item.stack_items():
					if Skills.NAMES.has(tape.recording_id):
						recordings[tape.recording_id] = recordings.get(tape.recording_id,0) + 1
			for file in item.documents():
				tiers[file.tier - 1] += 1
				count += 1
				score += file.tier

	func earned(alert: int) -> int:
		return (ESCAPE_XP + score) * (100 + clampi(alert, 0, 100))

static func level_at(amount: int) -> int:
	return 1 + floori(float(clampi(amount, 0, LIMIT)) / PER_LEVEL)

static func capacity(amount: int) -> int:
	return INITIAL + level_at(amount) - 1

static func xp_label(amount: int) -> String:
	if level_at(amount) == MAX_LEVEL: return "已满级"
	return "%s / %s" % [format_credit(amount % PER_LEVEL), format_credit(PER_LEVEL)]

static func format_credit(amount: int) -> String:
	return String.num(amount / 100.0, 2).trim_suffix(".0")

func _init() -> void:
	var amount := _read()
	if amount >= 0: credit = amount

func _read() -> int:
	var config := ConfigFile.new()
	var error := config.load(storage_path)
	if error == ERR_FILE_NOT_FOUND: return 0
	if error != OK: return -1
	var awards = config.get_value("escape", "awards", {})
	if not awards is Dictionary: return -1
	var totals = config.get_value("escape","tapes",{})
	var history = config.get_value("escape","tape_awards",{})
	if not totals is Dictionary or not history is Dictionary: return -1
	for id in totals:
		if not totals[id] is int or totals[id] < 0: return -1
	for row in history.values():
		if not row is Dictionary: return -1
		for amount in row.values():
			if not amount is int or amount < 0: return -1
	tapes = totals
	_tape_awards = history
	_awards = awards
	var amount = config.get_value("escape", "credit", -1)
	return amount if amount is int and amount >= 0 and amount <= LIMIT else -1

# Only replace a readable save. Retrying the same run writes the same target.
func bank(target: int, carried := {}) -> bool:
	if target == credit and gains(carried).is_empty(): return true
	if target < credit or target > LIMIT or _read() != credit: return false
	var config := ConfigFile.new()
	config.set_value("escape", "credit", target)
	var awards := _awards.duplicate()
	if not run_id.is_empty():
		awards[run_id] = awards.get(run_id, 0) + target - credit
	config.set_value("escape", "awards", awards)
	var totals := tapes.duplicate()
	var history := _tape_awards.duplicate()
	var row: Dictionary = history.get(run_id,{}).duplicate()
	var added := gains(carried)
	for id in added:
		totals[id] = mini(Skills.thresholds(id).back(), totals.get(id,0) + added[id])
		row[id] = carried[id]
	if not row.is_empty(): history[run_id] = row
	config.set_value("escape","tapes",totals)
	config.set_value("escape","tape_awards",history)
	var temp := storage_path + ".tmp"
	if config.save(temp) != OK: return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(storage_path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	_awards = awards
	tapes = totals
	_tape_awards = history
	credit = target
	return true
