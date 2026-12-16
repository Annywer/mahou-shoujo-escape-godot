extends "res://tools/verify_touch.gd"

const Portrait := preload("res://factory/portrait_panel.gd")
const Cuffs := State.Binding.Kind.LEATHER_ANKLE_CUFFS

func _count_dye(frame: Image, area: Rect2i, navy := false) -> int:
	var count := 0
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var pixel := frame.get_pixel(x, y)
			if pixel.a <= 0.5: continue
			if navy:
				if pixel.r < 0.25 and pixel.b - pixel.r > 0.10:
					count += 1
			elif pixel.r - maxf(pixel.g, pixel.b) > 0.14:
				count += 1
	return count

func _inspect(panel: Portrait, label: String, grade: int) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var pose := root.get_final_transform() * panel.figure.surface.get_global_transform_with_canvas()
	# Stop above the shoe ribbons, but include the raised edge at both calf motion extrema.
	for region in [Rect2(460, 1910, 130, 88), Rect2(228, 2010, 122, 90)]:
		var area := Rect2i(pose * region)
		var red := _count_dye(frame, area)
		var blue := _count_dye(frame, area, true)
		check(blue > 10 if grade == 4 else blue <= 2, "cuff dye " + label + " blue pixels " + str(blue))
		check(red > 10 if grade == 2 else red <= 2, "cuff dye " + label + " red pixels " + str(red))
	if not OS.get_cmdline_user_args().is_empty():
		var cutout := frame.get_region(Rect2i(pose * Rect2(184, 1580, 440, 832)))
		check(cutout.save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png")) == OK, "capture " + label)

func _step_on_heels(grade: int) -> void:
	var traps = current_scene.traps
	var player = current_scene.player
	var body = player.body
	var cuff = body.binding_at(&"ankle")
	var wear: float = cuff.durability
	check(cuff.level == grade and cuff.has_lock and not body.wearing_heels, "locked cuffs before trap")
	var key = next_plate(traps,traps.Kind.HEELS)
	if key != null:
		var origin: Vector2 = player.global_position
		player.global_position = Vector2(key) * traps.GRID
		traps._physics_process(0.0)
		player.global_position = origin
		check(traps.spent.has(key) and body.wearing_heels, "heel trap fired")
		check(body.binding_at(&"ankle") == cuff and cuff.level == grade and cuff.has_lock and cuff.durability == wear, "trap keeps cuff, grade, lock and wear")
		return
	check(false, "missing unused heel plate")

func run() -> void:
	# The original crop started below the triangular tip of the right cuff.
	var tip := Rect2i(527, 485, 31, 20)
	check(_count_dye(Portrait.AnkleCuffs.get_image(), tip) > 100, "original red cuff tip")
	check(_count_dye(Portrait.NavyAnkles.get_image(), tip) == 0, "dyed cuff tip")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var body = current_scene.player.body
	for site in body._worn.keys():
		body.unlock(site)
		body.take_off(site)
	body.primary_family = State.Binding.Family.LEATHER
	body.equip_binding(&"below_knee", State.Binding.Kind.BELT, false, true, true)
	var panel: Portrait = hud.console.portrait
	panel.set_process(false)
	for grade in [2, 3, 4]:
		body.equip_binding(&"ankle", Cuffs, false, true, grade == 3, grade == 4)
		for heels in [false, true]:
			if heels:
				_step_on_heels(grade)
			check(panel.leg_material.get_shader_parameter(&"cuff_pose") == 1, "spread pose")
			check(panel.leg_material.get_shader_parameter(&"cuff_level") == grade, "portrait matches cuff level")
			check(panel.leg_material.get_shader_parameter(&"wearing_heels") == heels, "portrait matches footwear")
			if DisplayServer.get_name() != "headless":
				for phase in [0.0, 3.08, 6.03]:
					panel.idle_time = phase
					panel._process(0.0)
					await _inspect(panel, "cuff_%d_%d_%d" % [int(heels), grade, phase], grade)
		# A grade change while the shoe plate is already visible must refresh it too.
		if grade == 4 and DisplayServer.get_name() != "headless":
			body.equip_binding(&"ankle", Cuffs, false, true, true)
			await _inspect(panel, "cuff_while_shod", 3)
		body.unlock(&"footwear")
		body.take_off(&"footwear")
	unload_current_scene()
	await create_timer(0.4).timeout
	print("CUFF ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
