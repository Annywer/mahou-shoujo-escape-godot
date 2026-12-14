extends Resource

const Binding := preload("res://player/restraint.gd")
enum Height { LOW = 1, MEDIUM = 2, HIGH = 4 }
const HEIGHT_NAMES := {Height.HIGH: "高", Height.MEDIUM: "中", Height.LOW: "低"}

@export var display_name: String
@export var icon: Texture2D
@export var inspect_model: PackedScene
@export var inspection_note: String
@export var display_upright := false
@export var pixel_inspection := false
@export var exposed_blade_length := 0.0
@export var installable := true
@export var use_time_factor := 1.0
@export var maximum_uses := 1
@export var reusable := false
@export var key_for: StringName = &""
@export var use_method := Binding.Method.CUT
@export var effect_fraction := 0.0
@export var tier := 1
@export var document_id: StringName
@export var quantity := 1
# Preserve source identities when custody restocks the original containers.
var merged_documents: Array[Resource] = []

# A stack stores its first file on the item itself and the rest in a flat list.
func documents() -> Array:
	return [self] + merged_documents if document_id else []

func mixed_documents() -> bool:
	for file in merged_documents:
		if file.document_id != document_id:
			return true
	return false

func stack_name() -> String:
	return "资料" if mixed_documents() else display_name

func inventory_label() -> String:
	return "%s ×%d" % [stack_name(), quantity] if document_id else display_name

func document_summary() -> String:
	if not mixed_documents():
		return ""
	var counts := {}
	var types := []
	for file in documents():
		if not counts.has(file.document_id):
			types.append(file)
			counts[file.document_id] = 0
		counts[file.document_id] += 1
	var lines := PackedStringArray()
	for file in types:
		lines.append("%s ×%d　%d级" % [file.display_name, counts[file.document_id], file.tier])
	return "\n".join(lines)

var uses_spent := 0
var remaining_uses: int:
	get: return maximum_uses - uses_spent
var height: int = Height.LOW

func usable() -> bool:
	return remaining_uses > 0 and (effect_fraction > 0.0 or use_method in [Binding.Method.KEY, Binding.Method.PICK])

func opens_lock(lock_kind: StringName) -> bool:
	return usable() and lock_kind != &"" and use_method in [Binding.Method.KEY, Binding.Method.PICK] and (key_for == &"" or key_for == lock_kind)

func can_use_on(binding: Binding) -> bool:
	if use_method in [Binding.Method.KEY, Binding.Method.PICK]:
		return opens_lock(binding.lock_kind)
	return usable() and binding.allows(use_method)

func use_once() -> float:
	if not usable():
		return 0.0
	if not reusable:
		uses_spent += 1
	return effect_fraction

func wear_label() -> String:
	return "∞" if reusable else "%d/%d" % [remaining_uses, maximum_uses]

func height_label() -> String:
	return format_heights(height)

static func format_heights(heights: int) -> String:
	var labels := PackedStringArray()
	for level: int in HEIGHT_NAMES:
		if heights & level:
			labels.append(HEIGHT_NAMES[level])
	return "、".join(labels)

func description() -> String:
	if document_id:
		var summary := document_summary()
		return "%s　高度 %s" % [inventory_label(), height_label()] + ("\n" + summary if summary else "")
	return "%s　高度 %s　耐久 %s" % [display_name, height_label(), wear_label()]
