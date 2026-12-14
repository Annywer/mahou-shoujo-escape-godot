extends VBoxContainer

const Actor := preload("res://player/player.gd")
const Spell := Actor.Spell
enum Phase { READY, CAST, CHARGE }

class PartMark extends TextureRect:
	const Art := preload("res://factory/command_face.gd")
	var ready_icon: Texture2D
	var blocked_icon: Texture2D
	var blocked := false

	func _init(symbol: StringName) -> void:
		ready_icon = Art.symbol_texture(symbol)
		blocked_icon = Art.symbol_texture(StringName("%s_blocked" % symbol))
		texture = ready_icon
		custom_minimum_size = Vector2(17, 17)
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func display(required: bool, available: bool) -> void:
		visible = required
		blocked = not available
		texture = blocked_icon if blocked else ready_icon

var mouth := PartMark.new(&"mouth")
var hands := PartMark.new(&"hands")
var method := Spell.Method.NONE
var summary_text := ""
var windup := -1.0
var chance := -1
var last_clock := Vector2i(-1, -1)
var compact := false
var mana_cost := 0

func set_compact(enabled: bool) -> void:
	if compact == enabled: return
	compact = enabled
	for row in get_children():
		row.visible = not compact
	queue_redraw()

func _draw() -> void:
	var face := get_theme_default_font()
	if shortcut.text.is_empty():
		for x in [3, 7]:
			for y in [4, 8, 12]:
				draw_rect(Rect2(x, y, 2, 2), Color("#abb5d4"))
	if not compact:
		if size.x >= 112 and not charge_hint.visible:
			draw_string(face,Vector2(18,15),spell_title,HORIZONTAL_ALIGNMENT_LEFT,size.x-64,13,Color("#eee7ff"))
		return
	var casting := last_clock.y > Phase.READY
	var lower := clock.text if casting else odds.text
	var shade := Color("#ffe2a8") if casting else Color("#d1d9f6")
	if not shortcut.text.is_empty():
		draw_rect(Rect2(-3,1,12,14),Color("#424a69"))
		draw_string(face,Vector2(-3,13),shortcut.text,HORIZONTAL_ALIGNMENT_CENTER,12,12,Color.WHITE)
	var cost_tint := Color("#d4b8ff")
	var x := size.x - ceilf(face.get_string_size(str(mana_cost),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x) - 3
	draw_colored_polygon(PackedVector2Array([Vector2(x,4),Vector2(x+2,8),Vector2(x,12),Vector2(x-2,8)]),cost_tint)
	draw_string(face,Vector2(0,13),str(mana_cost),HORIZONTAL_ALIGNMENT_RIGHT,size.x,12,cost_tint)
	draw_string(face,Vector2(-4,size.y-1),lower,HORIZONTAL_ALIGNMENT_CENTER,size.x+8,12,shade)

var spell_title := ""
var shortcut := Label.new()
var charge_hint := Label.new()
var cost := Label.new()
var odds := Label.new()
var clock := Label.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 5
	offset_right = -5
	offset_top = 1
	offset_bottom = -6
	add_theme_constant_override("separation", 0)
	_add_row(shortcut, cost, Color("#cad2ea"), Color("#d6c7fb"))
	charge_hint.text = "蓄力"
	charge_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	charge_hint.add_theme_font_size_override("font_size", 12)
	charge_hint.add_theme_color_override("font_color", Color("#c9bcff"))
	var top := shortcut.get_parent()
	top.add_child(charge_hint)
	top.move_child(charge_hint, 1)
	charge_hint.hide()
	var parts := HBoxContainer.new()
	parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(parts)
	parts.add_child(mouth)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.add_child(gap)
	parts.add_child(hands)
	_add_row(odds, clock, Color("#c6d9f1"), Color("#e1e4f4"))

func _add_row(left: Label, right: Label, left_ink: Color, right_ink: Color) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 2)
	add_child(row)
	for label: Label in [left, right]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", left_ink if label == left else right_ink)
		row.add_child(label)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func refresh_parts(spell: Spell, body: Actor.Body) -> void:
	# Check anatomical availability before global success modifiers or mana.
	method = spell.best_method(body)
	mouth.display(bool(spell.conditions & Spell.Method.MOUTH), spell.success_chance(Spell.Method.MOUTH, body) > 0.0)
	hands.display(bool(spell.conditions & Spell.Method.HANDS), spell.success_chance(Spell.Method.HANDS, body) > 0.0)

func parts_hint(spell: Spell) -> String:
	var requirement := "施法部位　" + spell.required_parts_text()
	if method == Spell.Method.NONE:
		return requirement + "（均受限）" if mouth.visible and hands.visible else requirement + "（受限）"
	if mouth.visible and hands.visible:
		var using_part := "当前用手部" if method == Spell.Method.HANDS else "当前用口部"
		if mouth.blocked or hands.blocked:
			using_part += " · " + ("口部受限" if mouth.blocked else "手部受限")
		return requirement + "\n" + using_part
	return requirement

static func chance_text(per_mille: int) -> String:
	return String.num(per_mille / 10.0, 1).trim_suffix(".0") + "%"

static func time_text(seconds: float) -> String:
	return "瞬发" if seconds <= 0.0 else String.num(maxf(0.1, snappedf(seconds, 0.1)), 1).trim_suffix(".0") + "秒"

func refresh_stats(actor: Actor, spell: Spell) -> bool:
	var next_chance := roundi(actor.cast_chance(spell, method) * 1000)
	var seconds := actor.cast_windup_seconds(spell)
	if chance == next_chance and windup == seconds:
		return false
	chance = next_chance
	windup = seconds
	mana_cost = spell.mana_cost
	if compact: queue_redraw()
	cost.text = "%d MP" % spell.mana_cost
	odds.text = chance_text(chance)
	summary_text = "%d 魔力 · %s · %s" % [spell.mana_cost, odds.text, time_text(windup)]
	if actor.casting != spell:
		display_clock(actor, spell)
	return true

func display_clock(actor: Actor, spell: Spell) -> void:
	var seconds := windup
	var phase := Phase.READY
	var tenths := roundi(seconds * 10)
	if actor.casting == spell:
		if spell == Actor.BOLT and actor.cast_progress >= 1.0:
			phase = Phase.CHARGE
			seconds = (1.0 - actor.bolt_charge) * actor.cast_seconds(spell) * Actor.BOLT_CHARGE_CASTS
		else:
			phase = Phase.CAST
			seconds *= 1.0 - actor.cast_progress
		tenths = ceili(seconds * 10)
	var clock_state := Vector2i(tenths, phase)
	if clock_state == last_clock:
		return
	last_clock = clock_state
	var duration := time_text(tenths / 10.0).replace("秒", "s")
	charge_hint.visible = phase == Phase.CHARGE and tenths > 0
	if phase == Phase.CHARGE and tenths == 0:
		duration = "蓄满"
	clock.text = duration
	queue_redraw()
