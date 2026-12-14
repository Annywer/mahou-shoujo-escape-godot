extends RefCounted

const Body := preload("res://player/body_parts.gd")
const Binding := Body.Binding
const NAMES := ["无警戒", "低警戒", "中警戒", "高警戒"]
const INSPECTION_SECONDS := [240.0, 240.0, 180.0, 120.0]
const CUFFS := {
	&"wrist": Binding.Kind.HANDCUFFS,
	&"ankle": Binding.Kind.LEATHER_ANKLE_CUFFS,
	&"toes": Binding.Kind.TOE_CUFFS,
}
const BASE := [&"mouth", &"wrist", &"ankle", &"vagina_outer"]
const LOW_START_EXTRA := [&"above_elbow", &"below_elbow", &"above_knee", &"below_knee"]
const MEDIUM := [&"above_knee", &"below_knee", &"thigh_root", &"above_elbow", &"below_elbow"]
static var initial := 0
var value := 0
var tier: int:
	get: return tier_for(value)
var fit: float:
	get: return 1.2 + (value - 70) * 0.01 if tier == 3 else (1.0 if tier == 2 else 0.75)

static func tier_for(points: int) -> int:
	if points >= 70: return 3
	if points >= 40: return 2
	return int(points >= 20)

func change(delta: int) -> void:
	value = clampi(value + delta, 70 if value >= 70 else 0, 100)

func uniform_slots(body: Body) -> Array:
	var slots := BASE.duplicate()
	if tier == 2:
		slots.append_array(MEDIUM)
	elif tier == 3:
		slots.append_array([&"eyes", &"neck", &"nipples"])
		for limb in Body.LIMBS:
			for point in limb:
				if point not in BASE: slots.append(point)
		if value >= 90: slots.append(&"armbinder")
	if body.wearing_heels:
		slots.erase(&"toes")
	return slots

func fit_uniform_piece(body: Body, point: StringName) -> void:
	var kind := Binding.kind_for(point)
	var ratio := fit
	match point:
		&"wrist": kind = Binding.Kind.HANDCUFFS
		&"ankle":
			kind = Binding.Kind.LEATHER_ANKLE_CUFFS
			if tier >= 2: ratio = 1.5 if tier == 2 else 2.0
		&"mouth":
			if tier >= 2: kind = Binding.Kind.HARNESS_GAG
	body.equip_binding(point, kind, point == &"mouth" and tier == 3, tier == 3, tier == 2, tier == 3, ratio)

func apply_uniform(body: Body) -> void:
	# Only a fresh low-alert start uses the default wrist and ankle belts.
	# Recapture still fits the custody uniform one piece at a time.
	if tier == 1:
		for point in BASE + LOW_START_EXTRA:
			body.equip_binding(point, Binding.kind_for(point), false, false, false, false, Binding.FITTED_RATIO)
		return
	for point in uniform_slots(body):
		fit_uniform_piece(body, point)

func fit_trap_gear(body: Body, point: StringName) -> void:
	body.equip_binding(point, Binding.kind_for(point), false, true, tier == 2, tier == 3, fit)

func bind_trap(body: Body, rng: RandomNumberGenerator) -> void:
	# A full loadout can still be refastened. Preserve cuff types and never
	# replace a sleeve or reach through it to change a hidden piece.
	var vacant: Array[StringName] = []
	var occupied: Array[StringName] = []
	for point: StringName in Body.LIMBS[0] + Body.LIMBS[1]:
		if body.covered_by_armbinder(point) or (point == &"toes" and body.wearing_heels): continue
		var pool := occupied if body.is_worn(point) else vacant
		pool.append(point)
	for i in 2:
		var pool := vacant if not vacant.is_empty() else occupied
		if pool.is_empty(): break
		var j := pool.find(&"wrist")
		var site: StringName = pool.pop_at(j if j >= 0 else rng.randi_range(0,pool.size()-1))
		var current := body.binding_at(site)
		if current:
			body.equip_binding(site, current.kind, false, true, tier == 2, tier == 3, fit)
		else:
			fit_trap_gear(body,site)

func add_random(body: Body, rng: RandomNumberGenerator, drone: bool, lock_added := false) -> StringName:
	var pool: Array = Body.LIMBS[0] + Body.LIMBS[1]
	if tier >= 2: pool.append_array([&"vagina_outer", &"nipples"])
	if not drone:
		pool.append_array([&"mouth", &"neck"])
		if tier >= 2: pool.append(&"eyes")
		if value >= 90: pool.append(&"armbinder")
	var candidates := []
	for point in pool:
		if body.is_worn(point) or body.covered_by_armbinder(point) or (point == &"toes" and body.wearing_heels): continue
		candidates.append([point, Binding.kind_for(point)])
		if CUFFS.has(point) and (not drone or Binding.supports_advanced_belt(CUFFS[point])):
			candidates.append([point, CUFFS[point]])
	if candidates.is_empty(): return &""
	var choice: Array = candidates[rng.randi_range(0,candidates.size()-1)]
	var point: StringName = choice[0]
	var kind: int = choice[1]
	var variant_gag := false
	if point == &"mouth" and tier >= 2:
		variant_gag = tier == 3 or rng.randi_range(0,1) == 1
		if tier == 3 or not variant_gag: kind = Binding.Kind.HARNESS_GAG
	body.equip_binding(point, kind, variant_gag, lock_added or tier == 3, tier == 2, tier == 3, fit)
	return point if body.is_worn(point) else &""
