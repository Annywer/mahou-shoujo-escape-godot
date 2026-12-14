extends Node2D

const Patrol := preload("res://factory/patrol.gd")
const Sight := preload("res://factory/sight.gd")
const SPEED := 180.0
const TURN_RATE := 8.0
const MAX_TRAVEL := 288.0
const IMPACT_SECONDS := 0.12

var direction := Vector2.UP
var target: Patrol
var charge := 0.0
var damage := 3
var _remaining := MAX_TRAVEL
var _impact_left := 0.0
var _trail := PackedVector2Array()
var _source: CharacterBody2D
var _sight: Sight
var _ray := PhysicsRayQueryParameters2D.new()

func _setup(source: CharacterBody2D, sight: Sight) -> void:
	_source = source
	_sight = sight
	_ray.collision_mask = 1 | Patrol.AIRBORNE_LAYER
	_ray.exclude = [source.get_rid()]
	_ray.hit_from_inside = true
	z_index = 3
	process_physics_priority = 4

func launch(source: CharacterBody2D, sight: Sight, tip: Vector2) -> void:
	_setup(source, sight)
	# The arrow may extend through a thin door while the body is flush against it.
	global_position = source.marker.global_position
	_travel_to(tip)
	_update_visibility()

func resume_flight(source: CharacterBody2D, sight: Sight) -> void:
	# The muzzle segment was already tested before saving.
	_setup(source, sight)
	_update_visibility()

func _travel_to(end: Vector2) -> void:
	_ray.from = global_position
	_ray.to = end
	var hit := get_world_2d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		global_position = end
		return
	global_position = hit.position
	if hit.collider is Patrol:
		hit.collider.take_hit(damage, false)
	target = null
	_impact_left = IMPACT_SECONDS

func _physics_process(delta: float) -> void:
	if _impact_left > 0.0:
		_impact_left = maxf(0.0, _impact_left - delta)
		if _impact_left <= 0.0:
			queue_free()
	else:
		if not is_instance_valid(target) or target.health == 0 or _source.body.blindfold_level > 0:
			target = null
		if target and _remaining < MAX_TRAVEL:
			var offset := target.global_position - global_position
			if not offset.is_zero_approx():
				var rate := maxf(TURN_RATE, 2.2 * SPEED / maxf(offset.length(), 1.0))
				direction = Vector2.from_angle(rotate_toward(direction.angle(), offset.angle(), rate * delta))
		var step := minf(SPEED * delta, _remaining)
		_trail.append(global_position)
		if _trail.size() > 6:
			_trail.remove_at(0)
		_travel_to(global_position + direction * step)
		_remaining -= step
		if _remaining <= 0.0 and _impact_left == 0.0:
			queue_free()
	_update_visibility()
	queue_redraw()

func _update_visibility() -> void:
	visible = _sight.can_see(global_position, false, true)

func _draw() -> void:
	var radius := lerpf(1.35, 2.6, charge)
	if _impact_left > 0.0:
		var t := 1.0 - _impact_left / IMPACT_SECONDS
		for i in 8:
			var ray := Vector2.from_angle(direction.angle() + TAU * i / 8.0)
			var reach := radius * (3.8 if i % 2 == 0 else 2.6)
			draw_line(ray * reach * t, ray * reach * (0.55 + 0.45 * t), Color(0.93, 0.86, 1.0, 1.0 - t), 0.6, true)
		draw_arc(Vector2.ZERO, radius + 4.0 * t, 0.0, TAU, 32, Color(0.87, 0.74, 1.0, 1.0 - t), 0.7, true)
		draw_circle(Vector2.ZERO, radius * (1.0 - t), Color("#f6edff"), true, -1, true)
		return
	var previous := Vector2.ZERO
	for i in range(_trail.size() - 1, -1, -1):
		var point := to_local(_trail[i])
		var weight := (i + 1.0) / _trail.size()
		if previous.distance_squared_to(point) > 0.01:
			draw_line(previous, point, Color(0.73, 0.61, 1.0, weight * 0.75), radius * weight * 1.5, true)
			draw_line(previous, point, Color(0.92, 0.89, 1.0, weight), radius * weight * 0.52, true)
		previous = point
	draw_circle(Vector2.ZERO, radius * 1.9, Color("#ad83f352"), true, -1, true)
	draw_circle(Vector2.ZERO, radius * 1.2, Color("#c49bff"), true, -1, true)
	draw_circle(Vector2.ZERO, radius * 0.74, Color("#fff8ff"), true, -1, true)
	if charge > 0.0:
		var axis := direction.orthogonal() * radius * (1.0 + charge)
		draw_line(-axis, axis, Color(1, 1, 1, charge), 0.55, true)
