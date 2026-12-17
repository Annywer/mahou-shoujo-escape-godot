extends Button

const Options := preload("res://factory/display_options.gd")
const Style := preload("res://factory/interface_finish.gd")
const ActorArt := preload("res://pixel_top/field_actor.png")
signal changed(enabled: bool)
var pixels := Options.pixel_enabled()

func _ready() -> void:
	name = "MapMarker"
	custom_minimum_size = Vector2(136,38)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_size_override("font_size",18)
	add_theme_stylebox_override("normal",Style.box(Color("#161d34"),Color("#444966"),5,4,5))
	add_theme_stylebox_override("hover",Style.box(Style.Plate,Style.Highlight,5,4,5))
	add_theme_stylebox_override("pressed",Style.box(Style.Inset,Style.Gold,5,4,5))
	preload("res://factory/input_device.gd").bind_menu_accept(self)
	_sync()
	pressed.connect(_change)

func _sync() -> void:
	text = "像素人物" if pixels else "原版箭头"
	tooltip_text = "切换为原版箭头" if pixels else "切换为像素人物"
	accessibility_name = "地图标记　" + text
	queue_redraw()

func _get_tooltip(_at: Vector2) -> String:
	return tooltip_text + "\n设置尚未保存" if Options.pixel_pending() else tooltip_text

func _change() -> void:
	pixels = not pixels
	Options.store_option("map", "pixel_actor", pixels)
	_sync()
	changed.emit(pixels)

func _draw() -> void:
	var center := Vector2(17,size.y * .5)
	if pixels:
		draw_texture_rect_region(ActorArt,Rect2(center - Vector2(16,20),Vector2(32,40)),Rect2(0,0,40,52))
	else:
		draw_circle(center,8,Style.Paper,false,1.5,true)
		draw_circle(center,3,Style.Paper,true,-1,true)
		draw_colored_polygon(PackedVector2Array([center+Vector2(6,-8),center+Vector2(12,-12),center+Vector2(11,-5)]),Style.Gold)
	var right := Vector2(size.x-16,size.y*.5)
	for side in [-1,1]:
		var points := PackedVector2Array()
		for p in [Vector2(-6,-3),Vector2(6,-3),Vector2(2,-7)]: points.append(right+p*side)
		draw_polyline(points,Style.Highlight,1.5,true)
