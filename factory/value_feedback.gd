extends Control

const Actor := preload("res://player/player.gd")
const Playfield := preload("res://factory/playfield.gd")
enum Kind { MANA, PLEASURE, FALL, EQUIPMENT, ENEMY_DAMAGE }
const TITLES := ["魔力", "快感", "摔倒", "", "体力"]
const COLORS := [Color("#d3b5ff"), Color("#ffa8ca"), Color("#ffc374"), Color("#a3e2cf"), Color("#ff9a80")]
const MERGE_GAP := 0.32
const LIFETIME := 1.30
const ROW_HEIGHT := 26.0

class Change:
	var kind: Kind
	var amount: float
	var age := 0.0
	var quiet := 0.0
	var text := ""
	var width := 0.0

	func title_width() -> float:
		return 0.0 if kind == Kind.EQUIPMENT else 34.0

var changes: Array[Change] = []
var actor: Actor
var portrait: Control
var field_obstacle := Rect2()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)

func track(player: Actor, qte_portrait: Control) -> void:
	actor = player
	portrait = qte_portrait
	actor.mana_changed.connect(_record.bind(Kind.MANA))
	actor.pleasure.value_changed.connect(_record.bind(Kind.PLEASURE))
	actor.balance.added_changed.connect(_record.bind(Kind.FALL))
	actor.enemy_stamina_lost.connect(func(loss:float): _record(-loss,Kind.ENEMY_DAMAGE))
	actor.body.binding_equipped.connect(_record_equipment)

func move_to(surface: Control) -> void:
	if get_parent() == surface:
		return
	changes.clear()
	set_process(false)
	reparent(surface, false)
	queue_redraw()

func _record_equipment(item: Actor.Body.Binding) -> void:
	var entry := Change.new()
	entry.kind = Kind.EQUIPMENT
	entry.text = "+" + item.display_name
	entry.width = get_theme_default_font().get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	changes.append(entry)
	set_process(true)
	queue_redraw()

func _record(amount: float, kind: Kind) -> void:
	if amount == 0.0: return
	if kind != Kind.ENEMY_DAMAGE and (get_parent() == portrait) != actor.escape.paying_qte_stamina:
		return
	var entry: Change
	for i in range(changes.size() - 1, -1, -1):
		var previous := changes[i]
		if previous.kind == kind:
			if previous.quiet <= MERGE_GAP and signf(previous.amount) == signf(amount):
				entry = previous
			break
	if not entry:
		entry = Change.new()
		entry.kind = kind
		changes.append(entry)
	entry.amount += amount
	entry.quiet = 0.0
	var shown := snappedf(absf(entry.amount), 0.1)
	if shown > 0.0:
		entry.text = ("+" if entry.amount > 0.0 else "−") + String.num(shown, 1).trim_suffix(".0")
		entry.width = entry.title_width() + get_theme_default_font().get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	for i in range(changes.size() - 1, -1, -1):
		var entry := changes[i]
		entry.age += delta
		entry.quiet += delta
		if entry.quiet >= LIFETIME:
			changes.remove_at(i)
	set_process(not changes.is_empty())
	queue_redraw()

func _draw() -> void:
	if changes.is_empty():
		return
	var font := get_theme_default_font()
	var width := 0.0
	var rows := 0
	for entry in changes:
		if not entry.text.is_empty():
			rows += 1
			width = maxf(width, entry.width)
	var area := Rect2(Vector2.ZERO, size)
	var anchor := Vector2(size.x - width - 8.0, size.y * 0.62)
	if get_parent() != portrait:
		area = Playfield.rect(size)
		var center := actor.get_global_transform_with_canvas().origin
		var gap: float = actor.marker.jump_guide_radius() * actor.get_canvas_transform().get_scale().x + 9.0
		anchor = center + Vector2(gap, -16)
		var left := center.x - gap - width
		# Reserve the whole rise so a value never jumps sides mid-flight.
		var path := Rect2(anchor - Vector2(0, rows * ROW_HEIGHT + 19), Vector2(width, rows * ROW_HEIGHT + 27))
		if left >= area.position.x + 6 and (path.end.x > area.end.x - 6 or path.intersects(field_obstacle)):
			anchor.x = left
	var x := clampf(anchor.x, area.position.x + 5, area.end.x - width - 6)
	var y := clampf(anchor.y, area.position.y + rows * ROW_HEIGHT + 23.0, area.end.y - 8)
	for i in range(changes.size() - 1, -1, -1):
		var entry := changes[i]
		if entry.text.is_empty():
			continue
		var rise := 19.0 * ease(minf(entry.age / LIFETIME, 1.0), 0.55)
		var at := Vector2(x, y - rise).round()
		var alpha := 1.0 - smoothstep(0.78, LIFETIME, entry.quiet)
		var pulse := 1.0 - smoothstep(0.0, 0.23, entry.quiet)
		var hit := entry.kind == Kind.ENEMY_DAMAGE
		var bump := sin(PI * minf(entry.age / 0.21, 1.0))
		var scale_up := 1.0 + (0.19 if hit else 0.09) * bump
		var pivot := at + Vector2(entry.width * 0.5, -8.0)
		draw_set_transform(pivot * (1.0 - scale_up), 0.0, Vector2.ONE * scale_up)
		var tint := Color(COLORS[entry.kind].lerp(Color.WHITE, 0.42 * pulse), alpha)
		if hit or entry.kind == Kind.EQUIPMENT:
			var mark := Rect2(at - Vector2(4,19),Vector2(entry.width + 8,24))
			draw_rect(mark,Color(Color("#181c30"),alpha * (0.55 + pulse * 0.24)))
			draw_rect(Rect2(mark.position,Vector2(2,mark.size.y)),tint)
		var ink := Color(0.09, 0.07, 0.14, 0.95 * alpha)
		if not TITLES[entry.kind].is_empty():
			draw_string_outline(font, at, TITLES[entry.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, ink)
			draw_string(font, at, TITLES[entry.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tint)
			at.x += entry.title_width()
		draw_string_outline(font, at, entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 5, ink)
		draw_string(font, at, entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, tint)
		y -= ROW_HEIGHT
