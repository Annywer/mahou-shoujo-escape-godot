@tool
extends "res://player/footprint.gd"

const Actor := preload("res://player/player.gd")
const RIM_RADIUS := Actor.RIM_RADIUS
const Atlas := preload("res://pixel_top/field_actor.png")
const CELL := Vector2(40,52)
# Only the sprite and its guide scale up. Contact tests still use the footprint.
const PIXEL_SIZE := RIM_RADIUS * 1.38 / 18.0
const PIXEL_RIM := PIXEL_SIZE * 23.0
const WALK := [0,3,0,6]
const DETAIL := 4.0
const DOT_RADIUS := 2.68
var pixel_mode := true
var _last_position := Vector2.ZERO
var _stride := 0.0
var _frame_offset := 0

func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_last_position = global_position
	if not Engine.is_editor_hint():
		var player := get_parent() as Actor
		player.posture_changed.connect(queue_redraw.unbind(1))
		player.inventory.changed.connect(queue_redraw)
		use_pixels(preload("res://factory/display_options.gd").pixel_enabled())
	else:
		set_physics_process(false)

func use_pixels(enabled: bool) -> void:
	pixel_mode = enabled
	_stride = 0.0
	_frame_offset = 0
	_last_position = global_position
	set_notify_local_transform(enabled)
	set_physics_process(enabled)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		queue_redraw()

# Sample once per movement tick. Render frames between ticks must not reset the stride.
func _physics_process(_delta: float) -> void:
	var player := get_parent() as Actor
	var moved := _last_position.distance_to(global_position)
	_last_position = global_position
	if player.posture == Actor.Posture.STANDING and not player.step.active and moved > 0.001 and moved < RIM_RADIUS:
		_stride = fmod(_stride + moved, 16.0)
	else:
		_stride = 0.0
	var next: int = WALK[int(_stride / 4.0)]
	if next != _frame_offset:
		_frame_offset = next
		queue_redraw()

static func draw_actor(canvas: Node2D, pose: int, heading: float, center: Vector2, pixel_size: float, stride := 0) -> void:
	# Upright figures face the camera plane. Only the supine sprite follows the head-to-foot axis.
	var facing := Vector2.UP.rotated(heading)
	var frame := 12
	var angle := heading
	var flip := 1.0
	if pose != Actor.Posture.SUPINE:
		var view := 0 if facing.y > 0.6 else (2 if facing.y < -0.6 else 1)
		flip = -1.0 if view == 1 and facing.x < 0 else 1.0
		frame = (9 if pose == Actor.Posture.SITTING else stride) + view
		angle = 0.0
	canvas.draw_set_transform(center, angle - canvas.global_rotation, Vector2(flip, 1.0) * pixel_size)
	if pose == Actor.Posture.CROUCHING:
		_draw_crouch(canvas, frame % 3)
	else:
		canvas.draw_texture_rect_region(Atlas, Rect2(-CELL * 0.5, CELL), Rect2(Vector2.RIGHT * frame * CELL.x, CELL))

# Keep the standing head and torso at native pixel scale, with tucked knees and grounded boots.
static func _draw_crouch(canvas: Node2D, view: int) -> void:
	var crop := Vector2(CELL.x, 35)
	canvas.draw_texture_rect_region(Atlas, Rect2(-20,-22,crop.x,crop.y), Rect2(Vector2.RIGHT * view * CELL.x, crop))
	var ink := Color("#18142c")
	var boot := Color("#433952")
	var edge := Color("#867490")
	for side in [-1, 1]:
		var x: int = (3 if side < 0 else 7) if view == 1 else side * 6
		var foot: int = x - 5 if view == 1 else side * 5
		canvas.draw_rect(Rect2(x-3,8,7,6),ink)
		canvas.draw_rect(Rect2(x-2,9,5,4),boot)
		canvas.draw_rect(Rect2(x-1,9,3,1),edge)
		canvas.draw_rect(Rect2(mini(x,foot)-2,12,absi(foot-x)+5,4),ink)
		canvas.draw_rect(Rect2(mini(x,foot)-1,12,absi(foot-x)+3,2),boot)
		canvas.draw_rect(Rect2(foot-2,15,6,2),ink)
		canvas.draw_rect(Rect2(foot,15,3,1),edge)

func _draw_pixel_rim(proportions: Vector2, half_arc: float, center: float) -> void:
	# The tip stays at the real interaction point. Leave room for it in the front arc.
	draw_set_transform(Vector2.ZERO, 0.0, proportions / DETAIL)
	var radius := PIXEL_RIM * DETAIL
	var start := -PI * 0.5 + 0.32
	var end := PI * 1.5 - 0.32
	var left := center - half_arc
	var right := center + half_arc
	draw_arc(Vector2.ZERO, radius, start, end, 96, Color("#101726d9"), 1.06 * DETAIL, true)
	draw_arc(Vector2.ZERO, radius, start, end, 96, Color("#c1cee684"), 0.24 * DETAIL, true)
	draw_arc(Vector2.ZERO, radius, left, right, 64, Color("#fff4da"), 0.61 * DETAIL, true)
	if half_arc == PI:
		return
	for angle in [left, right]:
		var dir := Vector2.from_angle(angle)
		draw_line(dir * (radius - 0.65 * DETAIL), dir * (radius + 0.65 * DETAIL), Color("#fff4da"), 0.44 * DETAIL, true)

func _draw_classic(lift: Vector2, proportions: Vector2, half_arc: float, dot_scale: float, center: float) -> void:
	draw_set_transform(lift, 0.0, proportions / DETAIL)
	var paper := Color("#fff6e8")
	var ink := Color("#131a29")
	draw_circle(Vector2.ZERO, RIM_RADIUS * DETAIL, Color("#29394822"), true, -1, true)
	draw_arc(Vector2.ZERO, RIM_RADIUS * DETAIL, 0, TAU, 96, Color("#273141c4"), 1.37 * DETAIL, true)
	draw_arc(Vector2.ZERO, RIM_RADIUS * DETAIL, 0, TAU, 96, paper, 0.92 * DETAIL, true)
	if half_arc < PI:
		draw_arc(Vector2.ZERO, RIM_RADIUS * DETAIL, center + half_arc, center + TAU - half_arc, 72, ink, 0.72 * DETAIL, true)
	draw_set_transform(lift, 0.0, proportions * dot_scale / DETAIL)
	draw_circle(Vector2.ZERO, (DOT_RADIUS + 0.42) * DETAIL, paper, true, -1, true)
	draw_circle(Vector2.ZERO, DOT_RADIUS * DETAIL, ink, true, -1, true)

func jump_guide_radius() -> float:
	return (PIXEL_RIM if pixel_mode else RIM_RADIUS) + 1.7

func _draw() -> void:
	var lift := Vector2.ZERO
	var proportions := Vector2.ONE
	var pose := Actor.Posture.STANDING
	var dot_scale := 1.0
	var half_arc := PI * 0.5
	var arc_center := PI * 0.5
	if not Engine.is_editor_hint():
		var player := get_parent() as Actor
		pose = player.posture
		proportions = Actor.BODY_PROPORTIONS[pose]
		if player.on_stool and pixel_mode:
			lift = Vector2.UP.rotated(-global_rotation) * 3.5
		if player.bounce_left > 0.0:
			var t := 1.0 - player.bounce_left / Actor.BOUNCE_SECONDS
			var first := t < 0.62
			var phase := t / 0.62 if first else (t - 0.62) / 0.38
			lift = Vector2.UP.rotated(-global_rotation) * (7.5 if first else 3.2) * 4.0 * phase * (1.0 - phase)
			draw_set_transform(Vector2.ZERO, -global_rotation, Vector2(1.0, 0.46))
			draw_circle(Vector2.ZERO, RIM_RADIUS, Color("#19203465"), true, -1, true)
		if Actor.Inventory.is_hand(player.inventory.selected) or (player.inventory.hand_capacity == 0 and player.inventory.selected != Actor.Inventory.Slot.FEET):
			var half_angle: float = Actor.HAND_HALF_ANGLE[player.body.arm_grade]
			var sources := Actor.Contact.hand_sources(pose, player.body.upper_back_method)
			if &"upper_arm" in sources:
				half_angle = PI * 0.5
				if pose == Actor.Posture.SUPINE: arc_center = -PI * 0.5
			elif &"shoulder_left" in sources:
				half_angle = PI if pose == Actor.Posture.STANDING else PI * 0.75
			half_arc = PI if half_angle == PI else atan2(sin(half_angle) * proportions.y, cos(half_angle) * proportions.x)
		if player.posture == Actor.Posture.CROUCHING:
			dot_scale = 0.68
		if player.posture == Actor.Posture.STANDING and player.step.active:
			if pixel_mode:
				lift = Vector2.UP.rotated(-global_rotation) * 1.65 * sin(PI * player.step.phase)
			else:
				dot_scale += 0.18 * sin(PI * player.step.phase)
		if player.windup_elapsed > 0.0:
			draw_set_transform(Vector2.ZERO, -global_rotation)
			var radius := jump_guide_radius()
			var end := -PI * 0.5 + TAU * minf(1.0, player.windup_elapsed / player.hop_windup_duration())
			draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color("#15192bdd"), 1.45, true)
			draw_arc(Vector2.ZERO, radius, -PI * 0.5, end, 96, Color("#ffc267"), 0.8, true)
			draw_circle(Vector2.from_angle(end) * radius, 0.86, Color("#fff5ce"), true, -1, true)
	var ink := Color("#131a29")
	# A jumping sprite rises above its ground footprint.
	var origin := Vector2.ZERO if pixel_mode else lift
	if pixel_mode:
		_draw_pixel_rim(proportions, half_arc, arc_center)
		if not Engine.is_editor_hint():
			(get_parent() as Actor).techniques.draw_swing(self)
		# Leave the head clear of the fixed interaction arrow when lying down.
		if pose == Actor.Posture.SUPINE:
			lift += Vector2.DOWN * PIXEL_SIZE * 1.5
		draw_actor(self, pose, global_rotation, lift, PIXEL_SIZE, _frame_offset)
	else:
		_draw_classic(lift, proportions, half_arc, dot_scale, arc_center)
	# Shorten the pixel arrow from its base, keeping the tip on the interaction point.
	var arrow_tip := arrow_base(proportions) + ARROW_SHAPE[0] + origin
	var arrow_scale := Vector2(1.0, 0.72) if pixel_mode else Vector2.ONE
	draw_set_transform(arrow_tip - ARROW_SHAPE[0] * arrow_scale, 0.0, arrow_scale / DETAIL)
	var tip := PackedVector2Array()
	for corner: Vector2 in ARROW_SHAPE:
		tip.append(corner * DETAIL)
	draw_colored_polygon(tip, Color("#ffc267"))
	tip.append(tip[0])
	draw_polyline(tip, ink, 0.55 * DETAIL, true)
	if not Engine.is_editor_hint():
		var player := get_parent() as Actor
		if not pixel_mode:
			player.techniques.draw_swing(self)
		if player.casting == Actor.BOLT:
			draw_set_transform(arrow_tip)
			var radius := (1.0 + 1.6 * player.bolt_charge) * player.cast_progress
			draw_circle(Vector2.ZERO, radius + 1.0, Color("#b38aef6a"), true, -1, true)
			draw_circle(Vector2.ZERO, radius, Color("#f3e8ff"), true, -1, true)
			if player.bolt_charge > 0.0:
				draw_arc(Vector2.ZERO, radius + 1.6, -PI/2, -PI/2 + TAU * player.bolt_charge, 32, Color("#dcbdff"), 0.5, true)
