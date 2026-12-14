extends RefCounted

const Binding := preload("res://player/restraint.gd")
const Kind := Binding.Kind
const Method := Binding.Method
const Build := preload("res://player/talent_build.gd")
const Loot := preload("res://factory_loot.gd")
const Actor := preload("res://player/player.gd")
const Status := preload("res://player/status_effect.gd")
const Strip := preload("res://factory/status_strip.gd")
const Face := preload("res://factory/command_face.gd")
const Help := preload("res://factory/guide_help.gd")
enum Page { BINDINGS, ITEMS, SPELLS, EFFECTS, TRAITS, HELP }
const PAGES := ["拘束具", "物品", "法术", "状态", "特质", "帮助"]

# Entries are read-only snapshots. No player, random loot roll or saved build is needed.
static func entries(page: Page, touch := OS.has_feature("mobile")) -> Array:
	match page:
		Page.BINDINGS: return _bindings()
		Page.ITEMS: return _items()
		Page.SPELLS: return _spells(touch)
		Page.HELP: return Help.topics(touch)
		Page.TRAITS:
			var traits := []
			for i in Build.TRAITS.size():
				var stat: String = Build.NAMES[i / 2]
				var points := 5 * (i % 2 + 1)
				traits.append({"title":Build.TRAITS[i], "group":stat + "特质",
					"icon":Strip.status_icon(Strip.first_trait + i),
					"facts":{"基础配点":"%s %d 点" % [stat,points], "解锁方式":"天赋配置"},
					"sections":{"效果":Build.DETAILS[i], "如何解锁":"在主菜单分配天赋点，保存后开局生效。临时加成不计入。"}})
			return traits
		_:
			var effects := []
			for i in Status.NAMES.size():
				var data: Array = EFFECTS[i]
				effects.append({"title":Status.NAMES[i], "group":data[0], "icon":Strip.status_icon(i),
					"facts":{"出现条件":data[1]}, "sections":{"影响":data[2], "应对":data[3]}})
			return effects

const BINDINGS := {
	Kind.BELT:["手臂、手腕、胸部、大腿、小腿、脚踝", "绑住手臂会限制手部动作，绑住腿或脚踝会拖慢移动。", "多条皮带挨在一起时，先看哪一处能借力。接触床角或螺丝的部位更容易挣脱。"],
	Kind.FINE_BELT:["手掌、手指、脚掌、脚趾", "手掌或手指被绑住时，无法用手施法。脚掌或脚趾被绑住时，走路更容易失去平衡。", "想恢复手部施法，手掌和手指都要解开。"],
	Kind.COLLAR:["颈部", "紧勒时行动多消耗 50% 体力，贴身时多消耗 25%。松脱后不再增加消耗。", "项圈不能挣扎或滑脱。无锁时可以徒手解开，也可以用切割降低耐久上限。"],
	Kind.BLINDFOLD:["眼部", "视野受限，无法使用魔力控物。马具口球还会固定眼罩。", "眼罩不能靠挣扎取下。戴着马具口球时，主动滑脱眼罩的效果减半。"],
	Kind.BALL_GAG:["口部", "口部道具栏被封住，口部施法受干扰。", ""],
	Kind.HARNESS_GAG:["口部", "口部道具栏被封住，口部施法受干扰。眼罩的主动滑脱效果减半。", ""],
	Kind.HANDCUFFS:["手腕", "手铐只固定手腕。手掌和手指能否活动，取决于它们是否也被绑住。", "戴上即锁，开锁后直接脱落。也可以先润滑，达到门槛后滑脱。"],
	Kind.TOE_CUFFS:["脚趾", "脚趾并紧，足部动作受限。穿上高跟鞋时会移除趾铐。", "戴上即锁，开锁后直接脱落。不能靠挣扎或切割取下，可以润滑后滑脱。"],
	Kind.LEATHER_ANKLE_CUFFS:["脚踝", "戴上后自动上锁，腿部束缚升至 2 级。挣扎耐久超过初始值时，双脚会被绑在一起。", "耐久降回 100% 后，双脚可以分开。踝铐仍在，无法滑脱。"],
	Kind.HIGH_HEELS:["足部 · 鞋履", "无法用脚拿道具。跳跃距离减半，换姿势的时间和每跳积累的摔倒值翻倍。", "无锁时可滑脱或解开。锁住后仍可切断。穿鞋时会取下脚掌和脚趾上的拘束具，鞋外仍能绑脚掌带。"],
	Kind.CROTCH_BELT:["小穴外、后庭", "同时占用两个部位。消耗体力会触发刺激，强度受敏感度和皮带紧度影响。", "双臂自由时可从任一部位徒手解开。有锁先开锁。手掌和手指都能活动时可挣扎。可切断，不能滑脱。"],
	Kind.ARMBINDER:["大臂中部至手指、双肩", "双臂完全受限。单手套里的拘束具仍然生效，遮住的部位无法使用道具或借力。", "先卸下肩带，再看单手套是否达到滑脱门槛。肩带或单手套即将失效时，可省去第一步。"],
	Kind.REINFORCED_ARMBINDER:["大臂中部至手指、双肩", "大臂和手腕各有一条加固带。这两处的挣扎伤害减半，单手套本身不受影响。", "对比两条加固带的挣扎耐久，先松开剩余比例更高的那条。这个比例决定了单手套的滑脱耐久下限。"],
	Kind.SHOULDER_STRAP:["左肩、右肩", "卸下一侧肩带，另一侧也会脱落。单手套仍需单独取下。", "肩带不能挣扎或徒手解开。切割或润滑后可尝试滑脱，也可以直接切断。"],
	Kind.REINFORCEMENT_BELT:["大臂中部、手腕", "滑脱加固带时，灵巧按 0 计算。加固带和它覆盖的部位受到的挣扎伤害减半。", "选带 ★ 的部位挣扎。挣扎或滑脱耐久降到一半时，就能尝试滑脱。"]
}

static func _bindings() -> Array:
	var result := []
	for kind in BINDINGS:
		var options := [Binding.new(kind)]
		if Binding.supports_advanced_belt(kind):
			var blue := Binding.new(kind)
			blue.navy = true
			options.append_array([Binding.new(kind, 0, true), blue])
		result.append(_binding_entry(options))
		if Binding.TYPES[kind].has("dildo_name"):
			var variant := Binding.new(kind)
			variant.dildo_gag = true
			result.append(_binding_entry([variant]))
	return result

static func _binding_entry(options: Array) -> Dictionary:
	var base: Binding = options[0]
	var data: Array = BINDINGS[base.kind]
	var note: String = data[2]
	if base.kind in [Kind.BALL_GAG,Kind.HARNESS_GAG]:
		note = "高潮声降为中声，摔倒声不变。起初无法用嘴施法。挣扎或滑脱达到「松脱」后，口部施法的基础成功率为 25%。" if base.dildo_gag else "口部施法的基础成功率为 50%。若也能用手施法，会自动选成功率更高的方式。"
	var names := PackedStringArray()
	for binding: Binding in options:
		names.append(binding.display_name)
	return {"title":base.display_name, "group":data[0], "variants":options, "keywords":" ".join(names) + (" 大臂 小臂 手肘 膝盖 乳头 腿根" if base.kind == Kind.BELT else ""),
		"facts":binding_facts(base), "sections":{"佩戴影响":data[1], "注意事项":note}}

static func binding_facts(binding: Binding) -> Dictionary:
	var methods := PackedStringArray()
	if binding.allows(Method.STRUGGLE): methods.append("挣扎")
	if binding.has_slip_track: methods.append("滑脱")
	if binding.has_hand_fastening: methods.append("解开")
	if binding.allows(Method.CUT): methods.append("切割")
	if binding.has_lock: methods.append("开锁")
	var facts := {"等级":"%d 级" % binding.level if binding.level else "无等级",
		"锁扣":"戴上即锁" if binding.has_lock else ("可上锁" if binding.lockable else "不可上锁")}
	if binding.family != Binding.Family.CUFF:
		facts["初始耐久"] = str(int(binding.initial_for(Method.STRUGGLE)))
	if binding.has_slip_track:
		facts["滑脱耐久"] = str(int(binding.initial_for(Method.SLIP)))
	facts["解除方式"] = "、".join(methods)
	return facts

static func _item(item: Loot.Item, group: String, facts: Dictionary, sections: Dictionary) -> Dictionary:
	return {"title":item.display_name, "group":group, "icon":item.icon, "item":item,
		"facts":facts, "sections":sections}

static func _items() -> Array:
	var result := []
	for spec in [
		[Loot.key_for("房门",&""),"房门","房间名对应门上的标记。不同房间的钥匙不能通用。","在其他房间的容器里找，也可能从拘束盒身上掉落。"],
		[Loot.key_for("保险柜",&""),"保险柜","钥匙名称和保险柜一一对应。","在保险柜所在房间以外的容器里找。"],
		[Loot.BindingKey,"普通拘束具锁","开锁后钥匙消耗。手铐和趾铐会直接脱落，其他拘束具仍需解除。","束具加工间、试制间、退件库。无人机和拘束盒停机时各掉落一把。"],
		[Loot.Card,"门禁","钥匙卡只对应卡面所写的门。离开基地需要找到东侧大门钥匙卡。","搜索其他房间的容器。拘束盒停机时还会掉落一把房门钥匙或一张门禁卡。"]
	]:
		var key: Loot.Item = spec[0]
		var entry := _item(key,"钥匙",{"对应目标":spec[1],"使用次数":"不限" if key.reusable else str(key.maximum_uses)},
			{"用途":spec[2],"查找范围":spec[3]})
		if key == Loot.Card: entry.title = "门禁钥匙卡"
		result.append(entry)
	for i in Loot.TOOLS.size():
		var item := Loot.tool(i)
		var role := "切割"
		var text := "降低可切割拘束具的耐久上限。上限降到 0 时，拘束具脱落。"
		if item.use_method == Method.OIL:
			role = "润滑"
			text = "降低滑脱耐久上限，接下来 3 次有效滑脱的伤害翻倍。没有滑脱条的拘束具无法润滑。"
		elif item.use_method == Method.PICK:
			role = "撬锁"
			text = "钥匙移到蓝条上时按一下，每段按一次。锁的等级越高，蓝条越多、越短。灵巧能加长蓝条，快感会让钥匙移动得更快。第 3 次失误时撬锁失败，有巧手时为第 4 次。成功或失败都消耗一次工具。"
		result.append(_item(item,"工具 · " + role,{"等级":"%d 级" % item.tier, "使用次数":"%d 次" % item.maximum_uses},
			{"用途":text,"常见位置":"、".join(Loot.TOOLS[i][5])}))
	for i in Loot.FILES.size():
		var file := Loot.document(i)
		result.append(_item(file,"文件",{"等级":"%d 级" % file.tier,"收纳":"可与其他资料叠放"},
			{"常见位置":"、".join(Loot.FILES[i][2]),"查看":"在发现列表里选中文件，打开详情查看图样。"}))
	return result

static func _spells(touch: bool) -> Array:
	var result := []
	var spells := [Actor.PERCEPTION,Actor.UNLOCK,Actor.BOLT] + Build.OPTIONS
	var hints := ["点场景中的标记，查看附近的物品和设施。" if touch else "列出周围发现的物品和设施。按 C 切换发现，打开详情查看。","对可施法的锁使用。高级开锁术可替换它。","按住蓄力，松开施放。"] + Build.HINTS
	for i in spells.size():
		var spell: Actor.Spell = spells[i]
		var entry := {"title":spell.resource_name, "group":"基础法术" if i < 3 else "选配法术",
			"icon":Face.spell_texture(spell),
			"facts":{"魔力消耗":"%d 点" % spell.mana_cost,"施法部位":spell.required_parts_text(),
			"占用法术位":"%d 格" % spell.slot_cost if spell.slot_cost else "不占用",
			"移动施法":"瞬发" if spell == Actor.MUSCLE else "移速 %d%%" % roundi(Actor.Spell.CHANT_MOVE_FACTOR * 100)},
			"sections":{"效果":hints[i], "习得":"开局自带。" if i < 3 else "在「天赋配置」中选配。每点法力提供 1 个法术位。"}}
		result.append(entry)
	result.append({"title":"魔力控物", "group":"基础能力", "icon":Face.symbol_texture(&"telekinesis"),
		"facts":{"施法部位":"眼部","魔力消耗":"随距离增加","占用法术位":"不占用"},
		"sections":{"效果":"开启「控物」后，可将物品拖到道具栏，或把工具直接拖到部位或装备上。将随身工具拖到空墙缝即可安装。","使用条件":"眼部必须自由。距离越远，消耗的魔力越多。随身工具每次消耗 1 点魔力，使用背包内的工具额外消耗 5 点。"}})
	return result

const Id := Status.Id
const EFFECTS := {
	Id.GAG:["口部","戴着口球","口部道具栏无法使用。","先用其他可用栏位收纳物品。"],
	Id.INTERFERENCE:["施法","戴着口球","口部施法的成功率降低。","手掌和手指都自由时，可改用支持手部施法的法术。"],
	Id.LEG_LOW:["腿部","大腿被绑住","移动变慢，失去平衡的风险增加。","查看大腿各处，解除对应的拘束具。"],
	Id.LEG_HIGH:["腿部","小腿被绑或戴着踝铐","移动受到更大限制。","检查小腿和脚踝。只松开大腿的皮带无法消除这个状态。"],
	Id.ANKLE:["足部","脚踝被并紧","站立行走受限，足部拘束生效。","检查脚踝。皮革踝铐只在耐久超过 100% 时并紧双脚。"],
	Id.SOLE:["足部","脚掌被绑住","足部活动受限，移动时更容易失去平衡。","解除脚掌上的拘束具。高跟鞋外也可能有脚掌带。"],
	Id.TOES:["足部","脚趾被绑住","足部活动受限，摔倒积蓄增加。","查看脚趾上的拘束具。趾铐可以开锁，细带可以挣扎。"],
	Id.LEGS_BOUND:["腿部","大腿、小腿和足部都受限","移动和起身更困难。","先解除其中一组的限制，再尝试换姿。"],
	Id.ARM_LOW:["手臂","大臂被绑住","手臂动作受限。","查看大臂上侧、中部和手肘上方。"],
	Id.ARM_HIGH:["手臂","小臂受限或戴着单手套","手臂活动范围进一步缩小。","检查小臂和单手套。手臂受限时，可以靠墙借力起身。"],
	Id.WRIST:["手部","手腕被固定","手腕活动受限。手掌和手指仍可分别活动，除非也被绑住。","检查手腕上的皮带或手铐。"],
	Id.PALM:["手部","手掌受限","不能用手施法，也不能用手辅助挣扎。","检查掌部和覆盖手掌的单手套。"],
	Id.FINGERS:["手部","手指受限","需要手指的动作和手部施法无法进行。","先恢复手指活动，再检查手掌是否也受限。"],
	Id.ARMS_BOUND:["手臂","前臂和手部同时受限","手臂和手部动作都受限。","戴着单手套时，选带 ★ 的部位挣扎。"],
	Id.BLINDFOLD:["眼部","戴着眼罩","视野受限，魔力控物不可用。","检查眼罩是否被马具口球固定。"],
	Id.EXHAUSTED:["体力","体力耗尽","进入恢复期，暂时无法继续消耗体力。","等体力恢复后再行动。"],
	Id.AROUSAL:["快感","快感超过 50%","有效属性和施法成功率下降。","暂停会增加快感的动作，或施放净心咒。"],
	Id.CLIMAX:["快感","快感达到上限","高潮时发出大声响，戴着假阳具口球时降为中声。暂时无法行动，快感清零，结束后才会重新累积。","留意赶来调查的敌人。"],
	Id.AFTERGLOW:["快感","高潮结束","体力上限、移速和体术伤害减半，攻击间隔延长。","余韵期间，坐着或躺着挪动同样的距离不会额外消耗体力。"],
	Id.CORNER:["环境","部位接触尖锐角落","接触部位挣扎时力量 +%d。" % Actor.CORNER_STRENGTH,"调整姿势和朝向，让要挣脱的部位碰到床角。"],
	Id.OIL:["道具","拘束具已润滑","接下来 3 次有效滑脱的伤害翻倍。","选中对应部位，查看图标上剩余的次数。"],
	Id.BRACED:["环境","身体靠墙","清空摔倒积蓄，可以借力起身。","靠近墙面，看到状态图标后再尝试起身。"],
	Id.SCREW:["环境","部位接触凸出的螺丝","接触部位挣扎时力量 +%d。" % Actor.SCREW_STRENGTH,"调整姿势，让目标部位接触低处的检修盖。"],
	Id.MARK:["陷阱","踩中淫纹陷阱","10 分钟内，最终获得的快感变为 1.5 倍。","再次踩中会重新计时，倍率不叠加。"],
	Id.THIN_HOOK:["环境","身体部位碰到高处的细挂钩","接触部位操作时，灵巧先结算加减，再翻倍。点挂钩图标可查看受益部位。","在清洁杂物间、包装杂物间或员工休息室的墙上寻找。"]
}
