extends VBoxContainer

const Binding := preload("res://player/restraint.gd")
const StageColors := [Color("#d48e83"), Color("#e5b576"), Color("#83bdca"), Color("#a4cf9b")]
const OilColor := Color("#89d5ce")

var show_in_qte: bool
var method: Binding.Method
var caption := Label.new()
var details := Label.new()
var drops := Control.new()
var rail := Control.new()
var fraction := 0.0
var capacity_fraction := 1.0
var stage := Binding.State.TIGHT
var oil_count := 0

func _init(way: Binding.Method, in_qte := false) -> void:
	method = way
	show_in_qte = in_qte
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_constant_override("separation", 3)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(heading)
	caption.text = "拘束具耐久" if way == Binding.Method.STRUGGLE else "挣脱进度"
	caption.add_theme_font_size_override("font_size", 20 if in_qte else 14)
	heading.add_child(caption)
	drops.custom_minimum_size = Vector2(30, 14)
	drops.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drops.draw.connect(_draw_drops)
	heading.add_child(drops)
	details.add_theme_font_size_override("font_size", 18 if in_qte else 12)
	details.add_theme_color_override("font_color", Color("#c8cfe4"))
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.clip_text = true
	heading.add_child(details)
	rail.custom_minimum_size.y = 14
	rail.draw.connect(_draw_rail)
	add_child(rail)
	for control: Control in [caption, details, drops, rail]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.hide()
	mouse_entered.connect(_update_details)
	mouse_exited.connect(_update_details)
	focus_entered.connect(_update_details)
	focus_exited.connect(_update_details)
	visibility_changed.connect(_update_details)

func display(binding: Binding, removed := false) -> void:
	var initial := binding.initial_for(method)
	var remaining := binding.remaining_for(method)
	var capacity := binding.max_durability if method == Binding.Method.STRUGGLE else binding.slip_max_durability
	fraction = binding.state_ratio(method)
	capacity_fraction = capacity / initial
	stage = binding.state(method)
	oil_count = binding.oiled_slips if method == Binding.Method.SLIP else 0
	if show_in_qte:
		caption.text = "滑脱耐久" if method == Binding.Method.SLIP else "挣扎耐久"
		var state_label: String = Binding.STATE_NAMES[stage] + (" · 已锁" if binding.has_lock else "")
		if removed:
			state_label = "已取下"
		details.text = "%s　%s / %s" % [state_label, format_amount(remaining), format_amount(capacity)]
		tooltip_text = "初始耐久　%s" % format_amount(initial)
	elif method == Binding.Method.SLIP:
		fraction = clampf(1.0 - fraction, 0.0, 1.0)
		capacity_fraction = 1.0
		details.text = "%s　%s%%" % [Binding.STATE_NAMES[stage], format_amount(fraction * 100.0)]
		tooltip_text = "%s　%s / %s" % [caption.text, format_amount(fraction * initial), format_amount(initial)]
		if remaining > initial:
			tooltip_text += "　额外紧勒 %s" % format_amount(remaining - initial)
	else:
		details.text = "%s　%s/%s" % [Binding.STATE_NAMES[stage], format_amount(remaining), format_amount(initial)]
		if capacity < initial:
			details.text += "　上限 %s" % format_amount(capacity)
		elif capacity > initial:
			details.text = "%s　%s/%s　初始 %s" % [Binding.STATE_NAMES[stage], format_amount(remaining), format_amount(capacity), format_amount(initial)]
		tooltip_text = details.text
	if method == Binding.Method.SLIP and binding.slip_floor_ratio() > 0.0:
		tooltip_text += "　单手套滑脱耐久 %s%% · 受加固带限制，最低 %s%%" % [format_amount(binding.state_ratio(method) * 100), format_amount(binding.slip_floor_ratio() * 100)]
	accessibility_name = caption.text
	accessibility_description = details.text + ("　润滑 %d 次" % oil_count if oil_count else "")
	drops.visible = oil_count > 0
	drops.queue_redraw()
	rail.queue_redraw()
	_update_details()

func _update_details() -> void:
	details.visible = is_visible_in_tree() and (show_in_qte or has_focus() or get_viewport().gui_get_hovered_control() == self)

static func format_amount(value: float) -> String:
	return String.num(value, 1).trim_suffix(".0")

func _draw_rail() -> void:
	var width := roundi(rail.size.x)
	if width <= 0:
		return
	var top := 2.0
	var height := 9.0
	var bottom := top + height
	var cap := clampi(roundi(width * capacity_fraction), 0, width)
	var fill := clampi(roundi(width * fraction), 0, cap)
	rail.draw_rect(Rect2(0, top, width, height), Color("#171b2d"))
	if cap > 0:
		rail.draw_rect(Rect2(0, top, cap, height), Color("#405268"))
	if fill > 0:
		rail.draw_rect(Rect2(0, top, fill, height), StageColors[stage])
	for start in range(cap - int(height), width, 6):
		var left := maxi(cap, start)
		var right := mini(width, start + int(height))
		if left < right:
			rail.draw_line(Vector2(left, bottom - (left - start)), Vector2(right, bottom - (right - start)), Color("#38475b"), 1.0, true)
	for quarter in range(1, 4):
		var x := roundf(width * quarter / 4.0)
		rail.draw_rect(Rect2(x - 1, top, 2, height), Color("#172337"))
	if cap < width:
		rail.draw_rect(Rect2(clampi(cap - 1, 0, width - 1), top - 2, 2, height + 4), Color("#e4eaf0"))
	if fill == 0 and (show_in_qte or method == Binding.Method.STRUGGLE):
		rail.draw_rect(Rect2(0, top, 2, height), StageColors[stage])
	if capacity_fraction > 1.0:
		var extra_cap := clampf(capacity_fraction - 1.0, 0.0, 1.0)
		var extra_fill := clampf(fraction - 1.0, 0.0, extra_cap)
		rail.draw_rect(Rect2(0, bottom + 1, width * extra_cap, 2), Color("#66515a"))
		rail.draw_rect(Rect2(0, bottom + 1, width * extra_fill, 2), Color("#ffa989"))

func _draw_drops() -> void:
	for i in oil_count:
		var x := 2.0 + 10.0 * i
		drops.draw_colored_polygon(PackedVector2Array([
			Vector2(x + 3, 1), Vector2(x + 6.5, 7), Vector2(x + 6.3, 9.4),
			Vector2(x + 4.8, 11), Vector2(x + 1.5, 11), Vector2(x, 9.4), Vector2(x - 0.2, 7)
		]), OilColor)
