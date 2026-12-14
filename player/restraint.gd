extends RefCounted

const SensitiveEquipment := preload("res://player/sensitive_equipment.gd")
enum Kind { BELT, FINE_BELT, BALL_GAG, BLINDFOLD, CROTCH_BELT, HANDCUFFS, HARNESS_GAG, COLLAR, LEATHER_ANKLE_CUFFS, TOE_CUFFS, HIGH_HEELS, ARMBINDER, SHOULDER_STRAP, REINFORCED_ARMBINDER, REINFORCEMENT_BELT }
enum Family { OTHER, LEATHER, CUFF, COLLAR }
enum State { TIGHT, FITTED, LOOSE, FAILING }
enum Method { STRUGGLE, SLIP, UNTIE, CUT, OIL, KEY, PICK }
const STATE_NAMES := ["紧勒", "贴身", "松脱", "即将失效"]
const METAL_CUFF_DURABILITY := 999.0
const BELT_GRADES := ["普通", "高级", "强化"]
const BELT_NAMES := {Kind.BELT: "拘束皮带", Kind.FINE_BELT: "细拘束皮带"}
const TYPES := {
	Kind.BELT: {"name": BELT_GRADES[0] + BELT_NAMES[Kind.BELT], "family": Family.LEATHER, "level": 2, "maximum": 60.0},
	Kind.FINE_BELT: {"name": BELT_GRADES[0] + BELT_NAMES[Kind.FINE_BELT], "family": Family.LEATHER, "level": 2, "maximum": 36.0},
	Kind.BALL_GAG: {"name": "普通口球", "dildo_name": "普通假阳具口球", "level": 2, "maximum": 45.0},
	Kind.BLINDFOLD: {"name": "皮革眼罩", "family": Family.LEATHER, "level": 2, "maximum": 60.0},
	Kind.CROTCH_BELT: {"name": "股间皮带", "family": Family.LEATHER, "ordinary_lock": true, "level": 2, "maximum": 60.0, "gear": preload("res://items/crotch_belt.tres")},
	Kind.HANDCUFFS: {"name": "手铐", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.ARMBINDER: {"name": "单手套", "family": Family.LEATHER, "level": 3, "maximum": 180.0},
	Kind.REINFORCED_ARMBINDER: {"name": "加固单手套", "family": Family.LEATHER, "level": 3, "maximum": 180.0},
	Kind.REINFORCEMENT_BELT: {"name": "加固拘束皮带", "family": Family.LEATHER, "level": 3, "maximum": 60.0},
	Kind.SHOULDER_STRAP: {"name": "单手套肩带", "family": Family.LEATHER, "level": 2, "maximum": 45.0},
	Kind.HIGH_HEELS: {"name": "高跟鞋", "family": Family.LEATHER, "level": 2, "maximum": 60.0},
	Kind.TOE_CUFFS: {"name": "趾铐", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.HARNESS_GAG: {"name": "马具口球", "dildo_name": "马具假阳具口球", "level": 3, "maximum": 60.0},
	Kind.COLLAR: {"name": "普通皮革项圈", "family": Family.COLLAR, "level": 2, "maximum": 60.0},
	Kind.LEATHER_ANKLE_CUFFS: {"name": "皮革踝铐", "family": Family.LEATHER, "level": 2, "maximum": 90.0},
}
const SLIP_BASE_THRESHOLD := 0.50
const SLIP_THRESHOLD_PER_DEX := 0.04
const COLLAR_STAMINA_FACTORS := [1.5, 1.25, 1.0, 1.0]
const STRUGGLE_SCALE := 2.0
const LOCK_BREAK_STRENGTH := 10
const MAX_TIGHTEN_RATIO := 2.0
const FITTED_RATIO := 0.75
const LOOSE_RATIO := 0.50
const MAX_LEVEL := 5
const ADVANCED_BELT_NAME := "高级皮革拘束带"
const ADVANCED_BELT_LEVEL := 3

var kind: Kind
var is_sleeve: bool:
	get: return kind in [Kind.ARMBINDER, Kind.REINFORCED_ARMBINDER]
var reinforcements: Array = []
var navy := false:
	set(value): navy = value and supports_advanced_belt(kind)
var advanced := false:
	set(value): advanced = value and supports_advanced_belt(kind)
var dildo_gag := false
var display_name: String:
	get:
		if BELT_NAMES.has(kind):
			return belt_name(kind, level == ADVANCED_BELT_LEVEL, level == 4)
		if navy or advanced: return belt_name(kind, advanced, navy)
		return TYPES[kind].dildo_name if dildo_gag else TYPES[kind].name
var gear: SensitiveEquipment
var has_lock := false
var lock_kind: StringName:
	get:
		if not has_lock:
			return &""
		return &"restraint" if TYPES[kind].get("ordinary_lock", gear == null) else &"special_restraint"
var family: Family:
	get: return TYPES[kind].get("family", Family.OTHER)
var lockable: bool:
	get: return TYPES[kind].get("ordinary_lock", gear == null)
var has_hand_fastening: bool:
	get: return kind != Kind.SHOULDER_STRAP and family != Family.CUFF and (not gear or (gear.escape_methods & (1 << Method.UNTIE)) != 0)
var has_slip_track: bool:
	get: return not gear and family != Family.COLLAR and kind != Kind.LEATHER_ANKLE_CUFFS
var difficulty: int:
	get: return level if level > 0 else 2
var _practice_level: int
var level: int:
	get:
		if kind in [Kind.BALL_GAG,Kind.HARNESS_GAG]: return TYPES[kind].level
		if navy: return 4
		if _practice_level > 0: return _practice_level
		return ADVANCED_BELT_LEVEL if advanced else TYPES[kind].level
var original_durability: float:
	get: return TYPES[kind].maximum
var max_durability: float
var durability: float
var slip_max_durability: float
var slip_durability: float
var oiled_slips := 0

func _init(type: Kind, practice_level := 0, advanced_belt := false) -> void:
	kind = type
	advanced = advanced_belt
	has_lock = family == Family.CUFF or type == Kind.LEATHER_ANKLE_CUFFS
	if TYPES[kind].has("gear"):
		gear = TYPES[kind].gear.duplicate()
	_practice_level = clampi(practice_level, 0, MAX_LEVEL)
	max_durability = initial_for(Method.STRUGGLE)
	durability = max_durability
	slip_max_durability = original_durability if has_slip_track else 0.0
	slip_durability = slip_max_durability

static func belt_name(type: Kind, high: bool, blue := false) -> String:
	if BELT_NAMES.has(type):
		return BELT_GRADES[2 if blue else (1 if high else 0)] + BELT_NAMES[type]
	if type == Kind.LEATHER_ANKLE_CUFFS:
		return "深蓝皮革踝铐" if blue else ("高级皮革踝铐" if high else TYPES[type].name)
	return "深蓝皮革拘束带" if blue else (ADVANCED_BELT_NAME if high else TYPES[type].name)

static func supports_advanced_belt(type: Kind) -> bool:
	return type in [Kind.BELT, Kind.FINE_BELT, Kind.CROTCH_BELT, Kind.COLLAR, Kind.LEATHER_ANKLE_CUFFS]

static func kind_for(slot: StringName) -> Kind:
	match slot:
		&"vagina_outer", &"anus": return Kind.CROTCH_BELT
		&"armbinder": return Kind.ARMBINDER
		&"armbinder_upper_band", &"armbinder_wrist_band": return Kind.REINFORCEMENT_BELT
		&"shoulder_left", &"shoulder_right": return Kind.SHOULDER_STRAP
		&"footwear": return Kind.HIGH_HEELS
		&"eyes": return Kind.BLINDFOLD
		&"mouth": return Kind.BALL_GAG
		&"neck": return Kind.COLLAR
		&"palm", &"fingers", &"sole", &"toes": return Kind.FINE_BELT
	return Kind.BELT

func remaining_for(method: Method) -> float:
	return slip_durability if method == Method.SLIP else durability

func initial_for(method: Method) -> float:
	if family == Family.CUFF:
		return original_durability
	return original_durability if method in [Method.SLIP, Method.OIL] else original_durability * STRUGGLE_SCALE

func set_fit(ratio: float) -> void:
	durability = initial_for(Method.STRUGGLE) * ratio
	max_durability = maxf(durability, initial_for(Method.STRUGGLE))
	if has_slip_track:
		slip_durability = initial_for(Method.SLIP) * ratio
		slip_max_durability = maxf(slip_durability, initial_for(Method.SLIP))
	oiled_slips = 0

# A finite limit also keeps the lock on if linked wear exhausts the slip track.
func struggle_damage_limit(strength: int) -> float:
	if not has_lock or strength >= LOCK_BREAK_STRENGTH:
		return INF
	if strength <= 0:
		return 0.0
	var floor_amount := initial_for(Method.STRUGGLE) * (LOCK_BREAK_STRENGTH - strength) / LOCK_BREAK_STRENGTH
	return maxf(0.0, snappedf(durability - floor_amount, 0.000001))

func remaining_ratio(method: Method) -> float:
	return remaining_for(method) / initial_for(method)

func action_dexterity(player_dexterity: int) -> int:
	return 0 if kind == Kind.REINFORCEMENT_BELT else player_dexterity

func slip_floor_ratio() -> float:
	var floor_ratio := 0.0
	for belt in reinforcements:
		floor_ratio = maxf(floor_ratio, belt.state_ratio(Method.STRUGGLE))
	return floor_ratio

func state_ratio(method: Method) -> float:
	var raw := remaining_ratio(method)
	return maxf(raw, slip_floor_ratio()) if method == Method.SLIP else raw

func slip_room() -> float:
	return maxf(0.0, slip_durability - slip_floor_ratio() * initial_for(Method.SLIP))

func released_by(method: Method) -> bool:
	if method == Method.SLIP:
		return state_ratio(method) <= 0.0
	return durability <= 0.0 or (has_slip_track and slip_max_durability <= 0.0 and slip_floor_ratio() <= 0.0)

func state(method := Method.STRUGGLE) -> State:
	var ratio := state_ratio(method)
	if ratio > FITTED_RATIO: return State.TIGHT
	if ratio > LOOSE_RATIO: return State.FITTED
	if ratio > 0.25: return State.LOOSE
	return State.FAILING

func gag_cast_chance() -> float:
	if not dildo_gag:
		return 0.5
	return 0.25 if state(Method.STRUGGLE) >= State.LOOSE or state(Method.SLIP) >= State.LOOSE else 0.0

func receive_escape_damage(amount: float, method: Method, direct: bool) -> void:
	if method == Method.STRUGGLE:
		if amount < 0.0:
			if direct:
				var gain := -amount
				max_durability = minf(initial_for(method) * MAX_TIGHTEN_RATIO, snappedf(max_durability + gain, 0.000001))
				durability = minf(max_durability, snappedf(durability + gain, 0.000001))
				if has_slip_track:
					var slip_gain := gain / STRUGGLE_SCALE
					slip_max_durability = minf(original_durability * MAX_TIGHTEN_RATIO, snappedf(slip_max_durability + slip_gain, 0.000001))
					slip_durability = minf(slip_max_durability, snappedf(slip_durability + slip_gain, 0.000001))
			return
		_lower_struggle_limit(amount)
		if has_slip_track:
			_lower_slip_limit(amount / STRUGGLE_SCALE)
		return
	if not has_slip_track:
		return
	if method == Method.SLIP and amount < 0.0:
		if direct:
			slip_durability = minf(slip_max_durability, slip_durability - amount)
		return
	var bonus := direct and oiled_slips > 0 and amount > 0.0 and slip_durability > 0.0
	slip_durability -= minf(slip_room(), amount * (2.0 if bonus else 1.0))
	if bonus:
		oiled_slips -= 1

func apply_tool(method: Method, fraction: float) -> bool:
	if method not in [Method.CUT, Method.OIL] or not allows(method):
		return false
	var loss := initial_for(method) * (6 - difficulty) * fraction
	if method == Method.OIL:
		_lower_slip_limit(loss)
		oiled_slips = 3
		return slip_max_durability == 0.0 and not is_sleeve and kind not in [Kind.HIGH_HEELS, Kind.SHOULDER_STRAP]
	_lower_struggle_limit(loss)
	return max_durability == 0.0

func _lower_struggle_limit(loss: float) -> void:
	max_durability = maxf(0.0, snappedf(max_durability - loss, 0.000001))
	durability = minf(durability, max_durability)

func _lower_slip_limit(loss: float) -> void:
	slip_max_durability = maxf(0.0, snappedf(slip_max_durability - loss, 0.000001))
	slip_durability = minf(slip_durability, slip_max_durability)

static func slip_threshold(dexterity: int) -> float:
	return SLIP_BASE_THRESHOLD + SLIP_THRESHOLD_PER_DEX * maxi(0, dexterity)

func allows(method: Method, dexterity := 0) -> bool:
	if method in [Method.KEY, Method.PICK]:
		return has_lock
	if method == Method.UNTIE:
		return has_hand_fastening and not has_lock
	if method in [Method.SLIP, Method.OIL] and not has_slip_track:
		return false
	if family == Family.COLLAR:
		return method == Method.CUT
	if family == Family.CUFF and method in [Method.CUT, Method.STRUGGLE]:
		return false
	if kind == Kind.HIGH_HEELS and method == Method.SLIP and has_lock:
		return false
	if kind in [Kind.BLINDFOLD, Kind.HIGH_HEELS, Kind.SHOULDER_STRAP] and method == Method.STRUGGLE:
		return false
	if gear and (gear.escape_methods & (1 << method)) == 0:
		return false
	if method in [Method.CUT, Method.OIL]:
		return true
	if method == Method.SLIP:
		if slip_floor_ratio() > 0.0 and slip_room() <= 0.000001:
			return false
		return minf(remaining_ratio(Method.STRUGGLE), state_ratio(Method.SLIP)) <= slip_threshold(action_dexterity(dexterity)) + 0.000000001
	return method == Method.STRUGGLE

func base_effort(attribute: int) -> float:
	return (4.0 + 2.0 * attribute) / (1.0 + 0.35 * (difficulty - 1))

func slip_stroke_effort(dexterity: int) -> float:
	return base_effort(action_dexterity(dexterity)) * (0.35 if state(Method.SLIP) == State.TIGHT else 0.65)
