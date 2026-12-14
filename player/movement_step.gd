extends RefCounted

var active := false
var cooldown := 0.0
var phase := 0.0
var _direction := Vector2.ZERO
var _distance := 0.0
var _travelled := 0.0
var _cost := 0.0
var _duration := 0.0
var _grounded := false

func begin(direction: Vector2, distance: float, duration: float, interval: float, cost: float, grounded: bool) -> void:
	_direction = direction
	_distance = distance
	_travelled = 0.0
	_cost = cost
	_duration = duration
	_grounded = grounded
	phase = 0.0
	# Carry fractional ticks across repeated grounded steps to preserve average speed.
	cooldown = interval + (minf(0.0, cooldown) if grounded else 0.0)
	active = true

func grounded_cost_so_far() -> float:
	return _cost * clampf(_travelled / _distance, 0.0, 1.0) if _grounded and _distance > 0.0 else 0.0

func advance(actor: CharacterBody2D, delta: float) -> float:
	# Sample the current pace even mid-step, including the gap before the next step.
	var travel_delta: float = delta * actor.cast_move_factor
	var probe := _direction * (_distance * travel_delta / maxf(travel_delta, _duration))
	var elapsed: float = travel_delta * actor.door_motion_factor(probe)
	cooldown -= elapsed
	if not active:
		return 0.0
	var next_phase := minf(1.0, phase + elapsed / _duration)
	var motion := _direction * (_distance * (next_phase - phase))
	var start := actor.position
	var blocked: bool = actor.perform_motion(motion)
	var actual := actor.position - start
	_travelled += clampf(actual.dot(_direction), 0.0, motion.length())
	actor.velocity = actual / delta
	phase = next_phase
	if phase < 1.0 and not blocked:
		return 0.0
	active = false
	if blocked:
		if _travelled < 0.001:
			return 0.0
		if _grounded:
			return grounded_cost_so_far()
	return _cost
