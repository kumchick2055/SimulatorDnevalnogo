extends CanvasLayer

const SETTINGS_PATH = "user://settings.cfg"

onready var player = $"../Player"
onready var menu = $Overlay/Panel/Menu
onready var settings = $Overlay/Panel/Settings
onready var slider = $Overlay/Panel/Settings/Slider
onready var volume = $Overlay/Panel/Settings/Volume


func _ready():
	var config = ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		slider.value = float(config.get_value("mouse", "sensitivity", 1.0))
		volume.value = float(config.get_value("audio", "volume", 100.0))
	_change_sensitivity(slider.value)
	_change_volume(volume.value)
	volume.connect("value_changed", self, "_change_volume")
	slider.connect("value_changed", self, "_change_sensitivity")
	menu.get_node("Resume").connect("pressed", self, "_resume")
	menu.get_node("Options").connect("pressed", self, "_show_settings")
	settings.get_node("Back").connect("pressed", self, "_resume")
	_resume()


func _process(_delta):
	$HUD.visible = not get_tree().paused and not player.peephole.active and not (player.phone and player.phone.focused())


func _input(event):
	if event.is_action_pressed("ui_cancel"):
		get_tree().set_input_as_handled()
		if get_tree().paused:
			_resume()
		else:
			_pause()


func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT and is_inside_tree() and not get_tree().paused:
		_pause()


func _pause():
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	$HUD.hide()
	$Overlay.show()
	settings.hide()
	menu.show()
	menu.get_node("Resume").grab_focus()


func _show_settings():
	menu.hide()
	settings.show()
	slider.grab_focus()


func _change_sensitivity(value):
	player.sensitivity = value
	settings.get_node("Value").text = "Чувствительность мыши   %d %%" % round(value * 100)


func _change_volume(value):
	AudioServer.set_bus_mute(0, value == 0)
	if value > 0:
		AudioServer.set_bus_volume_db(0, linear2db(value / 100.0))
	settings.get_node("VolumeValue").text = "Общая громкость   %d %%" % value


func _resume():
	if settings.visible:
		var config = ConfigFile.new()
		config.set_value("mouse", "sensitivity", slider.value)
		config.set_value("audio", "volume", volume.value)
		if config.save(SETTINGS_PATH) != OK:
			push_warning("Не удалось сохранить настройки")
		settings.hide()
	$Overlay.hide()
	$HUD.show()
	var dialing = player.phone and player.phone.dialing()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if dialing else Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false
