extends Spatial

const SETTINGS = preload("res://GameSettings.gd")
const GAME_SCENE = "res://Main.tscn"
const SHOT_DURATION = 10.0
const CUT_FADE = 0.75

var shot = 0
var shot_time = 0.0
var values = [100, 100]
var page = "Home"
var home_focus = 0
var changing = false
var quitting = false
var transition_time = 0.0
var ui_ready = false

onready var shots = $Shots.get_children()
onready var camera = $Camera
onready var film = $Screen/Film.material
onready var ui = $Screen/Interface
onready var home = $Screen/Interface/Home
onready var options = $Screen/Interface/Options
onready var controls = $Screen/Interface/Controls
onready var confirm = $Screen/Interface/Confirm


func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	values = SETTINGS.read()
	SETTINGS.apply_volume(values[1])
	options.get_node("Sensitivity/Slider").value = values[0]
	options.get_node("Volume/Slider").value = values[1]
	_refresh_values()
	options.get_node("Sensitivity/Slider").connect("value_changed", self, "_setting_changed", [0])
	options.get_node("Volume/Slider").connect("value_changed", self, "_setting_changed", [1])
	for panel in [home, options, controls, confirm]:
		for node in panel.get_children():
			if node is Button:
				_bind_button(node)
			elif node is VBoxContainer:
				for child in node.get_children():
					if child is HSlider:
						_bind_focus(child)
						child.connect("drag_ended", self, "_slider_released")
	home.get_node("Start").connect("pressed", self, "_start")
	home.get_node("Settings").connect("pressed", self, "_show_page", ["Options"])
	home.get_node("Controls").connect("pressed", self, "_show_page", ["Controls"])
	home.get_node("Quit").connect("pressed", self, "_show_page", ["Confirm"])
	options.get_node("Back").connect("pressed", self, "_back")
	controls.get_node("Back").connect("pressed", self, "_back")
	confirm.get_node("Cancel").connect("pressed", self, "_back")
	confirm.get_node("Quit").connect("pressed", self, "_quit")
	# Keep the barracks at the opening time throughout the title sequence.
	$Barracks/HallClocks.set_physics_process(false)
	get_viewport().connect("size_changed", self, "_layout")
	_layout()
	home.get_node("Start").grab_focus()
	_update_shot()
	ui_ready = true


func _layout():
	var size = get_viewport().get_visible_rect().size
	var scale = min(size.x / 1152.0, size.y / 648.0)
	ui.rect_scale = Vector2.ONE * scale
	ui.rect_position = Vector2(0, (size.y - 648.0 * scale) * 0.5)


func _bind_focus(node):
	node.connect("mouse_entered", self, "_hover", [node])
	node.connect("focus_entered", self, "_focus_sound")


func _bind_button(button):
	_bind_focus(button)
	button.connect("button_down", self, "_press_sound")
	button.connect("button_up", self, "_release_sound")


func _hover(node):
	if not changing and not node.has_focus():
		node.grab_focus()


func _focus_sound():
	if ui_ready and not changing:
		$Rollover.play()


func _press_sound():
	$Click.play()


func _release_sound():
	$Release.play()


func _slider_released(changed):
	if changed:
		_release_sound()
		_save()


func _setting_changed(value, index):
	values[index] = int(value)
	SETTINGS.apply_volume(values[1])
	_refresh_values()
	_save()


func _refresh_values():
	options.get_node("Sensitivity/Caption").text = "Чувствительность мыши   %d%%" % values[0]
	options.get_node("Volume/Caption").text = "Громкость звука   %d%%" % values[1]


func _save():
	if SETTINGS.save(values) != OK:
		push_warning("Не удалось сохранить настройки")


func _show_page(name):
	if changing:
		return
	if page == "Home":
		var focused = ui.get_focus_owner()
		if focused:
			home_focus = ["Start", "Settings", "Controls", "Quit"].find(str(focused.name))
	page = name
	for panel in [home, options, controls, confirm]:
		panel.visible = panel.name == page
	ui_ready = false
	match page:
		"Home": home.get_child(max(0, home_focus)).grab_focus()
		"Options": options.get_node("Sensitivity/Slider").grab_focus()
		"Controls": controls.get_node("Back").grab_focus()
		"Confirm": confirm.get_node("Cancel").grab_focus()
	ui_ready = true


func _back():
	if page == "Options":
		_save()
	_show_page("Home")


func _unhandled_input(event):
	if changing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_tree().set_input_as_handled()
		_release_sound()
		if page == "Home":
			_show_page("Confirm")
		else:
			_back()


func _update_shot():
	var t = smoothstep(0.0, SHOT_DURATION, shot_time)
	var take = shots[shot]
	camera.global_transform = take.get_node("From").global_transform.interpolate_with(
		take.get_node("To").global_transform, t)
	var cut = max(1.0 - smoothstep(0.0, CUT_FADE, shot_time),
		smoothstep(SHOT_DURATION - CUT_FADE, SHOT_DURATION, shot_time))
	film.set_shader_param("fade", cut)


func _process(delta):
	if changing:
		transition_time += delta
		var t = smoothstep(0.0, 0.55, transition_time)
		ui.modulate.a = 1.0 - t
		$Screen/Black.color.a = t
		if transition_time >= 0.55:
			set_process(false)
			if quitting:
				get_tree().quit()
				return
			var error = get_tree().change_scene(GAME_SCENE)
			if error != OK:
				changing = false
				ui.modulate.a = 1.0
				$Screen/Black.color.a = 0.0
				for button in home.get_children():
					button.disabled = false
				set_process(true)
				push_error("Не удалось загрузить игру: %s" % error)
		return
	shot_time += delta
	if shot_time >= SHOT_DURATION:
		shot_time = fmod(shot_time, SHOT_DURATION)
		shot = (shot + 1) % shots.size()
	_update_shot()


func _start():
	_begin_transition(false)


func _quit():
	_begin_transition(true)


func _begin_transition(quit_game):
	if changing:
		return
	_save()
	changing = true
	quitting = quit_game
	transition_time = 0.0
	for panel in [home, confirm]:
		for node in panel.get_children():
			if node is Button:
				node.disabled = true
	$Draft.stop()
	$SourceWind.stop()
