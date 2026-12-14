extends RefCounted

const DOCK := 60.0
# Keep the room framing and blindfold reach stable as the HUD changes shape.
const ROOM_VIEW_HEIGHT := 196.5

static var wide := false

static func rect(viewport: Vector2) -> Rect2:
	if wide: return Rect2(Vector2.ZERO, viewport)
	return Rect2(0, 0, roundf(viewport.x * 0.65), viewport.y - DOCK)

static func camera_bias(viewport: Vector2, zoom: Vector2) -> Vector2:
	return (viewport * 0.5 - rect(viewport).get_center()) / zoom
