extends "res://tools/verify_pickups.gd"

const Actor = preload("res://player/player.gd")
const Height = Actor.Item.Height

func pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func begin(p: Actor, sequence: PackedInt32Array) -> void:
	p.balance.clear()
	p.balance.sequence = sequence
	p.balance.start_input_window()
	await refresh()

func run() -> void:
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	await refresh()
	var p: Actor = current_scene.player
	var hud = current_scene.get_node("Overlay/FallHUD")
	p.set_physics_process(false)
	for width in [250, 440, 936]:
		var field := Rect2(0, 0, width, 720)
		for length in [2, 6, 28]:
			var count: int = hud._visible_count(field, length)
			var box: Rect2 = hud._sequence_box(field, count)
			check(field.encloses(box) and count * hud.KEY_PITCH <= box.size.x, "balance keys fit field")
	await begin(p, [KEY_W, KEY_W, KEY_D])
	check(hud.visible and hud.anticipating, "balance prompt shown")
	p.qte_input_left = 0.2
	press(KEY_W)
	press(KEY_W, false)
	check(p.balance.cursor == 0, "blocked direction ignored")
	p.qte_input_left = 0.0
	press(KEY_W)
	press(KEY_W, false)
	check(p.balance.cursor == 1, "first keyboard direction")
	pad(JOY_BUTTON_DPAD_UP)
	check(hud.device.using_gamepad and p.balance.cursor == 2, "repeated direction on gamepad")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(not p.balance.checking() and hud.steadied and hud.result_left > 0, "success with no input lock")
	hud._process(hud.RESULT_TIME)
	check(not hud.visible, "result expires")
	await begin(p, [KEY_D, KEY_A])
	finger(0, Vector2(220, 250), true)
	drag(0, Vector2(280, 250))
	check(p.balance.cursor == 1 and hud.device.using_touch, "touch direction")
	var wall := StaticBody2D.new()
	wall.collision_layer = Height.LOW | Height.MEDIUM | Height.HIGH
	var surface := CollisionShape2D.new()
	surface.shape = RectangleShape2D.new()
	surface.shape.size = Vector2(2, 20)
	wall.add_child(surface)
	wall.position = p.position + Vector2(9, 0)
	current_scene.add_child(wall)
	await physics_frame
	await physics_frame
	p.advance_condition(0.01)
	await refresh()
	check(not p.balance.checking() and not hud.visible and hud.stick.contacts.is_empty(), "wall clears touch without result")
	finger(0, Vector2(280, 250), false)
	wall.queue_free()
	await physics_frame
	await physics_frame
	await begin(p, [KEY_A, KEY_D])
	press(KEY_D)
	press(KEY_D, false)
	check(not p.balance.checking() and hud.result_left > 0 and not hud.steadied, "wrong key reports fall")
	await begin(p, [KEY_A, KEY_D])
	check(hud.result_left == 0, "new prompt replaces previous result")
	p.advance_condition(p.balance.remaining)
	check(not p.balance.checking() and hud.result_left > 0 and not hud.steadied, "timeout reports fall")
	unload_current_scene()
	await create_timer(0.55).timeout
	print("Balance display checks: ", checks, ", failures: ", errors)
	quit(int(errors > 0))
