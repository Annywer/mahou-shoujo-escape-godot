extends Node2D

const Icon := preload("res://pixel_top/thin_hook.svg")
const Height := preload("res://items/item.gd").Height
const ROOMS := ["清洁杂物间", "包装杂物间", "员工休息室"]
const ART_RECT := Rect2(-5.5, -3, 11, 11)
var inward := Vector2.DOWN

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"survey_fixtures")

func _draw() -> void:
	draw_texture_rect(Icon, ART_RECT, false)

func survey_bounds() -> Rect2:
	return global_transform * ART_RECT

func contacts(actor, part: StringName) -> bool:
	if (actor.global_position - global_position).dot(inward) < 0.0:
		return false
	return actor.environment_contact(part, global_position + inward * 4.0, Height.HIGH)

func detail() -> Array:
	return ["细挂钩", "墙上固定着一枚细金属钩。", Icon, "", "res://pixel_top/models/thin-hook.tscn", {"height": Height.HIGH}]

# Sample the room side of solid wall runs. Reserve enough floor at the mount for
# the player to walk up and turn, even when the room rolled a large cabinet.
static func wall_sites(floor_node, blocked: Array[Rect2]) -> Dictionary:
	var sites := {}
	for room: String in ROOMS:
		sites[room] = []
	for wall: Rect2 in floor_node.walls:
		var vertical := wall.size.y > wall.size.x
		var tangent := Vector2.DOWN if vertical else Vector2.RIGHT
		var normal := Vector2.RIGHT if vertical else Vector2.DOWN
		var half_span := wall.size.dot(tangent) * 0.5
		var offset := -half_span + 16.0
		while offset <= half_span - 16.0:
			for side: float in [-1.0, 1.0]:
				var facing := normal * side
				var mount := wall.get_center() + tangent * offset + facing * (wall.size.dot(normal) * 0.5 + 0.5)
				var approach := mount + facing * 14.0
				var room: String = floor_node.location_at(approach)
				if not sites.has(room) or floor_node.location_at(mount) != room:
					continue
				var access := Rect2(mount, Vector2.ZERO).expand(mount + facing * 25.0)
				access = access.grow_individual(tangent.x * 8.0, tangent.y * 8.0, tangent.x * 8.0, tangent.y * 8.0)
				if blocked.any(func(rect: Rect2): return rect.intersects(access, true)):
					continue
				sites[room].append([mount, facing])
			offset += 3.0
	return sites
