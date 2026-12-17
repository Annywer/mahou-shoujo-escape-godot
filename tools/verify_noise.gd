extends "res://tools/verify_touch.gd"

const Actor = preload("res://player/player.gd")
const Kind = State.Binding.Kind
var cues := []

func check_noise(fall: bool, loud: bool, label: String, simultaneous := false) -> void:
	var p: Actor = current_scene.player
	var encounter = current_scene.get_node("PatrolEncounter")
	var before: float = encounter._inspection_left
	var children: int = encounter.get_child_count()
	cues.clear()
	p.pleasure.lock_left = 0.0
	p.pleasure.value = p.pleasure.MAXIMUM - 0.01 if simultaneous else 0.0
	if fall:
		p._lose_balance()
	else:
		p.pleasure.gain(p.pleasure.MAXIMUM)
	check((p.pleasure.lock_left > 0.0) == (not fall or simultaneous), label + " climax")
	check(cues == [Actor.NoiseCue.FALL if fall else Actor.NoiseCue.CLIMAX], label + " single cue")
	check(encounter.get_child_count() == children + 1, label + " wave count")
	var wave = encounter.get_child(-1)
	check(wave.material.get_shader_parameter("loud") == loud, label + " ring")
	check(is_equal_approx(before - encounter._inspection_left, 20.0 if loud else 0.0), label + " patrol")

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await process_frame
	tap(current_scene.get_node("Menu/Actions/Start"))
	await process_frame
	var talents = current_scene.get_child(-1)
	tap(talents.skill_panel.next_button)
	await process_frame
	tap(talents.save_button)
	await scene_changed
	await process_frame
	var p: Actor = current_scene.player
	# The starting loadout can have no impact-triggered gear.
	p.body.primary_family = State.Binding.Family.LEATHER
	p.body.equip_binding(&"vagina_outer")
	check(p.body.fall_stimulus() > 0.01, "impact can cross the threshold")
	p.noise_made.connect(func(cue, _origin): cues.append(cue))
	for kind in [Kind.BALL_GAG, Kind.HARNESS_GAG]:
		for variant in [false, true]:
			p.body.equip_binding(&"mouth", kind, variant)
			var gag := p.body.binding_at(&"mouth")
			var label := str(kind, "/", variant)
			check(gag.kind == kind and gag.dildo_gag == variant, label + " equipped")
			check_noise(false, not variant, label)
			check_noise(true, true, label + " fall")
			if variant:
				check_noise(true, true, label + " fall at threshold", true)
	check(p.body.take_off(&"mouth"), "remove gag")
	check_noise(false, true, "no gag")
	current_scene.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("NOISE ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
