extends RefCounted

const OUTSIDE := ["环廊", "东侧出口", "走廊", "出口"]
var _rooms: Dictionary[String, Array] = {}
var _outside: Array[Rect2] = []

func _init(patches: Array[Dictionary]) -> void:
	# Match location_at: the last patch owns the overlap, including door recesses.
	var covered: Array[Rect2] = []
	for i in range(patches.size() - 1, -1, -1):
		var patch := patches[i]
		var pieces: Array[Rect2] = [patch.area]
		for other in covered:
			if not other.intersects(patch.area):
				continue
			var remaining: Array[Rect2] = []
			for piece in pieces:
				_subtract(piece, other, remaining)
			pieces = remaining
		covered.append(patch.area)
		if patch.name in OUTSIDE:
			_outside.append_array(pieces)
		else:
			_rooms.get_or_add(patch.name, []).append_array(pieces)

static func _subtract(area: Rect2, other: Rect2, result: Array[Rect2]) -> void:
	var cut := area.intersection(other)
	if not cut.has_area():
		result.append(area)
		return
	if area.position.y < cut.position.y:
		result.append(Rect2(area.position.x, area.position.y, area.size.x, cut.position.y - area.position.y))
	if area.end.y > cut.end.y:
		result.append(Rect2(area.position.x, cut.end.y, area.size.x, area.end.y - cut.end.y))
	if area.position.x < cut.position.x:
		result.append(Rect2(area.position.x, cut.position.y, cut.position.x - area.position.x, cut.size.y))
	if area.end.x > cut.end.x:
		result.append(Rect2(cut.end.x, cut.position.y, area.end.x - cut.end.x, cut.size.y))

func reach(room: String, loud: bool, view: Rect2) -> Array[Rect2]:
	var areas: Array[Rect2] = []
	if _rooms.has(room):
		areas.assign(_rooms[room])
	elif loud:
		areas.append(view)
	else:
		for area in _outside:
			if view.intersects(area):
				areas.append(view.intersection(area))
	return areas
