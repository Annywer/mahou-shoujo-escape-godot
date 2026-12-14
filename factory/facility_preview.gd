extends "res://factory/exhibit_view.gd"

# Keep the visited scenes alive for this preview's lifetime, never their instances.
var _scenes: Dictionary[String, PackedScene] = {}

func _ready() -> void:
	thumbnail = true
	super()
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_ARROW
	tooltip_text = ""
	accessibility_name = "设施模型"
	ruler.hide()
	hide()

func present(info: Array) -> bool:
	var path := ""
	if info.size() > 4 and info[4] is String:
		path = info[4]
	return present_path(path)

func present_path(path: String) -> bool:
	visible = not path.is_empty()
	if visible and (not source or path != source.resource_path):
		if not _scenes.has(path):
			_scenes[path] = load(path)
		show_model(_scenes[path], false, true)
	return visible
