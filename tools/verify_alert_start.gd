extends "res://tools/verify_skills.gd"

const AlertRules := preload("res://factory/alert_rules.gd")

func talents() -> Menu:
	for node in current_scene.get_children():
		if node is Menu: return node
	return null

func stock() -> Array:
	var result := []
	for box in current_scene.containers:
		result.append(box.loot.map(func(item): return [item.display_name,item.rarity]))
	return result

func run() -> void:
	var prefix := "user://alert_start_%d_" % OS.get_process_id()
	Progress.storage_path = prefix+"progress.cfg"
	Build.storage_path = prefix+"talents.cfg"
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await create_timer(0.5).timeout
	var title = current_scene
	var slider: HSlider = title.find_children("*","HSlider",true,false)[0]
	slider.value = 75
	var hint: Label = title.get_node("Menu/MediaBonus")
	check(hint.text.contains("+3.0%") and hint.text.contains("+1.5%"),"title bonus")
	click(title.start_button)
	await process_frame
	var page := talents()
	check(page != null and page.launch_after_save and not page.save_button.disabled,"valid build opens before starting")
	if not page:
		quit(1)
		return
	menu_key(KEY_ESCAPE)
	await process_frame
	check(talents()==null and title.start_button.has_focus() and slider.value==75,"cancel restores start")
	click(title.abilities)
	await process_frame
	page = talents()
	check(page != null and not page.launch_after_save,"standalone talents")
	click(page.allocation_button)
	click(page.save_button)
	await process_frame
	check(current_scene==title and title.abilities.has_focus(),"save without launch")
	click(title.start_button)
	await process_frame
	page = talents()
	click(page.skill_panel.next_button)
	click(page.save_button)
	await scene_changed
	await physics_frame
	var patrol = current_scene.get_node("PatrolEncounter")
	check(current_scene.initial_alert==75 and patrol.alert.value==75,"initial alert snapshot")
	var before := stock()
	patrol.alert.change(10)
	AlertRules.initial = 0
	var data := State.capture(current_scene)
	check(data.initial_alert==75 and Slots._can_restore(data),"save original alert")
	for invalid in [-1,101,"50"]:
		data.initial_alert = invalid
		check(not Slots._can_restore(data),"invalid initial alert")
	data.initial_alert = 75
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))),"load start snapshot")
	await scene_changed
	await physics_frame
	check(not has_meta(&"load_error") and current_scene.initial_alert==75 and current_scene.get_node("PatrolEncounter").alert.value==85,"independent live alert")
	check(before==stock(),"same box contents on load")
	await test_abandon_and_hardcore()
	unload_current_scene()
	await create_timer(0.5).timeout
	for path in [Build.storage_path,Progress.storage_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("ALERT START ",checks," checks ",errors," errors")
	quit(int(errors>0))

func test_abandon_and_hardcore() -> void:
	var menu = current_scene.get_node("Overlay/Location/PauseMenu")
	check(menu.open_menu() and not menu.save_button.disabled, "normal run can save")
	await process_frame
	click(menu.abandon)
	await process_frame
	check(menu.confirmation.visible and menu.cancel_abandon.has_focus(), "abandon defaults to cancel")
	menu_key(KEY_ESCAPE)
	await process_frame
	check(menu.home.visible and menu.abandon.has_focus() and paused, "back cancels abandonment")
	click(menu.abandon)
	await process_frame
	click(menu.confirm_abandon)
	await scene_changed
	await create_timer(0.5).timeout
	check(not paused and not FileAccess.file_exists(Progress.storage_path), "return without settlement")
	var title = current_scene
	var slider: HSlider = title.find_children("*","HSlider",true,false)[0]
	var toggle: CheckButton = title.hardcore
	check(toggle.disabled and not toggle.button_pressed, "hardcore off at start")
	slider.value = 40
	click(toggle)
	check(toggle.button_pressed, "hardcore at medium threshold")
	slider.value = 39
	check(toggle.disabled and not toggle.button_pressed, "lowering alert clears mode")
	slider.value = 70
	check(not toggle.disabled and not toggle.button_pressed, "high alert still opt-in")
	click(toggle)
	slider.value = 40
	check(toggle.button_pressed, "keep selection at medium")
	check(toggle.get_global_rect().end.y <= title.start_button.get_global_rect().position.y, "toggle clears actions")
	click(title.start_button)
	await process_frame
	var page := talents()
	click(page.skill_panel.next_button)
	click(page.save_button)
	await scene_changed
	await physics_frame
	check(current_scene.hardcore and current_scene.initial_alert == 40, "hardcore launched from talents")
	current_scene.get_node("PatrolEncounter").change_alert(-5)
	check(not State.blocked(current_scene).is_empty() and State.capture(current_scene).is_empty(), "no snapshot after alert falls")
	menu = current_scene.get_node("Overlay/Location/PauseMenu")
	check(menu.open_menu() and menu.save_button.disabled and not menu.load_button.disabled, "hardcore disables save only")
	menu._open_saves(true)
	check(menu.panel.visible, "direct save menu blocked")
	await process_frame
	click(menu.abandon)
	await process_frame
	click(menu.cancel_abandon)
	await process_frame
	check(menu.home.visible and menu.save_button.disabled, "cancel keeps hardcore")
	click(menu.abandon)
	await process_frame
	click(menu.confirm_abandon)
	await scene_changed
	check(not paused and not AlertRules.hardcore_requested and not FileAccess.file_exists(Progress.storage_path), "abandon clears mode without settlement")
