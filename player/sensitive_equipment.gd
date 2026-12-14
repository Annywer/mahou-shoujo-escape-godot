extends Resource

enum Trigger { PASSIVE, TIMED, COMBINED }
const TRIGGER_NAMES := ["被动刺激型","自主刺激型","综合型"]
@export var trigger := Trigger.PASSIVE
@export var covered: Array[StringName] = []
@export var stimulated: Array[StringName] = []
const STATE_MULTIPLIERS := [1.5, 1.0, 0.5, 0.0]
@export var base_pleasure := 5.0
@export var stamina_interval := 6.0
@export var time_interval := 0.0
@export_flags("挣扎","滑脱","解开","切割","涂油") var escape_methods := 0
@export var struggle_requires_palm_and_fingers := false
var spent := 0.0
var elapsed := 0.0

func pulses(seconds: float, stamina_cost: float) -> int:
	var count := 0
	if trigger != Trigger.TIMED and stamina_interval > 0.0:
		spent += stamina_cost
		var n := floori((spent + 0.0000001) / stamina_interval)
		spent = maxf(0.0, spent - n * stamina_interval)
		count += n
	if trigger != Trigger.PASSIVE and time_interval > 0.0:
		elapsed += seconds
		var n := floori((elapsed + 0.0000001) / time_interval)
		elapsed = maxf(0.0, elapsed - n * time_interval)
		count += n
	return count
