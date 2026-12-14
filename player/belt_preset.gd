extends RefCounted

# Keep the saved console selection from the original colour switch.
const SettingsPath := "user://portrait_palette.cfg"
var black := true
var navy := false

func _init() -> void:
	var config := ConfigFile.new()
	if config.load(SettingsPath) == OK:
		black = config.get_value("portrait", "black_belts", true) == true
		navy = config.get_value("portrait", "navy_belts", false) == true

func set_black(value: bool) -> void:
	if black == value:
		return
	black = value
	_save()

func set_navy(value: bool) -> void:
	if navy == value:
		return
	navy = value
	_save()

func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("portrait", "black_belts", black)
	config.set_value("portrait", "navy_belts", navy)
	if config.save(SettingsPath) != OK:
		push_warning("Could not save the portrait belt colour.")

