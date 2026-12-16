extends Control

const ArmAtlas := preload("res://factory/art/qte/arm_atlas.webp")
const LegAtlas := preload("res://factory/art/qte/leg_atlas.webp")
const Portrait := preload("res://factory/portrait_panel.gd")
var still: Portrait
var still_point: StringName
var figure := preload("res://factory/portrait_motion.gd").new()
var frame := 0.0
var playing := false
var paid_this_tick := false

func _init() -> void:
	custom_minimum_size = Vector2(260, 254)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_fit)
	add_child(figure)
	hide()

func present(body: Portrait.Body, point: StringName, target: Portrait.Body.Binding = null) -> void:
	reset()
	var mesh_path: String
	var atlas: Texture2D
	show()
	var use_still := body.is_worn(&"suit") or Portrait.is_armbinder_view(body, point)
	# A restored summary can outlive its target. The action meshes include leather.
	if not target:
		target = body.binding_at(point)
	if target and (target.family == Portrait.Body.Binding.Family.ROPE or target.is_tape):
		use_still = true
	match &"" if use_still else body.contact_profile(point):
		&"upper_arm", &"forearm", &"hand":
			mesh_path = "res://factory/art/qte/arm_motion.res"
			atlas = ArmAtlas
		&"thigh", &"calf", &"foot":
			mesh_path = "res://factory/art/qte/leg_motion.res"
			atlas = LegAtlas
		_:
			clip_contents = true
			figure.hide()
			if not still:
				still = Portrait.new()
				still.framed = false
				add_child(still)
				move_child(still, 0)
				still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				still.offset_top = 6
				still.offset_bottom = -6
				body.get_parent().pleasure.value_changed.connect(still.refresh_expression.bind(body).unbind(1))
				body.get_parent().pleasure.changed.connect(still.refresh_expression.bind(body))
				body.equipment_changed.connect(func():
					if still.is_visible_in_tree():
						_refresh_still(body))
			still_point = point
			_refresh_still(body)
			still.show()
			return
	if still:
		still.hide()
	figure.show()
	if figure.texture != atlas:
		figure.set_clip(load(mesh_path), atlas)
		_fit()

func _refresh_still(body: Portrait.Body) -> void:
	still.show_equipment(body)
	var item := body.binding_at(still_point)
	var rear := still.upper_rope and item and (item.is_tape or (item.upper_rope and still_point in Portrait.Body.Upper.BACK_SLOTS))
	still.show_facing(body, still_point, Portrait.Facing.BACK if rear else Portrait.Facing.AUTO)

func _fit() -> void:
	figure.fit(Rect2(Vector2(4, 4), size - Vector2(8, 8)))
	if figure.texture == ArmAtlas:
		figure.position.y = size.y - figure.canvas_size.y * figure.scale.y

func _draw() -> void:
	preload("res://factory/interface_finish.gd").portrait_field(self)

func on_stamina_spent(amount: float) -> void:
	if amount > 0.0 and figure.is_visible_in_tree():
		paid_this_tick = true
		playing = true

func advance(delta: float) -> void:
	if not playing:
		return
	frame += delta * figure.fps
	if frame >= figure.last_frame:
		if not paid_this_tick:
			reset()
			return
		frame = fmod(frame, figure.last_frame)
	paid_this_tick = false
	figure.seek(frame)

func reset() -> void:
	playing = false
	paid_this_tick = false
	frame = 0.0
	if figure.mesh:
		figure.seek(0.0)
