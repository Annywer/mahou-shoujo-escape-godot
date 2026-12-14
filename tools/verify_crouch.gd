extends "res://tools/verify_pickups.gd"

const Actor = preload("res://player/player.gd")
const Pose = Actor.Posture
const Slots = Actor.Inventory.Slot
const Height = Actor.Item.Height
const Save = preload("res://factory/save_slots.gd")

func duration(actor, target) -> float:
	actor.set_posture(target)
	if actor.posture_target != target:
		check(false, "cannot begin timed posture " + str(target))
		return -1
	actor._advance_posture(0.01)
	var seconds: float = 0.01 / actor.posture_progress
	actor._advance_posture(10)
	check(actor.posture == target, "timed posture finished")
	return seconds

func check_gaits(p: Actor, bar) -> void:
	await physics_frame
	var start := p.position
	var heading := p.marker.rotation
	p.marker.rotation = -PI / 2
	p.jump_preparation = true
	press(KEY_A)
	for i in 8:
		await physics_frame
	press(KEY_A, false)
	var standing := start.x - p.position.x
	check(standing > 0, "standing reference")
	p.position = start
	duration(p, Pose.CROUCHING)
	check(bar.mode_button.visible and not bar.preparation.visible, "crouch gait controls")
	check(not p.uses_standing_hop() and not p.uses_scoot(), "default crouch walk")
	press(KEY_A)
	for i in 8:
		await physics_frame
	press(KEY_A, false)
	check(absf(start.x-p.position.x-standing*0.5)<0.002, "crouch walk half standing speed")
	p.position = start
	press(KEY_Q)
	press(KEY_Q, false)
	check(p.uses_scoot() and bar.mode_button.text.ends_with("挪动"), "keyboard switches to scoot")
	p.set_touch_axis(Vector2.LEFT, false)
	await physics_frame
	check(p.step.active and not p.in_jump() and p.windup_elapsed==0, "grounded scoot with jump preparation enabled")
	check(is_equal_approx(p.step._distance/(p.step.cooldown+p.get_physics_process_delta_time()),p.base_move_speed()*0.5), "half speed per scoot cycle")
	p.set_touch_axis(Vector2.ZERO, false)
	for tick in 30:
		if not p.step.active and p.step.cooldown <= 0:
			break
		await physics_frame
	check(absf(start.x-p.position.x-p.SCOOT_DISTANCE)<0.002, "one complete scoot")
	await refresh()
	tap(bar.mode_button)
	check(not p.uses_scoot() and bar.mode_button.text.ends_with("步行"), "touch switches to walk")
	await physics_frame
	p.body.equip_binding(&"sole")
	check(p.uses_scoot() and bar.mode_button.disabled and not bar.preparation.visible, "bound feet force scoot")
	p.set_touch_axis(Vector2.LEFT, false)
	p.set_touch_axis(Vector2.ZERO, false)
	p.set_touch_axis(Vector2.LEFT, false)
	await physics_frame
	p.set_touch_axis(Vector2.ZERO, false)
	check(p.step.active and not p.in_jump() and p.windup_elapsed==0, "double tilt cannot jump in crouch")
	for tick in 12:
		if not p.step.active:
			break
		await physics_frame
	duration(p, Pose.STANDING)
	check(p.uses_standing_hop() and bar.preparation.visible, "standing hop restored")
	p.body.take_off(&"sole")
	p.position = start
	p.marker.rotation = heading
	p.jump_preparation = false
	p.stamina = p.stamina_limit
	p.balance.clear()

func run() -> void:
	change_scene_to_file(Save.DEBUG_MAP)
	await scene_changed
	await physics_frame
	await refresh()
	var s = current_scene
	var p: Actor = s.player
	var hud = s.get_node("Overlay/Location")
	var bar = hud.get_node("PostureControls")
	var hand := Slots.LEFT_HAND
	p.inventory.select(hand)
	await check_gaits(p, bar)
	check(not p.has_back_support(), "unbraced startup fixture")
	var sitting := duration(p, Pose.SITTING)
	check(not p.can_request_posture(Pose.CROUCHING), "no sitting to crouch")
	p.set_posture(Pose.SUPINE)
	check(not p.can_request_posture(Pose.CROUCHING), "no supine to crouch")
	duration(p, Pose.SITTING)
	var standing := duration(p, Pose.STANDING)
	p.balance.added = 3
	check(is_equal_approx(duration(p, Pose.CROUCHING) * 2, sitting), "crouch down is half sit down")
	check(p.balance.added == 3, "no gain or reset on crouch")
	check(p.can_request_posture(Pose.SITTING) and not p.can_request_posture(Pose.SUPINE), "crouch exits")
	check(p.held_height(hand)==(Height.LOW|Height.MEDIUM), "free hand range")
	for profile in Actor.Contact.PROFILES:
		for grade in 4:
			var original := Actor.Contact.heights(profile, Pose.STANDING, grade)
			var expected := int(bool(original & 3)) | (2 if original & 4 else 0)
			check(Actor.Contact.heights(profile,Pose.CROUCHING,grade)==expected,"lower " + str(profile))
	p.body.equip_binding(&"wrist")
	check(p.held_height(hand)==Height.LOW, "restricted hand low only")
	p.body.take_off(&"wrist")
	check(is_equal_approx(duration(p, Pose.STANDING) * 2, standing), "rise is half sit to stand")
	var gain := p.balance.added - 3
	check(gain > 0, "unbraced rise adds fall")
	p.balance.clear()
	p.body.equip_binding(&"footwear")
	check(p.body.wearing_heels,"heels fixture")
	check(is_equal_approx(duration(p,Pose.CROUCHING),sitting),"heels double crouch time")
	check(is_equal_approx(duration(p,Pose.STANDING),standing),"heels double rise time")
	check(is_equal_approx(p.balance.added,gain*2),"heels double rise gain")
	p.body.take_off(&"footwear")
	p.balance.clear()
	var wall := StaticBody2D.new()
	wall.collision_layer = Height.LOW | Height.MEDIUM | Height.HIGH
	var surface := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(2, 20)
	surface.shape = rect
	wall.add_child(surface)
	wall.position = p.position+Vector2(9,0)
	s.add_child(wall)
	await physics_frame
	await physics_frame
	check(p.has_back_support(),"wall fixture")
	duration(p,Pose.CROUCHING)
	duration(p,Pose.STANDING)
	check(p.balance.added==0, "braced rise adds no fall")
	wall.queue_free()
	await refresh()
	p.stamina=0.01
	p.set_posture(Pose.CROUCHING)
	p._advance_posture(1)
	check(p.posture==Pose.STANDING and p.posture_target<0 and p.balance.added==0,"unfunded crouch fails safely")
	p.stamina=p.stamina_limit
	press(KEY_F4)
	press(KEY_F4,false)
	check(p.posture_target == Pose.CROUCHING, "F4 crouch")
	if p.posture_target >= 0: p._advance_posture(10)
	await physics_frame
	await refresh()
	check(bar.buttons[Pose.CROUCHING].button_pressed, "selected posture")
	check(bar.size.x<=318 and bar.buttons[Pose.SUPINE].get_global_rect().end.x<=bar.get_global_rect().end.x+1, "buttons fit")
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		await RenderingServer.frame_post_draw
		var screen := root.get_texture().get_image()
		screen.save_png(OS.get_cmdline_user_args()[0])
	check(Save._can_restore(State.capture(s)), "crouch save accepted")
	tap(bar.buttons[Pose.SITTING])
	check(p.posture_target==Pose.SITTING,"touch crouch to sit")
	if p.posture_target >= 0: p._advance_posture(10)
	duration(p,Pose.STANDING)
	await physics_frame
	await refresh()
	tap(bar.buttons[Pose.CROUCHING])
	check(p.posture_target == Pose.CROUCHING,"touch crouch")
	if p.posture_target >= 0: p._advance_posture(10)
	duration(p,Pose.STANDING)
	p.balance.clear()
	var drop = place(s,s.Loot.tool(1))
	var item = drop.item
	p.inventory.select(Slots.FEET)
	check(not p.can_crouch_pickup(Slots.FEET, Height.LOW), "feet do not trigger")
	p.inventory.select(hand)
	p.body.equip_binding(&"wrist")
	check(drop.pickup_slot(p)!=hand, "restricted hand cannot auto crouch")
	p.body.take_off(&"wrist")
	p.inventory.select(hand)
	await refresh()
	check(not p.can_crouch_pickup(hand,Height.MEDIUM) and not p.reaches_height(hand,Height.LOW,p.position), "no passive low reach")
	check(hud.prompt_target==drop and hud.door_prompt.text.contains("蹲下"),"auto pickup prompt")
	tap(hud.door_prompt)
	check(p.posture_target==Pose.CROUCHING and drop.item==item and not p.inventory.item_at(hand),"wait for crouch")
	for tick in 150:
		if p.posture_target!=Pose.CROUCHING:break
		await physics_frame
	check(p.inventory.item_at(hand)==item and p.posture_target==Pose.STANDING, "receive then rise")
	for tick in 200:
		if p.posture_target!=Pose.STANDING:break
		await physics_frame
	check(p.posture==Pose.STANDING and is_equal_approx(p.balance.added,gain),"automatic rise adds fall")
	p.inventory.remove_at(hand)
	await refresh()
	drop = place(s,s.Loot.tool(2))
	await refresh()
	press(KEY_E)
	press(KEY_E,false)
	check(p.posture_target==Pose.CROUCHING, "keyboard low pickup")
	drop.global_position += Vector2(50,0)
	if p.posture_target>=0: p._advance_posture(10)
	check(drop.item and not p.inventory.item_at(hand),"out of range never taken")
	if p.posture_target>=0: p._advance_posture(10)
	drop.global_position = p.global_position
	await refresh()
	s.try_interact(drop,&"interact")
	p._interrupt_movement()
	check(not p.inventory.item_at(hand) and p.crouch_pickup.is_empty(), "interrupt clears pickup")
	duration(p,Pose.CROUCHING)
	check(p.posture_target<0 and drop.item,"manual crouch never takes stale item")
	duration(p,Pose.STANDING)
	p.balance.clear()
	await refresh()
	s.try_interact(drop,&"interact")
	var data := State.capture(s)
	check(data.has("crouch_pickup") and Save._can_restore(data),"save pending pickup")
	var bad := data.duplicate(true)
	bad.crouch_pickup.item = -1
	check(not Save._can_restore(bad),"reject invalid pickup id")
	check(Save.load_run(self,data),"resume pickup")
	await scene_changed
	await physics_frame
	await refresh()
	s = current_scene
	p = s.player
	if p.posture_target==Pose.CROUCHING: p._advance_posture(10)
	check(p.inventory.item_at(hand)!=null and p.posture_target==Pose.STANDING, "restored item identity")
	if p.posture_target>=0: p._advance_posture(10)
	var spare_drop = place(s,s.Loot.tool(1))
	var spare_item = spare_drop.item
	check(s.try_interact(spare_drop,&"interact") and p.posture_target==Pose.CROUCHING,"use other free hand")
	if p.posture_target>=0:p._advance_posture(10)
	check(p.inventory.remove_at(Slots.RIGHT_HAND)==spare_item,"other hand receives item")
	if p.posture_target>=0:p._advance_posture(10)
	p.inventory.remove_at(hand)
	var removed = place(s,s.Loot.tool(1))
	s.try_interact(removed,&"interact")
	removed.queue_free()
	await refresh()
	if p.posture_target>=0:p._advance_posture(10)
	check(not p.inventory.item_at(hand) and p.posture_target==Pose.STANDING,"deleted pickup never transferred")
	if p.posture_target>=0:p._advance_posture(10)
	p.balance.clear()
	await refresh()
	var box = s.Fixture.new()
	box.prepare("toolbox",true)
	box.scale = Vector2.ONE*s.FIXTURE_SCALE
	box.position = p.position + Vector2(0,-19)
	s.add_child(box)
	box.install_door()
	box.door.opened = true
	var loot = s.Loot.tool(1)
	box.loot.assign([s.Loot.tool(3),loot])
	await physics_frame
	p.inventory.select(hand)
	check(s.accessible_slot(box,box.interaction_point(),loot)==hand,"low container in reach")
	check(s._receive_from_box(box,loot,hand) and not p.inventory.item_at(hand),"listed item waits")
	if p.posture_target>=0: p._advance_posture(10)
	check(p.inventory.item_at(hand)==loot and box.loot.size()==1, "selected box item only")
	if p.posture_target>=0: p._advance_posture(10)
	box.queue_free()
	await refresh()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	for goal in [Pose.CROUCHING, Pose.STANDING]:
		pad.pressed = true
		root.push_input(pad,true)
		pad.pressed = false
		root.push_input(pad,true)
		check(p.posture_target==goal,"gamepad up toggles crouch")
		if p.posture_target>=0:p._advance_posture(10)
	p.balance.added = p.fall_limit()-0.1
	duration(p,Pose.CROUCHING)
	duration(p,Pose.STANDING)
	check(p.balance.checking(), "rise starts balance check")
	p.balance.clear()
	s.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("CROUCH ",checks," checks ",errors," errors")
	quit(int(errors>0))
