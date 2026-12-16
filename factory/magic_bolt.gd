extends Node2D

const Moves := preload("res://player/techniques.gd")
const Patrol := preload("res://factory/patrol.gd")
const Sight := preload("res://factory/sight.gd")
const SPEED := 180.0
const TURN_RATE := 8.0
const MAX_TRAVEL := 288.0
const IMPACT_SECONDS := 0.12

var wave := false
var windup := 0.0
var direction := Vector2.UP
var target: Patrol
var charge := 0.0
var damage := 3
var _remaining := MAX_TRAVEL
var _impact_left := 0.0
var _hit_patrol := false
var _normal := Vector2.ZERO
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

func launch_wave(source: CharacterBody2D, sight: Sight, strong: bool) -> void:
	_setup(source,sight)
	wave = true
	charge = 1.0 if strong else 0.0
	windup = Moves.WAVE_WINDUP
	_remaining = Moves.WAVE_REACH
	global_position = source.marker.global_position + direction * 6.0
	_update_visibility()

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
	_hit_patrol = hit.collider is Patrol or (wave and hit.collider.is_in_group(&"melee_targets"))
	_normal = hit.normal if hit.normal != Vector2.ZERO else -direction
	if _hit_patrol:
		hit.collider.take_hit(damage, false)
		if wave and charge > 0.0 and hit.collider is Patrol:
			hit.collider.push_back(direction * Moves.PUSH_DISTANCE)
	target = null
	_impact_left = IMPACT_SECONDS

func _physics_process(delta: float) -> void:
	if windup > 0.0:
		windup = maxf(0.0,windup-delta)
		global_position = _source.marker.global_position
		if windup > 0.0:
			global_position += direction * lerpf(12.0,6.0,windup / Moves.WAVE_WINDUP)
		else:
			_travel_to(global_position + direction * 12.0)
			_remaining -= 12.0
		_update_visibility()
		queue_redraw()
		return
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

func _draw_wave() -> void:
	draw_set_transform(Vector2.ZERO,direction.angle())
	var size := 6.0 + 2.4 * charge
	var t := 1.0 - _impact_left / IMPACT_SECONDS
	if _impact_left > 0.0:
		draw_arc(Vector2.ZERO,size*(1.0+t),0,TAU,24,Color(0.4,0.85,1.0,1.0-t),1.3,true)
		for i in 12:
			var ray := Vector2.from_angle(i*TAU/12)*size
			draw_line(ray*t,ray*(t+1.0)*(1.0 if i%2 else 1.5),Color(0.8,1,1,1-t),1.2,true)
		size *= 1.0 - t
	elif windup > 0.0:
		var progress := 1.0 - windup/Moves.WAVE_WINDUP
		draw_arc(Vector2.ZERO,size*(2.0-progress),-progress*PI,PI-progress*PI,18,Color("#99eaff"),0.85,true)
		size *= 0.22 + 0.65 * progress
	else:
		var phase := _remaining * 0.14
		var outline := PackedVector2Array()
		for i in 22:
			var angle := -PI + TAU*i/22.0
			var edge := Vector2.from_angle(angle)
			var ripple := 1.0 + 0.09*sin(angle*6.0+phase) + 0.06*sin(angle*11.0-phase)
			outline.append(edge*size*ripple*1.25)
		draw_colored_polygon(outline, Color("#2175f8a0"))
		for i in 7:
			var side := (i-3)*0.29
			var curl := 0.23*sin(phase+i*1.7)
			var tail := Vector2(-2.9+absf(side)*1.1+0.48*sin(phase+i),side+curl)
			var bend := Vector2(-1.2,side*0.94-curl)
			var edge := Vector2(-0.28,side)
			var points := PackedVector2Array()
			for point: Vector2 in [edge-Vector2(0,0.27),bend-Vector2(0,0.14),tail,bend+Vector2(0,0.14),edge+Vector2(0,0.27)]:
				points.append(point*size)
			draw_colored_polygon(points,Color("#249affbe"))
			draw_polyline(PackedVector2Array([edge*size,bend*size,tail*size]),Color("#96faffcb"),0.65,true)
	draw_circle(Vector2.ZERO,size*1.48,Color("#368cff35"))
	draw_circle(Vector2.ZERO,size,Color("#1c88fa"))
	draw_arc(Vector2.ZERO,size*1.06,-2.2,2.2,24,Color("#83faff"),1.4,true)
	for i in 3:
		var angle := i*TAU/3.0+_remaining*0.09
		draw_arc(Vector2.ZERO,size*(1.27+0.07*sin(angle*3.0)),angle,angle+0.96,9,Color("#b5faff"),0.55,true)
	draw_circle(Vector2.ZERO,size*0.78,Color("#81eeff"))
	draw_circle(Vector2(size*0.16,0),size*0.57,Color.WHITE)

func _draw() -> void:
	if wave:
		_draw_wave()
		return
	var radius := lerpf(1.35, 2.6, charge)
	if _impact_left > 0.0:
		var t := 1.0 - _impact_left / IMPACT_SECONDS
		# A wall sheds fragments back into the room. A direct hit blooms in all directions.
		var ink := Color("#ffdc96") if _hit_patrol else Color("#ceb6ff")
		var arc := PI if _hit_patrol else 1.23
		var start := _normal.angle() - arc
		for i in 9:
			var ray := Vector2.from_angle(start + arc * 2.0 * i / 9.0)
			var reach := radius * (5.0 if i % 2 == 0 else 3.2)
			draw_line(ray * reach * t, ray * reach * (0.55 + 0.45 * t), Color(ink, 1.0 - t), 0.85, true)
		draw_arc(Vector2.ZERO, radius + 4.0 * t, start, start + arc * 2.0, 32, Color(ink, 1.0 - t), 0.7, true)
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
