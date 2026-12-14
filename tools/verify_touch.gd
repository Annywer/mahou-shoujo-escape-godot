extends SceneTree

const State = preload("res://factory/run_state.gd")
const Method = State.Binding.Method
const Guide = preload("res://factory/guide_catalog.gd")
var checks := 0
var errors := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("Touch: " + label)

func _initialize() -> void:
	run.call_deferred()

func finger(id: int, at: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func drag(id: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(button: Control) -> void:
	var at := button.get_global_rect().get_center()
	finger(0,at,true)
	finger(0,at,false)

func check_copy(s, hud) -> void:
	var mobile := str(Guide.entries(Guide.Page.HELP, true)) + str(Guide.entries(Guide.Page.SPELLS, true))
	for key in ["按 E", "按住 E", "按住 S", "Tab", "F1", "按 C", "键盘", "手柄", "快捷键", "数字键", "滚轮", "鼠标", "Esc", "按 H", "按 M"]:
		check(not mobile.contains(key), "mobile help excludes " + key)
	check(mobile.contains("双指") and mobile.contains("长按") and mobile.contains("左上角"), "touch help gestures")
	var desktop := str(Guide.entries(Guide.Page.HELP, false))
	check(desktop.contains("按住 E") and desktop.contains("按 Tab"), "desktop guide retains bindings")
	var device = s.get_node("InputDevice")
	check(device.interaction_hint("移到身侧", true, true) == "长按　移到身侧", "touch alternate hold")
	var items = hud.get_node("InventoryBar")
	check(items.shortcut.text=="切换" and items.transfer.text=="换位" and items.discard.text=="丢弃", "touch inventory")
	var techniques = hud.get_node("TechniqueBar")
	check(techniques.punch.text=="近身打" and techniques.kick.text=="飞踢", "touch techniques")
	var magic = hud.get_node("MagicHUD")
	check(magic.readouts[s.player.BOLT].shortcut.text.is_empty() and magic.bolt.tooltip_text.contains("左上角"), "spell drag handle")
	check(s.minimap.device.using_touch and s.overview.device.using_touch, "map input matches HUD")

func check_detail(s) -> void:
	var survey = s.perception
	for i in survey.findings.size():
		var world: Vector2 = survey.anchor_for(survey.findings[i])
		if world == Vector2.INF or survey.scene_at(world) != i: continue
		var at: Vector2 = s.get_canvas_transform() * world
		if not root.get_visible_rect().has_point(at): continue
		finger(0,at,true)
		if s._tap_detail != i:
			finger(0,at,false,true)
			continue
		drag(0,at+Vector2(9,0))
		check(s._tap_detail==i and s.player.movement_stick()==Vector2.ZERO,"tap tolerates finger drift")
		finger(0,at,false,true)
		check(s._tap_detail==-1 and survey.selected==-1,"cancel does not inspect")
		finger(0,at,true)
		drag(0,at+Vector2(9,0))
		finger(0,at,false)
		check(survey.selected==i,"tap inspects after drift")
		survey.close_detail()
		finger(0,at,true)
		drag(0,at+Vector2(58,0))
		check(s._tap_detail==-1 and s.player.movement_stick().x>0,"drag moves instead of inspecting")
		finger(0,at,false)
		check(survey.selected==-1,"drag release does not inspect")
		return
	check(false,"visible detail fixture")

func check_grip(s,hud) -> void:
	var p = s.player
	for slot in p.body._worn.keys():
		p.body.unlock(slot)
		p.body.take_off(slot)
	var door = s.cell_gate
	door.unlock()
	p.global_position = door.interaction_point() + door.face_normal()*12
	p.marker.global_rotation = door.global_rotation
	p.force_update_transform()
	await physics_frame
	s.camera.reset_smoothing()
	s.camera.force_update_scroll()
	await process_frame
	await process_frame
	check(hud.prompt_target==door and hud.door_prompt.visible,"door prompt in reach")
	check(hud.door_prompt.text=="抓住把手", "touch grip label")
	var at := Vector2(380,335)
	var along := Vector2.RIGHT.rotated(door.global_rotation)
	tap(hud.door_prompt)
	check(door.is_gripped(),"touch prompt grips door after lift")
	finger(0,at,true)
	drag(0,at+along*80)
	check(door.is_gripped() and p.movement_stick().is_equal_approx(along),"tap then move keeps grip")
	finger(0,at,false)
	await process_frame
	check(hud.door_prompt.text=="松开把手", "touch release label")
	tap(hud.door_prompt)
	check(not door.is_gripped(),"release before second grip")
	await process_frame
	# Same-contact dragging and a fresh stick stroke must never drive the door together.
	var grab_at: Vector2 = hud.door_prompt.get_global_rect().get_center()
	finger(0,grab_at,true)
	var motion := InputEventScreenDrag.new()
	motion.position = root.get_final_transform() * (grab_at+along*56)
	motion.relative = motion.position - root.get_final_transform() * grab_at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	check(p.pointer_steering and s.walk_stick.contacts.is_empty(),"same finger drags handle directly")
	for tick in 12: p._update_motion(1.0/60)
	check(door.slide>0,"direct touch moves door")
	finger(0,grab_at+along*56,false)
	check(door.is_gripped() and not p.pointer_steering and not p._drag_goal.is_valid(),"lift ends only direct drag")
	finger(0,at,true)
	check(door.is_gripped(),"new touch does not release handle")
	drag(0,at+along*90)
	check(p.movement_stick().is_equal_approx(along),"grip uses floating stick")
	for tick in 90:
		p._update_motion(1.0/60)
		if door.opened: break
	finger(0,at,false)
	check(door.opened and door.is_gripped(),"stick opens door without losing grip")
	check(p.movement_stick()==Vector2.ZERO and not p.pointer_steering,"lift stops motion")
	finger(0,at,true)
	drag(0,at-along*7)
	finger(0,at,false,true)
	check(door.is_gripped() and not p.pointer_steering,"canceled touch keeps grip")
	await process_frame
	tap(hud.door_prompt)
	check(not door.is_gripped() and p.inventory.handle_slot<0,"prompt releases grip")
	var box = s.Fixture.new()
	box.prepare("toolbox",true)
	box.scale = Vector2.ONE * s.FIXTURE_SCALE
	box.position = s.MapFloor.world(281.5,389)
	s.add_child(box)
	box.install_door()
	s.openables.append(box.door)
	await physics_frame
	p.marker.rotation = PI
	p.apply_fitted_posture(p.Posture.SUPINE,box.door.interaction_point()+Vector2.DOWN*12)
	check(box.door.grab(p) and p.inventory.handle_slot==p.Inventory.Slot.FEET,"hook drawer")
	p.toggle_reverse_mode()
	finger(0,at,true)
	drag(0,at+Vector2.DOWN*90)
	for tick in 90:
		p._update_motion(1.0/60)
		if box.door.opened: break
	finger(0,at,false)
	check(box.door.opened and box.door.is_gripped(),"reverse stick pulls drawer")
	var click := InputEventMouseButton.new()
	click.position = at
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)
	check(not box.door.is_gripped(),"desktop click still releases")

func run() -> void:
	if OS.get_cmdline_user_args().size() == 2:
		var dims := OS.get_cmdline_user_args()
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		root.content_scale_size = Vector2i(int(dims[0]),int(dims[1]))
		await process_frame
		check(root.get_visible_rect().size.is_equal_approx(Vector2(root.content_scale_size)),"viewport")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await process_frame
	tap(current_scene.get_node("Menu/Actions/Start"))
	await scene_changed
	await process_frame
	var s = current_scene
	var p = s.player
	var hud = s.get_node("Overlay/Location")
	var tr = hud.get_node("StruggleTrial")
	var sheet = hud.get_node("BodyInspector")
	var at := Vector2(380,335)
	var alt := Vector2(790,415)
	check(s.get_node("InputDevice").using_touch or not OS.has_feature("mobile"),"mobile hints")
	for point in [at,alt]:
		finger(0,point,true)
		check(not p.pointer_steering and p.movement_stick()==Vector2.ZERO,"no movement on tap")
		drag(0,point+Vector2(6,3))
		check(p.movement_stick()==Vector2.ZERO,"dead zone")
		drag(0,point+Vector2(90,0))
		check(p.movement_stick().is_equal_approx(Vector2.RIGHT),"floating origin")
		check(not p._touch_sprint,"full walk without sprint")
		drag(0,point+Vector2(130,0))
		check(p._touch_sprint and p.movement_stick().is_equal_approx(Vector2.RIGHT),"sprint beyond ring")
		drag(0,point+Vector2(108,0))
		check(p._touch_sprint,"sprint threshold jitter")
		drag(0,point+Vector2(88,0))
		check(not p._touch_sprint and p.movement_stick().is_equal_approx(Vector2.RIGHT),"ease back to walk")
		drag(0,point+Vector2(135,0))
		finger(0,point,false,true)
		check(p.movement_stick()==Vector2.ZERO and not p._touch_sprint,"canceled sprint")
	check(s.get_node("InputDevice").using_touch,"touch device")
	check_copy(s,hud)
	var mouse := InputEventMouseButton.new()
	mouse.position = at
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	check(p.pointer_steering and s.walk_stick.contacts.is_empty(),"desktop pointer")
	mouse.pressed = false
	root.push_input(mouse,true)
	check(not p.pointer_steering,"desktop release")
	check(hud.get_node("InventoryBar").shortcut.text=="Tab" and hud.get_node("TechniqueBar").kick.text.begins_with("K"), "return to keyboard labels")
	check(not hud.get_node("MagicHUD").readouts[p.BOLT].shortcut.text.is_empty(), "restore spell digits")
	var pad := InputEventJoypadMotion.new()
	pad.axis = JOY_AXIS_RIGHT_X
	pad.axis_value = 0.4
	root.push_input(pad,true)
	check(hud.get_node("InventoryBar").shortcut.text=="LB" and hud.get_node("TechniqueBar").kick.text.begins_with("RT"), "gamepad labels")
	check(s.get_node("InputDevice").interaction_hint("移到身侧", true, true)=="长按 B　移到身侧", "gamepad hold")
	pad.axis_value = 0.0
	root.push_input(pad,true)
	await process_frame
	check_detail(s)
	finger(0,at,true)
	check(Input.is_action_pressed("move_to_pointer"),"touch mapped to left click")
	drag(0,at+Vector2(45,0))
	check(p.movement_stick().x > 0.2 and p.movement_stick().x < 0.8,"analog travel")
	drag(0,at+Vector2(135,0))
	check(hud.get_node("PauseMenu").open_menu(),"pause while moving")
	finger(0,at,false)
	hud.get_node("PauseMenu").resume.pressed.emit()
	check(p.movement_stick()==Vector2.ZERO and not p._touch_sprint and not Input.is_action_pressed("move_to_pointer"),"no stuck direction")
	if p.uses_standing_hop():
		p.jump_preparation=true
		for press in 2:
			finger(0,at,true)
			drag(0,at+Vector2(88,0))
			check(p.movement_stick().x==float(press),"two flicks to jump")
			finger(0,at,false)
		p.jump_preparation=false
	var point := &""
	for slot in p.body._worn:
		if p.escape.can_choose_qte_method(slot,Method.STRUGGLE):
			point = slot
			break
	check(point != &"","struggle fixture")
	sheet._select(point)
	sheet._act(Method.STRUGGLE)
	await process_frame
	at = tr.board.get_global_rect().get_center()
	alt = Vector2(210,320)
	check(root.get_visible_rect().encloses(tr.instrument_panel.get_global_rect()),"QTE fits")
	tap(tr.help_button)
	await process_frame
	check(tr.help_sheet.visible and not tr.help_sheet.controls.visible and tr.help_sheet.instructions.text.contains("双指"), "touch struggle instructions")
	tap(tr.help_sheet.back)
	await process_frame
	check(not tr.help_sheet.visible, "dismiss touch help")
	tr.help_sheet.present(true, true)
	check(not tr.help_sheet.controls.visible and tr.help_sheet.instructions.text.contains("圆环") and not tr.help_sheet.instructions.text.contains("双指"), "touch slip instructions")
	tr.help_sheet.present(false, false)
	check(tr.help_sheet.controls.visible, "restore keyboard and gamepad help")
	tr.help_sheet.dismiss()
	var game = tr.round_state
	var right: Vector2 = tr.board.get_global_transform_with_canvas() * (tr.board.key_origin(1) + Vector2(0,16))
	var left: Vector2 = tr.board.get_global_transform_with_canvas() * (tr.board.key_origin(0) + Vector2(0,16))
	finger(0,right,true)
	check(game.held==[false,true],"right key on press")
	drag(0,right-Vector2(65,0))
	check(game.held==[false,true],"key press stays on its side")
	finger(1,left,true)
	check(game.held==[true,true],"two keys together")
	finger(0,right,false)
	check(game.held==[true,false],"right released without left tap")
	finger(0,at,true)
	drag(0,at-Vector2(68,0))
	finger(1,left,false,true)
	check(game.held==[true,false],"same side still held by stick")
	finger(0,at,false)
	check(game.held==[false,false],"last contact released")
	finger(0,at,true)
	check(game.held==[false,false],"emulated mouse ignored")
	drag(0,at+Vector2(72,0))
	check(game.held==[false,true],"right only")
	finger(1,alt,true)
	drag(1,alt-Vector2(68,0))
	check(game.held==[true,true],"two thumbs")
	finger(0,at,false)
	check(game.held==[true,false],"one thumb lifted")
	finger(1,alt,false,true)
	check(game.held==[false,false],"touch canceled")
	finger(0,at,true)
	finger(0,at,false)
	check(game.held==[false,false],"tap release")
	var key := InputEventKey.new()
	key.physical_keycode=KEY_D
	key.pressed=true
	root.push_input(key,true)
	check(game.held==[false,true] and not s.get_node("InputDevice").using_touch,"keyboard")
	key.pressed=false
	root.push_input(key,true)
	tap(tr.help_button)
	check(tr.help_sheet.visible and tr.sticks.contacts.is_empty(),"help tap")
	tr.help_sheet.dismiss()
	finger(0,at,true)
	drag(0,at-Vector2(64,0))
	tr.pause_button.pressed.emit()
	finger(0,at,false)
	hud.get_node("PauseMenu").resume.pressed.emit()
	tr._physics_process(.001)
	check(game.held==[false,false] and tr.sticks.contacts.is_empty(),"no stale press after pausing")
	tap(tr.pause_button)
	check(paused and hud.get_node("PauseMenu").visible,"pause tap")
	await process_frame
	tap(hud.get_node("PauseMenu").resume)
	check(not paused and tr.can_process(),"resume tap")
	tr._close()
	for slot in p.body._worn:
		p.body.binding_at(slot).durability = p.body.binding_at(slot).max_durability * 0.4
		if p.escape.can_choose_qte_method(slot,Method.SLIP):
			point = slot
			break
	sheet._select(point)
	sheet._act(Method.SLIP)
	await process_frame
	var slip = tr.slip_board.trial
	check(slip != null,"slip fixture")
	at = tr.slip_board.get_global_rect().get_center()
	var lead_key: Vector2 = tr.slip_board.get_global_transform_with_canvas() * (tr.slip_board.key_origin(slip.lead) + Vector2(0,16))
	finger(0,lead_key,true)
	check(slip.held[slip.lead] and not slip.held[1-slip.lead],"slip key")
	finger(0,lead_key,false)
	check(slip.held==[false,false],"slip key release")
	finger(0,at,true)
	drag(0,at+Vector2(-64 if slip.lead==0 else 64,0))
	check(slip.held[slip.lead] and not slip.held[1-slip.lead],"slip lead")
	tr._advance_round(0.08)
	finger(0,at,false)
	check(slip.held==[false,false],"slip release")
	tr._close()
	p.balance.sequence = PackedInt32Array([KEY_D,KEY_D,KEY_W,KEY_A,KEY_S])
	p.balance.cursor = 0
	p.balance.start_input_window()
	finger(0,alt,true)
	drag(0,alt+Vector2(48,0))
	drag(0,alt+Vector2(72,0))
	check(p.balance.cursor==1,"held direction counted once")
	drag(0,alt+Vector2(60,58))
	drag(0,alt+Vector2(58,60))
	check(p.balance.checking() and p.balance.cursor==1,"diagonal drift does not submit another direction")
	drag(0,alt)
	for dir in [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]:
		drag(0,alt+dir*64)
	finger(0,alt,false)
	check(not p.balance.checking() and p.balance.extra_letters>0,"four directions and repeat")
	var item = p.body.binding_at(point)
	var lock = State.PickTrial.begin(p,item,1.0,func(_result):pass,point)
	lock.ready_in = 0.0
	finger(0,alt,true)
	finger(0,alt,false,true)
	check(lock.misses==0 and lock.hits==0,"cancel doesn't strike")
	lock.phase = lock.zones[0].x + 0.01
	finger(0,alt,true)
	finger(0,alt,false)
	check(lock.hits==1 and lock.misses==0,"tap once")
	lock.phase = lock.zones[1].x + 0.01
	finger(0,at,true)
	drag(0,at+Vector2(0,64))
	drag(0,at+Vector2(0,72))
	finger(0,at,false)
	check(lock.hits==2 and lock.misses==0,"one flick")
	lock.end(lock.Result.CANCEL)
	await process_frame
	await check_grip(s,hud)
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("RESULT ", checks, " checks ", errors, " errors")
	quit(int(errors>0))
