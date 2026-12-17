extends "res://tools/verify_touch.gd"

const Slots := preload("res://factory/save_slots.gd")
const Alert := preload("res://factory/alert_rules.gd")
const Binding := State.Binding
const Motor := Binding.Motor

func _rolls(traps, size: int) -> void:
	var counts := PackedInt32Array()
	counts.resize(traps.Kind.size())
	traps.contact_rng.seed = 303
	for i in 30000: counts[traps._roll_kind()] += 1
	print("SAMPLE ", size, " ", counts)
	for i in counts.size():
		check(absf(counts[i] - 30000.0/size) < 300 if i < size else counts[i] == 0, "uniform contact roll " + str(i))

func _stimulus() -> void:
	var alert := Alert.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 399
	var seen := {}
	for i in 72:
		var body := Alert.Body.new()
		root.add_child(body)
		body.primary_family = Binding.Family.ROPE if i%2 else Binding.Family.LEATHER
		alert.value = [0,20,40,70][i/2%4]
		alert.stimulus_trap(body,rng)
		var first := body._worn.duplicate()
		var total := int(body.nipple_rings) + int(body.is_worn(body.chest_belt_slot())) + int(body.is_worn(&"vagina_outer")) + body.egg_slots().size()
		check(total == 2, "two compatible devices even without a front tie")
		for item in first.values(): seen[item.kind] = true
		for j in 3: alert.stimulus_trap(body,rng)
		check(body.nipple_rings and body.egg_slots().size() == 3, "fill remaining accessory slots")
		for item in first.values():
			check(item in body._worn.values() or (item.kind == Binding.Kind.TENSION_RING and body.motor != null), "only passive rings can be upgraded")
		body.free()
	check(seen.size() == 6 and seen.has_all(Binding.CROTCH_KINDS), "both materials, chest wrap, ring variants and egg")

func _step(stage, kind: int) -> void:
	var traps = stage.traps
	var key = next_plate(traps,kind)
	check(key != null, "live plate")
	if key == null: return
	var start: Vector2 = stage.player.global_position
	stage.player.global_position = Vector2(key)*traps.GRID
	traps._physics_process(0.0)
	check(traps.spent.has(key) and traps._flash_kind == kind, "contact resolves once")
	var after: int = traps.contact_rng.state
	traps._physics_process(0.0)
	check(after == traps.contact_rng.state, "no reroll while standing")
	stage.player.global_position = start

func _scan_plates(stage) -> Vector2i:
	var traps = stage.traps
	var survey = stage.perception
	var sight = survey.sight
	var near_key := Vector2i((stage.player.global_position / traps.GRID).round())
	var used := near_key + Vector2i.DOWN
	var far_key = traps.plates.keys().filter(func(k):return not traps.spent.has(k) and not sight.view().has_point(Vector2(k)*traps.GRID))[0]
	traps.plates[near_key] = traps.UNROLLED
	traps.plates[used] = traps.UNROLLED
	traps.spent[used] = true
	var state: int = traps.contact_rng.state
	survey.on_spell_cast(stage.player.PERCEPTION,survey.Spell.Result.FAILED,survey.Spell.Method.HANDS)
	check(traps.revealed.is_empty(), "failed perception keeps traps hidden")
	survey.on_spell_cast(stage.player.PERCEPTION,survey.Spell.Result.SUCCESS,survey.Spell.Method.HANDS)
	check(traps.revealed.has(near_key) and not traps.revealed.has(used) and not traps.revealed.has(far_key), "only exposed live plates revealed")
	check(traps.reveal(sight) == 0 and traps.contact_rng.state == state, "scan neither repeats discoveries nor rolls effects")
	return near_key

func _attack_seed(success: bool) -> int:
	var rng := RandomNumberGenerator.new()
	for i in 100:
		rng.seed = i
		if (rng.randf() < 0.25) == success: return i
	return -1

func _combat(stage) -> void:
	var e = stage.get_node("PatrolEncounter")
	var p = stage.player
	var drone = e._spawn(e.Patrol.Kind.DRONE)
	var box = e._spawn(e.Patrol.Kind.BOX)
	var ring = p.body.motor
	var egg = p.body.binding_at(&"egg_1").motor
	ring.switch_mode(Motor.Mode.LOW)
	egg.switch_mode(Motor.Mode.MEDIUM)
	drone.begin_chase()
	box.begin_chase()
	var before: float = p.stamina
	var stock: int = drone.stock
	e.rng.seed = _attack_seed(true)
	drone._drone_action()
	check(p.stamina == before and drone.stock == stock and ring.drive_tier == 1 and egg.drive_tier == 2, "drone replaces attack")
	p._advance_vibration(0.2)
	check(ring.running and egg.running and ring.charge < ring.capacity, "combat uses power")
	e.rng.seed = _attack_seed(true)
	box.attack_wait = 0
	box._box_action(0.01)
	box._box_action(0.1)
	check(box._box_remote and p.stamina == before and ring.drive_tier == 2, "box skips entire interval")
	var saved := State.capture(stage)
	check(saved.shift.units.any(func(row):return row._box_remote), "saved box interval")
	check(saved.actor.wear[&"nipples"].motor.combat_tier == 2, "saved combat tier")
	box.attack_wait = 0
	var state: int = e.rng.state
	box._box_action(0.1)
	check(p.stamina < before and not box._box_remote and e.rng.state == state, "high cap leaves regular hit")
	drone.disengage()
	e._physics_process(0.0)
	check(ring.continuous, "second pursuer keeps combat active")
	box.disengage()
	e._physics_process(0.0)
	check(not ring.continuous and ring.drive_tier == 0 and egg.drive_tier == 1, "restore after last pursuer")
	e.rng.seed = _attack_seed(false)
	drone.begin_chase()
	before = p.stamina
	drone._drone_action()
	check(p.stamina < before and not ring.continuous, "failed roll uses normal attack")
	ring.charge = 0
	egg.charge = 2
	e.damage_player(p.stamina + 1.0)
	e._physics_process(0.0)
	check(e._recovering and ring.charge == ring.capacity and egg.charge == egg.capacity, "defeat recharge")
	box.global_position = p.global_position
	e._start_escort(box)
	e._advance_escort(0.0)
	check(e.is_towing(), "escort pickup")
	egg.charge = 1
	e._route.clear()
	e._route.append({"at":box.global_position})
	e._advance_escort(0.0)
	check(e._stage == e.Transfer.FITTING and egg.charge == egg.capacity, "charge again on arrival")

func _sustained() -> void:
	var motor := Motor.new(4)
	motor.switch_mode(Motor.Mode.LOW)
	motor.raise_in_combat()
	motor.advance(95.0, func(_band): pass, func(): pass)
	check(motor.running and motor.drive_tier == 1 and motor.charge < motor.capacity, "no idle gap across a cycle")
	motor.set_overdrive(true)
	var saved := Motor.new(4)
	saved.restore(motor.snapshot())
	saved.set_overdrive(false)
	check(saved.running and saved.drive_tier == 1, "combat resumes under expired overdrive")
	motor.end_combat()
	check(motor.running and motor.drive_tier == 2 and motor.combat_tier == -1, "overdrive survives last pursuer")
	motor.set_overdrive(false)
	check(not motor.continuous and motor.drive_tier == 0, "original setting after both effects")

func run() -> void:
	_sustained()
	_stimulus()
	change_scene_to_file(Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var stage = current_scene
	var p = stage.player
	var traps = stage.traps
	check(not p.has_motors() and traps.plates.values().all(func(n):return n == -1), "unassigned plates")
	_rolls(traps,5)
	p.body.equip_binding(&"nipples", Binding.Kind.VIBRATION_RING)
	p.body.equip_egg(&"anus_inner")
	_rolls(traps,6)
	var ring = p.body.motor
	var egg = p.body.binding_at(&"egg_1").motor
	ring.charge = 0
	egg.respond_to_remote(true)
	_step(stage,traps.Kind.VIBRATION)
	check(ring.running and egg.running and ring.drive_tier == 2 and ring.charge == ring.capacity, "override empty and disabled devices")
	p._advance_vibration(2.5)
	check(p.overdrive_left == 57.5 and egg.charge == egg.capacity and ring.charge == ring.capacity, "overdrive without drain")
	for device in [ring, egg]:
		check(device.clip >= Motor.Mode.HIGH * Motor.clips_per_tier() and device.clip < Motor.Library.CLIPS.size(), "overdrive high clip")
	_step(stage,traps.Kind.VIBRATION)
	check(p.overdrive_left == 60, "refresh instead of stacking")
	p._advance_vibration(0.5)
	var revealed := _scan_plates(stage)
	var data := State.capture(stage)
	var playing := [ring.clip, egg.clip]
	var untouched = traps.plates.keys().filter(func(k):return not traps.spent.has(k))[0]
	data.world.traps[untouched] = traps.Kind.HEELS
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))), "load overdrive")
	await scene_changed
	await physics_frame
	stage = current_scene
	p = stage.player
	check(stage.traps.revealed.has(revealed), "retain scanned plate on reload")
	ring = p.body.motor
	egg = p.body.binding_at(&"egg_1").motor
	check([ring.clip, egg.clip] == playing, "same overdrive clips after load")
	check(absf(p.overdrive_left-59.5)<0.1 and ring.running and egg.running and ring.elapsed>=500, "saved duration and clip")
	check(not p.apply_remote(true,stage.drop_rng) and ring.running, "no remote shutdown during overdrive")
	var strip = stage.get_node("Overlay/Location/BodyInspector").effects
	strip._refresh()
	check(strip.buttons[strip.Id.OVERDRIVE].visible, "overdrive status shown after load")
	strip._hover(strip.Id.OVERDRIVE, true)
	check(strip.caption.text.contains("震动装备") and strip.caption.text.contains("不耗电"), "overdrive caption names affected equipment")
	strip._hover(strip.Id.OVERDRIVE, false)
	p._advance_vibration(p.overdrive_left-0.05)
	check(ring.running and egg.running and ring.charge == ring.capacity and egg.charge == egg.capacity, "full final second")
	p._advance_vibration(0.05)
	check(p.overdrive_left == 0 and not ring.overdrive and egg.switched_off and not egg.running, "restore shutoff after trap")
	strip._refresh()
	check(not strip.buttons[strip.Id.OVERDRIVE].visible, "status removed after expiry")
	_step(stage,stage.traps.Kind.MARK)
	check(p.pleasure.mark_left > 0.0 and not p.body.wearing_heels, "old plate kind ignored on load")
	p.body.take_off(&"egg_1")
	p.body.equip_egg(&"vagina_inner")
	_combat(stage)
	unload_current_scene()
	await create_timer(0.3).timeout
	print("OVERDRIVE ",checks," checks ",errors," errors")
	quit(int(errors>0))
