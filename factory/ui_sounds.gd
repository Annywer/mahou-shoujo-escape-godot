extends AudioStreamPlayer

enum Cue { NONE, CLICK, SUCCESS, FAILURE, ACTION }
const Sounds := {
	Cue.CLICK: preload("res://factory/audio/ui_click.wav"),
	Cue.SUCCESS: preload("res://factory/audio/ui_success.wav"),
	Cue.FAILURE: preload("res://factory/audio/ui_failure.wav"),
}
var pending := Cue.NONE
var field := preload("res://factory/field_audio.gd").new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = preload("res://factory/audio_mix.gd").route(&"Interface")
	volume_db = -9.0
	add_child(field)
	field.requested.connect(_queue.bind(Cue.ACTION))
	for control in get_parent().find_children("*", "BaseButton", true, false):
		_bind_control(control)
	for menu in get_parent().find_children("*", "PopupMenu", true, false):
		_bind_control(menu)
	for tabs in get_parent().find_children("*", "TabBar", true, false):
		_bind_control(tabs)
	get_tree().node_added.connect(_bind_control)

func _bind_control(node: Node) -> void:
	if node.has_meta(&"audio_preview"): return
	if node is BaseButton and get_parent().is_ancestor_of(node) and not node.pressed.is_connected(click):
		node.pressed.connect(click)
		node.gui_input.connect(_disabled_input.bind(node))
	elif node is PopupMenu and get_parent().is_ancestor_of(node):
		var menu_click := click.unbind(1)
		if not node.id_pressed.is_connected(menu_click):
			node.id_pressed.connect(menu_click)
	elif node is TabBar and get_parent().is_ancestor_of(node):
		var tab_click := click.unbind(1)
		if not node.tab_clicked.is_connected(tab_click):
			node.tab_clicked.connect(tab_click)

func _disabled_input(event: InputEvent, button: BaseButton) -> void:
	if button.disabled and ((event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or event.is_action_pressed("ui_accept")):
		result(false)

func click() -> void:
	_queue(Cue.CLICK)

func result(success: bool) -> void:
	_queue(Cue.SUCCESS if success else Cue.FAILURE)

func _queue(cue: Cue) -> void:
	# One button activation can report both a press and its outcome in the same turn.
	if pending == Cue.NONE:
		_flush.call_deferred()
	pending = maxi(pending, cue) as Cue

func _flush() -> void:
	if is_inside_tree():
		if pending == Cue.ACTION:
			field.play_pending()
		else:
			stream = Sounds[pending]
			play()
	pending = Cue.NONE

func _exit_tree() -> void:
	stop()
	stream = null
