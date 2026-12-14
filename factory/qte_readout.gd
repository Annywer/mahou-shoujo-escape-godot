extends Control

const Round := preload("res://player/balance_struggle.gd")
const Slip := preload("res://player/slip_practice.gd")
const Actor := preload("res://player/player.gd")
const Style := preload("res://factory/interface_finish.gd")

var balance: Round
var slip: Slip
var player: Actor
var practice_fraction := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = "动作状态"

func _draw() -> void:
	if not balance and not slip:
		return
	var stamina := player.stamina / player.stamina_limit if player else practice_fraction
	_column(0, "体力", "%d%%" % ceili(stamina * 100.0), stamina, Style.Mint if stamina > 0.25 else Color("#fa9279"))
	if player:
		var pleasure := player.pleasure.value / player.pleasure.MAXIMUM
		_column(1, "快感", "%d%%" % floori(pleasure * 100.0), pleasure, Color("#f3aac8"))
		var attribute := balance.strength if balance else slip.dexterity
		var limit := 10.0 + Actor.CORNER_STRENGTH + Actor.SCREW_STRENGTH if balance else 10.0
		_column(2, "力量" if balance else "灵巧", str(attribute), attribute / limit, Style.Highlight)

func _column(index: int, label: String, number: String, ratio: float, tint: Color) -> void:
	var font := get_theme_default_font()
	var width := (size.x - 20.0) / 3.0 if player else size.x
	var x := (width + 10.0) * index
	draw_string(font, Vector2(x, 21), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.Quiet)
	draw_string(font, Vector2(x, 21), number, HORIZONTAL_ALIGNMENT_RIGHT, width, 15, tint)
	var bar := Rect2(x, 28, width, 4)
	draw_rect(bar, Style.Edge)
	bar.size.x *= clampf(ratio, 0.0, 1.0)
	draw_rect(bar, tint)
