extends "res://tools/verify_touch.gd"

const Slots := preload("res://factory/save_slots.gd")
const Alert := preload("res://factory/alert_rules.gd")
const Spell := preload("res://player/spell.gd")
const Kind := State.Binding.Kind
const Mouth := &"mouth"

func _capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await create_timer(2.5 if label in ["before", "equipped"] else 0.25).timeout
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, "capture " + label)

func _odds(spell: Spell, method: Spell.Method, percent: int) -> void:
	var p = current_scene.player
	var readout = current_scene.get_node("Overlay/Location/MagicHUD").spell_readout(spell)
	var label := "%s at %d%%" % [spell.resource_name, percent]
	check(readout.method == method and readout.odds.text == "%d%%" % percent, "HUD " + label)
	check(spell.best_method(p.body) == method and is_equal_approx(p.cast_chance(spell, method), percent * 0.01), "cast " + label)

func _cast_pair(spell: Spell, fail_seed: int, pass_seed: int) -> void:
	var p = current_scene.player
	var unlock: bool = spell == p.UNLOCK
	if unlock: check(p.body.add_lock(Mouth), "lock bit")
	for roll in [fail_seed, pass_seed]:
		var success: bool = roll == pass_seed
		p.mana = 100.0
		p.spell_rng.seed = roll
		check(p.cast_spell(spell, Mouth if unlock else &"") == Spell.Result.STARTED, "begin " + spell.resource_name)
		if not p.casting: return
		p._advance_cast(20.0)
		check(not p.casting and p.mana == 100.0 - spell.mana_cost, "pay once " + spell.resource_name)
		var applied: bool = not p.body.binding_at(Mouth).has_lock if unlock else p.invisible_left > 0.0
		check(applied == success, "effect %s seed %d" % [spell.resource_name, roll])

func _spells(p) -> void:
	_odds(p.UNLOCK, Spell.Method.MOUTH, 80)
	_odds(p.Talents.INVISIBLE, Spell.Method.BOTH, 80)
	_odds(p.PERCEPTION, Spell.Method.HANDS, 80)
	# Godot 4.7 rolls just above and just below 80% and 30% respectively.
	_cast_pair(p.UNLOCK, 1012, 138)
	p.body.equip_binding(&"palm")
	_odds(p.PERCEPTION, Spell.Method.MOUTH, 80)
	_odds(p.Talents.INVISIBLE, Spell.Method.NONE, 0)
	check(p.cast_spell(p.Talents.INVISIBLE) == Spell.Result.NO_METHOD, "hand method remains blocked")
	p.body.take_off(&"palm")
	p.pleasure.value = 50
	_odds(p.BOLT, Spell.Method.HANDS, 80)
	p.pleasure.value = 75
	_odds(p.Talents.INVISIBLE, Spell.Method.BOTH, 30)
	_cast_pair(p.Talents.INVISIBLE, 241, 44)
	p.pleasure.value = 91
	_odds(p.UNLOCK, Spell.Method.MOUTH, 0)
	p.magic_proficiency = 10
	_odds(p.UNLOCK, Spell.Method.MOUTH, 50)
	p.pleasure.value = 0
	_odds(p.PERCEPTION, Spell.Method.HANDS, 100)
	p.magic_proficiency = p.build.points.z

func _other_gags(p, panel, bit: Texture2D) -> void:
	check(Kind.BALL_GAG == 2 and Kind.HARNESS_GAG == 6, "legacy mouth save IDs")
	for kind in [Kind.BALL_GAG, Kind.HARNESS_GAG]:
		p.body.equip_binding(Mouth, kind)
		check(panel.gag.visible and panel.gag.texture != bit, "legacy portrait %d" % kind)
		_odds(p.UNLOCK, Spell.Method.MOUTH, 50)
		_odds(p.Talents.INVISIBLE, Spell.Method.BOTH, 50)
		_odds(p.PERCEPTION, Spell.Method.HANDS, 100)
		p.body.equip_binding(Mouth, kind, true)
		_odds(p.UNLOCK, Spell.Method.NONE, 0)
		_odds(p.Talents.INVISIBLE, Spell.Method.NONE, 0)
		p.body.binding_at(Mouth).set_fit(0.5)
		p.body.durability_changed.emit()
		_odds(p.UNLOCK, Spell.Method.MOUTH, 25)

func _random_gear() -> void:
	var body := Alert.Body.new()
	root.add_child(body)
	# Leave only the mouth vacant. The candidate pool can then be tested without relying on its order.
	for point in Alert.Body.LIMBS[0] + Alert.Body.LIMBS[1] + [&"neck", &"eyes", &"vagina_outer", &"nipples"]:
		body.equip_binding(point)
	# Isolate the target site from equipment draws.
	body.equip_binding(&"nipples",Kind.VIBRATION_RING)
	for i in Alert.Binding.EGG_SLOTS.size(): body.equip_egg(&"anus_inner")
	var rules := Alert.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1215
	for alert in [0, 20, 39, 40, 69, 70]:
		rules.value = alert
		if alert == 70:
			body.equip_binding(Mouth)
			check(rules.add_random(body, rng, true) == Alert.Binding.TAPE_OUTER, "drone fills the high-alert outer wrap")
			body.equip_binding(&"armbinder")
			body._remove_binding(Mouth)
		check(rules.add_random(body, rng, true) == Mouth, "drone fills vacant mouth %d" % alert)
		var gag := body.binding_at(Mouth)
		if alert < 40:
			check(gag.kind == Kind.BALL_GAG and gag.level == 2, "basic drone gag")
		elif alert < 70:
			check(gag.kind == Kind.HARNESS_GAG or (gag.kind == Kind.BALL_GAG and gag.dildo_gag), "medium drone gag")
		else:
			check(gag.kind == Kind.HARNESS_GAG and gag.dildo_gag, "high drone gag")
		body._remove_binding(&"eyes")
		var site := rules.add_random(body, rng, true)
		if alert < 40:
			check(site == &"", "no drone blindfold below 40")
			body.equip_binding(&"eyes")
		else:
			check(site == &"eyes" and body.binding_at(site).level == (4 if alert >= 70 else 3), "drone blindfold grade")
		check(rules.add_random(body, rng, true) == &"" and body.binding_at(Mouth) == gag, "drone skips occupied sites")
		body._remove_binding(Mouth)
		var kinds := {}
		for i in 32:
			if rules.add_random(body, rng, false) != Mouth: break
			var item := body.binding_at(Mouth)
			kinds[item.kind] = item.level
			body._remove_binding(Mouth)
		if alert < 40:
			check(kinds == {Kind.BALL_GAG: 2, Kind.BIT_GAG: 1}, "basic random mouth pieces %d" % alert)
		else:
			check(kinds.has(Kind.HARNESS_GAG) and not kinds.has(Kind.BIT_GAG), "high alert mouth pieces %d" % alert)
	body.queue_free()

func run() -> void:
	_random_gear()
	var stage = load(Slots.DEBUG_MAP).instantiate()
	stage.get_node("Player").build.points = Vector3i(5, 3, 4)
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var sheet = hud.get_node("BodyInspector")
	var panel = hud.console.portrait
	var p = current_scene.player
	# Keep the same base pose and expression tier on both sides of the comparison.
	p.body.equip_binding(&"wrist")
	panel.set_process(false)
	await _capture("before")
	var base = panel.figure.texture
	sheet._open()
	sheet.trial.button_pressed = true
	sheet.region_buttons[0].pressed.emit()
	sheet.points[Mouth].pressed.emit()
	var options = sheet.sample_type
	var matches := 0
	for i in options.item_count:
		if options.get_item_metadata(i).kind == Kind.BIT_GAG:
			matches += 1
			options.select(i)
			options.item_selected.emit(i)
	check(matches == 1 and options.is_visible_in_tree() and sheet.studio.model != null, "one fitting option with model")
	check(sheet.studio.source == preload("res://items/models/bit_gag.glb"), "bit model")
	check(sheet.selected_name.text == "口衔" and "1 级" in sheet.detail.text and "-20%" in sheet.notes.text, "fitting preview")
	await _capture("preview")
	sheet.equip.pressed.emit()
	sheet._close()
	var item = p.body.binding_at(Mouth)
	check(item and item.kind == Kind.BIT_GAG and item.level == 1 and not item.dildo_gag, "equip level 1 bit")
	check(not p.inventory.slot_enabled(p.Inventory.Slot.MOUTH), "mouth inventory blocked")
	var strip = sheet.effects
	strip._refresh()
	strip._hover(strip.Id.INTERFERENCE, true)
	check(strip.caption.text.contains(item.display_name) and strip.caption.text.contains("口部和手部") and strip.caption.text.contains("80%"), "interference names the source and both casting methods")
	strip._hover(strip.Id.INTERFERENCE, false)
	check(panel.figure.texture == base and panel.gag.visible and not panel.mouth_expression.visible, "same pose with mouth covered")
	var bit: Texture2D = panel.BitGag.get_frame_texture(&"bit", 0)
	check(panel.gag.texture == bit, "bit plate")
	await _capture("equipped")
	var saved = State.capture(current_scene)
	_spells(p)
	p.pleasure.value = 60
	check(panel.eye_expression.visible and panel.expression_tier == 3 and not panel.mouth_expression.visible, "eyes change independently")
	check(bit in panel.message_face() and panel.mouth_expression.texture not in panel.message_face(), "message face")
	await _capture("expression")
	p.body.equip_binding(&"eyes")
	p.body.equip_binding(&"neck")
	check(panel.gag.texture == bit and panel.blindfold.visible and panel.collar.visible and not panel.eye_expression.visible, "layered face")
	check(not p.body.harness_secures_blindfold(p.body.binding_at(&"eyes")), "bit does not secure blindfold")
	await _capture("layers")
	p.body.equip_binding(&"suit")
	var trial = hud.get_node("StruggleTrial").portrait
	trial.present(p.body, Mouth)
	check(panel.figure.texture == panel.SuitArt and panel.gag.visible and panel.gag.texture == bit, "suit with bit")
	check(trial.still.gag.visible and trial.still.gag.texture == bit, "trial with bit")
	await _capture("suit")
	check(Slots._can_restore(saved) and Slots.load_run(self, bytes_to_var(var_to_bytes(saved))), "reload bit")
	await scene_changed
	await physics_frame
	p = current_scene.player
	hud = current_scene.get_node("Overlay/Location")
	panel = hud.console.portrait
	check(p.body.binding_at(Mouth).kind == Kind.BIT_GAG and panel.gag.visible and panel.gag.texture == bit, "restored bit")
	_odds(p.UNLOCK, Spell.Method.MOUTH, 80)
	p.body.binding_at(Mouth).set_fit(0.25)
	p.body.durability_changed.emit()
	_odds(p.UNLOCK, Spell.Method.MOUTH, 80)
	check(p.body.take_off(Mouth) and not panel.gag.visible and panel.mouth_expression.visible, "uncover mouth")
	check(p.inventory.slot_enabled(p.Inventory.Slot.MOUTH), "mouth inventory restored")
	_odds(p.UNLOCK, Spell.Method.MOUTH, 100)
	_odds(p.PERCEPTION, Spell.Method.HANDS, 100)
	var menu = hud.get_node("PauseMenu")
	menu.open_menu()
	menu.open_console.pressed.emit()
	var switches = menu.switches.filter(func(button): return button.get_meta(&"kind") == Kind.BIT_GAG)
	check(switches.size() == 1 and switches[0].is_visible_in_tree(), "single bit console entry")
	if switches:
		switches[0].button_pressed = true
		check(p.body.binding_at(Mouth).kind == Kind.BIT_GAG, "console equip")
		switches[0].button_pressed = false
		check(not p.body.is_worn(Mouth), "console remove")
	menu._resume()
	_other_gags(p, panel, bit)
	await create_timer(0.5).timeout
	unload_current_scene()
	await create_timer(0.5).timeout
	var book = load("res://factory/field_guide.gd").new()
	root.add_child(book)
	book._switch_page(Guide.Page.BINDINGS)
	await process_frame
	book._filter("口衔")
	check(book.heading.text == "口衔" and book.studio.model != null and book.studio.source == preload("res://items/models/bit_gag.glb"), "guide model")
	await _capture("guide")
	book._close()
	await create_timer(1.0).timeout
	print("BIT_GAG ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
