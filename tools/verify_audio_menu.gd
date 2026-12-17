extends "res://tools/verify_touch.gd"

const Mix := preload("res://factory/audio_mix.gd")
const Options := Mix.Options
const Device := preload("res://factory/input_device.gd")

func run() -> void:
	var file := "user://test_volume_%d.cfg" % OS.get_process_id()
	Options.settings_path = file
	check(Options.store_option("map","pixel_actor",false), "seed unrelated setting")
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await process_frame
	var title := current_scene
	var entry := title.get_node("Menu/Audio") as Button
	check(not entry.get_global_rect().intersects(title.get_node("Menu/Catalog").get_global_rect()), "audio entry clear of catalog")
	tap(entry)
	await process_frame
	var menu = title.get_node("AudioMenu")
	var count := AudioServer.bus_count
	for key in Mix.CHANNELS:
		var index := AudioServer.get_bus_index(key)
		check(index >= 0 and not AudioServer.is_bus_mute(index), "default unmuted "+key)
		check(is_zero_approx(AudioServer.get_bus_volume_db(index)), "default gain "+key)
		if index > 0: check(AudioServer.get_bus_send(index)==&"Master","send "+key)
	var motor := AudioServer.get_bus_index(&"Motor")
	var voice := AudioServer.get_bus_index(&"Voice")
	var track: HSlider = menu.sliders[&"Motor"]
	tap(track)
	check(absf(track.value - 50) <= 1, "adjust from touch")
	track.value = 31
	tap(menu.mutes[&"Motor"])
	check(AudioServer.is_bus_mute(motor) and not AudioServer.is_bus_mute(voice), "mute only motor")
	menu.sliders[&"Voice"].value = 67
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(voice)),0.67), "live level")
	Device.navigate_back(root)
	await process_frame
	await process_frame
	check(title.get_node("Menu").visible and not title.has_node("AudioMenu"),"title back")
	var cfg := ConfigFile.new()
	check(cfg.load(file)==OK and not cfg.get_value("map","pixel_actor",true), "preserve map setting")
	check(cfg.get_value("audio","levels",{}).get("Motor")==[31,true], "flush on close")
	Options.settings_path = file+".other"
	Mix.route(&"Master")
	check(not AudioServer.is_bus_mute(motor),"independent defaults")
	Options.settings_path = file
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	for channel in current_scene.player.motor_channels.values():
		check(channel.bus == &"Motor","motor routing")
	check(hud.hero_voice.bus == &"Voice" and hud.ui_sounds.bus == &"Interface","voice and UI routing")
	for player in current_scene.find_children("*","AudioStreamPlayer",true,false):
		check(player.bus != &"Master","unrouted "+str(player.get_path()))
	check(AudioServer.bus_count==count and AudioServer.is_bus_mute(motor), "reload mute, reuse buses")
	var pause = hud.get_node("PauseMenu")
	check(pause.open_menu(),"pause")
	await process_frame
	await process_frame
	tap(pause.home.get_node("Audio"))
	await process_frame
	menu = pause.get_node("AudioMenu")
	tap(menu.mutes[&"Motor"])
	check(not AudioServer.is_bus_mute(motor) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(motor)),0.31),"restore motor volume")
	for key in menu.tests:
		tap(menu.tests[key])
		check(menu.preview.playing and menu.preview.bus == key and not menu.preview.stream_paused, "preview in pause "+key)
	menu.sliders[&"Master"].value = 0
	check(AudioServer.is_bus_mute(0) and menu.tests[&"Voice"].disabled,"global mute at zero")
	var patrol = current_scene.get_node("PatrolEncounter")
	var before: float = patrol._inspection_left
	var actor = current_scene.player
	actor.noise_made.emit(actor.NoiseCue.FALL,actor.global_position)
	var wave = patrol.get_child(-1)
	check(wave.get_child(0).bus == &"Effects","dynamic sound routing")
	check(is_equal_approx(before - patrol._inspection_left,20.0),"muted noise advances inspection")
	menu._reset()
	for key in Mix.CHANNELS:
		check(Mix.levels[key]==[100,false], "restore defaults "+key)
	Device.navigate_back(root)
	await process_frame
	await process_frame
	check(paused and pause.panel.visible and not pause.has_node("AudioMenu"),"back stays paused")
	pause._resume()
	unload_current_scene()
	await create_timer(0.6).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("AUDIO ",checks," checks ",errors," errors")
	quit(int(errors>0))
