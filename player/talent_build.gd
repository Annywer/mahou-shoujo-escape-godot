extends RefCounted

const Progress := preload("res://player/escape_progress.gd")
const Skills := Progress.Skills
var progress := Progress.new()
var extra_slots := 0
var skills := {}

func skill(id: StringName) -> int:
	return skills.get(id,0)

func capacity() -> int:
	return Skills.BASE_SLOTS + extra_slots

func set_skill(id: StringName, on: bool) -> bool:
	if not on:
		skills.erase(id)
		return true
	var level := progress.skill_level(id)
	if not level or not Skills.NAMES.has(id) or skills.has(id) or Skills.cost(skills)+Skills.COST[id] > capacity(): return false
	skills[id] = level
	return true

func can_adjust_slots(delta: int) -> bool:
	var next := extra_slots + delta
	return next >= 0 and next <= Skills.MAX_EXTRA and delta <= remaining() and Skills.BASE_SLOTS + next >= Skills.cost(skills)

func adjust_slots(delta: int) -> bool:
	if not can_adjust_slots(delta): return false
	extra_slots += delta
	return true
const SENSITIVE_SITES := {&"nipples": "乳头", &"vagina": "小穴", &"anus": "后庭", &"thigh_root": "腿根", &"sole": "足底"}
const SENSITIVITY_CAP := 10
const EXCHANGE_CAP := 5
var exchanged := 0
const MUSCLE := preload("res://player/muscle_spell.tres")
const DECOY := preload("res://player/decoy_spell.tres")
const INVISIBLE := preload("res://player/invisible_spell.tres")
const CALM := preload("res://player/calm_spell.tres")
const REMOTE := preload("res://player/remote_spell.tres")
const BURST := preload("res://player/burst_spell.tres")
const BLADE := preload("res://player/blade_spell.tres")
const TELEPORT := preload("res://player/teleport_spell.tres")
const OPTIONS := [MUSCLE, DECOY, INVISIBLE, CALM, REMOTE, BURST, BLADE, TELEPORT]
const KNIFE_HINT := "魔力刃召唤一把小刀，可切割 %d 次。小刀最多同时存在两把，收押时消失。"
const HINTS := [
	"下 3 次挣扎时，力量和灵巧各 +2。",
	"替身留在原地 90 秒，吸引巡逻敌人。",
	"隐身 15 秒，期间可穿过敌人。",
	"快感在 10 秒内降至施法时的 20%，期间停止增长。",
	"高级开锁术替换开锁术，可打开视野内的房门锁和身上的拘束具锁。",
	"爆炸对目标位置周围的敌人造成伤害。",
	KNIFE_HINT % 2,
	"随机传送到基地内的房间或走廊。"
]
const PATH := Progress.PROFILE_PREFIX + "talents.cfg"
static var storage_path := PATH
const NAMES := ["力量", "灵巧", "法力"]
const NOTES := [
	"力量提高近战和挣扎伤害，加快体力恢复。",
	"灵巧提高滑脱门槛，加快换姿，降低摔倒风险。",
	"法力加快咏唱和回魔，每点加 1 个法术位。"
]
const TRAITS := ["独力起身", "强力挣脱", "巧手", "稳步", "空间背包与瞬发", "精通咏唱"]
const DETAILS := [
	"不穿高跟鞋时，你能从仰躺直接站起。腿部拘束等级越高，起身越费体力。",
	"自身挣扎伤害 +50%。",
	"撬锁容错 +1 次。仰躺时手能碰到脚掌和脚趾，日式后缚和后手观音缚除外。",
	"基础移速 +20%。摔倒上限固定为 200，不受快感影响。仰躺时手还能碰到脚踝。",
	"空间背包提供 2 格，每次存取消耗 5 点魔力。魔法弹点按瞬发，长按蓄力。",
	"施法成功率 +50%，咏唱时间 −20%。"
]
var points := Vector3i.ZERO
var sensitivity: Dictionary[StringName, int] = {}
var loadout: Array[Resource] = []

func spell_hint(spell: Resource) -> String:
	var rank := skill(&"blade") if spell == BLADE else 0
	if rank == 3: return Skills.rank_effect(&"blade", rank) + "次数用完后可再次施放。"
	if rank: return KNIFE_HINT % (2 + rank)
	return HINTS[OPTIONS.find(spell)]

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
	if cfg.load(storage_path) == OK:
		var p = cfg.get_value("build", "points", Vector3i.ZERO)
		var bonus = cfg.get_value("build", "exchanged", 0)
		if bonus is int and bonus >= 0 and bonus <= EXCHANGE_CAP:
			exchanged = bonus
		if p is Vector3i and p == p.clampi(0, Progress.ATTRIBUTE_CAP) and p.x+p.y+p.z <= budget():
			points = p
			for site: StringName in SENSITIVE_SITES:
				var value = cfg.get_value("sensitivity", site, 0)
				if value is int and value >= 0 and value <= SENSITIVITY_CAP:
					sensitivity[site] = value
			var extra = cfg.get_value("build","extra_slots",0)
			restore_slots(extra if extra is int and extra >= 0 and extra <= remaining() else 0)
			var selected = cfg.get_value("build","skills",[])
			if selected is Array:
				for id in selected:
					if Skills.NAMES.has(id): set_skill(id,true)
			var ids = cfg.get_value("build", "spells", [MUSCLE.resource_path] if cfg.get_value("build", "muscle", false) else [])
			for id in ids:
				for spell in OPTIONS:
					if spell.resource_path == id:
						equip(spell, true)

static func stamina_capacity(force: int) -> int:
	return 100 + 5 * force

static func mana_capacity(magic: int) -> int:
	return 100 + 5 * magic

func budget() -> int:
	return mini(Progress.MAXIMUM, progress.budget + exchanged)

func can_exchange(delta: int) -> bool:
	if delta == 1:
		return exchanged < EXCHANGE_CAP and budget() < Progress.MAXIMUM
	return delta == -1 and exchanged > 0 and remaining() > 0

func exchange(delta: int) -> void:
	if can_exchange(delta):
		exchanged += delta

func remaining() -> int:
	return budget() - points.x - points.y - points.z - extra_slots

func sensitivity_budget() -> int:
	# Spend earned points first. Exchanged points never generate another pair.
	var ordinary := mini(progress.budget, points.x + points.y + points.z + extra_slots)
	return (ordinary >> 1) + exchanged

func restore_slots(saved_extra: int) -> void:
	# Detect the old sensitivity scale against the original budget, before refunding slots.
	extra_slots = saved_extra
	migrate_sensitivity()
	if saved_extra <= Skills.MAX_EXTRA: return
	extra_slots = Skills.MAX_EXTRA
	# Loaded runs must regenerate the same spring layout and loot pool.
	var order := skills.keys()
	for id in [&"affinity", &"luck"]:
		if skills.has(id):
			order.erase(id)
			order.push_front(id)
	var space := capacity()
	for id in order:
		if Skills.COST[id] <= space:
			space -= Skills.COST[id]
		else:
			skills.erase(id)
	# Preserve the earlier allocations and only trim the excess from the last sites.
	var excess := -sensitivity_remaining()
	for i in range(SENSITIVE_SITES.size()-1, -1, -1):
		if excess <= 0: break
		var site: StringName = SENSITIVE_SITES.keys()[i]
		var trim := mini(excess, sensitivity.get(site, 0))
		if trim:
			sensitivity[site] -= trim
			excess -= trim

# Previous builds spent one sensitivity point per talent. Round across
# sites so splitting an odd count between two sites still gives a point.
func migrate_sensitivity() -> void:
	if sensitivity_remaining() >= 0: return
	var carry := 0
	for site: StringName in SENSITIVE_SITES:
		var value: int = sensitivity.get(site, 0) + carry
		sensitivity[site] = value >> 1
		carry = value % 2

func sensitivity_remaining() -> int:
	var available := sensitivity_budget()
	for site: StringName in SENSITIVE_SITES:
		available -= sensitivity.get(site, 0)
	return available

func adjust_sensitivity(site: StringName, delta: int) -> void:
	var value: int = sensitivity.get(site, 0) + delta
	if SENSITIVE_SITES.has(site) and value >= 0 and value <= SENSITIVITY_CAP and (delta < 0 or delta <= sensitivity_remaining()):
		sensitivity[site] = value

func save() -> bool:
	if sensitivity_remaining() != 0 or remaining() < 0 or not Skills.valid(skills,extra_slots):
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("build", "points", points)
	cfg.set_value("build","extra_slots",extra_slots)
	cfg.set_value("build","skills",skills.keys())
	cfg.set_value("build", "exchanged", exchanged)
	cfg.set_value("build", "spells", loadout.map(func(spell): return spell.resource_path))
	for site: StringName in SENSITIVE_SITES:
		cfg.set_value("sensitivity", site, sensitivity.get(site, 0))
	if cfg.save(storage_path) != OK:
		push_warning("Could not save talent settings.")
		return false
	return true
