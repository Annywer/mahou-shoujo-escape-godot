extends RefCounted

const Progress := preload("res://player/escape_progress.gd")
var progress := Progress.new()
const SENSITIVE_SITES := {&"nipples": "乳头", &"vagina": "小穴", &"anus": "后庭", &"thigh_root": "腿根", &"sole": "足底"}
const SENSITIVITY_CAP := 10
const MUSCLE := preload("res://player/muscle_spell.tres")
const DECOY := preload("res://player/decoy_spell.tres")
const INVISIBLE := preload("res://player/invisible_spell.tres")
const CALM := preload("res://player/calm_spell.tres")
const REMOTE := preload("res://player/remote_spell.tres")
const BURST := preload("res://player/burst_spell.tres")
const BLADE := preload("res://player/blade_spell.tres")
const OPTIONS := [MUSCLE, DECOY, INVISIBLE, CALM, REMOTE, BURST, BLADE]
const HINTS := ["瞬发。接下来 3 次挣扎，力量和灵巧各 +2。", "在原地留下替身，持续 90 秒。巡逻的敌人会优先查看替身。", "隐身 40 秒，可穿过敌人。", "10 秒内快感降至施法时的 20%，期间停止增长。", "替换开锁术，可点选视野内的锁。", "对选定位置周围的敌人造成伤害。", "可切割 3 次，效果同锋利的小刀，次数不叠加。在装备栏点「魔力切割」会立即用掉 1 次。"]
const PATH := "user://talents.cfg"
const NAMES := ["力量", "灵巧", "法力"]
const NOTES := [
	"提高近战和挣扎伤害，加快体力恢复。",
	"更早尝试滑脱，换姿势更快，更不易摔倒。",
	"加快咏唱和回魔，每点增加 1 个法术位。"
]
const TRAITS := ["独力起身", "强力挣脱", "巧手", "稳步", "空间背包与瞬发", "精通咏唱"]
const DETAILS := [
	"没穿高跟鞋时，仰躺也能直接站起。双腿绑得越紧，起身越费体力。",
	"挣扎时，自己造成的最终伤害 +50%。",
	"撬锁时可多失误 1 次，第 4 次失误才会失败。",
	"基础移速 +20%。摔倒值上限固定为 200，快感不再影响平衡。",
	"获得 2 格空间背包，每次存取消耗 5 点魔力。魔法弹点按瞬发，长按蓄力。",
	"每点法力额外增加 5% 施法成功率。咏唱时间缩短 20%。"
]
var points := Vector3i.ZERO
var sensitivity: Dictionary[StringName, int] = {}
var loadout: Array[Resource] = []

func used_slots() -> int:
	var count := 0
	for spell in loadout:
		count += spell.slot_cost
	return count

func equip(spell: Resource, on: bool) -> void:
	if not on:
		loadout.erase(spell)
	elif spell in OPTIONS and spell not in loadout and used_slots() + spell.slot_cost <= points.z:
		loadout.append(spell)

func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		var p = cfg.get_value("build", "points", Vector3i.ZERO)
		if p is Vector3i and p == p.clampi(0, 10) and p.x+p.y+p.z <= progress.budget:
			points = p
			for site: StringName in SENSITIVE_SITES:
				var value = cfg.get_value("sensitivity", site, 0)
				if value is int and value >= 0 and value <= SENSITIVITY_CAP:
					sensitivity[site] = value
			var ids = cfg.get_value("build", "spells", [MUSCLE.resource_path] if cfg.get_value("build", "muscle", false) else [])
			for id in ids:
				for spell in OPTIONS:
					if spell.resource_path == id:
						equip(spell, true)

static func stamina_capacity(force: int) -> int:
	return 100 + 5 * force

static func mana_capacity(magic: int) -> int:
	return 100 + 5 * magic

func remaining() -> int:
	return progress.budget - points.x - points.y - points.z

func sensitivity_remaining() -> int:
	var available := progress.budget - remaining()
	for site: StringName in SENSITIVE_SITES:
		available -= sensitivity.get(site, 0)
	return available

func adjust_sensitivity(site: StringName, delta: int) -> void:
	var value: int = sensitivity.get(site, 0) + delta
	if SENSITIVE_SITES.has(site) and value >= 0 and value <= SENSITIVITY_CAP and (delta < 0 or delta <= sensitivity_remaining()):
		sensitivity[site] = value

func save() -> bool:
	if sensitivity_remaining() != 0:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("build", "points", points)
	cfg.set_value("build", "spells", loadout.map(func(spell): return spell.resource_path))
	for site: StringName in SENSITIVE_SITES:
		cfg.set_value("sensitivity", site, sensitivity.get(site, 0))
	if cfg.save(PATH) != OK:
		push_warning("Could not save talent settings.")
		return false
	return true
