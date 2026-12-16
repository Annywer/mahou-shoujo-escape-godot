extends Button

signal swap_requested(source: Button, destination: Button)
signal charge_started
signal charge_released

const HOLD_SECONDS := 0.2
var charge_slot := false
var _waiting := false
var _charging := false
var _elapsed := 0.0
var _targeted := false
var aiming := false:
	set(value):
		aiming = value
		queue_redraw()
var _remaining := 0.0
var _full := 1.0
var _charges := false

func _ready() -> void:
	set_process(false)
	mouse_exited.connect(_clear_target)

func _gui_input(event: InputEvent) -> void:
	if not charge_slot or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_waiting = not disabled
		_elapsed = 0.0
		# The number corner remains a drag handle even after a long press.
		set_process(_waiting and not Rect2(0, 0, 22, 22).has_point(event.position))
	else:
		if _waiting and not disabled and Rect2(Vector2.ZERO, size).has_point(event.position):
			charge_started.emit()
			charge_released.emit()
		elif _charging:
			charge_released.emit()
		_clear_press()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= HOLD_SECONDS:
		_waiting = false
		_charging = not disabled
		set_process(false)
		if _charging:
			charge_started.emit()

func _clear_press() -> void:
	set_process(false)
	_waiting = false
	_charging = false

func _get_drag_data(_at_position: Vector2) -> Variant:
	if _charging or get_tree().paused:
		return null
	_clear_press()
	var preview := Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph := TextureRect.new()
	glyph.texture = icon
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.modulate = Color("#ddd6ff")
	glyph.size = Vector2(34, 34)
	glyph.position = -glyph.size * 0.5
	preview.add_child(glyph)
	set_drag_preview(preview)
	return self

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var accepts: bool = data is Button and data != self and data.get_parent() == get_parent() and not get_tree().paused
	if accepts != _targeted:
		_targeted = accepts
		queue_redraw()
	return accepts

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(at_position, data):
		swap_requested.emit(data, self)

func _clear_target() -> void:
	if _targeted:
		_targeted = false
		queue_redraw()

func set_remaining(left: float, full: float, charges: bool) -> void:
	if _remaining == left: return
	_remaining = left
	_full = full
	_charges = charges
	queue_redraw()

func _get_tooltip(_at: Vector2) -> String:
	if _remaining <= 0.0: return tooltip_text
	return tooltip_text + ("\n剩余 %d 次" if _charges else "\n剩余 %d 秒") % ceili(_remaining)

func _draw() -> void:
	if _remaining > 0.0:
		var track := Rect2(3, size.y - 6, size.x - 6, 4)
		draw_rect(track, Color("#101429"))
		var fill := track
		fill.size.x = maxf(1.0, roundf(track.size.x * _remaining / _full))
		if _charges:
			draw_rect(fill, Color("#ccb2ff"))
			for i in range(1, int(_full)):
				draw_rect(Rect2(roundf(track.position.x + i * track.size.x / _full) - 1, track.position.y, 2, 4), Color("#101429"))
		else:
			draw_rect(fill, Color("#ffc784") if _remaining <= minf(10.0, _full * 0.2) else Color("#9eeaff"))
			draw_rect(Rect2(fill.end.x - 1, track.position.y, 1, 4), Color.WHITE)
	if aiming:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1), Color("#d7bcff"), false, 2.0)
	elif _targeted:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-2), Color("#c5c8ff"), false, 2.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_target()
	elif what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_press()
		if is_inside_tree() and get_viewport().gui_get_drag_data() == self:
			get_viewport().gui_cancel_drag()
