extends AudioStreamPlayer2D

const Hinge := preload("res://factory/hinged_door.gd")
const Rail := preload("res://factory/audio/door_rail.wav")
const Creak := preload("res://factory/audio/door_hinge.wav")
const DoorShut := preload("res://factory/audio/door_shut.wav")
const CabinetShut := preload("res://factory/audio/locker_shut.wav")
var fixture: Node2D
var hinged: bool
var small: bool
var travel := 0.0
var distance_this_tick := 0.0
var idle_seconds := 0.0

func _travel() -> float:
	return fixture.angle * fixture.leaf_size.x if hinged else fixture.slide

func attach(door: Node2D, cabinet: bool) -> void:
	fixture = door
	hinged = door is Hinge
	small = cabinet
	travel = _travel()
	name = "DoorFoley"
	max_distance = 360.0
	panning_strength = 0.55
	door.add_child(self)
	set_physics_process(false)
	door.panel_moved.connect(_on_motion)

func _exit_tree() -> void:
	stop()
	stream = null

func _on_motion() -> void:
	var current := _travel()
	var distance := absf(current - travel)
	travel = current
	if is_zero_approx(distance):
		return
	idle_seconds = 0.0
	if is_zero_approx(current):
		distance_this_tick = 0.0
		set_physics_process(false)
		stream = CabinetShut if small else DoorShut
		volume_db = -13.0 if small else -9.0
		pitch_scale = 1.0
		play()
		return
	distance_this_tick += distance
	if not is_physics_processing():
		stream = Creak if hinged else Rail
		_set_speed(distance_this_tick / get_physics_process_delta_time())
		play()
		set_physics_process(true)

func _set_speed(speed: float) -> void:
	var rate := clampf(speed / 52.0, 0.0, 1.0)
	pitch_scale = lerpf(0.78, 1.10, rate) * (1.16 if small else 1.0)
	volume_db = lerpf(-23.0, -9.0, sqrt(rate)) - (3.0 if small else 0.0)

func _physics_process(delta: float) -> void:
	if distance_this_tick > 0.0:
		_set_speed(distance_this_tick / delta)
		distance_this_tick = 0.0
		return
	idle_seconds += delta
	volume_db -= 240.0 * delta
	if idle_seconds >= 0.08:
		stop()
		set_physics_process(false)
