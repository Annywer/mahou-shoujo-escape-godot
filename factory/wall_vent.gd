extends Node2D

const Plan := preload("res://factory/floor.gd")
const REQUIRED_KICKS := 3
const HALF_WIDTH := 11.0
var normal: Vector2
var wall: Rect2
var other
var hits := 0
var opened: bool:
	get: return hits >= REQUIRED_KICKS
const Grille := preload("res://pixel_top/vent.svg")
const Duct := preload("res://pixel_top/vent-open.svg")

# Project each route endpoint onto the room-facing surface of its nearest wall.
func mount(entry: Vector2, walls: Array) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var best := INF
	for rect: Rect2 in walls:
		var face := entry.clamp(rect.position, rect.end)
		var distance := entry.distance_squared_to(face)
		if distance < best:
			best = distance
			wall = rect
			normal = (entry - face).normalized()
			position = face + normal * 0.1
	add_to_group(&"survey_fixtures")
	add_to_group(&"survey_secrets")

# The wall cap occludes the grille. Only its upper lip projects into the room.
const LIP_DEPTH := 2.0

func lip_bounds() -> Rect2:
	var half := normal.orthogonal().abs() * HALF_WIDTH + normal.abs() * (LIP_DEPTH * 0.5)
	return Rect2(global_position + normal * (LIP_DEPTH * 0.5) - half, half * 2.0)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, normal.angle() - PI / 2)
	draw_rect(Rect2(-HALF_WIDTH,0,HALF_WIDTH*2,LIP_DEPTH),Color("#28383f"))
	for x in [-HALF_WIDTH, HALF_WIDTH-1.5]:
		draw_rect(Rect2(x,0,1.5,1.5),Color("#82979a"))
		draw_rect(Rect2(x+0.5,0.5,0.5,0.5),Color("#3a5257"))
	if opened:
		draw_rect(Rect2(-9.5,0,19,1.5),Color("#0c1721"))
		return
	draw_rect(Rect2(-9.5,0,19,1.5),Color("#52696f"))
	draw_rect(Rect2(-9.5,0,19,0.5),Color("#acbfbb"))
	for x in [-3.0,-0.5,2.0]:
		draw_rect(Rect2(x,0,1.5,1.5),Color("#e2ab58"))

func touching(actor: CharacterBody2D) -> bool:
	var point := actor.global_position
	if not in_front(point) or not aligned(point): return false
	# Allow the slanted edge of the prone collision hull to touch the wall.
	var reach: float = actor.marker.radius_toward(actor.posture, normal)
	return normal.dot(point - global_position) <= reach + LIP_DEPTH

func survey_bounds() -> Rect2:
	var half := normal.abs() * (Plan.WALL * 0.5) + normal.orthogonal().abs() * HALF_WIDTH
	var bounds := Rect2(global_position - normal * (Plan.WALL * 0.5) - half, half * 2.0)
	return bounds.merge(Rect2(bounds.position + normal * 2.5, bounds.size))

func in_front(point: Vector2) -> bool:
	return normal.dot(point - global_position) >= 0.0

func aligned(point: Vector2) -> bool:
	return absf(normal.cross(point - global_position)) <= HALF_WIDTH

func kick(point: Vector2, direction: Vector2) -> bool:
	if opened or direction.dot(normal) >= 0.0 or not aligned(point):
		return false
	if absf((point - global_position).dot(normal)) > 0.3:
		return false
	hits += 1
	queue_redraw()
	return true

func open_from_inside() -> void:
	hits = REQUIRED_KICKS
	queue_redraw()

func restore_grille() -> void:
	hits = 0
	queue_redraw()

func landing(actor: CharacterBody2D) -> Vector2:
	var radius: float = actor.marker.radius_toward(actor.posture, normal)
	for offset: float in [0.0, -4.0, 4.0, -8.0, 8.0, -HALF_WIDTH, HALF_WIDTH]:
		var at := global_position + normal.orthogonal() * offset
		for extra: float in [0.6, 2.0, 4.0]:
			var center := at + normal * (radius + extra)
			if actor.marker.fit_center(actor.posture, center, actor.marker.global_rotation, false) != Vector2.INF:
				return center
	return Vector2.INF

func detail(_gamepad := false) -> Array:
	var summary := "飞踢　%d / %d\n踢掉格栅后，躺下向通风口挪动" % [hits, REQUIRED_KICKS]
	if opened:
		summary = "格栅已脱落\n躺下向通风口挪动即可进入"
	var model := "vent_open.tscn" if opened else "vent.tscn"
	return ["墙上通风口", summary, Duct if opened else Grille, "", "res://pixel_top/models/" + model]
