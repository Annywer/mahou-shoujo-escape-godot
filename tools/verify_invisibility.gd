extends SceneTree

const Slots := preload("res://factory/save_slots.gd")
const Spell := preload("res://player/spell.gd")
const Cloak := preload("res://player/invisible_spell.tres")

var checks := 0
var errors := 0
var p
var hud

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error("Invisibility: " + reason)
		errors += 1

func bind_stage() -> void:
	p = current_scene.player
	p.set_physics_process(false)
	hud = current_scene.perception.magic_hud
	for unit in current_scene.get_node("PatrolEncounter").units:
		unit.set_physics_process(false)

func reload_run(snapshot: Dictionary) -> void:
	check(Slots.load_run(self, bytes_to_var(var_to_bytes(snapshot))), "restore snapshot")
	await scene_changed
	bind_stage()

func blocked(phase: String) -> void:
	hud._process(0)
	check(hud.buttons[Cloak].disabled, phase + " slot disabled")
	var mana: float = p.mana
	check(p.cast_spell(Cloak) == Spell.Result.INTERRUPTED and not p.casting and p.mana == mana, phase + " prevents payment")

func run() -> void:
	var stage = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	p = stage.get_node("Player")
	p.build.points = Vector3i(4, 4, 4)
	p.build.sensitivity.clear()
	p.build.sensitivity[&"sole"] = 6
	p.build.loadout.clear()
	p.build.equip(Cloak, true)
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	bind_stage()
	for slot in p.body._worn.keys():
		p.body._remove_binding(slot)
	p.pleasure.value = 0
	p.mana = 100
	check(Cloak.best_method(p.body) == Spell.Method.BOTH, "both parts required")
	check(p.cast_spell(Cloak) == Spell.Result.STARTED, "begin chant")
	p.body.equip_binding(&"palm")
	p._advance_cast(0.1)
	check(not p.casting and p.invisible_left == 0 and p.invisible_cooldown == 0, "losing hand cancels with no cooldown")
	check(Cloak.best_method(p.body) == Spell.Method.NONE and p.PERCEPTION.best_method(p.body) == Spell.Method.MOUTH, "mouth alone only works for flexible spells")
	p.body.take_off(&"palm")
	p.body.equip_binding(&"mouth", p.body.Binding.Kind.BALL_GAG, true)
	check(p.cast_spell(Cloak) == Spell.Result.NO_METHOD and p.mana == 80, "hands alone insufficient")
	check(hud.spell_readout(Cloak).mouth.blocked and not hud.spell_readout(Cloak).hands.blocked, "only mouth unavailable")
	p.body.take_off(&"mouth")
	check(p.cast_spell(Cloak) == Spell.Result.STARTED, "retry interrupted cast")
	p._advance_cast(10)
	check(p.invisible_left == 15 and p.invisible_cooldown == 0 and p.modulate.a < 1, "15s active before cooldown")
	p.advance_condition(14.75)
	blocked("active")
	check(p.invisible_left == 0.25 and p.invisible_cooldown == 0, "cooldown not ticking during effect")
	var active = current_scene.RunState.capture(current_scene)
	await reload_run(active)
	check(p.invisible_left == 0.25 and p.invisible_cooldown == 0, "active save")
	var fx = current_scene.spell_fx
	check(fx.is_processing() and fx.flashes.is_empty(), "restored cloak resumes warning without replaying cast")
	p.advance_condition(0.25)
	check(fx.flashes.size() == 1 and fx.flashes[0].effect == fx.Cue.REVEALED, "visible transition plays once")
	fx._process(0.5)
	check(not fx.is_processing() and fx.flashes.is_empty(), "cooldown has no active effect")
	blocked("cooldown")
	check(p.invisible_left == 0 and p.invisible_cooldown == 30 and p.modulate.a == 1, "cooldown starts upon becoming visible")
	check(hud.spell_readout(Cloak).clock.text == "冷却 30s", "cooldown shown")
	p.advance_condition(11)
	var cooldown = current_scene.RunState.capture(current_scene)
	await reload_run(cooldown)
	check(p.invisible_cooldown == 19 and p.invisible_left == 0, "cooldown save")
	paused = true
	p.set_physics_process(true)
	await physics_frame
	await physics_frame
	p.set_physics_process(false)
	check(p.invisible_cooldown == 19, "paused clock")
	paused = false
	p.advance_condition(18.99)
	blocked("last tick")
	p.advance_condition(0.01)
	hud._process(0)
	check(not hud.buttons[Cloak].disabled and p.cast_spell(Cloak) == Spell.Result.STARTED, "ready after full cooldown")
	p._advance_cast(10)
	p.advance_condition(15.25)
	check(p.invisible_cooldown == 29.75, "split a tick across expiration")
	active.actor.values.erase("invisible_cooldown")
	active.actor.values.invisible_left = 39.0
	await reload_run(active)
	check(p.invisible_left == 15 and p.invisible_cooldown == 0, "old effect capped")
	for frame in 900:
		p.advance_condition(1.0 / 60)
	check(p.invisible_left == 0 and is_equal_approx(p.invisible_cooldown, 30), "60 Hz expiration")
	for frame in 1800:
		p.advance_condition(1.0 / 60)
	check(p.invisible_cooldown == 0, "60 Hz ready")
	unload_current_scene()
	await create_timer(0.4).timeout
	print("INVISIBILITY ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
