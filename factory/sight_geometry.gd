extends RefCounted

# Convex, positive-winding world-space polygons. Splitting into convex pieces keeps
# holes (e.g. an old cast inside today's view) out of the renderer's triangulation.
static func rectangle(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

static func bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		rect = rect.expand(point)
	return rect

static func clip_edge(poly: PackedVector2Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	if poly.is_empty():
		return result
	var edge := b - a
	var prev := poly[-1]
	var d := edge.cross(prev - a)
	for curr: Vector2 in poly:
		var e := edge.cross(curr - a)
		if (e < 0.0) != (d < 0.0):
			var cut := prev.lerp(curr, d / (d - e))
			if result.is_empty() or result[-1].distance_squared_to(cut) > 0.00000001:
				result.append(cut)
		if e >= 0.0 and (result.is_empty() or result[-1].distance_squared_to(curr) > 0.00000001):
			result.append(curr)
		prev = curr
		d = e
	if result.size() > 1 and result[0].distance_squared_to(result[-1]) <= 0.00000001:
		result.resize(result.size()-1)
	if result.size() < 3:
		return PackedVector2Array()
	var twice_area := 0.0
	for i in range(1, result.size()-1):
		twice_area += (result[i]-result[0]).cross(result[i+1]-result[0])
	return result if twice_area > 0.00002 else PackedVector2Array()

static func _inside_edge(poly: PackedVector2Array, a: Vector2, b: Vector2) -> bool:
	var edge := b - a
	for point: Vector2 in poly:
		if edge.cross(point - a) < 0.0:
			return false
	return true

static func intersection(poly: PackedVector2Array, other: PackedVector2Array) -> PackedVector2Array:
	return _intersect(poly, other, null)

# Subtraction needs the incoming polygon only for edges that can cut it.
# A repeated vertex has no outside half-plane.
static func _intersect(poly: PackedVector2Array, other: PackedVector2Array, stages) -> PackedVector2Array:
	# Fragments have already been cleaned. External outlines need one initial cut.
	for i in other.size():
		if (i > 0 or stages != null) and _inside_edge(poly, other[i-1], other[i]):
			continue
		if stages != null and other[i-1] != other[i]:
			stages[i] = poly
		poly = clip_edge(poly, other[i-1], other[i])
		if poly.is_empty():
			break
	return poly

# One clipping pass can cut the same fragments dozens of times. Only split
# fragments need new bounds. Work backwards to preserve the drawing order.
var pieces: Array[PackedVector2Array]
var boxes: Array[Rect2] = []
var _stages: Dictionary[int, PackedVector2Array] = {}

func _init(initial: Array[PackedVector2Array]) -> void:
	pieces = initial
	for piece in pieces:
		boxes.append(bounds(piece))

func subtract(cut: PackedVector2Array, box: Rect2) -> void:
	for j in range(pieces.size() - 1, -1, -1):
		if not box.intersects(boxes[j], true):
			continue
		_stages.clear()
		if _intersect(pieces[j], cut, _stages).is_empty():
			continue
		pieces.remove_at(j)
		boxes.remove_at(j)
		var at := j
		for i in _stages:
			var outside := clip_edge(_stages[i], cut[i], cut[i-1])
			if not outside.is_empty():
				pieces.insert(at, outside)
				boxes.insert(at, bounds(outside))
				at += 1

static func center(poly: PackedVector2Array) -> Vector2:
	var total := Vector2.ZERO
	for p in poly:
		total += p
	return total / poly.size()

# Keep the triangle order and discard thin fans at jambs. Submit the whole
# layer at once so new fragments do not allocate individual render buffers.
static func paint_regions(canvas: CanvasItem, polygons: Array[PackedVector2Array], tint: Color) -> void:
	var vertices := PackedVector2Array()
	var indices := PackedInt32Array()
	for poly in polygons:
		var base := vertices.size()
		vertices.append_array(poly)
		for i in range(1, poly.size() - 1):
			if (poly[i] - poly[0]).cross(poly[i+1] - poly[0]) > 0.000001:
				indices.append(base)
				indices.append(base + i)
				indices.append(base + i + 1)
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices, PackedColorArray([tint]))

static func closest(poly: PackedVector2Array, to: Vector2) -> Vector2:
	if Geometry2D.is_point_in_polygon(to, poly):
		return to
	var best := poly[0]
	for i in poly.size():
		var p := Geometry2D.get_closest_point_to_segment(to, poly[i-1], poly[i])
		if p.distance_squared_to(to) < best.distance_squared_to(to):
			best = p
	return best
