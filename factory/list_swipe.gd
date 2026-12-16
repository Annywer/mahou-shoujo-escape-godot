extends RefCounted

const MaxRows := 5
const Slop := 10.0
var start := Vector2.INF
var offset := 0.0
var scrolling := false

static func style(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 9
	var grip := StyleBoxFlat.new()
	grip.bg_color = Color("#91d6c6")
	grip.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("grabber", grip)

# Use canvas coordinates because a scrolled button moves under the finger.
# Only a completed tap returns its starting point in the control's local space.
func tap(control: Control, bar: VScrollBar, event: InputEvent) -> Vector2:
	if event.device != InputEvent.DEVICE_ID_EMULATION or not event is InputEventMouse:
		return Vector2.INF
	var point: Vector2 = control.get_global_transform() * event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		control.accept_event()
		if event.pressed:
			start = point
			offset = bar.value
			scrolling = false
		else:
			var origin := start
			start = Vector2.INF
			if not event.canceled and not scrolling and origin.distance_to(point) <= Slop:
				return control.get_global_transform().affine_inverse() * origin
	elif event is InputEventMouseMotion and start.is_finite():
		control.accept_event()
		if scrolling or start.distance_to(point) > Slop:
			scrolling = true
			bar.value = offset + start.y - point.y
	return Vector2.INF
