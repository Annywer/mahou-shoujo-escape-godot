extends Control

const StandingLayer := preload("res://factory/standing_layer.gd")
const LayerShader := preload("res://factory/standing_layer.gdshader")
const PoseField := preload("res://factory/art/standing_idle_field.png")
const GazeField := preload("res://factory/art/standing_gaze_field.png")
const ChestField := preload("res://factory/art/standing_chest_field.png")
const TurnField := preload("res://factory/art/standing_turn_field.png")
const TorsoTurn := preload("res://factory/art/standing_turn.tres")
const BaseArt := preload("res://factory/art/hero_base.png")
const UnboundArt := preload("res://factory/art/hero_unbound.png")
const Layers := preload("res://factory/art/portrait_layers.tres")
const ChestLayers := preload("res://factory/art/portrait_chest.tres")
const RedLegs := preload("res://factory/art/portrait_legs.png")
const BlackLegs := preload("res://factory/art/portrait_legs_black.png")
const NavyLayers := preload("res://factory/art/portrait_navy.tres")
const NavyLegs := preload("res://factory/art/portrait_legs_navy.png")
const NavyAnkles := preload("res://factory/art/portrait_ankle_cuffs_navy.png")
const NavyHeels := preload("res://factory/art/portrait_high_heels_navy.png")
const ToeCuffs := preload("res://factory/art/portrait_toe_cuffs.png")
const HighHeels := preload("res://factory/art/portrait_high_heels.png")
const AnkleCuffs := preload("res://factory/art/portrait_ankle_cuffs.png")
const SpreadCalfField := preload("res://factory/art/standing_calf_field.png")
const CalfShift := preload("res://factory/art/standing_calf_shift.tres")
const Face := preload("res://factory/art/portrait_face.tres")
const Expressions := preload("res://factory/art/portrait_expressions.tres")
const Pleasure := preload("res://player/pleasure.gd")
const Body := preload("res://player/body_parts.gd")
const Ink := Color("#37334e")
const PortraitMotion := preload("res://factory/portrait_motion.gd")
enum RingFrame { SINGLE, BELT, FULL_BELT }
var armbinder_motion: PortraitMotion
var armbinder_frame := 0.0
var figure := StandingLayer.new()
var leg_material := ShaderMaterial.new()
var arms := StandingLayer.new()
var chest := StandingLayer.new()
var rings := StandingLayer.new()
var belt := StandingLayer.new()
var gag := StandingLayer.new()
var blindfold := StandingLayer.new()
var collar := StandingLayer.new()
var eye_expression := StandingLayer.new()
var mouth_expression := StandingLayer.new()
var expression_tier := 0
var framed := true
var cloth_material := ShaderMaterial.new()
var eyes_material := ShaderMaterial.new()
var idle_time := 0.0
var chest_position := Vector2.ZERO
var chest_velocity := Vector2.ZERO
var look := Vector2.ZERO
var pointer_position := Vector2.ZERO
var recent_motion := Vector2.ZERO
var pointer_active := false
var direction_active := false

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP if framed else Control.MOUSE_FILTER_IGNORE
	leg_material.shader = preload("res://factory/portrait_legs.gdshader")
	leg_material.set_shader_parameter("spread_calf_field", SpreadCalfField)
	cloth_material.shader = LayerShader
	eyes_material.shader = LayerShader
	for mat: ShaderMaterial in [cloth_material, eyes_material, leg_material]:
		mat.set_shader_parameter(&"pose_field", PoseField)
		mat.set_shader_parameter(&"gaze_field", GazeField)
		mat.set_shader_parameter(&"chest_field", ChestField)
		mat.set_shader_parameter(&"turn_field", TurnField)
	figure.surface.material = leg_material
	figure.texture = BaseArt
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(figure)
	figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	figure.offset_left = 4
	figure.offset_right = -4
	figure.offset_top = 12
	figure.sync_art()
	rings.surface.hide()
	collar.hide()
	gag.hide()
	blindfold.hide()
	for layer in [arms, chest, rings, belt, eye_expression, mouth_expression, gag, blindfold, collar]:
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = figure.stretch_mode
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.surface.material = eyes_material if layer == eye_expression else cloth_material
		figure.add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	get_window().mouse_exited.connect(_clear_pointer)
	_sync_eyes()

func show_armbinder(enabled: bool) -> void:
	if enabled and not armbinder_motion:
		armbinder_motion = PortraitMotion.new()
		add_child(armbinder_motion)
		armbinder_motion.set_clip(preload("res://factory/art/qte/armbinder_idle.res"), preload("res://factory/art/qte/armbinder_atlas.webp"))
		resized.connect(_fit_armbinder)
		_fit_armbinder()
	if armbinder_motion:
		armbinder_motion.visible = enabled
	figure.visible = not enabled

func _fit_armbinder() -> void:
	# Keep the face and the laced panel together in the narrow sidebar. The source ends at the thighs.
	var bounds := Rect2(435, 30, 640, 2274)
	var extent := (size - Vector2(6, 10)).max(Vector2.ONE)
	armbinder_motion.scale = Vector2.ONE * minf(extent.x / bounds.size.x, extent.y / bounds.size.y)
	armbinder_motion.position = Vector2(size.x * 0.5 - bounds.get_center().x * armbinder_motion.scale.x,
			size.y - bounds.end.y * armbinder_motion.scale.y)

func show_equipment(body: Body) -> void:
	leg_material.set_shader_parameter("equipped_legs", RedLegs)
	leg_material.set_shader_parameter("advanced_legs", BlackLegs)
	leg_material.set_shader_parameter("navy_legs", NavyLegs)
	leg_material.set_shader_parameter("ankle_cuffs", AnkleCuffs)
	leg_material.set_shader_parameter("navy_cuffs", NavyAnkles)
	var sole := body.binding_at(&"sole")
	leg_material.set_shader_parameter("heel_plates", NavyHeels if sole and sole.navy else HighHeels)
	figure.texture = UnboundArt if not body.nipple_rings and body.get_parent().portrait_expression_tier() < 0 else BaseArt
	for mat: ShaderMaterial in [cloth_material, eyes_material, leg_material]:
		mat.set_shader_parameter(&"bound_figure", figure.texture == BaseArt)
	var mouth := body.binding_at(&"mouth")
	var eyes := body.binding_at(&"eyes")
	var neck := body.binding_at(&"neck")
	var harness := mouth != null and mouth.kind == Body.Binding.Kind.HARNESS_GAG
	gag.texture = Face.get_frame_texture(&"gag", int(harness))
	blindfold.texture = Face.get_frame_texture(&"blindfold", int(harness))
	gag.visible = harness or (mouth != null and mouth.kind == Body.Binding.Kind.BALL_GAG)
	blindfold.visible = eyes != null and eyes.kind == Body.Binding.Kind.BLINDFOLD
	collar.visible = neck != null and neck.kind == Body.Binding.Kind.COLLAR
	eye_expression.visible = not blindfold.visible
	mouth_expression.visible = not gag.visible
	refresh_expression(body)
	var worn := 0
	var advanced_slots := 0
	var navy_slots := 0
	for i in Body.LIMBS[1].size():
		var leg := body.binding_at(Body.LIMBS[1][i])
		if leg:
			worn |= 1 << i
			if leg.navy: navy_slots |= 1 << i
			if leg.advanced: advanced_slots |= 1 << i
	leg_material.set_shader_parameter("worn_slots", worn)
	leg_material.set_shader_parameter("advanced_slots", advanced_slots)
	leg_material.set_shader_parameter("navy_slots", navy_slots)
	var toe := body.binding_at(&"toes")
	var toe_plate := RedLegs
	if toe:
		toe_plate = ToeCuffs if toe.kind == Body.Binding.Kind.TOE_CUFFS else (NavyLegs if toe.navy else (BlackLegs if toe.advanced else RedLegs))
	leg_material.set_shader_parameter("toe_plate", toe_plate)
	var ankle := body.binding_at(&"ankle")
	var pose := 0
	if ankle and ankle.kind == Body.Binding.Kind.LEATHER_ANKLE_CUFFS:
		if body.ankles_together:
			pose = 3
		else:
			pose = 2 if body.is_worn(&"mid_calf") or body.forefoot_binding_count > 0 else 1
	leg_material.set_shader_parameter("cuff_pose", pose)
	leg_material.set_shader_parameter("cuff_level", ankle.level if pose else 0)
	leg_material.set_shader_parameter("wearing_heels", body.wearing_heels)
	collar.texture = _belt_frame(Face, &"collar", 0, neck)
	var full := body.active_effects.has(Body.Status.Id.ARMS_BOUND)
	var grade := 3 if full else body.arm_impairment
	if body.is_worn(&"armbinder"):
		# Only the exposed upper arm can show a separate front-facing belt.
		grade = int(body.is_worn(&"upper_arm_top"))
		full = false
	# The arm harness has one shared illustration per impairment stage.
	var arm_belt: Body.Binding
	for point in Body.LIMBS[0]:
		var arm := body.binding_at(point)
		if arm and not body.covered_by_armbinder(point) and (arm.advanced or arm.navy) and (full or body.contact_profile(point) != &"hand"):
			arm_belt = arm
			if arm.navy: break
	arms.texture = _belt_frame(Layers, &"arms", grade - 1, arm_belt) if grade > 0 else null
	var chest_item := body.binding_at(&"nipples")
	chest.texture = _belt_frame(ChestLayers, &"chest", int(full), chest_item) if chest_item and chest_item.kind == Body.Binding.Kind.BELT else null
	# Each belted pose leaves the leather clear and places both rings below its edge.
	var ring_frame := RingFrame.SINGLE
	if chest.texture:
		ring_frame = RingFrame.FULL_BELT if full else RingFrame.BELT
	rings.texture = ChestLayers.get_frame_texture(&"rings", ring_frame) if body.nipple_rings else null
	var gear := body.binding_at(&"vagina_outer")
	belt.texture = _belt_frame(Layers, &"belt", int(full), gear) if gear and gear.kind == Body.Binding.Kind.CROTCH_BELT else null

	for layer: StandingLayer in [figure, arms, chest, rings, belt, gag, blindfold, collar]:
		layer.sync_art()
	_sync_eyes()

func _belt_frame(sheet: SpriteFrames, animation: StringName, frame: int, binding: Body.Binding) -> Texture2D:
	if binding and binding.navy:
		return NavyLayers.get_frame_texture(animation, frame)
	return sheet.get_frame_texture(animation + "_black" if binding and binding.advanced else animation, frame)

func refresh_expression(body: Body) -> void:
	var next := maxi(0, body.get_parent().portrait_expression_tier())
	if next == expression_tier:
		return
	expression_tier = next
	eye_expression.texture = Expressions.get_frame_texture(&"eyes", next - 1) if next > 0 else null
	mouth_expression.texture = Expressions.get_frame_texture(&"mouth", next - 1) if next > 0 else null

	eye_expression.sync_art()
	mouth_expression.sync_art()
	_sync_eyes()

# Keep each message's face and equipment as they appeared when it was posted.
func message_face() -> Array[Texture2D]:
	var tier := expression_tier
	# The expression plates are registered against the bound portrait's face.
	var layers: Array[Texture2D] = [figure.texture]
	if tier > 0:
		if not blindfold.visible:
			layers.append(Expressions.get_frame_texture(&"eyes", tier - 1))
		if not gag.visible:
			layers.append(Expressions.get_frame_texture(&"mouth", tier - 1))
	for overlay in [gag, blindfold, collar]:
		if overlay.visible:
			layers.append(overlay.texture)
	return layers

func _sync_eyes() -> void:
	var base_profile := 0 if figure.texture == UnboundArt else 1
	leg_material.set_shader_parameter(&"eye_profile", base_profile if not blindfold.visible and expression_tier == 0 else -1)
	eyes_material.set_shader_parameter(&"eye_profile", expression_tier + 1 if not blindfold.visible and expression_tier > 0 else -1)

func _clear_pointer() -> void:
	pointer_active = false
	recent_motion = Vector2.ZERO

func _in_sidebar(point: Vector2) -> bool:
	return framed and point.x >= get_global_transform_with_canvas().origin.x

func _gaze_radius() -> float:
	return clampf(get_global_transform_with_canvas().x.length() * size.x * 0.08, 10.0, 27.0)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if (event is InputEventMouseMotion and not event.relative.is_zero_approx()) or (event is InputEventMouseButton and event.pressed):
		if pointer_active and event is InputEventMouseMotion and _in_sidebar(pointer_position) and _in_sidebar(event.position):
			recent_motion = (recent_motion + (event.position - pointer_position) / _gaze_radius()).limit_length(1.0)
		else:
			recent_motion = Vector2.ZERO
		pointer_position = event.position
		pointer_active = true
		direction_active = false
	elif (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.20):
		for action: StringName in [&"move_west", &"move_east", &"move_north", &"move_south", &"stick_west", &"stick_east", &"stick_north", &"stick_south", &"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
			if event.is_action_pressed(action):
				_clear_pointer()
				direction_active = true
				break

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if armbinder_motion and armbinder_motion.visible:
		armbinder_frame = fmod(armbinder_frame + delta * armbinder_motion.fps, armbinder_motion.last_frame)
		armbinder_motion.seek(armbinder_frame)
		return
	idle_time = fmod(idle_time + delta, TorsoTurn.max_domain)
	var phase := idle_time * TAU / 14.0
	var turn := TorsoTurn.sample(idle_time)
	leg_material.set_shader_parameter("calf_shift", CalfShift.sample(fmod(idle_time, CalfShift.max_domain)))
	var target := Vector2.ZERO
	var follow_rate := 10.0
	if pointer_active and get_viewport_rect().has_point(pointer_position):
		var eyes_at := figure.surface.get_global_transform_with_canvas() * Vector2(332, 302)
		var offset := pointer_position - eyes_at
		if _in_sidebar(pointer_position):
			var radius := _gaze_radius()
			var direct := (offset / (Vector2.ONE * radius + offset.abs())).limit_length(1.0)
			# Distant controls still leave room for a glance following a short mouse stroke.
			var motion_weight := 0.55 * smoothstep(3.0 * radius, 6.0 * radius, offset.length())
			target = direct.lerp(recent_motion, motion_weight) * Vector2(1.35, 1.5)
			follow_rate = 18.0
		else:
			var span := maxf(54.0, figure.surface.scale.x * 280.0)
			target = offset / (span + offset.length())
	elif direction_active:
		target = Input.get_vector("move_west", "move_east", "move_north", "move_south")
		var stick := Input.get_vector("stick_west", "stick_east", "stick_north", "stick_south")
		if stick.length_squared() > target.length_squared():
			target = stick
		if target.is_zero_approx():
			target = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	look = look.lerp(target, 1.0 - exp(-delta * follow_rate))
	recent_motion *= exp(-delta * 3.0)
	var idle := Vector2(0.65 * sin(phase * 2.0) + 0.20 * sin(phase), sin(phase * 3.0))
	var follow := _chest_follow(Vector2(idle.x + 0.22 * turn, -idle.y), delta)
	for mat: ShaderMaterial in [cloth_material, eyes_material, leg_material]:
		mat.set_shader_parameter(&"idle_pose", idle)
		mat.set_shader_parameter(&"torso_turn", turn)
		mat.set_shader_parameter(&"chest_offset", follow)
	for mat: ShaderMaterial in [eyes_material, leg_material]:
		mat.set_shader_parameter(&"look", look)

func _chest_follow(target: Vector2, delta: float) -> Vector2:
	# Closed-form damped spring around the moving rib cage, in portrait pixels.
	var lag := chest_position - target
	var decay := exp(-4.2 * delta)
	var wave := sin(5.6 * delta) / 5.6
	var hold := cos(5.6 * delta)
	chest_position = target + decay * (lag * hold + (chest_velocity + lag * 4.2) * wave)
	chest_velocity = decay * (chest_velocity * hold - (lag * 49.0 + chest_velocity * 4.2) * wave)
	return ((chest_position - target) * Vector2(46.0, 29.0)).clamp(Vector2(-8, -8), Vector2(8, 8))

func _draw() -> void:
	if not framed:
		return
	var paper := Color("#484977")
	var lilac := Color("#797ca9")
	var edge := Color("#f3ecfd60")
	for i in 64:
		var t := float(i) / 63
		draw_rect(Rect2(0, size.y * i / 64, size.x, ceilf(size.y / 64) + 1), paper.lerp(lilac, t).lerp(Color("#b4a7d9"), sin(t*PI)*.50))
	var center := Vector2(size.x * 0.5, size.y * 0.32)
	for i in 64:
		var axis := Vector2.from_angle(TAU*i/64)
		draw_line(center+axis*size.x*.64,center+axis*(size.x*.64+(8 if i%4==0 else 4)),edge,1,true)
	for point in [Vector2(.14,.18),Vector2(.83,.32),Vector2(.12,.60),Vector2(.81,.84),Vector2(.22,.88)]:
		preload("res://factory/interface_finish.gd").spark(self,size*point,7,Color("#fff9e3d9"))
	for radius: float in [size.x * 0.63, size.x * 0.69, size.x * 1.3]:
		draw_arc(center, radius, 0, TAU, 160, edge, 1, true)
	draw_line(Vector2(0, size.y * 0.75), Vector2(size.x, size.y * 0.52), edge, 1, true)
	draw_line(Vector2(0, size.y * 0.77), Vector2(size.x, size.y * 0.54), edge, 1, true)
	var rim := Rect2(Vector2(9, 9), size - Vector2(18, 18))
	draw_rect(rim, Color("#ffffff73"), false, 1)
	var gold := preload("res://factory/interface_finish.gd").Gold
	for d in [Vector2.ONE, Vector2(-1,1), Vector2(1,-1), -Vector2.ONE]:
		var corner: Vector2 = rim.get_center()-rim.size*.5*d
		draw_line(corner, corner + Vector2(d.x * 17, 0), gold, 2)
		draw_line(corner, corner + Vector2(0, d.y * 17), gold, 2)
