extends Resource

@export var outlines: Dictionary[String, PackedVector2Array] = {}

func shape_for(texture: Texture2D, size: Vector2) -> ConvexPolygonShape2D:
	var model := texture.resource_path.get_file().get_basename()
	var hull := outlines[model].duplicate()
	for i in hull.size():
		hull[i] *= size
	var shape := ConvexPolygonShape2D.new()
	shape.points = hull
	return shape
