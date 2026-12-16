extends Control

const Actor := preload("res://player/player.gd")
const Binding := Actor.Body.Binding
const Kind := Binding.Kind
const Playfield := preload("res://factory/playfield.gd")
const Style := preload("res://factory/interface_finish.gd")
const Face := preload("res://factory/art/fonts/body.otf")
const Width := 342.0
const ToggleSize := 32.0
const Header := 38.0
const Arrival := 0.34
const LiveRows := 4
const ReviewRows := 8
const Capacity := 60
const Linger := 7.0
const Fade := 1.3
const Ink := Color("#101426")
const Blue := Color("#b7d9ff")
const Lilac := Color("#d5c4ff")
const Amber := Color("#ffcf90")
const Coral := Color("#ffaba0")

class Entry:
	var words: String
	var cue: StringName
	var count := 1
	var layout := TextParagraph.new()
	var height := 0.0
	var ink_width := 0.0

	func _init(text: String, kind: StringName) -> void:
		words = text
		cue = kind
		typeset()

	func typeset() -> void:
		layout.clear()
		layout.width = Width - 44.0
		layout.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		layout.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		layout.add_string(words if count == 1 else "%s  ×%d" % [words, count], Face, 17)
		height = maxf(32.0, ceilf(layout.get_size().y) + 8.0)
		ink_width = 0.0
		for i in layout.get_line_count():
			ink_width = maxf(ink_width, layout.get_line_width(i))

var entries: Array[Entry] = []
var pending: Entry
var expanded := false
var offset := 0
var age := 0.0
var live_count := 0
var outgoing: Entry
var travel := 0.0
var last_arrival := Arrival
var hold_progress: Callable
var toggle := Button.new()
var list := Control.new()
var play_inset := 0.0:
	set(value):
		play_inset = value
		_place()
var _trial_top := 0.0
var map_header: Control
var contents: Control

func _ready() -> void:
	name = "EventLog"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(list)
	list.clip_contents = true
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.draw.connect(_paint)
	list.hide()
	add_child(toggle)
	toggle.flat = true
	toggle.size = Vector2.ONE * ToggleSize
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.tooltip_text = "事件记录" if OS.has_feature("mobile") else "事件记录  H"
	toggle.accessibility_name = "事件记录"
	toggle.draw.connect(_clock)
	toggle.pressed.connect(_review)
	toggle.hide()
	resized.connect(_place)
	set_process(false)
	_place()

const EquipmentEvents := {
	&"equipped": ["戴上了%s", &"equip"],
	&"restored": ["补回了%s", &"equip"],
	&"locked": ["给%s上了锁", &"equip"],
	&"unlocked": ["打开了%s的锁", &"unlock"],
	&"unlocked_removed": ["%s解锁后自动脱落", &"unequip"],
	&"untied": ["解开了%s", &"unequip"],
	&"detached": ["%s随之脱落", &"unequip"],
	&"removed": ["取下了%s", &"unequip"],
	&"escaped": ["挣脱了%s", &"unequip"],
	&"slipped": ["从%s中滑脱", &"unequip"],
	&"severed": ["切断了%s", &"unequip"],
	&"cut": ["切割了%s", &"tool"],
	&"oiled": ["给%s涂了润滑油", &"tool"],
}

func _equipment_notice(point: StringName, item: Binding, event: StringName, names: Dictionary) -> void:
	# The hook's action report includes both the pull and the final state of the garment.
	if event == &"unzipped": return
	var details: Array = EquipmentEvents[event]
	var site: String = names.get(point, "")
	var target := item.target_name(point, site)
	var template: String = details[0]
	if item.kind == Kind.LATEX_SUIT and event in [&"locked", &"unlocked"]:
		target = Binding.zipper_label(point)
	elif item.upper_rope and point == &"":
		target = "上身绳缚（%s）" % item.display_name
	elif event == &"detached" and item.is_chest_rope:
		template = "%s随大臂绳一起脱落"
	if event == &"equipped":
		if item.kind == Kind.TAPE_SEPARATE:
			record("双手分别缠上了胶带", &"equip")
			return
		if item.kind == Kind.TAPE_TOGETHER:
			record("双手被胶带缠在一起", &"equip")
			return
		if item.kind in [Kind.LATEX_SUIT, Kind.HIGH_HEELS]: template = "穿上了%s"
		elif item.is_sleeve: template = "套上了%s"
		elif item.family == Binding.Family.ROPE: template = "绑上了%s"
		elif item.kind in Binding.BELT_NAMES or item.kind in [Kind.CROTCH_BELT, Kind.SHOULDER_STRAP, Kind.REINFORCEMENT_BELT]:
			template = "系上了%s"
		elif item.kind == Kind.VIBRATION_EGG: template = "放入了%s"
	elif event == &"removed" and item.kind in [Kind.LATEX_SUIT, Kind.HIGH_HEELS]:
		template = "脱下了%s"
	var words := template % target
	if event == &"equipped" and item.has_lock: words += "并上锁"
	if not site.is_empty() and not item.gear and not item.upper_rope and not item.is_tape and not item.is_chest_rope and not item.is_sleeve \
			and item.kind not in [Kind.LATEX_SUIT, Kind.SHOULDER_STRAP, Kind.REINFORCEMENT_BELT]:
		words = "%s · %s" % [site, words]
	record(words, details[1])

func spell_result(spell: Actor.Spell, result: int, _method: int) -> void:
	var reason: String
	match result:
		Actor.Spell.Result.SUCCESS:
			# Perception reports the scan result in place of a second success line.
			if spell.effect != Actor.Spell.Effect.PERCEPTION:
				record("施放了%s" % spell.resource_name, &"spell")
			return
		Actor.Spell.Result.FAILED: reason = "施法失败"
		Actor.Spell.Result.NO_MANA: reason = "魔力不足"
		Actor.Spell.Result.NO_METHOD: reason = "无法用%s施法" % spell.required_parts_text()
		Actor.Spell.Result.NO_TARGET:
			match spell.effect:
				Actor.Spell.Effect.UNLOCK: reason = "没有可开的锁"
				Actor.Spell.Effect.TELEPORT: reason = "没有合适的落点"
				_: reason = "没有可用目标"
		Actor.Spell.Result.INTERRUPTED: reason = "施法中断"
		_: return
	record("%s · %s" % [spell.resource_name, reason], &"blocked")

func _physical(cue: Actor.PhysicalCue) -> void:
	match cue:
		Actor.PhysicalCue.FELL: record("摔倒了", &"blocked")
		Actor.PhysicalCue.STEADIED: record("稳住了身体", &"info")

func bind(actor: Actor, speech: Control, progress: Callable, names: Dictionary) -> void:
	hold_progress = progress
	actor.spell_cast.connect(spell_result)
	actor.physical_reaction.connect(_physical)
	actor.body.binding_notice.connect(_equipment_notice.bind(names))
	actor.stamina_depleted.connect(func(): record("体力耗尽", &"exhausted"))
	actor.fall_item_dropped.connect(func(item: Actor.Item): record("摔落了" + item.inventory_label(), &"discard"))
	speech.visibility_changed.connect(func(): visible = speech.visible)
	visible = speech.visible
	hidden.connect(func():
		if expanded: _review())

func attach(header: Control, inventory: Control) -> void:
	map_header = header
	contents = inventory
	map_header.item_rect_changed.connect(_place)
	contents.item_rect_changed.connect(_place)
	contents.visibility_changed.connect(_place)
	_place()

# Only transfer the live rows. History, radio and shortcuts belong to the HUD.
func show_over_trial(panel: Control, top: float) -> void:
	if expanded: _review()
	list.reparent(panel, false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_trial_top = top
	_place()

func restore_from_trial(panel: Control) -> void:
	if list.get_parent() != panel: return
	list.reparent(self, false)
	process_mode = Node.PROCESS_MODE_INHERIT
	list.scale = Vector2.ONE
	_place()

func _place() -> void:
	if list.get_parent() != self:
		# Keep clear of the central board and the exit button on narrow screens.
		var factor := clampf((size.x * 0.5 - 454.0) / Width, 0.72, 1.0)
		list.scale = Vector2.ONE * factor
		list.position = Vector2(size.x - Width * factor - 14.0, _trial_top).round()
		return
	var right := Playfield.rect(size).end.x - 12.0
	var top := 10.0
	if map_header:
		right = map_header.get_rect().end.x
		top = map_header.get_rect().get_center().y - toggle.size.y * 0.5
	toggle.position = Vector2(right - toggle.size.x, top).round()
	top = (map_header.get_rect().end.y if map_header else toggle.get_rect().end.y) + 6.0
	if play_inset == 0.0 and contents and contents.visible:
		top = maxf(top, contents.position.y + contents.size.y + 7.0)
	list.position = Vector2(right - Width, top + play_inset).round()

func attempt(words: String) -> void:
	pending = null if words.is_empty() else Entry.new(words, &"pending")
	if pending:
		travel = 0.0
	_refresh()

func record(words: String, cue: StringName) -> void:
	if words.is_empty() or cue in [&"walk", &"scoot", &"hop"]: return
	var previous: Entry = entries.back() if not entries.is_empty() else null
	if live_count > 0 and previous and previous.words == words and previous.cue == cue and age < 2.0:
		previous.count += 1
		previous.typeset()
	else:
		if not expanded and not pending and live_count == LiveRows:
			outgoing = entries[entries.size() - LiveRows]
			travel = outgoing.height
		live_count = mini(live_count + 1, LiveRows)
		entries.append(Entry.new(words, cue))
		if entries.size() > Capacity: entries.pop_front()
		# Keep the same records under the pointer while reading older events.
		if offset > 0:
			offset = mini(offset + 1, maxi(0, entries.size() - ReviewRows))
	age = 0.0
	last_arrival = 0.0 if not expanded else Arrival
	toggle.show()
	_refresh()

func _review() -> void:
	if entries.is_empty(): return
	expanded = not expanded
	last_arrival = Arrival
	list.mouse_filter = Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	offset = 0
	travel = 0.0
	toggle.queue_redraw()
	_refresh()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or entries.is_empty() or get_tree().paused: return
	var key := event as InputEventKey
	var wheel := event as InputEventMouseButton
	var step := 0
	if expanded and event.is_action_pressed("ui_cancel"):
		_review()
	elif key and key.pressed and not key.echo and not key.is_command_or_control_pressed() and not key.alt_pressed:
		if key.keycode == KEY_H:
			_review()
		elif expanded and key.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
			step = (ReviewRows - 1) * (1 if key.keycode == KEY_PAGEUP else -1)
		else: return
	elif wheel and wheel.pressed and list.visible and list.get_global_rect().has_point(wheel.position):
		if wheel.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return
		if not expanded: _review()
		step = 1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -1
	else: return
	if step:
		offset = clampi(offset + step, 0, maxi(0, entries.size() - ReviewRows))
		_refresh()
	get_viewport().set_input_as_handled()

func _refresh() -> void:
	list.visible = expanded or pending != null or live_count > 0
	set_process(live_count > 0 or pending != null)
	if not list.visible: return
	var h := Header + 6.0 if expanded else 0.0
	for entry in _page(): h += entry.height
	list.size = Vector2(Width, h)
	list.modulate.a = 1.0 if expanded or pending else 1.0 - smoothstep(Linger, Linger + Fade, age)
	list.queue_redraw()

func _page() -> Array[Entry]:
	var end := entries.size() - offset
	var limit := ReviewRows if expanded else mini(live_count, LiveRows - int(pending != null))
	var page := entries.slice(maxi(0, end - limit), end)
	if pending and not expanded: page.append(pending)
	return page

func _process(delta: float) -> void:
	if not list.is_visible_in_tree(): return
	age += delta
	if last_arrival < Arrival:
		last_arrival = minf(Arrival, last_arrival + delta)
		list.queue_redraw()
		toggle.queue_redraw()
	if pending and not expanded:
		list.queue_redraw()
	if travel > 0.0:
		travel = move_toward(travel, 0.0, 180.0 * delta)
		list.queue_redraw()
	if live_count > 0 and age >= Linger + Fade:
		live_count = 0
		_refresh()
	elif live_count > 0 and age >= Linger and not expanded and not pending:
		list.modulate.a = 1.0 - smoothstep(Linger, Linger + Fade, age)

func _clock() -> void:
	var tint := Style.Paper if expanded or toggle.is_hovered() else Color("#b7c8eb")
	var c := toggle.size * 0.5
	var glow := 1.0 - last_arrival / Arrival
	if glow > 0.0:
		toggle.draw_circle(c, 10.0 + 5.0 * (1.0 - glow), Color(Blue,glow), false, 1.5, true)
	toggle.draw_arc(c, 9, -PI * 0.81, PI * 0.99, 32, Ink, 4.0, true)
	toggle.draw_arc(c, 9, -PI * 0.81, PI * 0.99, 32, tint, 1.8, true)
	toggle.draw_polyline(PackedVector2Array([c + Vector2(-8,-10),c + Vector2(-8,-5),c + Vector2(-3,-5)]),tint,1.8,true)
	toggle.draw_polyline(PackedVector2Array([c + Vector2(0,-5),c,c + Vector2(4,2)]),tint,1.8,true)

func _paint() -> void:
	var page := _page()
	var y := roundf(travel) + (Header if expanded else 0.0)
	if travel > 0.0 and outgoing:
		page.push_front(outgoing)
		y -= outgoing.height
	if expanded:
		list.draw_rect(Rect2(Vector2.ZERO, list.size), Color("#14182af7"))
		list.draw_rect(Rect2(0,0,Width,Header-3), Style.Plate)
		list.draw_string(Face,Vector2(15,24),"事件记录",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Style.Paper)
		var end := entries.size() - offset
		var range_text := "%d – %d  /  %d" % [end - page.size() + 1, end, entries.size()]
		list.draw_string(Face,Vector2(100,23),range_text,HORIZONTAL_ALIGNMENT_RIGHT,Width-115,14,Style.Quiet)
		if entries.size() > ReviewRows:
			var unit := (list.size.y - Header - 6.0) / entries.size()
			list.draw_rect(Rect2(4, Header + (end - ReviewRows) * unit, 2, ReviewRows * unit), Style.Highlight)
	for i in page.size():
		var entry := page[i]
		var opacity := 1.0 if expanded else 1.0 - 0.10 * (page.size() - i - 1)
		var color := Style.Paper
		match entry.cue:
			&"enemy", &"exhausted", &"blocked": color = Coral
			&"spell", &"equip": color = Lilac
			&"card", &"unlock", &"pending", &"tool": color = Amber
			&"machine", &"unequip": color = Color("#93e7cc")
			&"take", &"take_foot", &"retrieve": color = Blue
		var newest: bool = not expanded and entry != pending and entry == entries.back()
		var arrival := smoothstep(0.0, 0.2, last_arrival) if newest else 1.0
		var flash := 1.0 - smoothstep(0.03, Arrival, last_arrival) if newest else 0.0
		var shift := roundf((1.0 - arrival) * 10.0)
		if not expanded:
			var x := maxf(0.0, floorf(Width - entry.ink_width - 52.0)) + shift
			var bottom := y + entry.height - 2
			var strip := PackedVector2Array([Vector2(x+7,y),Vector2(Width,y),Vector2(Width,bottom),Vector2(x,bottom),Vector2(x,y+7)])
			list.draw_colored_polygon(strip,Color(Ink.lerp(color,0.14*flash),opacity * (0.73 if newest or entry == pending else 0.56)))
			list.draw_rect(Rect2(Width-2,y+3,2,entry.height-8),Color(color,opacity*0.86))
		elif i > 0:
			list.draw_rect(Rect2(15,y,Width-30,1),Color(Style.Edge,0.4))
		var at := Vector2(12 + shift, y + roundf((entry.height - entry.layout.get_size().y) * 0.5) - 1)
		entry.layout.draw_outline(list.get_canvas_item(), at, 4, Color(Ink, 0.93 * opacity))
		entry.layout.draw(list.get_canvas_item(), at, Color(color, opacity))
		var c := Vector2(Width - 16, y + roundf(entry.height * 0.5))
		if flash > 0.0:
			list.draw_circle(c, 6.0 + (1.0-flash)*7.0, Color(color,flash*0.75),false,1.5,true)
		var dot := Color(color, opacity)
		_mark(c, entry, dot)
		y += entry.height

func _mark(c: Vector2, entry: Entry, dot: Color) -> void:
	if entry == pending:
		var fraction: float = hold_progress.call()
		list.draw_circle(c,6,Color(dot,0.32),false,2,true)
		list.draw_arc(c,6,-PI/2,-PI/2 + TAU * fraction,24,dot,2,true)
	elif entry.cue == &"unequip":
		list.draw_polyline(PackedVector2Array([c+Vector2(-6,0), c+Vector2(-2,4), c+Vector2(6,-5)]),dot,2,true)
	elif entry.cue == &"spell":
		list.draw_colored_polygon(PackedVector2Array([c+Vector2(0,-8),c+Vector2(2,-2),c+Vector2(7,0),c+Vector2(2,2),c+Vector2(0,8),c+Vector2(-2,2),c+Vector2(-7,0),c+Vector2(-2,-2)]), dot)
	elif entry.cue in [&"enemy", &"exhausted", &"blocked"]:
		list.draw_polyline(PackedVector2Array([c+Vector2(-6,4),c+Vector2(0,-6),c+Vector2(6,4),c+Vector2(-6,4)]),dot,1.8,true)
	elif entry.cue in [&"take", &"take_foot", &"retrieve"]:
		list.draw_rect(Rect2(c-Vector2(5,1),Vector2(10,2)),dot)
		list.draw_rect(Rect2(c-Vector2(1,5),Vector2(2,10)),dot)
	else:
		list.draw_colored_polygon(PackedVector2Array([c+Vector2.UP*5,c+Vector2.RIGHT*5,c+Vector2.DOWN*5,c+Vector2.LEFT*5]),dot)
