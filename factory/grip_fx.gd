extends Node2D

const DURATION := 0.32
var elapsed := 0.0
var slipping := false
var actor: Node2D

func play(handle: Node2D, holder: Node2D, slipped: bool) -> void:
	handle.add_child(self)
	z_index = 5
	actor = holder
	global_position = actor.grip_contact()
	slipping = slipped

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION or (not slipping and actor.grip_owner() != get_parent()):
		queue_free()
		return
	if not slipping:
		global_position = actor.grip_contact()
	queue_redraw()

func _draw() -> void:
	var t := elapsed / DURATION
	var travel := 1.0 - (1.0 - t) * (1.0 - t)
	var fade := 1.0 - smoothstep(0.40, 1.0, t)
	var ink := Color(0.06, 0.11, 0.18, fade)
	if slipping:
		for sign_x in [-1, 1]:
			for i in 2:
				var p := Vector2(sign_x * (3 + 6 * travel), i * 3 - 1.5)
				var d := Vector2(sign_x * 2.0, -1)
				draw_line(p-d, p+d, ink, 1.6, true)
				draw_line(p-d, p+d, Color(1.0, 0.58, 0.32, fade), 0.8, true)
	else:
		for a: float in [0.0, PI]:
			var r := 8.5 - 5.0 * travel
			draw_arc(Vector2.ZERO, r, a-0.8, a+0.8, 16, ink, 1.8, true)
			draw_arc(Vector2.ZERO, r, a-0.8, a+0.8, 16, Color(0.53, 0.96, 0.83, fade), 0.9, true)
