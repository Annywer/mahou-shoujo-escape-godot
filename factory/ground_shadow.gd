@tool
extends RefCounted

const CAST := Vector2(3.2, 4.4)
static var _penumbra: StyleBoxFlat

static func paint(canvas: Node2D, bounds: Rect2, height: float, pivot := Vector2.ZERO, angle := 0.0) -> void:
	if _penumbra == null:
		_penumbra = StyleBoxFlat.new()
		_penumbra.bg_color = Color("#18253563")
		_penumbra.shadow_color = _penumbra.bg_color
		_penumbra.shadow_size = 3
		_penumbra.set_corner_radius_all(1)
	# The door leaf rotates under a fixed overhead light.
	var offset := CAST.rotated(-canvas.global_rotation) * height
	canvas.draw_set_transform(pivot + offset, angle)
	canvas.draw_style_box(_penumbra, bounds)
	canvas.draw_set_transform(Vector2.ZERO)
