extends StyleBox

const Style := preload("res://factory/interface_finish.gd")
var grade := 0
var active: bool
var hover: bool
var disabled: bool

func _init(selected := false, hot := false, sealed := false) -> void:
	active = selected
	hover = hot
	disabled = sealed

func _draw(canvas: RID, area: Rect2) -> void:
	var a := area.position
	var b := area.end
	var rim: Color = Style.QualityEdge[grade] if grade else Color("#426074")
	var fill: Color = Style.QualityBase[grade] if grade else Color("#1a2d3e")
	if hover: fill = fill.lerp(rim,0.16)
	if active: rim = Style.Mint
	RenderingServer.canvas_item_add_rect(canvas, area.grow(-1), fill)
	RenderingServer.canvas_item_add_line(canvas,Vector2(a.x+1,b.y-2),b-Vector2(1,2),rim,2 if active else 1,true)
	if active:
		RenderingServer.canvas_item_add_rect(canvas,Rect2(a+Vector2(1,2),Vector2(3,area.size.y-5)),rim)
	if disabled:
		for i in 3:
			var end := Vector2(b.x-10-i*4,a.y+3)
			RenderingServer.canvas_item_add_line(canvas,end-Vector2(3,-5),end,Color("#a7b3d2"),1,true)
