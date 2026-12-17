extends AudioStreamPlayer

const Binding := preload("res://player/restraint.gd")
const Tension := preload("res://factory/audio/rope-leather-tension.mp3")
var last_frame := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stream = Tension
	# The original recording peaks around -22 dBFS before gain.
	bus = preload("res://factory/audio_mix.gd").route(&"Effects")
	volume_db = 11.0
	max_polyphony = 2

func on_tension(item: Binding, continuing := false) -> void:
	if continuing and playing:
		return
	if item.family not in [Binding.Family.LEATHER, Binding.Family.ROPE, Binding.Family.COLLAR] and item.kind != Binding.Kind.HIGH_HEELS and item.kind not in Binding.MOUTH_KINDS:
		return
	# A single application can fit several pieces at once.
	var frame := Engine.get_process_frames()
	if frame != last_frame:
		last_frame = frame
		play()
