extends "res://tools/verify_touch.gd"

const Gear = State.Binding.SensitiveEquipment

func run() -> void:
	var slots = load("res://factory/save_slots.gd")
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	var body = p.body
	body.primary_family = body.Binding.Family.LEATHER
	p.stamina = 80.0
	p.pleasure.value = 0.0
	body.set_sensitivity(&"vagina",2)
	body.equip_binding(&"vagina_outer")
	p.spend_stamina(2.75)
	check(p.pleasure.value == 0.0, "tension below threshold")
	p.spend_stamina(0.25)
	check(is_equal_approx(p.pleasure.value,1.65), "tension includes sensitivity and tightness")
	p.spend_stamina(7.0)
	check(is_equal_approx(p.pleasure.value,4.95), "two pulses on one payment")
	var data = State.capture(current_scene)
	check(slots._can_restore(data) and slots.load_run(self,data), "tension save")
	await scene_changed
	p = current_scene.player
	body = p.body
	var gear: Gear = body.active_gear[body.binding_at(&"vagina_outer")]
	check(gear.spent == 1.0, "new save preserves remainder")
	var timing = data.actor.wear[&"vagina_outer"].timing
	timing.erase("stamina_interval")
	timing.spent = 4.0
	check(slots._can_restore(data) and slots.load_run(self,data), "legacy tension save")
	await scene_changed
	p = current_scene.player
	body = p.body
	var sheet = current_scene.get_node("Overlay/Location/BodyInspector")
	gear = body.active_gear[body.binding_at(&"vagina_outer")]
	check(gear.spent == 2.0, "legacy save preserves progress")
	body.set_sensitivity(&"vagina",2)
	body.set_sensitivity(&"nipples",1)
	body.set_sensitivity(&"thigh_root",2)
	body.set_sensitivity(&"sole",0)
	for site in [&"nipples",&"thigh_root",&"sole"]:
		body.equip_binding(site)
	check(body.active_gear.size() == 3,"zero sensitivity local gear inactive")
	body.set_sensitivity(&"sole",1)
	for site in [&"vagina_outer",&"nipples",&"thigh_root",&"sole"]:
		var effect: Gear = body.active_gear[body.binding_at(site)]
		check(effect.base_pleasure == (1.0 if site in [&"vagina_outer",&"nipples"] else 0.5),"belt base " + str(site))
	for site in [&"vagina_outer",&"anus",&"nipples",&"thigh_root",&"sole"]:
		sheet._select(site)
		check(sheet.notes.text.contains("牵扯"),"equipment note " + str(site))
	var chest = body.binding_at(&"nipples")
	chest.set_fit(0.7)
	body.set_sensitivity(&"nipples",0)
	check(body._pulse_damage(chest) == 1.0,"fitted base unaffected")
	body.set_sensitivity(&"nipples",10)
	check(body._pulse_damage(chest) == 1.25,"fitted sensitivity adds 25 percent at ten")
	body.set_sensitivity(&"anus",10)
	var belt = body.binding_at(&"vagina_outer")
	check(is_equal_approx(body._pulse_damage(belt),1.65),"coverage alone adds no sensitivity")
	var original = gear.stimulated
	gear.stimulated = [&"anus"]
	check(body._pulse_damage(belt) == 1.875,"direct stimulation uses reduced sensitivity")
	gear.stimulated = [&"vagina",&"anus"]
	check(is_equal_approx(body._pulse_damage(belt),2.025),"mixed stimulation scales each site independently")
	gear.stimulated = original
	chest.set_fit(1.0)
	body.set_sensitivity(&"nipples",1)
	p.pleasure.value = 0.0
	p.spend_stamina(1.0)
	check(is_equal_approx(p.pleasure.value,1.65),"independent counters")
	p.spend_stamina(2.0)
	check(is_equal_approx(p.pleasure.value,4.74375),"four independent multipliers")
	check(is_equal_approx(body.fall_stimulus(),4.74375) and gear.spent == 2.0,"fall keeps remainders")
	body.equip_binding(&"eyes")
	p.pleasure.apply_mark()
	p.pleasure.value = 0.0
	p.spend_stamina(3.0)
	check(is_equal_approx(p.pleasure.value,9.2503125),"eye and mark multiply once")
	p.pleasure.value = 0.0
	p.pleasure.gain(10.0)
	check(is_equal_approx(p.pleasure.value,19.5),"unrelated source unchanged")
	p.pleasure.gain(50.0)
	check(p.pleasure.lock_left > 0 and p.pleasure.after_left == 0, "climax precedes afterglow")
	p.pleasure.gain(10.0)
	check(p.pleasure.value == 0.0, "no gain during lock")
	p.pleasure.advance(p.pleasure.lock_left)
	check(p.pleasure.after_left > 0, "afterglow starts at lock expiry")
	var strip = sheet.effects
	var after = body.Status.Id.AFTERGLOW
	strip._refresh()
	strip._hover(after,true)
	check(strip.buttons[after].visible and strip.caption.text.contains("-50%"), "afterglow tooltip")
	var caption: String = strip.caption.text
	p.pleasure.advance(1.0)
	strip._refresh()
	check(strip.caption.text != caption, "afterglow timer ticks")
	p.spend_stamina(3.0)
	check(is_equal_approx(p.pleasure.value,9.2503125 * 0.5), "afterglow halves marked equipment gain once")
	p.pleasure.value = 0.0
	p.pleasure.gain(10.0)
	check(is_equal_approx(p.pleasure.value,9.75), "afterglow halves direct gain")
	p.pleasure.advance(p.pleasure.after_left)
	strip._refresh()
	check(not strip.buttons[after].visible, "afterglow clears from HUD")
	p.pleasure.value = 0.0
	p.pleasure.gain(10.0)
	check(is_equal_approx(p.pleasure.value,19.5), "normal gain at afterglow expiry")
	gear.trigger = Gear.Trigger.TIMED
	gear.base_pleasure = 2.0
	check(not gear.has_tension and body._pulse_damage(body.binding_at(&"anus")) == 6.0,"timed source exempt")
	current_scene.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("TENSION ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
