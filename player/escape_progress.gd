extends RefCounted

const Inventory := preload("res://player/inventory.gd")
const INITIAL := 12
const MAXIMUM := 30
const ESCAPE_XP := 1
# Store hundredths, so even a single low-tier file keeps its full alert bonus.
const PER_LEVEL := 1000
# Three attributes can each take ten points. Every level must award a usable point.
const MAX_LEVEL := 1 + MAXIMUM - INITIAL
const LIMIT := (MAX_LEVEL - 1) * PER_LEVEL
static var storage_path := "user://escape_progress.cfg"
var credit := 0
var run_id := ""
var _awards := {}

# All slots from one run share the highest payout already credited.
func unclaimed(amount: int) -> int:
	return maxi(0, amount - _awards.get(run_id, 0))

var level: int:
	get: return level_at(credit)
var budget: int:
	get: return capacity(credit)

class Cargo:
	var tiers := [0, 0, 0]
	var count := 0
	var score := 0
	var held_card := false
	var stored_card := false

	func _init(inventory: Inventory, exit_code: StringName) -> void:
		var hands := Inventory.Slot.size()
		for i in hands + inventory.pockets.size():
			var item := inventory.drag_item(i)
			if not item: continue
			if item.key_for == exit_code:
				if i < hands: held_card = true
				else: stored_card = true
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
	_awards = awards
	var amount = config.get_value("escape", "credit", -1)
	return amount if amount is int and amount >= 0 and amount <= LIMIT else -1

# Only replace a readable save. Retrying the same run writes the same target.
func bank(target: int) -> bool:
	if target == credit: return true
	if target < credit or target > LIMIT or _read() != credit: return false
	var config := ConfigFile.new()
	config.set_value("escape", "credit", target)
	var awards := _awards.duplicate()
	if not run_id.is_empty():
		awards[run_id] = awards.get(run_id, 0) + target - credit
	config.set_value("escape", "awards", awards)
	var temp := storage_path + ".tmp"
	if config.save(temp) != OK: return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(storage_path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	_awards = awards
	credit = target
	return true
