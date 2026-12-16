extends "res://tools/verify_touch.gd"

const Alert := preload("res://factory/alert_rules.gd")
const Slots := preload("res://factory/save_slots.gd")
const Binding := State.Binding
const A := &"anus_inner"
const B := &"vagina_inner"
const Eggs := Binding.EGG_SLOTS

func _uniform() -> void:
	var alert := Alert.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23578
	var counts := {}
	var sites := {}
	for tier in 4:
		alert.value = [0,20,40,70][tier]
		for i in 12:
			var body := Alert.Body.new()
			root.add_child(body)
			body.primary_family = Binding.Family.LEATHER if i%2 else Binding.Family.ROPE
			alert.apply_uniform(body,rng)
			var slots := body.egg_slots()
			check(slots.size() in [[0],[0],[1],[2,3]][tier],"egg alert count")
			if tier == 3: counts[slots.size()] = true
			for slot in slots:
				var egg := body.binding_at(slot)
				sites[egg.egg_site] = true
				check(egg.motor.capacity == (tier+1)*90 and egg.motor.mode in ([1,3] if tier==2 else [2]),"egg uniform mode and capacity")
			body.free()
	check(counts.size() == 2 and sites.has(A) and sites.has(B),"egg random coverage")
	var body := Alert.Body.new()
	root.add_child(body)
	var first := body.equip_egg(A)
	var initial := body.binding_at(first)
	initial.motor.charge = 15.0
	for slot in alert.uniform_slots(body,rng):
		alert.fit_uniform_piece(body,slot)
	check(body.egg_slots().size() in [2,3] and body.binding_at(first) == initial and initial.motor.charge == 15.0,"recapture only adds missing units")
	body.free()

func _click_button(button: Button) -> void:
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.position = button.get_global_transform_with_canvas() * (button.size / 2)
	check(button.is_visible_in_tree() and root.get_visible_rect().has_point(click.position), "egg control reachable " + button.text)
	click.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		click.pressed = down
		root.push_input(click, true)

func _check_tools(menu, sheet, body) -> void:
	check(menu.open_menu(), "egg debug pause")
	await _click_button(menu.open_console)
	menu.console.current_tab = sheet.part_region[A]
	var buttons = menu.egg_buttons
	for site in [A, A, B]:
		await _click_button(buttons[site])
	check(body.egg_slots(A) == [Eggs[0], Eggs[1]] and body.egg_slots(B) == [Eggs[2]], "egg console mixed stack")
	check(buttons[A].disabled and buttons[B].disabled, "egg console shared limit")
	var last = body.binding_at(Eggs[2])
	await _click_button(buttons[Eggs[1]])
	check(buttons[Eggs[1]].disabled and not buttons[B].disabled and body.binding_at(Eggs[2]) == last, "egg console remove by number")
	await _click_button(buttons[B])
	check(body.egg_slots(B) == [Eggs[1], Eggs[2]], "egg console refill gap")
	for slot in Eggs:
		await _click_button(buttons[slot])
	check(body.egg_slots().is_empty(), "egg console clear")
	await _click_button(menu.back)
	await _click_button(menu.resume)
	sheet._select(A)
	sheet._open()
	await create_timer(0.3).timeout
	await _click_button(sheet.trial)
	await _click_button(sheet.equip)
	check(sheet.selected == Eggs[0] and body.egg_slots(A) == [Eggs[0]], "egg fitting from empty site")
	await _click_button(sheet.equip)
	check(body.egg_slots().is_empty(), "egg fitting removal")
	sheet._close()

func run() -> void:
	_uniform()
	change_scene_to_file(Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	var b = p.body
	b.primary_family = Binding.Family.LEATHER
	var hud = current_scene.get_node("Overlay/Location")
	var sheet = hud.get_node("BodyInspector")
	var art = hud.console.portrait
	await _check_tools(hud.get_node("PauseMenu"),sheet,b)
	b.equip_binding(&"nipples")
	var belt = b.binding_at(&"nipples")
	check(b.equip_egg(&"vagina_outer") == &"","outer site excluded")
	sheet.add_egg_buttons[A].pressed.emit()
	check(b.binding_at(&"nipples")==belt and not b.is_worn(&"nipples_outer"),"egg leaves chest alone")
	b.nipple_rings = true
	sheet.add_egg_buttons[A].pressed.emit()
	sheet.add_egg_buttons[B].pressed.emit()
	check(b.egg_slots(A).size()==2 and b.egg_slots(B).size()==1 and b.equip_egg(A)==&"" and sheet.add_egg_buttons[B].disabled,"shared cap")
	sheet._select(A)
	check(sheet.selected==Eggs[0] and sheet.motor_label.visible,"site selection")
	sheet._select(Eggs[1])
	sheet.motor_mode.item_selected.emit(3)
	check(b.binding_at(Eggs[1]).motor.mode==3 and b.binding_at(Eggs[0]).motor.mode==0,"independent debug modes")
	b.set_sensitivity(A,10)
	b.set_sensitivity(B,10)
	b.set_sensitivity(&"nipples",0)
	check(is_equal_approx(b.vibration_gain(1,A),1.25) and is_equal_approx(b.vibration_gain(1,B),1.5),"sensitivity multipliers")
	for i in p.MOTOR_SLOTS.size():
		var slot = p.MOTOR_SLOTS[i]
		var m = b.binding_at(slot).motor
		var tier: int = [0,0,1,2][i]
		m.switch_mode(tier)
		m.offset = 0
		m.clip = tier*14
	p.pleasure.value = 0
	p._advance_vibration(0.1)
	check(is_equal_approx(p.pleasure.value,0.4+0.15*1.25+0.3*1.25+0.45*1.5),"combined pulses")
	var streams := {}
	var playbacks := {}
	for slot in p.MOTOR_SLOTS:
		var channel = p.motor_channels[slot]
		check(channel.playing and channel.stream == Binding.Motor.Library.CLIPS[b.binding_at(slot).motor.clip][0],"sounding " + slot)
		streams[channel] = true
		playbacks[channel.get_stream_playback()] = true
	check(streams.size()==4 and playbacks.size()==4 and not playbacks.has(null),"four concurrent channels")
	art._sync_lights()
	check(art.egg_material.get_shader_parameter(&"lights").is_equal_approx(Vector3(0.28,0.62,1.0)),"independent green lights")
	check(p.locked and p.vibration_pause_left == p.VIBRATION_PAUSE_SECONDS, "simultaneous motors share one pause")
	p.advance_condition(p.VIBRATION_PAUSE_SECONDS)
	check(not p.locked, "simultaneous pauses do not stack")
	b.equip_binding(&"mid_thigh")
	check(art.egg_layers[2].current.region.position == Vector2(520,348),"belt registration")
	b.set_sample_worn(&"mid_thigh",true,Binding.Kind.ROPE)
	check(art.egg_layers[2].current.region.position == Vector2(520,696),"rope registration")
	b.set_sample_worn(&"mid_thigh",false)
	b.equip_binding(&"vagina_outer")
	check(not p.escape.can_untie(Eggs[1]) and not b.take_off(Eggs[1]),"belt blocks interior")
	b.take_off(&"anus")
	b.equip_binding(&"wrist")
	check(not p.escape.can_untie(Eggs[1]),"arms required")
	b.take_off(&"wrist")
	var before: float = p.pleasure.value
	check(p.escape.start(Eggs[1],Method.UNTIE),"untie single unit")
	p.escape.advance(p.escape.duration+0.1)
	check(is_equal_approx(p.pleasure.value,before) and not b.is_worn(Eggs[1]) and b.binding_at(&"nipples_outer")==belt,"no removal gain or chest shift")
	check(not art.egg_layers[1].surface.visible and art.egg_layers[0].surface.visible and art.egg_layers[2].surface.visible,"middle removed without shifting")
	check(not p.motor_channels[Eggs[1]].playing and p.motor_channels[Eggs[0]].playing and p.motor_channels[Eggs[2]].playing and p.motor_channels[&"nipples"].playing,"only removed channel stops")
	b.binding_at(Eggs[0]).motor.charge=0.01
	p._advance_vibration(0.1)
	check(not p.motor_channels[Eggs[0]].playing and p.motor_channels[Eggs[2]].playing and p.motor_channels[&"nipples"].playing,"battery stops its own channel")
	var snapshot = b.inspection_snapshot()
	b.take_off(Eggs[2])
	b.restore_missing(snapshot)
	check(b.binding_at(Eggs[2]).egg_site==B,"inspection restores site")
	var data = State.capture(current_scene)
	check(Slots._can_restore(data) and Slots.load_run(self,data),"egg save")
	await scene_changed
	await physics_frame
	b=current_scene.player.body
	check(b.egg_slots()==[Eggs[0],Eggs[2]] and b.egg_slots(B)==[Eggs[2]],"saved stack gap and locations")
	check(b.binding_at(Eggs[0]).motor.charge==0.0 and b.binding_at(Eggs[2]).motor.start_interrupt_cd>0.0 and b.motor!=null,"restored independent power and cooldown")
	check(b.equip_egg(B)==Eggs[1],"reuse gap")
	for slot in Eggs: b.take_off(slot)
	for i in 3: b.equip_egg(B)
	check(b.egg_slots(B).size()==3 and b.equip_egg(A)==&"","all three at one site")
	current_scene.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("EGGS ",checks," checks ",errors," errors")
	quit(int(errors>0))

