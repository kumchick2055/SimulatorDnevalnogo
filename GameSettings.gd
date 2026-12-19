extends Node

signal changed
signal language_changed

const PATH = "user://settings.cfg"
const ENGLISH = preload("res://menu/English.gd")
const ACTIONS = [
	["move_forward", "Вперёд"], ["move_back", "Назад"],
	["move_left", "Влево"], ["move_right", "Вправо"],
	["sprint", "Бег"], ["jump", "Прыжок"], ["crouch", "Присесть"],
	["lean_left", "Наклон влево"], ["interact", "Взаимодействие / наклон вправо"],
	["flashlight", "Фонарик"], ["sleep", "Сон / пробуждение"],
	["energy_slot", "Энергетик"], ["use_item", "Использовать / бросить"],
	["laundry_remove", "Достать бельё / листать"], ["pause", "Пауза"]
]
const AUDIO_BUSES = {"master": "Master", "effects": "Effects", "ambience": "Ambience", "interface": "Interface", "dialogue": "Dialogue"}
const DEFAULTS = {
	"language": "ru", "sensitivity": 100, "invert_y": false,
	"quality": 1, "fullscreen": false, "resolution": 0, "vsync": true,
	"fov": 78, "motion_blur": true,
	"master": 100, "effects": 100, "ambience": 100, "interface": 100, "dialogue": 100
}
const RESOLUTIONS = [Vector2(1152,648), Vector2(1280,720), Vector2(1600,900), Vector2(1920,1080), Vector2(2560,1440)]
const SOUNDS = {
	"hover": preload("res://audio/source/ui/buttonrollover.wav"),
	"click": preload("res://audio/source/ui/buttonclick.wav"),
	"release": preload("res://audio/source/ui/buttonclickrelease.wav")
}
var values = DEFAULTS.duplicate(true)
var defaults = {}
var bindings = {}
var sounds = {}
var sound_ready = false
var last_hover_time = -1000


func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	for action in ACTIONS:
		var name = action[0]
		if not InputMap.has_action(name):
			InputMap.add_action(name)
		if name == "use_item" and InputMap.get_action_list(name).empty():
			var mouse = InputEventMouseButton.new()
			mouse.button_index = BUTTON_LEFT
			InputMap.action_add_event(name, mouse)
		elif name == "pause" and InputMap.get_action_list(name).empty():
			var key = InputEventKey.new()
			key.scancode = KEY_ESCAPE
			InputMap.action_add_event(name, key)
		if name == "energy_slot":
			var keypad = InputEventKey.new()
			keypad.scancode = KEY_KP_1
			InputMap.action_add_event(name, keypad)
		defaults[name] = InputMap.get_action_list(name).duplicate()
	_create_buses()
	_create_translations()
	_load()
	_apply_bindings()
	apply_global()
	for name in SOUNDS:
		var sound = AudioStreamPlayer.new()
		sound.stream = SOUNDS[name]
		sound.bus = "Interface"
		sound.volume_db = -3 if name != "click" else 0
		add_child(sound)
		sounds[name] = sound
	sound_ready = true


func _create_buses():
	for bus in AUDIO_BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var index = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, "Master")


func _create_translations():
	var translation = Translation.new()
	translation.locale = "en"
	var russian = Translation.new()
	russian.locale = "ru"
	for message in ENGLISH.MESSAGES:
		translation.add_message(message, ENGLISH.MESSAGES[message])
		russian.add_message(message, message)
	TranslationServer.add_translation(translation)
	TranslationServer.add_translation(russian)


func _load():
	var config = ConfigFile.new()
	config.load(PATH)
	values.sensitivity = clamp(int(round(float(config.get_value("mouse", "sensitivity", 1.0)) * 100)), 10, 300)
	values.master = clamp(int(config.get_value("audio", "volume", 100)), 0, 100)
	for key in DEFAULTS:
		values[key] = config.get_value("settings", key, values[key])
	values.language = "en" if values.language == "en" else "ru"
	values.quality = clamp(int(values.quality), 0, 2)
	values.resolution = clamp(int(values.resolution), 0, RESOLUTIONS.size()-1)
	values.sensitivity = clamp(int(values.sensitivity), 10, 300)
	values.fov = clamp(int(values.fov), 60, 100)
	for key in AUDIO_BUSES:
		values[key] = clamp(int(values[key]), 0, 100)
	for action in ACTIONS:
		var binding = config.get_value("bindings", action[0]) if config.has_section_key("bindings", action[0]) else null
		if binding is Dictionary and binding.has("type") and binding.has("code"):
			if binding.type in ["key", "mouse"] and int(binding.code) > 0:
				bindings[action[0]] = binding


func save():
	var config = ConfigFile.new()
	config.load(PATH)
	# Keep the format used by earlier builds readable.
	config.set_value("mouse", "sensitivity", values.sensitivity / 100.0)
	config.set_value("audio", "volume", values.master)
	for key in values:
		config.set_value("settings", key, values[key])
	if config.has_section("bindings"):
		config.erase_section("bindings")
	for name in bindings:
		config.set_value("bindings", name, bindings[name])
	return config.save(PATH)


func set_value(key, value):
	if not DEFAULTS.has(key):
		return
	var old_language = values.language
	values[key] = value
	if key == "language":
		TranslationServer.set_locale(values.language)
	elif AUDIO_BUSES.has(key):
		_apply_audio()
	elif key in ["fullscreen", "resolution", "vsync"]:
		_apply_display()
	elif key == "quality":
		_apply_graphics()
	apply_scene_settings(get_tree().current_scene)
	save()
	if old_language != values.language:
		emit_signal("language_changed")
	emit_signal("changed")


func apply_global():
	TranslationServer.set_locale(values.language)
	_apply_audio()
	_apply_display()
	_apply_graphics()


func _apply_audio():
	for key in AUDIO_BUSES:
		var index = AudioServer.get_bus_index(AUDIO_BUSES[key])
		var volume = int(values[key])
		AudioServer.set_bus_mute(index, volume == 0)
		AudioServer.set_bus_volume_db(index, linear2db(max(0.001, volume/100.0)))


func _apply_display():
	OS.vsync_enabled = values.vsync
	OS.window_fullscreen = values.fullscreen
	if not values.fullscreen:
		var size = RESOLUTIONS[values.resolution]
		if OS.window_size != size:
			OS.window_size = size
			OS.center_window()


func _apply_graphics():
	var viewport = get_tree().get_root()
	viewport.msaa = [Viewport.MSAA_DISABLED, Viewport.MSAA_4X, Viewport.MSAA_8X][values.quality]


func apply_scene(scene):
	if not is_instance_valid(scene):
		return
	_assign_audio(scene)
	apply_scene_settings(scene)


func apply_scene_settings(scene):
	if not is_instance_valid(scene):
		return
	var world = scene.get_node_or_null("WorldEnvironment")
	if world and world.environment:
		world.environment.ssao_enabled = values.quality != 0
	var player = scene.get_node_or_null("Player")
	if player:
		player.sensitivity = values.sensitivity / 100.0
		player.invert_y = values.invert_y
		player.motion_blur_enabled = values.motion_blur
		player.camera.fov = values.fov


func _assign_audio(node):
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
		if node.name in ["Draft", "SourceWind", "Snoring"]:
			node.bus = "Ambience"
		elif node.name == "Line" and node.get_parent().has_method("hang_up"):
			node.bus = "Dialogue"
		elif node.name in ["Rollover", "Release", "Key"] or node.get_parent().name == "MainMenu":
			node.bus = "Interface"
		else:
			node.bus = "Effects"
	for child in node.get_children():
		_assign_audio(child)


func _event_for(binding):
	if binding.type == "mouse":
		var event = InputEventMouseButton.new()
		event.button_index = int(binding.code)
		return event
	var event = InputEventKey.new()
	if binding.get("physical", true):
		event.physical_scancode = int(binding.code)
	else:
		event.scancode = int(binding.code)
	return event


func _binding_for(event):
	if event is InputEventKey:
		var physical = event.physical_scancode != 0
		return {"type": "key", "code": event.physical_scancode if physical else event.scancode, "physical": physical}
	if event is InputEventMouseButton:
		return {"type": "mouse", "code": event.button_index}
	return {}


func primary_binding(name):
	if bindings.has(name):
		return bindings[name].duplicate()
	if defaults.has(name) and not defaults[name].empty():
		return _binding_for(defaults[name][0])
	return {}


func _apply_bindings():
	for action in ACTIONS:
		var name = action[0]
		InputMap.action_erase_events(name)
		if bindings.has(name):
			InputMap.action_add_event(name, _event_for(bindings[name]))
		else:
			for event in defaults[name]:
				var original = _binding_for(event)
				var used = false
				for other in bindings:
					var bound = bindings[other]
					if bound.type == original.type and bound.code == original.code:
						used = true
						break
				if not used:
					InputMap.action_add_event(name, event)


func rebind(name, event):
	var binding = _binding_for(event)
	if binding.empty() or binding.code == 0:
		return false
	var previous = primary_binding(name)
	# Swap conflicting keys, keeping both actions available.
	for action in ACTIONS:
		var other = action[0]
		if other == name:
			continue
		var candidate = primary_binding(other)
		if not candidate.empty() and candidate.type == binding.type and candidate.code == binding.code:
			bindings[other] = previous
	bindings[name] = binding
	_apply_bindings()
	save()
	emit_signal("changed")
	return true


func reset_bindings():
	bindings.clear()
	_apply_bindings()
	save()
	emit_signal("changed")


func key_label(name):
	var binding = primary_binding(name)
	if binding.empty():
		return "—"
	if binding.type == "mouse":
		var labels = {BUTTON_LEFT: "ЛКМ", BUTTON_RIGHT: "ПКМ", BUTTON_MIDDLE: "СКМ", BUTTON_WHEEL_UP: "Колесо ↑", BUTTON_WHEEL_DOWN: "Колесо ↓"}
		return tr(labels.get(int(binding.code), "Мышь %d" % int(binding.code)))
	return OS.get_scancode_string(int(binding.code))


func prompt(name, message):
	return "%s   %s" % [key_label(name), tr(message)]


func play_ui(name):
	if sound_ready and sounds.has(name):
		sounds[name].play()


func wire_controls(node):
	if node is BaseButton or node is HSlider:
		if not node.is_connected("mouse_entered", self, "_hover_sound"):
			node.connect("mouse_entered", self, "_hover_sound")
			node.connect("focus_entered", self, "_hover_sound")
		if node is BaseButton and not node.is_connected("pressed", self, "_click_sound"):
			node.connect("pressed", self, "_click_sound")
	for child in node.get_children():
		wire_controls(child)


func _hover_sound():
	var now = OS.get_ticks_msec()
	if now - last_hover_time > 50:
		last_hover_time = now
		play_ui("hover")


func _click_sound():
	play_ui("click")
