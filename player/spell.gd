extends Resource

enum Method { NONE = 0, MOUTH = 1, HANDS = 2 }
enum Effect { PERCEPTION, UNLOCK, BOLT, MUSCLE, DECOY, INVISIBLE, CALM, BURST, BLADE }
enum Result { SUCCESS, FAILED, NO_METHOD, NO_MANA, INTERRUPTED, STARTED, NO_TARGET }

@export_flags("口部", "手部") var conditions := 0
@export_range(0, 100) var mana_cost := 10
@export_range(0, 10) var slot_cost := 0
@export var effect := Effect.PERCEPTION
const CHANT_MOVE_FACTOR := 0.6

func required_parts_text() -> String:
	return ["", "口部", "手部", "口部或手部"][conditions]

func _base_chance(method: Method, body: Node) -> float:
	if (conditions & method) == 0:
		return 0.0
	match method:
		Method.HANDS: return 1.0 if body.palm_finger_count == 0 else 0.0
		Method.MOUTH:
			var gag = body.binding_at(&"mouth")
			return gag.gag_cast_chance() if gag else 1.0
	return 0.0

static func pleasure_penalty(pleasure_fraction: float) -> float:
	return 2.0 * maxf(0.0, pleasure_fraction - 0.5)

func success_chance(method: Method, body: Node, pleasure_fraction := 0.0) -> float:
	return maxf(0.0, _base_chance(method, body) - pleasure_penalty(pleasure_fraction))

func best_method(body: Node) -> Method:
	var hands := _base_chance(Method.HANDS, body)
	var mouth := _base_chance(Method.MOUTH, body)
	if hands > 0.0 and hands >= mouth:
		return Method.HANDS
	return Method.MOUTH if mouth > 0.0 else Method.NONE
