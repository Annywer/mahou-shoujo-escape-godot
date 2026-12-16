extends Label

const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const Water := Color("#79ddff")
const KeySize := 26.0

var lens: Button
var _panel := Style.box(Color("#101929f7"), Style.Edge, 12, 7, 6)
var _cap := Style.box(Style.Mint, Color.TRANSPARENT, 0, 0, 4)
var _key := ""
var _icon: Texture2D
var _detail := ""
var _tint := Style.Mint
var _alternate: bool
var _hot := false
var _hold := false
var progress := -1.0:
	set(next):
		if progress != next:
			var changed_state := (progress >= 0.0) != (next >= 0.0)
			progress = next
			if _hold and changed_state: _highlight(_hot)
			queue_redraw()

func _init(alternate := false) -> void:
	_alternate = alternate
	_panel.shadow_size = 3
	_panel.shadow_offset = Vector2(0, 2)
	_panel.shadow_color = Color("#05091280")
	add_theme_stylebox_override("normal", _panel)
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Style.Paper)
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_highlight.bind(true))
	mouse_exited.connect(_highlight.bind(false))
	hide()

func _highlight(active: bool) -> void:
	_hot = active
	var holding := _hold and progress >= 0.0
	_panel.border_color = _tint if holding or (active and mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND) else Style.Edge

func present(device: Device, action: String, hold := false, enabled := true,
		icon: Texture2D = null, detail := "", tint := Style.Mint, counter_width := 0.0, inspectable := false) -> void:
	var key := device.interaction_key(_alternate) if enabled else ""
	var caption := "长按　" + action if hold else action
	var height := 46.0 if device.using_touch else 40.0
	if (not lens or lens.visible == inspectable) and text == caption and key == _key and _icon == icon and tint == _tint \
			and custom_minimum_size.y == height and enabled == (mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND):
		if _detail == detail: return
		# Only the digits change during absorption.
		if counter_width > 0:
			_detail = detail
			accessibility_description = detail
			queue_redraw()
			return
	_hold = hold
	_key = key
	_icon = icon
	_detail = detail
	_tint = tint
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	_highlight(_hot)
	_cap.bg_color = tint
	_cap.set_corner_radius_all(13 if device.using_gamepad else 4)
	_panel.content_margin_left = 12 if key.is_empty() else KeySize + 17
	if icon: _panel.content_margin_left += 25
	_panel.content_margin_right = 12
	if lens:
		lens.visible = inspectable
		if inspectable: _panel.content_margin_right += lens.custom_minimum_size.x
	if not detail.is_empty():
		var suffix := counter_width if counter_width > 0 else ceilf(get_theme_font("font").get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
		_panel.content_margin_right += suffix + 20
	custom_minimum_size.y = height
	text = caption
	accessibility_name = device.interaction_hint(action,hold,_alternate) if enabled else action
	accessibility_description = detail
	reset_size()
	queue_redraw()

# Reserve the key cap even when touch hides it, so the columns do not move.
func keyed_width() -> float:
	return get_combined_minimum_size().x + (KeySize + 5 if _key.is_empty() else 0.0)

func _draw() -> void:
	var face := get_theme_font("font")
	var mid := floorf(size.y * .5)
	if not _key.is_empty():
		draw_style_box(_cap, Rect2(7,mid-13,KeySize,KeySize))
		draw_string(face,Vector2(7,mid+6),_key,HORIZONTAL_ALIGNMENT_CENTER,KeySize,17,Style.Midnight)
	if _icon:
		draw_texture_rect(_icon,Rect2(_panel.content_margin_left-26,mid-11,22,22),false)
	if not _detail.is_empty():
		var start := size.x - _panel.content_margin_right + 10
		draw_line(Vector2(start,mid-9),Vector2(start,mid+9),Style.Edge)
		var width := size.x - start - 22
		if lens and lens.visible: width -= lens.custom_minimum_size.x
		draw_string(face,Vector2(start+10,mid+6),_detail,HORIZONTAL_ALIGNMENT_RIGHT,width,16,_tint)
	if progress >= 0.0:
		var fraction := clampf(progress, 0, 1)
		var depth := 6 if _hold else 4
		var rail := Rect2(6, size.y - depth - 2, size.x - 12, depth)
		if _hold:
			draw_rect(Rect2(2, 2, (size.x - 4) * fraction, size.y - 4), Color(_tint, 0.14))
		draw_rect(rail, Style.Rim)
		rail.size.x *= fraction
		draw_rect(rail, _tint)
		if rail.size.x >= 2:
			draw_rect(Rect2(rail.end.x - 2, rail.position.y, 2, depth), Color.WHITE)
