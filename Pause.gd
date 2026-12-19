extends CanvasLayer

const GAME_SCENE = "res://Main.tscn"
const MENU_SCENE = "res://menu/MainMenu.tscn"
var opened = false
var page = "Home"
var saved_preview = PoolByteArray()
var hidden_hud = []
var leaving = false

onready var player = $"../Player"
onready var ui = $Interface
onready var home = $Interface/Home
onready var options = $Interface/Options
onready var slots = $Interface/Slots


func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	home.get_node("Resume").connect("pressed", self, "_close")
	home.get_node("Save").connect("pressed", self, "_save")
	home.get_node("Load").connect("pressed", self, "_show_slots", ["load"])
	home.get_node("Settings").connect("pressed", self, "_show_options")
	home.get_node("MainMenu").connect("pressed", self, "_main_menu")
	home.get_node("Quit").connect("pressed", self, "_quit")
	options.connect("back", self, "_show_home")
	slots.connect("back", self, "_show_home")
	slots.connect("slot_selected", self, "_slot_selected")
	Settings.wire_controls(home)
	Settings.connect("changed", self, "_update_hint")
	get_viewport().connect("size_changed", self, "_layout")
	_update_hint()
	_layout()


func _layout():
	var size = get_viewport().get_visible_rect().size
	var scale = min(size.x/1152.0, size.y/648.0)
	ui.rect_scale = Vector2.ONE * scale
	ui.rect_position = (size - Vector2(1152,648)*scale) * 0.5


func _update_hint():
	$HUD/Hint.text = "%s / %s   —   %s       %s       %s       %s" % [
		Settings.key_label("lean_left"), Settings.key_label("interact"), tr("Наклон"),
		Settings.prompt("interact", "Взаимодействие"),
		Settings.prompt("flashlight", "Фонарик"), Settings.prompt("pause", "Пауза")
	]


func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT and is_inside_tree() and is_instance_valid(player) and not opened and not leaving:
		_open()


func _open():
	if opened or leaving:
		return
	if player.duty_sheet:
		player.duty_sheet.close(true)
	saved_preview = Saves.screenshot(get_viewport())
	opened = true
	get_tree().paused = true
	$HUD.hide()
	# Hide input hints; keep the actual world and the player's view behind the menu.
	var items = [player.get_node("Effects/Prompt"), player.get_node("Effects/Energy"), player.grip.hint]
	var rest_hud = player.get_node_or_null("Effects/RestHUD")
	if rest_hud:
		items.append(rest_hud)
	if player.phone:
		items.append(player.phone.hint)
	for item in items:
		if item.visible:
			hidden_hud.append(item)
			item.hide()
	$Film.show()
	ui.show()
	$Interface/Status.text = ""
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_home()


func _close():
	if not opened:
		return
	opened = false
	ui.hide()
	$Film.hide()
	for item in hidden_hud:
		if is_instance_valid(item):
			item.show()
	hidden_hud.clear()
	var dialing = player.phone and player.phone.dialing()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if dialing else Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false


func _process(_delta):
	if not opened:
		$HUD.visible = not player.duty_sheet and not player.sleeping and not player.peephole.active and not (player.phone and player.phone.focused())


func _show_page(name):
	page = name
	home.visible = name == "Home"
	$Interface/Title.visible = home.visible
	$Interface/Rule.visible = home.visible
	$Interface/Status.visible = home.visible
	options.visible = name == "Options"
	slots.visible = name == "Slots"


func _show_home():
	_show_page("Home")
	home.get_node("Resume").grab_focus()


func _show_options():
	_show_page("Options")
	options.open()


func _show_slots(mode):
	_show_page("Slots")
	slots.open(mode)


func _save():
	if Saves.active_slot < 0:
		_show_slots("save")
		return
	_report_save(Saves.save_current(saved_preview))


func _report_save(result):
	if result == OK:
		$Interface/Status.text = tr("Игра сохранена · слот %d") % (Saves.active_slot+1)
	else:
		$Interface/Status.text = tr("Не удалось сохранить игру")


func _slot_selected(slot, operation):
	if operation == "save":
		_report_save(Saves.save_to(slot, saved_preview))
		_show_home()
	elif operation == "load" and Saves.prepare_load(slot):
		leaving = true
		get_tree().paused = false
		var error = get_tree().change_scene(GAME_SCENE)
		if error != OK:
			leaving = false
			Saves.cancel_pending()
			get_tree().paused = true
			_show_home()
			$Interface/Status.text = tr("Не удалось загрузить игру")


func _main_menu():
	if Saves.active_slot < 0:
		_show_slots("save")
		return
	if Saves.active_slot >= 0:
		var result = Saves.save_current(saved_preview)
		if result != OK:
			_report_save(result)
			return
	leaving = true
	get_tree().paused = false
	var error = get_tree().change_scene(MENU_SCENE)
	if error != OK:
		leaving = false
		get_tree().paused = true


func _quit():
	Saves.request_quit()


func _input(event):
	if leaving:
		return
	if opened and page == "Options" and options.capture_binding(event):
		get_tree().set_input_as_handled()
		return
	var pause_pressed = event.is_action_pressed("pause")
	if opened and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		pause_pressed = false
	if pause_pressed or (opened and event.is_action_pressed("ui_cancel")):
		get_tree().set_input_as_handled()
		if opened:
			if page == "Slots" and slots.cancel_confirmation():
				return
			if page != "Home":
				_show_home()
			else:
				_close()
		elif player.duty_sheet:
			player.duty_sheet.close()
		else:
			_open()
