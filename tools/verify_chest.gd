extends "res://tools/verify_touch.gd"

func check_ring_light(plate: AtlasTexture, left: Vector2i, right: Vector2i) -> void:
	var pixels := plate.atlas.get_image()
	var offset := Vector2i(plate.region.position - plate.margin.position)
	# The emissive center is brighter than the pink spill on either side.
	for point in [left, right]:
		var core := pixels.get_pixelv(offset + point)
		check(core.a > 0.9 and core.r > 0.95 and core.g > 0.75 and core.b > 0.9, "ring light on metal")
		for side in [Vector2i.LEFT, Vector2i.RIGHT]:
			var spill := pixels.get_pixelv(offset + point + side * 2)
			check(spill.a > 0.9 and spill.r > 0.75 and spill.b > spill.g + 0.16 and spill.g < core.g - 0.12, "pink falloff on both edges")

func run() -> void:
	var slots = load("res://factory/save_slots.gd")
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var sheet = hud.get_node("BodyInspector")
	var portrait = hud.console.portrait
	var body = current_scene.player.body
	var site := &"nipples"
	sheet._select(site)
	await process_frame
	await process_frame
	check(sheet.nipple_rings.is_visible_in_tree() and not portrait.rings.surface.visible, "rings initially absent")
	var count = body.restraint_count
	tap(sheet.nipple_rings)
	await process_frame
	check(body.nipple_rings and sheet.selected == site, "tap toggles accessory without changing selection")
	check(body.restraint_count == count and not body.is_worn(site), "no extra binding")
	var single = portrait.ChestLayers.get_frame_texture(&"rings", portrait.RingFrame.SINGLE)
	check(portrait.rings.current == single and portrait.rings.surface.visible, "ring-only layer")
	check_ring_light(single, Vector2i(208,801), Vector2i(487,788))
	for full in [false, true]:
		if full:
			body.equip_binding(&"wrist")
			body.equip_binding(&"mid_forearm")
		for color in range(3):
			body.equip_binding(site,body.Binding.Kind.BELT,false,false,color==1,color==2)
			var item = body.binding_at(site)
			var leather = portrait.chest.current
			var expected = portrait.NavyLayers if color==2 else portrait.ChestLayers
			check(leather == expected.get_frame_texture(&"chest_black" if color==1 else &"chest",int(full)), "belt palette preserved")
			var plate = portrait.rings.current
			check(item and leather and plate and plate != single, "combined belt and ring plate")
			if not plate: continue
			check(plate == portrait.ChestLayers.get_frame_texture(&"rings", 2 if full else 1), "torso mask matches posture")
			var pixels = plate.atlas.get_image()
			for pt in [Vector2i(206,745),Vector2i(493,742)]:
				check(pixels.get_pixelv(pt+Vector2i(plate.region.position-plate.margin.position)).a>0.9,"exposed skin retained")
			check_ring_light(plate, Vector2i(215,810 if full else 811), Vector2i(481,799 if full else 797))
			for pt in [Vector2i(206,781),Vector2i(488,765)]:
				check(pixels.get_pixelv(pt+Vector2i(plate.region.position-plate.margin.position)).a==0.0,"belt stays visible")
			body.nipple_rings = false
			check(not portrait.rings.surface.visible and portrait.chest.current == leather and body.binding_at(site) == item, "belt alone unchanged")
			body.nipple_rings = true
			check(portrait.rings.current == plate and body.binding_at(site) == item, "rings after belt")
		body.set_sample_worn(site,false)
		check(portrait.rings.current == single and not portrait.chest.surface.visible, "remove belt restores rings")
	body.equip_binding(site)
	var data = State.capture(current_scene)
	check(slots._can_restore(data) and slots.load_run(self,data),"reload together")
	await scene_changed
	hud = current_scene.get_node("Overlay/Location")
	check(hud.get_node("BodyInspector").nipple_rings.button_pressed and hud.console.portrait.rings.surface.visible and hud.console.portrait.chest.surface.visible,"restored accessory and belt")
	data.actor.erase("nipple_rings")
	check(slots._can_restore(data) and slots.load_run(self,data),"older save")
	await scene_changed
	hud = current_scene.get_node("Overlay/Location")
	check(not current_scene.player.body.nipple_rings and not hud.console.portrait.rings.surface.visible and hud.console.portrait.chest.surface.visible,"legacy default")
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("CHEST ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
