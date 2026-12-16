extends RefCounted

# The extended factory uses 0.75 mask texels per world unit.
# Query and drawing sample the same texels.
const DENSITY := 0.75
var bounds: Rect2
var explored_bounds := Rect2()
var image: Image
var texture: ImageTexture
var _rows: Array[PackedInt32Array] = []
var _dirty := false
var _world_to_pixel := Transform2D.IDENTITY

func setup(world: Rect2i) -> void:
	bounds = Rect2(world)
	explored_bounds = Rect2()
	var size := Vector2i(bounds.size * DENSITY).max(Vector2i.ONE)
	# Match the normalized UV sampling used by both map shaders.
	var density := Vector2(size) / bounds.size
	_world_to_pixel = Transform2D(0.0, density, 0.0, -bounds.position * density)
	image = Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	image.fill(Color.BLACK)
	texture = ImageTexture.create_from_image(image)
	_rows.clear()
	_rows.resize(size.y)
	_dirty = false

# Saved rows are already sorted and merged. Rebuild the mask in one pass.
func restore(rows: Array, area: Rect2) -> void:
	explored_bounds = area
	image.fill(Color.BLACK)
	for y in rows.size():
		var row: PackedInt32Array = rows[y]
		_rows[y] = row.duplicate()
		for i in range(0, row.size(), 2):
			image.fill_rect(Rect2i(row[i], y, row[i + 1] - row[i], 1), Color.WHITE)
	_dirty = true
	upload()

func upload() -> void:
	if _dirty:
		texture.update(image)
		_dirty = false

func knows(point: Vector2) -> bool:
	if not bounds.has_point(point):
		return false
	var pixel := Vector2i(_world_to_pixel * point).clamp(Vector2i.ZERO, image.get_size() - Vector2i.ONE)
	return image.get_pixelv(pixel).r > 0.5

# Rasterize convex footprints at pixel centers. Each row stores disjoint
# half-open intervals; revisiting an interval performs no image or texture write.
func remember(poly: PackedVector2Array) -> void:
	if poly.size() < 3: return
	if not explored_bounds.has_area():
		explored_bounds = Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		explored_bounds = explored_bounds.expand(point)
	_scan(poly, true)

func anchor(poly: PackedVector2Array) -> Vector2:
	if not explored_bounds.has_area() or poly.size() < 3:
		return Vector2.INF
	# Walls and rectangular fixtures have the same horizontal span in every row.
	if (poly.size() == 4 and poly[2].x > poly[0].x and poly[2].y > poly[0].y
			and poly[1] == Vector2(poly[2].x, poly[0].y) and poly[3] == Vector2(poly[0].x, poly[2].y)):
		return _rect_anchor(poly[0], poly[2])
	return _scan(poly, false)

func _rect_anchor(top_left: Vector2, bottom_right: Vector2) -> Vector2:
	if not explored_bounds.intersects(Rect2(top_left, bottom_right - top_left), true):
		return Vector2.INF
	var limits := image.get_size()
	var start := Vector2i((_world_to_pixel * top_left - Vector2.ONE * 0.5).ceil()).clamp(Vector2i.ZERO, limits)
	var end := Vector2i((_world_to_pixel * bottom_right - Vector2.ONE * 0.5).ceil()).clamp(Vector2i.ZERO, limits)
	if start.x >= end.x:
		return Vector2.INF
	for y in range(start.y, end.y):
		var hit := _known_span(y, start.x, end.x)
		if hit != Vector2.INF:
			return hit
	return Vector2.INF

func _scan(poly: PackedVector2Array, record: bool) -> Vector2:
	var px := _world_to_pixel * poly
	var low := px[0]
	var high := low
	for p in px:
		low = low.min(p)
		high = high.max(p)
	var y0 := clampi(ceili(low.y - 0.5), 0, _rows.size())
	var y1 := clampi(ceili(high.y - 0.5), 0, _rows.size())
	if y1 <= y0:
		return Vector2.INF
	var width := image.get_width()
	# Skip rasterization only if every row already covers the entire bounding box.
	if record and _covered(maxi(0, floori(low.x)), mini(width, ceili(high.x)), y0, y1):
		return Vector2.INF
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	left.resize(y1 - y0)
	right.resize(y1 - y0)
	left.fill(width)
	for i in px.size():
		var a := px[i - 1]
		var b := px[i]
		if a.y == b.y:
			continue
		var descending := b.y > a.y
		var top := a if descending else b
		var bottom := b if descending else a
		var start := clampi(ceili(top.y - 0.5), y0, y1)
		var end := clampi(ceili(bottom.y - 0.5), start, y1)
		if top.x == bottom.x and start == y0 and end == y1:
			var side := right if descending else left
			side.fill(clampi(ceili(top.x - 0.5), 0, width))
			continue
		var slope := (bottom.x - top.x) / (bottom.y - top.y)
		var x := top.x + (start + 0.5 - top.y) * slope
		for y in range(start, end):
			var col := clampi(ceili(x - 0.5), 0, width)
			if descending:
				right[y - y0] = col
			else:
				left[y - y0] = col
			x += slope
	for y in range(y0, y1):
		var lo := left[y - y0]
		var hi := right[y - y0]
		if lo >= hi:
			continue
		if record:
			_add(y, lo, hi)
		else:
			var hit := _known_span(y, lo, hi)
			if hit != Vector2.INF:
				return hit
	return Vector2.INF

func _covered(lo: int, hi: int, y0: int, y1: int) -> bool:
	for y in range(y0, y1):
		var row := _rows[y]
		var i := row.bsearch(lo, false)
		if i % 2 == 0 or row[i] < hi:
			return false
	return true

func _known_span(y: int, lo: int, hi: int) -> Vector2:
	var row := _rows[y]
	# Odd insertion points lie inside a half-open run. Otherwise try the next start.
	var i := row.bsearch(lo, false)
	if i == row.size() or (i % 2 == 0 and row[i] >= hi):
		return Vector2.INF
	var overlap := lo if i % 2 else row[i]
	return bounds.position + Vector2(overlap + 0.5, y + 0.5) / _world_to_pixel.get_scale()

func _add(y: int, lo: int, hi: int) -> void:
	var row := _rows[y]
	# An interval touching the previous run must merge with it.
	var i := row.bsearch(lo) & ~1
	if i < row.size() and row[i] <= lo and hi <= row[i + 1]:
		return
	image.fill_rect(Rect2i(lo, y, hi - lo, 1), Color.WHITE)
	_dirty = true
	var j := i
	while j < row.size() and row[j] <= hi:
		lo = mini(lo, row[j])
		hi = maxi(hi, row[j + 1])
		j += 2
	if i == j:
		row.insert(i, hi)
		row.insert(i, lo)
	else:
		row[i] = lo
		row[i + 1] = hi
		# Only bridging separate spans changes the length of an existing run.
		if j > i + 2:
			_rows[y] = row.slice(0, i + 2) + row.slice(j)
