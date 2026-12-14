extends Node

const BuildMode := preload("res://factory/build_mode.gd")

const Contact := preload("res://player/body_contact.gd")
const Binding := preload("res://player/restraint.gd")
const HAND_ASSIST_MULTIPLIER := 2
const Balance := preload("res://player/balance_struggle.gd")
const Slip := preload("res://player/slip_practice.gd")
static var belt_preset := preload("res://player/belt_preset.gd").new()

# Each point has an ID, a label and optionally a list of more precise points.
const REGIONS := [
	{"name": "头颈", "groups": [
		{"name": "", "parts": [[&"eyes", "眼部"], [&"mouth", "口部"], [&"neck", "颈部"]]},
	]},
	{"name": "手胸", "groups": [
		{"name": "手臂", "parts": [
			[&"shoulder_left", "左肩"], [&"shoulder_right", "右肩"], [&"armbinder", "单手套"],
			[&"upper_arm", "大臂", [[&"upper_arm_top", "大臂上侧"], [&"mid_upper_arm", "大臂中部"], [&"above_elbow", "手肘上方"]]],
			[&"forearm", "小臂", [[&"below_elbow", "手肘下方"], [&"mid_forearm", "小臂中间"]]],
			[&"hand", "手部", [[&"wrist", "手腕"], [&"palm", "手掌"], [&"fingers", "手指"]]],
		]},
		{"name": "加固带", "parts": [[&"armbinder_upper_band", "大臂加固带"], [&"armbinder_wrist_band", "手腕加固带"]]},
	]},
	{"name": "臀腿", "groups": [
		{"name": "双腿", "parts": [
			[&"thigh", "大腿", [[&"thigh_root", "大腿根"], [&"mid_thigh", "大腿中部"], [&"above_knee", "膝盖上方"]]],
			[&"calf", "小腿", [[&"below_knee", "膝盖下方"], [&"mid_calf", "小腿中间"]]],
		]},
		{"name": "足部", "parts": [[&"ankle", "脚踝"], [&"sole", "脚掌"], [&"toes", "脚趾"], [&"footwear", "鞋履"]]},
	]},
	{"name": "敏感部位", "show_heading": false, "columns": 2, "groups": [
		{"name": "", "parts": [[&"nipples", "乳头"], [&"anus", "后庭"]]},
		{"name": "", "parts": [[&"vagina", "", [[&"vagina_outer", "小穴外"], [&"vagina_inner", "小穴内"]]]]},
	]},
]

signal equipment_changed
signal nipple_rings_changed(worn: bool)
signal binding_equipped(item: Binding)
signal struggle_tension(item: Binding, continuing: bool)
signal binding_notice(point: StringName, item: Binding, event: StringName)
# Structural changes already refresh durability through equipment_changed.
signal durability_changed
signal sensitivity_changed

const LIMBS := [
	[&"upper_arm_top", &"mid_upper_arm", &"above_elbow", &"below_elbow", &"mid_forearm", &"wrist", &"palm", &"fingers"],
	[&"thigh_root", &"mid_thigh", &"above_knee", &"below_knee", &"mid_calf", &"ankle", &"sole", &"toes"],
]
const ARM_COVERAGE := [&"mid_upper_arm", &"above_elbow", &"below_elbow", &"mid_forearm", &"wrist", &"palm", &"fingers"]
const BAND_SITES := {&"armbinder_upper_band": &"mid_upper_arm", &"armbinder_wrist_band": &"wrist"}
const SHOULDERS := [&"shoulder_left", &"shoulder_right"]
const Status := preload("res://player/status_effect.gd")
const FOOT_POINTS := [&"ankle", &"sole", &"toes"]
const ForefootEffects := {&"sole":Status.Id.SOLE,&"toes":Status.Id.TOES}

# Cosmetic accessory, independent of the restraint on the same site.
var nipple_rings := false:
	set(worn):
		if nipple_rings == worn:
			return
		nipple_rings = worn
		nipple_rings_changed.emit(worn)

var _slot_parents: Dictionary[StringName, StringName] = {}
var _worn: Dictionary[StringName, Binding] = {}
var active_gear: Dictionary[Binding, Binding.SensitiveEquipment] = {}
var _timed_gear: Dictionary[Binding, Binding.SensitiveEquipment] = {}
const Talents := preload("res://player/talent_build.gd")
const LOCAL_BELT_SITES := [&"thigh_root", &"sole"]
var _sensitivity: Dictionary[StringName, int] = {}

func _sensitivity_site(point: StringName) -> StringName:
	return &"vagina" if point in [&"vagina_outer", &"vagina_inner"] else point

func has_sensitivity(point: StringName) -> bool:
	return Talents.SENSITIVE_SITES.has(_sensitivity_site(point))

func sensitivity(point: StringName) -> int:
	return _sensitivity.get(_sensitivity_site(point), 0)

func set_sensitivity(point: StringName, value: int) -> void:
	var site := _sensitivity_site(point)
	var next_value := clampi(value, 0, Talents.SENSITIVITY_CAP)
	if not has_sensitivity(site) or sensitivity(site) == next_value:
		return
	_sensitivity[site] = next_value
	if site in LOCAL_BELT_SITES and is_worn(site):
		_sync_local_belt(site, binding_at(site))
	sensitivity_changed.emit()

# Trigger type is fixed while equipped. Only timed and combined effects tick at rest.
func _set_active_gear(item: Binding, gear: Binding.SensitiveEquipment) -> void:
	_timed_gear.erase(item)
	if not gear:
		active_gear.erase(item)
		return
	active_gear[item] = gear
	if gear.trigger != Binding.SensitiveEquipment.Trigger.PASSIVE:
		_timed_gear[item] = gear

func _sync_local_belt(site: StringName, item: Binding) -> void:
	if sensitivity(site) == 0:
		_set_active_gear(item, null)
	elif not active_gear.has(item):
		var effect: Binding.SensitiveEquipment = Binding.TYPES[Binding.Kind.CROTCH_BELT].gear.duplicate()
		effect.covered = [site]
		effect.stimulated = [site]
		effect.base_pleasure = 0.0
		_set_active_gear(item, effect)

func wears_tight_contact_belt() -> bool:
	var belt := binding_at(&"vagina_outer")
	if belt and belt.kind == Binding.Kind.CROTCH_BELT and belt.state() == Binding.State.TIGHT:
		return true
	for site: StringName in LOCAL_BELT_SITES:
		var item := binding_at(site)
		if item and active_gear.has(item) and item.state() == Binding.State.TIGHT:
			return true
	return false

func _pulse_damage(item: Binding) -> float:
	var gear := active_gear[item]
	var multiplier: float = Binding.SensitiveEquipment.STATE_MULTIPLIERS[item.state()]
	var amount := gear.base_pleasure
	for point in gear.stimulated:
		amount += sensitivity(point)
	return amount * multiplier

func stimulate(seconds: float, stamina_cost: float, receive: Callable) -> void:
	var sources := active_gear if stamina_cost > 0.0 else _timed_gear
	for item in sources:
		var n := sources[item].pulses(seconds, stamina_cost)
		if n > 0:
			var damage := _pulse_damage(item)
			for pulse in n:
				receive.call(damage)

func fall_stimulus() -> float:
	var total := 0.0
	for item in active_gear:
		var gear := active_gear[item]
		if gear.trigger != Binding.SensitiveEquipment.Trigger.TIMED:
			total += _pulse_damage(item)
	return total

var blindfold_level := 0
var stamina_cost_factor: float:
	get:
		var neck := binding_at(&"neck")
		return Binding.COLLAR_STAMINA_FACTORS[neck.state()] if neck and neck.family == Binding.Family.COLLAR else 1.0
var action_time_factor: float:
	get: return 1.0 + 0.4 * blindfold_level
var pleasure_factor: float:
	get: return 1.0 + 0.15 * blindfold_level
var fall_factor: float:
	get: return 1.0 + 0.5 * blindfold_level
var wearing_heels: bool:
	get: return is_worn(&"footwear")
var can_hold_with_toes: bool:
	get: return forefoot_binding_count == 0 and not wearing_heels

var active_effects: Array[int] = []
var restraint_count := 0
var impairment_sources := 0
var leg_impairment := 0
var arm_impairment := 0
var arm_grade := 0
var hands_bound := false
var palm_finger_count := 0
var forefoot_binding_count := 0
var feet_bound := false
var ankles_together := false
var ankles_only := false
var fully_bound := false

func _ready() -> void:
	for region in REGIONS:
		for group in region.groups:
			for part in group.parts:
				if part.size() > 2:
					for leaf in part[2]:
						_slot_parents[leaf[0]] = part[0]
				else:
					_slot_parents[part[0]] = &""

func has_bindings() -> bool:
	return not _worn.is_empty()

func is_worn(slot: StringName) -> bool:
	return _worn.has(slot)

func covered_by_armbinder(slot: StringName) -> bool:
	return is_worn(&"armbinder") and slot in ARM_COVERAGE

func in_armbinder_contest(slot: StringName) -> bool:
	return is_worn(&"armbinder") and (slot == &"armbinder" or slot in ARM_COVERAGE or slot in BAND_SITES)

# A lock at the current strength floor makes a site ineligible until strength changes.
func arm_struggle_choices(strength_at: Callable) -> Dictionary[StringName, float]:
	var rivals: Dictionary[StringName, float] = {}
	if not is_worn(&"armbinder"):
		return rivals
	for point: StringName in [&"armbinder"] + ARM_COVERAGE + BAND_SITES.keys():
		var item := binding_at(point)
		if item and allows_active(item, Binding.Method.STRUGGLE) and item.struggle_damage_limit(strength_at.call(point)) > 0.0:
			rivals[point] = item.remaining_ratio(Binding.Method.STRUGGLE)
	return rivals

func arm_struggle_factor(slot: StringName, strength_at: Callable) -> float:
	if not in_armbinder_contest(slot):
		return 1.0
	return arm_choice_factor(slot, arm_struggle_choices(strength_at))

func arm_choice_factor(slot: StringName, choices: Dictionary[StringName, float]) -> float:
	if not choices.has(slot) or not is_equal_approx(choices[slot], choices.values().max()):
		return 0.0
	var blocked_sites := {}
	for point in ARM_COVERAGE + BAND_SITES.keys():
		if is_worn(point) and not choices.has(point):
			blocked_sites[BAND_SITES.get(point, point)] = true
	return maxf(0.0, 1.0 - 0.2 * blocked_sites.size()) * reinforcement_damage_factor(slot)

func reinforcement_damage_factor(slot: StringName) -> float:
	for band in BAND_SITES:
		if is_worn(band) and (band == slot or BAND_SITES[band] == slot):
			return 0.5
	return 1.0

func sleeve_allows_slip_attempt(sleeve: Binding) -> bool:
	if _failing(sleeve):
		return true
	for point in SHOULDERS:
		var strap := binding_at(point)
		if not strap or _failing(strap):
			return true
	return false

func _failing(item: Binding) -> bool:
	return item.state() == Binding.State.FAILING or item.state(Binding.Method.SLIP) == Binding.State.FAILING

func contact_profile(point: StringName) -> StringName:
	point = BAND_SITES.get(point, point)
	match point:
		&"armbinder": return &"forearm"
		&"eyes", &"mouth", &"neck": return &"head"
		&"ankle", &"sole", &"toes", &"footwear": return &"foot"
	if Contact.PROFILES.has(point):
		return point
	var parent: StringName = _slot_parents.get(point, &"")
	return parent if Contact.PROFILES.has(parent) else &""

func standard_slot(slot: StringName) -> bool:
	return _slot_parents.has(slot)

func binding_at(slot: StringName) -> Binding:
	return _worn.get(slot)

func harness_secures_blindfold(item: Binding) -> bool:
	if item.kind != Binding.Kind.BLINDFOLD:
		return false
	var mouth := binding_at(&"mouth")
	return mouth != null and mouth.kind == Binding.Kind.HARNESS_GAG

func other_restraint_levels(point: StringName) -> int:
	var region := contact_profile(point)
	var total := 0
	for slot in _worn:
		var item := binding_at(slot)
		if slot != point and slot not in [&"footwear", &"armbinder"] and not item.gear and contact_profile(slot) == region:
			total += item.difficulty
	return total

func allows_active(item: Binding, method: Binding.Method, dexterity := 0) -> bool:
	if method == Binding.Method.STRUGGLE and item.gear and item.gear.struggle_requires_palm_and_fingers and palm_finger_count > 0:
		return false
	if method == Binding.Method.SLIP and item.is_sleeve and not sleeve_allows_slip_attempt(item):
		return false
	return item.allows(method, dexterity)

func sample_kinds(slot: StringName) -> Array:
	if not standard_slot(slot) or slot == &"vagina_inner" or slot in SHOULDERS or slot in BAND_SITES:
		return []
	if slot == &"armbinder":
		return [Binding.Kind.ARMBINDER, Binding.Kind.REINFORCED_ARMBINDER]
	if slot == &"wrist":
		return [Binding.Kind.BELT, Binding.Kind.HANDCUFFS]
	if slot == &"ankle":
		return [Binding.Kind.BELT, Binding.Kind.LEATHER_ANKLE_CUFFS]
	if slot == &"toes":
		return [Binding.Kind.FINE_BELT, Binding.Kind.TOE_CUFFS]
	if slot == &"mouth":
		return [Binding.Kind.BALL_GAG, Binding.Kind.HARNESS_GAG]
	return [Binding.kind_for(slot)]

func sample_options(slot: StringName) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for kind in sample_kinds(slot):
		var template: Dictionary = Binding.TYPES[kind]
		options.append({"kind": kind, "advanced": false, "dildo_gag": false, "name": template.name})
		if Binding.supports_advanced_belt(kind):
			options.append({"kind": kind, "advanced": true, "dildo_gag": false, "name": Binding.belt_name(kind, true)})
		if template.has("dildo_name"):
			options.append({"kind": kind, "advanced": false, "dildo_gag": true, "name": template.dildo_name})
	return options

func restraint_total() -> int:
	var items := {}
	for point in _worn:
		if point != &"footwear" and point != &"shoulder_right":
			items[_worn[point]] = true
	return items.size()

# Track locked sites separately from the item count, including lockable footwear.
func inspection_locks() -> Dictionary[StringName, bool]:
	var locks: Dictionary[StringName, bool] = {}
	for point in _worn:
		var item := _worn[point]
		if not item.gear or point == item.gear.covered[0]:
			locks[point] = item.has_lock
	return locks

# Keep a detached copy. A later cut can destroy both durability tracks on the live item.
func inspection_snapshot() -> Dictionary[StringName, Binding]:
	var snapshot: Dictionary[StringName, Binding] = {}
	for point in _worn:
		var item := _worn[point]
		if point == &"footwear" or (item.gear and point != item.gear.covered[0]):
			continue
		var saved := Binding.new(item.kind, item._practice_level, item.advanced)
		saved.navy = item.navy
		saved.dildo_gag = item.dildo_gag
		saved.has_lock = item.has_lock
		saved.max_durability = item.max_durability
		saved.durability = item.durability
		saved.slip_max_durability = item.slip_max_durability
		saved.slip_durability = item.slip_durability
		saved.oiled_slips = item.oiled_slips
		snapshot[point] = saved
	return snapshot

# The inspection consumes this snapshot and records a fresh one after punishment.
func restore_missing(snapshot: Dictionary[StringName, Binding]) -> void:
	var restored: Array[StringName] = []
	# Sleeves must be in place before their independent straps and bands.
	var points := snapshot.keys()
	if snapshot.has(&"armbinder"):
		points.erase(&"armbinder")
		points.push_front(&"armbinder")
	for point in points:
		if point == &"toes" and wearing_heels:
			continue
		var saved := snapshot[point]
		var current := binding_at(point)
		if current:
			if current.kind == saved.kind:
				continue
			_erase_equipment(point)
		if _install_binding(point, saved):
			restored.append(point)
	if restored.is_empty():
		return
	var sleeve := binding_at(&"armbinder")
	if sleeve:
		sleeve.reinforcements.clear()
		for band in BAND_SITES:
			if is_worn(band):
				sleeve.reinforcements.append(binding_at(band))
	_refresh_equipment()
	for point in restored:
		if point != &"shoulder_right":
			binding_equipped.emit(snapshot[point])
			binding_notice.emit(point, snapshot[point], &"restored")

func reinforce_all() -> void:
	var seen := {}
	for item in _worn.values():
		if seen.has(item): continue
		seen[item] = true
		item.receive_escape_damage(-0.2 * item.initial_for(Binding.Method.STRUGGLE), Binding.Method.STRUGGLE, true)
		if item.lockable: item.has_lock = true
	_refresh_equipment()

func apply_belt_preset(advanced: bool) -> void:
	if not BuildMode.allows_tools(): return
	belt_preset.set_black(advanced)
	for slot in _worn:
		var item := _worn[slot]
		if not item.gear or slot == item.gear.covered[0]:
			item.advanced = advanced
	equipment_changed.emit()

func set_navy_belts(enabled: bool) -> void:
	if not BuildMode.allows_tools(): return
	belt_preset.set_navy(enabled)
	for item in _worn.values():
		item.navy = enabled
	equipment_changed.emit()

func set_sample_worn(slot: StringName, worn: bool, kind := -1, dildo_gag := false, advanced := belt_preset.black) -> void:
	if not BuildMode.allows_tools(): return
	if covered_by_armbinder(slot):
		return
	if worn:
		equip_binding(slot, kind, dildo_gag, false, advanced, belt_preset.navy)
	else:
		_remove_binding(slot)

func equip_binding(slot: StringName, kind := -1, dildo_gag := false, locked := false, advanced := false, navy := false, fit := 0.0) -> void:
	if (covered_by_armbinder(slot) and fit <= 0.0) or (slot == &"toes" and wearing_heels):
		return
	var current := binding_at(slot)
	if current and kind == -1 and fit <= 0.0:
		return
	var desired := Binding.kind_for(slot) if kind == -1 else kind as Binding.Kind
	if not sample_kinds(slot).has(desired) or (dildo_gag and not Binding.TYPES[desired].has("dildo_name")):
		return
	if current and fit > 0.0:
		_erase_equipment(slot, &"")
		current = null
	if current and current.kind == desired:
		var want_advanced := advanced and Binding.supports_advanced_belt(desired)
		if current.dildo_gag != dildo_gag or current.advanced != want_advanced or current.navy != navy:
			current.navy = navy
			current.dildo_gag = dildo_gag
			current.advanced = want_advanced
			equipment_changed.emit()
		return
	var level := 0
	if fit > 0.0 and not Binding.supports_advanced_belt(desired) and Binding.TYPES[desired].level > 0:
		level = 4 if navy else (3 if advanced else 2)
	var item := Binding.new(desired, level, advanced)
	item.navy = navy
	if fit > 0.0: item.set_fit(fit)
	item.dildo_gag = dildo_gag
	if item.is_sleeve:
		if current:
			_erase_equipment(slot)
		if desired == Binding.Kind.REINFORCED_ARMBINDER:
			for band in BAND_SITES:
				var belt := Binding.new(Binding.Kind.REINFORCEMENT_BELT, item.level)
				belt.has_lock = locked
				_worn[band] = belt
				item.reinforcements.append(belt)
		for shoulder in SHOULDERS:
			var strap := Binding.new(Binding.Kind.SHOULDER_STRAP, level)
			strap.has_lock = locked
			if fit > 0.0: strap.set_fit(fit)
			_worn[shoulder] = strap
	if desired == Binding.Kind.HIGH_HEELS:
		_erase_equipment(&"toes")
		_erase_equipment(&"sole")
	if locked and item.lockable:
		item.has_lock = true
	if not _install_binding(slot, item):
		return
	_refresh_equipment()
	binding_equipped.emit(item)
	binding_notice.emit(slot, item, &"equipped")

func _install_binding(slot: StringName, item: Binding) -> bool:
	if item.gear:
		for point in item.gear.covered:
			if is_worn(point):
				return false
		for point in item.gear.covered:
			_worn[point] = item
		_set_active_gear(item, item.gear)
	else:
		_worn[slot] = item
		if slot in LOCAL_BELT_SITES:
			_sync_local_belt(slot, item)
		elif slot == &"nipples" and item.kind == Binding.Kind.BELT:
			var chest := Binding.SensitiveEquipment.new()
			chest.stimulated.assign([slot])
			_set_active_gear(item, chest)
	return true

func add_lock(slot: StringName) -> bool:
	var item := binding_at(slot)
	if covered_by_armbinder(slot) or not item or not item.lockable or item.has_lock:
		return false
	item.has_lock = true
	equipment_changed.emit()
	binding_notice.emit(slot, item, &"locked")
	return true

func unlock(slot: StringName) -> bool:
	var item := binding_at(slot)
	if not item or not item.has_lock:
		return false
	item.has_lock = false
	if item.family == Binding.Family.CUFF:
		return _remove_binding(slot, &"unlocked_removed")
	equipment_changed.emit()
	binding_notice.emit(slot, item, &"unlocked")
	return true

func take_off(slot: StringName) -> bool:
	var item := binding_at(slot)
	if not item or item.has_lock:
		return false
	return _remove_binding(slot)

func _remove_binding(slot: StringName, event := &"removed") -> bool:
	if not _erase_equipment(slot, event):
		return false
	_refresh_equipment()
	return true

func _erase_equipment(slot: StringName, event := &"removed") -> bool:
	var item := binding_at(slot)
	if not item:
		return false
	if slot in BAND_SITES:
		var sleeve := binding_at(&"armbinder")
		if sleeve:
			sleeve.reinforcements.erase(item)
	if item.is_sleeve or item.kind == Binding.Kind.SHOULDER_STRAP:
		for shoulder in SHOULDERS:
			_worn.erase(shoulder)
		if item.is_sleeve:
			for band in BAND_SITES:
				_worn.erase(band)
			item.reinforcements.clear()
			_worn.erase(slot)
	else:
		_set_active_gear(item, null)
		if item.gear:
			for point in item.gear.covered:
				_worn.erase(point)
		else:
			_worn.erase(slot)
	if event != &"":
		binding_notice.emit(slot, item, event)
	return true

func occupied_neighbors(slot: StringName, method := Binding.Method.STRUGGLE) -> Array[StringName]:
	var result: Array[StringName] = []
	if method == Binding.Method.STRUGGLE and is_worn(&"armbinder"):
		if slot == &"armbinder":
			for point in LIMBS[0] + BAND_SITES.keys():
				if is_worn(point):
					result.append(point)
			return result
		if slot in LIMBS[0] or slot in BAND_SITES:
			result.append(&"armbinder")
	if slot == &"footwear":
		for point: StringName in FOOT_POINTS:
			if is_worn(point):
				result.append(point)
		return result
	if slot in FOOT_POINTS and wearing_heels:
		result.append(&"footwear")
	for chain: Array in LIMBS:
		var site: StringName = BAND_SITES.get(slot, slot)
		var index := chain.find(site)
		if index < 0:
			continue
		for i in range(maxi(0, index - 2), mini(chain.size(), index + 3)):
			if chain[i] != slot and is_worn(chain[i]):
				result.append(chain[i])
			for band in BAND_SITES:
				if band != slot and is_worn(band) and BAND_SITES[band] == chain[i]:
					result.append(band)
		break
	return result

func _escape_divisor(adjacent: Array[StringName]) -> int:
	# The outer sleeve costs one extra even when it is the only neighbor.
	if &"armbinder" in adjacent:
		return maxi(adjacent.size() - 1, 1) + 1
	return maxi(adjacent.size(), 1)

func _struggle_factor(target: Binding, hand_assisted: bool) -> float:
	var power := 1.5 if get_parent().strength >= 10 else 1.0
	if target.has_lock:
		return 0.5 * power if target.family == Binding.Family.LEATHER else power
	return power * (HAND_ASSIST_MULTIPLIER if hand_assisted else 1.0)

func resolve_escape(slot: StringName, method: Binding.Method, strength_at: Callable, dexterity_at: Callable, round_result: Balance, slip_grade: Slip.Grade, hand_assisted: bool) -> bool:
	var target := binding_at(slot)
	var dexterity: int = dexterity_at.call(slot)
	if not target or not allows_active(target, method, dexterity) or (method == Binding.Method.SLIP and target.state(method) >= Binding.State.LOOSE):
		return false
	var adjacent := occupied_neighbors(slot, method)
	var divisor := _escape_divisor(adjacent)
	var limit := INF
	var loss: float
	if method == Binding.Method.STRUGGLE and round_result:
		limit = target.struggle_damage_limit(strength_at.call(slot))
		if limit <= 0.0:
			return false
		loss = round_result.zone_damage(divisor) * _struggle_factor(target, hand_assisted) * arm_struggle_factor(slot, strength_at)
		loss = minf(loss, minf(limit, target.max_durability))
		if loss <= 0.0:
			return true
		round_result.result_damage += loss
	elif method == Binding.Method.SLIP:
		loss = Slip.damage_for(slip_grade, target.slip_stroke_effort(dexterity) / divisor)
		if slip_grade != Slip.Grade.CLEAN:
			if loss < 0.0:
				target.receive_escape_damage(loss, method, true)
				_finish_durability_change()
			return true
	else:
		return false
	var direct := loss * (0.5 if method == Binding.Method.SLIP and harness_secures_blindfold(target) else 1.0)
	_apply_escape_wear(slot, method, direct, loss, limit, adjacent, strength_at, dexterity_at, true)
	if method == Binding.Method.STRUGGLE and direct > 0.0:
		struggle_tension.emit(target, false)
	return true

# Returns the funded action time actually used, including a partial final tick.
func advance_loose_escape(slot: StringName, method: Binding.Method, strength_at: Callable, dexterity_at: Callable, seconds: float, hand_assisted: bool, oiled: bool, first_tick: bool) -> float:
	var target := binding_at(slot)
	var dexterity: int = dexterity_at.call(slot)
	if not target or seconds <= 0.0 or not allows_active(target, method, dexterity) or target.state(method) < Binding.State.LOOSE:
		return 0.0
	var adjacent := occupied_neighbors(slot, method)
	var struggle := method == Binding.Method.STRUGGLE
	var attribute: int = strength_at.call(slot) if struggle else target.action_dexterity(dexterity)
	var limit := target.struggle_damage_limit(attribute) if struggle else INF
	var direct_factor := 1.0
	var rate := target.base_effort(attribute) / _escape_divisor(adjacent)
	if struggle:
		rate *= _struggle_factor(target, hand_assisted) * arm_struggle_factor(slot, strength_at)
		if rate <= 0.0:
			return seconds
	else:
		direct_factor = (2.0 if oiled else 1.0) * (0.5 if harness_secures_blindfold(target) else 1.0)
		rate *= direct_factor
	var remaining := target.remaining_for(method)
	var cap := minf(remaining, limit) if struggle else target.slip_room()
	if struggle and is_inf(limit) and target.has_slip_track and target.slip_floor_ratio() <= 0.0:
		cap = minf(cap, target.slip_max_durability * Binding.STRUGGLE_SCALE)
	# Integrate rate * (1.5 - remaining / initial) over this frame.
	var initial := target.initial_for(method)
	var headroom := 1.5 * initial - remaining
	var until_cap := initial / rate * log(1.0 + cap / headroom)
	var used := minf(seconds, until_cap)
	var damage := cap if used >= until_cap else headroom * (exp(rate * used / initial) - 1.0)
	if oiled and first_tick and damage > 0.0:
		target.oiled_slips -= 1
	_apply_escape_wear(slot, method, damage, damage / direct_factor, limit, adjacent, strength_at, dexterity_at, false)
	if struggle and damage > 0.0:
		struggle_tension.emit(target, not first_tick)
	return used

func _apply_escape_wear(slot: StringName, method: Binding.Method, damage: float, linked_damage: float, limit: float, adjacent: Array[StringName], strength_at: Callable, dexterity_at: Callable, apply_oil: bool) -> void:
	var target := binding_at(slot)
	var spread := linked_damage / maxi(adjacent.size(), 1) if method == Binding.Method.STRUGGLE else linked_damage
	# Snapshot each neighbor's reach before removal can change hand restrictions.
	var affected: Array[StringName] = []
	for neighbor in adjacent:
		if binding_at(neighbor).allows(method, dexterity_at.call(neighbor)):
			affected.append(neighbor)
	target.receive_escape_damage(damage, method, apply_oil)
	var removed := is_inf(limit) and target.released_by(method)
	var event := &"slipped" if method == Binding.Method.SLIP else &"escaped"
	if removed:
		_erase_equipment(slot, event)
	for neighbor in affected:
		var item := binding_at(neighbor)
		if not item:
			continue
		var neighbor_limit := item.struggle_damage_limit(strength_at.call(neighbor)) if method == Binding.Method.STRUGGLE and item.has_lock else INF
		var received := minf(spread, neighbor_limit)
		if received <= 0.0:
			continue
		item.receive_escape_damage(received, method, false)
		if is_inf(neighbor_limit) and item.released_by(method):
			_erase_equipment(neighbor, event)
			removed = true
	_finish_durability_change(removed)

func apply_tool(slot: StringName, method: Binding.Method, fraction: float, reach_anywhere := false) -> void:
	var binding := binding_at(slot)
	if (not reach_anywhere and covered_by_armbinder(slot)) or method not in [Binding.Method.CUT, Binding.Method.OIL] or not binding or not binding.allows(method):
		return
	var cut := method == Binding.Method.CUT
	var removed := binding.apply_tool(method, fraction) and _erase_equipment(slot, &"severed" if cut else &"slipped")
	if not removed:
		binding_notice.emit(slot, binding, &"cut" if cut else &"oiled")
	_finish_durability_change(removed)

func _ankles_drawn_together() -> bool:
	var ankle := binding_at(&"ankle")
	if not ankle:
		return false
	return ankle.kind != Binding.Kind.LEATHER_ANKLE_CUFFS or ankle.durability > ankle.initial_for(Binding.Method.STRUGGLE)

func _finish_durability_change(removed := false) -> void:
	if removed or ankles_together != _ankles_drawn_together():
		_refresh_equipment()
	else:
		durability_changed.emit()

func _refresh_equipment() -> void:
	var blindfold := binding_at(&"eyes")
	blindfold_level = blindfold.level if blindfold else 0
	var thigh := false
	var calf := false
	var upper_arm := is_worn(&"armbinder")
	var forearm := upper_arm
	hands_bound = upper_arm
	restraint_count = 0
	for point in _worn:
		if point != &"footwear" and point not in SHOULDERS and not _worn[point].gear:
			restraint_count += 1
		match _slot_parents[point]:
			&"thigh": thigh = true
			&"calf": calf = true
			&"upper_arm": upper_arm = true
			&"forearm": forearm = true
			&"hand": hands_bound = true
	var ankle := binding_at(&"ankle")
	var cuffed := ankle != null and ankle.kind == Binding.Kind.LEATHER_ANKLE_CUFFS
	ankles_together = _ankles_drawn_together()
	impairment_sources = int(thigh) + int(calf or cuffed) + int(upper_arm) + int(forearm)
	forefoot_binding_count = int(is_worn(&"sole")) + int(is_worn(&"toes"))
	feet_bound = ankles_together or forefoot_binding_count > 0
	ankles_only = ankles_together and forefoot_binding_count == 0
	leg_impairment = 2 if calf or cuffed else int(thigh)
	palm_finger_count = 2 if is_worn(&"armbinder") else int(is_worn(&"palm")) + int(is_worn(&"fingers"))
	arm_impairment = 2 if forearm else int(upper_arm)
	arm_grade = arm_impairment
	if hands_bound:
		arm_grade = 3 if forearm else 2
	fully_bound = feet_bound and thigh and calf
	_rebuild_effects()
	equipment_changed.emit()

func leg_grade() -> int:
	return 3 if fully_bound else leg_impairment

func impairment_at(point: StringName) -> int:
	match contact_profile(point):
		&"upper_arm", &"forearm", &"hand", &"shoulder_left", &"shoulder_right": return arm_grade
		&"thigh", &"calf", &"foot": return leg_grade()
	return 0

func movement_penalty(walking: bool) -> int:
	var foot_penalty := 0
	if feet_bound:
		foot_penalty = 3 if walking else 2
	return maxi(leg_impairment, foot_penalty) + int(fully_bound)

func _rebuild_effects() -> void:
	active_effects.clear()
	if blindfold_level > 0:
		active_effects.append(Status.Id.BLINDFOLD)
	if is_worn(&"mouth"):
		active_effects.append(Status.Id.GAG)
		active_effects.append(Status.Id.INTERFERENCE)
	if leg_impairment > 0:
		active_effects.append(Status.Id.LEG_HIGH if leg_impairment==2 else Status.Id.LEG_LOW)
	if ankles_together:
		active_effects.append(Status.Id.ANKLE)
	for slot in ForefootEffects:
		if is_worn(slot):
			active_effects.append(ForefootEffects[slot])
	if fully_bound:
		active_effects.append(Status.Id.LEGS_BOUND)
	if arm_impairment > 0:
		active_effects.append(Status.Id.ARM_HIGH if arm_impairment==2 else Status.Id.ARM_LOW)
	if is_worn(&"wrist") or covered_by_armbinder(&"wrist"):
		active_effects.append(Status.Id.WRIST)
	if is_worn(&"palm") or covered_by_armbinder(&"palm"):
		active_effects.append(Status.Id.PALM)
	if is_worn(&"fingers") or covered_by_armbinder(&"fingers"):
		active_effects.append(Status.Id.FINGERS)
	if arm_grade == 3:
		active_effects.append(Status.Id.ARMS_BOUND)
