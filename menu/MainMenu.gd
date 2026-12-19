extends Spatial

const GAME_SCENE = "res://Main.tscn"
const SHOT_DURATION = 10.0
const CUT_FADE = 0.75
var shot = 0
var shot_time = 0.0
var page = "Home"
var changing = false
var quitting = false
var transition_time = 0.0

onready var shots = $Shots.get_children()
onready var camera = $Camera
onready var film = $Screen/Film.material
onready var ui = $Screen/Interface
onready var home = $Screen/Interface/Home
onready var options = $Screen/Interface/Options
onready var slots = $Screen/Interface/Slots
onready var confirm = $Screen/Interface/Confirm


func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Settings.apply_scene(self)
	home.get_node("Start").connect("pressed", self, "_show_page", ["Slots"])
	home.get_node("Settings").connect("pressed", self, "_show_page", ["Options"])
	home.get_node("Quit").connect("pressed", self, "_show_page", ["Confirm"])
	options.connect("back", self, "_back")
	slots.connect("back", self, "_back")
	slots.connect("slot_selected", self, "_slot_selected")
	confirm.get_node("Cancel").connect("pressed", self, "_back")
	confirm.get_node("Quit").connect("pressed", self, "_quit")
	Settings.wire_controls(home)
	Settings.wire_controls(confirm)
	$Barracks/HallClocks.set_physics_process(false)
	get_viewport().connect("size_changed", self, "_layout")
	_layout()
	home.get_node("Start").grab_focus()
	_update_shot()


func _layout():
	var size = get_viewport().get_visible_rect().size
	var scale = min(size.x/1152.0,size.y/648.0)
	ui.rect_scale = Vector2.ONE * scale
	ui.rect_position = (size - Vector2(1152,648)*scale)*0.5


func _show_page(name):
	if changing:
		return
	page = name
	for panel in [home,options,slots,confirm]:
		panel.visible = panel.name == page
	for node in [$Screen/Interface/Title, $Screen/Interface/TitleSmall, $Screen/Interface/Rule]:
		node.visible = page in ["Home", "Confirm"]
	match page:
		"Home": home.get_node("Start").grab_focus()
		"Options": options.open()
		"Slots": slots.open("start")
		"Confirm": confirm.get_node("Cancel").grab_focus()


func _back():
	_show_page("Home")


func _input(event):
	if not changing and page == "Options" and options.capture_binding(event):
		get_tree().set_input_as_handled()


func _unhandled_input(event):
	if changing:
		return
	if event.is_action_pressed("ui_cancel"):
		get_tree().set_input_as_handled()
		if page == "Slots" and slots.cancel_confirmation():
			return
		Settings.play_ui("release")
		if page == "Home":
			_show_page("Confirm")
		else:
			_back()


func _slot_selected(slot, operation):
	var ok = Saves.prepare_new(slot) if operation == "new" else Saves.prepare_load(slot)
	if ok:
		_begin_transition(false)
	else:
		slots.status.text = tr("Не удалось загрузить игру")


func _update_shot():
	var t = smoothstep(0.0, SHOT_DURATION, shot_time)
	var take = shots[shot]
	camera.global_transform = take.get_node("From").global_transform.interpolate_with(take.get_node("To").global_transform, t)
	var cut = max(1.0-smoothstep(0.0,CUT_FADE,shot_time),smoothstep(SHOT_DURATION-CUT_FADE,SHOT_DURATION,shot_time))
	film.set_shader_param("fade",cut)


func _process(delta):
	if changing:
		transition_time += delta
		var t = smoothstep(0.0,0.55,transition_time)
		ui.modulate.a = 1.0 - t
		$Screen/Black.color.a = t
		if transition_time >= 0.55:
			set_process(false)
			if quitting:
				Saves.request_quit()
				return
			var error = get_tree().change_scene(GAME_SCENE)
			if error != OK:
				Saves.cancel_pending()
				changing = false
				ui.modulate.a = 1.0
				$Screen/Black.color.a = 0.0
				ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
				$Screen/Black.mouse_filter = Control.MOUSE_FILTER_IGNORE
				set_process(true)
				slots.status.text = tr("Не удалось загрузить игру")
		return
	shot_time += delta
	if shot_time >= SHOT_DURATION:
		shot_time = fmod(shot_time,SHOT_DURATION)
		shot = (shot+1)%shots.size()
	_update_shot()


func _quit():
	_begin_transition(true)


func _begin_transition(quit_game):
	if changing:
		return
	changing = true
	quitting = quit_game
	transition_time = 0.0
	$Screen/Black.mouse_filter = Control.MOUSE_FILTER_STOP
	$Draft.stop()
	$SourceWind.stop()
