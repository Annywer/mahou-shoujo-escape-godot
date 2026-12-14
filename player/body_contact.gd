extends RefCounted

const Height := preload("res://items/item.gd").Height
const Footprint := preload("res://player/footprint.gd")
enum Area { ALL = 1, FRONT, REAR, FRONT_90, REAR_90, REAR_120, ARROW, REAR_270 }
const GROUND := 16
const LOW := Height.LOW
const MID := Height.MEDIUM
const HIGH := Height.HIGH

# Crouching uses standing directions and lowers the final standing height mask one step.
const CROUCHING := 3
# Columns are standing, sitting, supine. Each cell pairs heights with its directional and ground areas.
const PROFILES := {
	&"head": [[MID | HIGH, Area.ALL], [MID, Area.ALL], [LOW, Area.ARROW | GROUND]],
	&"shoulder_left": [[MID | HIGH, Area.ALL], [MID, Area.REAR_270], [LOW, Area.REAR_270 | GROUND]],
	&"shoulder_right": [[MID | HIGH, Area.ALL], [MID, Area.REAR_270], [LOW, Area.REAR_270 | GROUND]],
	&"upper_arm": [[MID | HIGH, Area.REAR], [MID, Area.REAR], [LOW, Area.FRONT | GROUND]],
	&"forearm": [[MID, Area.REAR_120], [MID | LOW, Area.REAR_120], [LOW, Area.FRONT | GROUND]],
	&"hand": [[MID | HIGH, Area.ALL], [MID | LOW, Area.ALL | GROUND], [LOW, GROUND]],
	&"nipples": [[MID, Area.FRONT_90], [MID, Area.FRONT_90], [LOW, GROUND]],
	&"vagina": [[MID, Area.FRONT_90], [LOW, Area.FRONT_90], [LOW, GROUND]],
	&"anus": [[MID, Area.REAR_90], [LOW, Area.REAR_90 | GROUND], [LOW, GROUND]],
	&"thigh": [[MID, Area.ALL], [LOW, Area.ALL | GROUND], [LOW, Area.REAR | GROUND]],
	&"calf": [[LOW, Area.ALL], [MID | LOW, Area.ALL | GROUND], [MID | LOW, Area.REAR | GROUND]],
	&"foot": [[LOW, GROUND], [LOW, Area.FRONT | GROUND], [MID | LOW, Area.REAR | GROUND]],
	# Voluntary mouth actions retain their own aim even when the head can contact a fixture all around.
	&"mouth": [[MID | HIGH, Area.FRONT], [MID, Area.FRONT], [LOW, GROUND]],
}

static func heights(profile: StringName, pose: int, arm_grade: int) -> int:
	if pose == CROUCHING:
		var standing := heights(profile, 0, arm_grade)
		return (standing >> 1) | (standing & LOW)
	if profile == &"hand":
		if pose == 0 and arm_grade > 0:
			return MID
		if pose == 1 and arm_grade >= 2:
			return LOW
	return PROFILES[profile][pose][0]

static func in_area(profile: StringName, pose: int, offset: Vector2, on_ground: bool) -> bool:
	var area: int = PROFILES[profile][0 if pose == CROUCHING else pose][1]
	if pose != 2 and ((profile == &"shoulder_left" and offset.x > 0.00001) or (profile == &"shoulder_right" and offset.x < -0.00001)):
		return false
	if on_ground and area & GROUND:
		var radii: Vector2 = Footprint.PROPORTIONS[pose] * Footprint.RADIUS
		if (offset / radii).length_squared() <= 1.00001:
			return true
	match area & ~GROUND:
		Area.ALL: return true
		Area.ARROW: return Footprint.near_arrow(offset, pose)
	if offset.is_zero_approx():
		return false
	match area & ~GROUND:
		Area.FRONT: return offset.y <= 0.00001
		Area.REAR: return offset.y >= -0.00001
		Area.FRONT_90: return absf(Vector2.UP.angle_to(offset)) <= PI / 4.0 + 0.00001
		Area.REAR_90: return absf(Vector2.DOWN.angle_to(offset)) <= PI / 4.0 + 0.00001
		Area.REAR_270: return absf(Vector2.DOWN.angle_to(offset)) <= 3.0 * PI / 4.0 + 0.00001
		Area.REAR_120: return absf(Vector2.DOWN.angle_to(offset)) <= PI / 3.0 + 0.00001
	return false
