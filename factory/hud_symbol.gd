extends Control

const Tone := Color("#a4bde8")
var symbol: int

func _init(kind: int) -> void:
	symbol = kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _line(points: Array, tone: Color) -> void:
	draw_polyline(PackedVector2Array(points), tone, 1.6, true)

func _draw() -> void:
	match symbol:
		0: # A diagonal blade with a crossguard
			_line([Vector2(2,15), Vector2(6,11), Vector2(5,9), Vector2(13,1), Vector2(16,1), Vector2(15,5), Vector2(8,12), Vector2(6,11)], Tone)
			_line([Vector2(3,8),Vector2(10,15)], Tone)
		1:
			_line([Vector2(8,1),Vector2(10,6),Vector2(15,8),Vector2(10,10),Vector2(8,16),Vector2(6,10),Vector2(1,8),Vector2(6,6),Vector2(8,1)], Tone)
			draw_circle(Vector2(15,2), 1.2, Tone, true, -1, true)
		2:
			_line([Vector2(2,6),Vector2(15,6),Vector2(14,15),Vector2(3,15),Vector2(2,6),Vector2(4,3),Vector2(13,3),Vector2(15,6)], Tone)
			_line([Vector2(6,6),Vector2(6,9),Vector2(10,9),Vector2(10,6)], Tone)
