extends RefCounted

# One ID per skill. Tape rarity and learned rank are independent.
const BASE_SLOTS := 3
const MAX_SLOTS := 15
const MAX_EXTRA := MAX_SLOTS - BASE_SLOTS
const THRESHOLDS := [1,5,13]
const UNCOMMON_THRESHOLDS := [1,4,9]
const RARE_THRESHOLDS := [1,3,6]
const RARE := [&"toes",&"endurance",&"lucid",&"pyramid",&"contortion",&"luck"]
const TOE_BONUS := [0,1,2,5]
const SLIP_PER_DEX := [0.0,0.005,0.01,0.02]
const COMMON := [&"home",&"swift",&"eye",&"sense",&"reserve",&"breath",&"blade",&"power"]
const UNCOMMON := [&"affinity",&"current",&"focus",&"stride",&"patience",&"wave",&"balance"]
const GROUPS := [COMMON,UNCOMMON,RARE]
const CONVERSION := [0.0,0.25,0.5,1.0]
const SPRINT_COST := [1.0,0.75,0.5,0.5]
const NAMES := {
	&"home":"蹲蹲", &"swift":"身轻如燕", &"eye":"神龙之眼", &"sense":"强化感知",
	&"reserve":"早有准备", &"breath":"呼吸法", &"blade":"强化魔力刃", &"power":"力大无穷",
	&"affinity":"魔力亲和", &"current":"电流相生", &"focus":"战斗专注", &"stride":"寒泥挪燕步", &"patience":"这里要忍住",
	&"wave":"波动拳", &"balance":"平衡极佳",
	&"toes":"足趾灵活", &"endurance":"耐绑王", &"lucid":"玲珑心", &"pyramid":"金字塔符文",
	&"contortion":"缩骨术", &"luck":"小福星"
}
const COST := {&"home":1,&"swift":1,&"eye":2,&"sense":2,&"reserve":1,&"breath":2,&"blade":1,&"power":1,
	&"affinity":2,&"current":3,&"focus":2,&"stride":1,&"patience":2,&"wave":1,&"balance":2,
	&"toes":2,&"endurance":2,&"lucid":2,&"pyramid":1,&"contortion":3,&"luck":1}
const RANKS := {
	&"toes":["手能碰到脚趾时，可用足部栏的工具解开手部拘束。脚趾敏感度 +1。","手碰到脚趾时，挣扎的基础力量和灵巧翻倍，最多 2 倍。敏感度再加 1。","手指或脚趾有一处自由，就能完成施法手势。敏感度再加 3。"],
	&"luck":["震动必定出现特殊频率。","施法成功率高于 75% 时必定成功。","各类箱子的稀有物品掉率增加 5 个百分点。"],
	&"wave":["可切换近战和远程。远程向前发射，冷却 2 秒。","近战命中时击退敌人。","强化每拳消耗 5 点魔力，伤害 +50%，击退更远。"],
	&"affinity":["吸收魔力漩涡的速度翻倍。","地图上多出 5 个魔力漩涡。","所有魔力恢复量 +20%。"],
	&"focus":["战斗中力量 +2。","战斗中灵巧 +2。","每场战斗自动闪避一次敌人的行动。"],
	&"stride":["加速跑、跳的额外体力消耗 −25%。","额外体力消耗改为 −50%。","加速跑、跳时不会摔倒，高潮除外。"],
	&"eye":["背对挂钩时也能看见挂钩。","看见视野内的墙缝。","看见视野内敌人携带的物品。"],
	&"sense":["指向视野外最近的未知魔力漩涡。","追踪视野外最近的敌人，持续 10 秒。","指向视野外最近的未知保险箱。"],
	&"breath":["体力恢复 +25%，堵嘴时失效。","堵嘴时仍有 12.5% 的恢复加成。","仅假阳具类口球会使加成失效。"],
	&"blade":["魔力刃可切割 3 次。","魔力刃可切割 4 次。","施法后可直接切割 4 次，不占道具栏。"]
}

static func group(id: StringName) -> int:
	return 2 if id in RARE else (1 if id in UNCOMMON else 0)

static func thresholds(id: StringName) -> Array:
	return [THRESHOLDS,UNCOMMON_THRESHOLDS,RARE_THRESHOLDS][group(id)]

static func level(count: int, id := &"") -> int:
	var result := 0
	for threshold in thresholds(id):
		if count >= threshold: result += 1
	return result

static func progress(count: int, id := &"") -> String:
	var rank := level(count,id)
	var goals := thresholds(id)
	if rank == 3: return "已满级"
	var previous: int = goals[rank-1] if rank else 0
	return "%d / %d" % [count-previous,goals[rank]-previous]

# The skill page shows these conditions once above all three ranks.
const CONTEXT := {
	&"home":"在旧工具间或员工休息室内生效。",
	&"lucid":"适用于法术、控物、飞踢和远程波动拳。",
	&"contortion":"戴上拘束具时生效。"
}

static func description(id: StringName, rank: int) -> String:
	return CONTEXT.get(id,"") + rank_effect(id,rank)

static func rank_effect(id: StringName, rank: int) -> String:
	match id:
		&"endurance": return "每件拘束具使体力上限 +%d。" % (2*rank)
		&"lucid": return "冷却时间 −%d%%。" % (10*rank)
		&"pyramid": return "收押时保留所有可用栏位的道具。" if rank==3 else "收押时随机保留 %d 个可用栏位的道具。" % rank
		&"contortion": return "每点灵巧增加 %s%% 挣脱进度。" % str(SLIP_PER_DEX[rank]*100)
		&"balance": return "摔倒值积蓄速度 −%d%%。" % (20*rank)
		&"current": return "消耗电量的 %d%% 转为魔力。" % roundi(100*CONVERSION[rank])
		&"patience": return "快感上限 +%d。" % (20*rank)
		&"home": return "力量和灵巧各 +%d，体力上限 +%d。" % [rank,10*rank]
		&"swift": return "移动速度 +%d%%。" % (5*rank)
		&"reserve": return "魔力储存上限 +%d。" % (20*rank)
		&"power": return "基础力量 +%d。" % rank
	return RANKS[id][rank-1]

static func cost(loadout: Dictionary) -> int:
	var used := 0
	for id in loadout: used += COST[id]
	return used

static func valid(loadout: Variant, extra: Variant, legacy := false) -> bool:
	var limit := 30 if legacy else MAX_EXTRA
	if not extra is int or extra < 0 or extra > limit or not loadout is Dictionary: return false
	for id in loadout:
		if not NAMES.has(id) or not loadout[id] is int or loadout[id] not in [1,2,3]: return false
	return cost(loadout) <= BASE_SLOTS + extra
