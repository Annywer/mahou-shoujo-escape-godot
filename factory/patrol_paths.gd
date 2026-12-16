extends RefCounted

# The outer service corridors leave just under six units of centre-line clearance.
const STEP := 5

# Patrols of the same radius and collision mask share map geometry. Queries run
# synchronously on the physics thread; the route and retry timer stay per unit.
class Grid extends AStarGrid2D:
	const MAX_HITS := 1024
	const EDGE_EPSILON := 0.002
	var query := PhysicsShapeQueryParameters2D.new()
	var space: PhysicsDirectSpaceState2D
	var dirty: Dictionary[Rect2i, bool] = {}
	var revision := 0
	var next_row: int

	func _init(world: World2D, bounds: Rect2i, radius: float, mask: int) -> void:
		space = world.direct_space_state
		var circle := CircleShape2D.new()
		circle.radius = radius
		query.shape = circle
		query.collision_mask = mask
		region = Rect2i(bounds.position / STEP, bounds.size / STEP + Vector2i.ONE)
		cell_size = Vector2.ONE * STEP
		diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		next_row = region.position.y

	func door_moved(sweep: Rect2, layers: int) -> void:
		if not (query.collision_mask & layers):
			return
		# Unbuilt rows will sample the new pose on their first pass.
		var built := Rect2i(region.position.x, region.position.y, region.size.x, next_row - region.position.y)
		var area := _cells(sweep.grow(query.shape.radius)).intersection(built)
		if area.has_area():
			dirty[area] = true

	func clear_between(origin: Vector2, target: Vector2) -> bool:
		query.transform = Transform2D(0.0, origin)
		query.motion = target - origin
		return space.cast_motion(query)[0] >= 1.0

	func _scan(area: Rect2i) -> void:
		query.motion = Vector2.ZERO
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var id := Vector2i(x, y)
				query.transform = Transform2D(0.0, get_point_position(id))
				set_point_solid(id, not space.intersect_shape(query, 1).is_empty())

	func _cells(bounds: Rect2) -> Rect2i:
		var first := Vector2i((bounds.position / STEP).ceil())
		var last := Vector2i((bounds.end / STEP).floor())
		return Rect2i(first, last - first + Vector2i.ONE)

	# Release the temporary query shape before sampling corners. Resized door
	# panels must be visible to the physics broad phase in this same tick.
	func _row_shapes(area: Rect2i) -> Array[Dictionary]:
		var window := Rect2(get_point_position(area.position), Vector2(area.size - Vector2i.ONE) * STEP)
		var shape := RectangleShape2D.new()
		shape.size = window.grow(query.shape.radius + STEP * 0.5).size
		var probe := PhysicsShapeQueryParameters2D.new()
		probe.shape = shape
		probe.transform = Transform2D(0.0, window.get_center())
		probe.collision_mask = query.collision_mask
		probe.exclude = query.exclude
		return space.intersect_shape(probe, MAX_HITS)

	func _populate(area: Rect2i) -> void:
		var hits := _row_shapes(area)
		if hits.size() == MAX_HITS:
			_scan(area)
			return
		for hit in hits:
			var body: CollisionObject2D = hit.collider
			var source := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape2D
			if not source:
				_scan(area)
				return
			_mark_shape(source, area)

	func _mark_shape(source: CollisionShape2D, area: Rect2i) -> void:
		var pose := source.global_transform
		var radius: float = query.shape.radius
		var box := pose * source.shape.get_rect()
		var reach := box.grow(radius)
		var outer := _cells(reach.grow(EDGE_EPSILON)).intersection(area)
		if not outer.has_area():
			return
		# Let physics resolve rotated shapes, polygons and near-tangent grid points.
		if (not source.shape is RectangleShape2D or not _axis_aligned(pose, source.shape.size)
				or outer != _cells(reach.grow(-EDGE_EPSILON)).intersection(area)):
			_scan(outer)
			return
		# Only the four corners of the expanded rectangle can miss the circle.
		fill_solid_region(outer, true)
		var inner := _cells(box)
		var low := inner.position.clamp(outer.position, outer.end)
		var high := inner.end.clamp(outer.position, outer.end)
		for xs: Vector2i in [Vector2i(outer.position.x, low.x), Vector2i(high.x, outer.end.x)]:
			if xs.y <= xs.x:
				continue
			if low.y > outer.position.y:
				_scan(Rect2i(xs.x, outer.position.y, xs.y - xs.x, low.y - outer.position.y))
			if high.y < outer.end.y:
				_scan(Rect2i(xs.x, high.y, xs.y - xs.x, outer.end.y - high.y))

	func _axis_aligned(pose: Transform2D, size: Vector2) -> bool:
		# Measure drift in world units so a quarter-turn tolerates float rounding.
		var x := (pose.x * size.x).abs()
		var y := (pose.y * size.y).abs()
		return minf(x.y + y.x, x.x + y.y) < EDGE_EPSILON

	func build_rows(count: int) -> bool:
		if next_row == region.end.y:
			return true
		if is_dirty():
			update()
		var rows := mini(count, region.end.y - next_row)
		_populate(Rect2i(region.position.x, next_row, region.size.x, rows))
		next_row += rows
		return next_row == region.end.y

	func sync() -> void:
		build_rows(region.size.y)
		if dirty.is_empty():
			return
		for area: Rect2i in dirty:
			# Rebuild the sweep like a fresh strip, including space vacated by the leaf.
			fill_solid_region(area, false)
			_populate(area)
		dirty.clear()
		revision += 1

	func nearest(point: Vector2) -> Vector2i:
		var center := Vector2i((point / STEP).round())
		# A clear point strictly inside the center cell has a unique nearest node.
		if is_in_boundsv(center) and not is_point_solid(center):
			var at := get_point_position(center)
			var offset := (point - at).abs()
			if maxf(offset.x, offset.y) < STEP * 0.5 and clear_between(point, at):
				return center
		var found := region.end
		var best := INF
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var id := center + Vector2i(dx, dy)
				if not is_in_boundsv(id) or is_point_solid(id):
					continue
				var at := get_point_position(id)
				var distance := point.distance_squared_to(at)
				if distance < best and clear_between(point, at):
					best = distance
					found = id
		return found

var path := PackedVector2Array()
var _next := 0
var _grid: Grid
var _revision := -1
var goal := Vector2.INF
var _allow_partial := false
var retry := 0.0

func waypoint(origin: Vector2, target: Vector2, grid: Grid, delta: float, approach_only := false) -> Vector2:
	if grid.clear_between(origin, target):
		path.clear()
		_next = 0
		retry = 0.0
		return target
	grid.sync()
	retry -= delta
	var changed := _allow_partial != approach_only or goal.distance_squared_to(target) > STEP * STEP
	if grid != _grid or _revision != grid.revision or changed or (_next == path.size() and retry <= 0.0):
		var start := grid.nearest(origin)
		var end := grid.nearest(target)
		# A sound can come from the solid face of a cabinet or vent.
		if approach_only and end == grid.region.end:
			end = Vector2i((target / STEP).round())
		if start != grid.region.end and grid.is_in_boundsv(end):
			path = grid.get_point_path(start, end, approach_only)
		else:
			path.clear()
		_grid = grid
		_revision = grid.revision
		_next = 0
		goal = target
		_allow_partial = approach_only
		retry = 0.5
	while _next < path.size() and origin.distance_squared_to(path[_next]) < 0.25:
		_next += 1
	while _next + 1 < path.size() and grid.clear_between(origin, path[_next + 1]):
		_next += 1
	return path[_next] if _next < path.size() else origin
