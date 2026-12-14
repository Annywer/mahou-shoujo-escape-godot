extends ColorRect

const Pleasure := preload("res://player/pleasure.gd")
var meter: Pleasure
var target := 0.0

func _init(source: Pleasure) -> void:
	meter = source
	name = "PleasureVignette"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://factory/pleasure_vignette.gdshader")
	material = glow

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color.a = clampf(meter.value / meter.MAXIMUM, 0.0, 1.0)
	meter.value_changed.connect(_sync)
	_sync(0.0)

func _sync(_amount: float) -> void:
	target = clampf(meter.value / meter.MAXIMUM, 0.0, 1.0)
	visible = target > 0.0 or color.a > 0.0
	set_process(not is_equal_approx(color.a, target))

func _process(delta: float) -> void:
	color.a = move_toward(color.a, target, delta * 2.0)
	if is_equal_approx(color.a, target):
		visible = target > 0.0
		set_process(false)
