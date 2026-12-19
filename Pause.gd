extends CanvasLayer

const GAME_SETTINGS = preload("res://GameSettings.gd")
const SPREAD = preload("res://booklet/Spread.gd")
const MAIN = 0
const SETTINGS = 1
const CONTROLS = 2
var values = [100,100]
var dirty = false
var hidden_hud = []
var opened = false
var progress = 0.0
var turn = 1.0
var dragging = -1
var main_selection = 0
var glyph_time = 0.0

onready var player = $"../Player"
onready var active = $SpreadA
onready var other = $SpreadB
onready var display = $SpreadA/Print
onready var paper = $Book/Pages.material


func _ready():
	values = GAME_SETTINGS.read()
	_apply_settings()
	for view in [active,other]:
		view.get_texture().flags = Texture.FLAG_FILTER
	paper.set_shader_param("current",active.get_texture())
	paper.set_shader_param("previous",other.get_texture())
	get_viewport().connect("size_changed",self,"_layout")
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _layout():
	var size = get_viewport().get_visible_rect().size
	var scale = min(size.x/1000.0,size.y/650.0)
	var t = smoothstep(0.0,1.0,progress)
	$Book.rect_scale = Vector2.ONE * scale * lerp(0.85,1.0,t)
	$Book.rect_position = (size-$Book.rect_size)*0.5 + Vector2(0,scale*(84*(1-t)-12))
	$Book.modulate.a = t
	$Focus.material.set_shader_param("focus",t)


func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT and is_inside_tree() and not opened and is_instance_valid(player):
		_open()


func _open():
	if player.duty_sheet:
		player.duty_sheet.close(true)
	opened = true
	if not get_tree().paused:
		get_tree().paused = true
		$HUD.hide()
		var items = player.get_node("Effects").get_children() + [player.grip.hint,player.camera.get_node("Hand"),player.camera.get_node("Can"),player.grip.get_node("Hand")]
		if player.phone:
			items.append(player.phone.hint)
		for item in items:
			if item.visible:
				hidden_hud.append(item)
				item.hide()
		$Focus.show()
		$Book.show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	turn = 1.0
	paper.set_shader_param("turn",turn)
	main_selection = 0
	display.page = MAIN
	display.confirm = false
	display.selected = 0
	_layout()
	_redraw()
	$Paper.play()


func _close():
	opened = false
	dragging = -1
	_save()
	$Paper.play()
	if progress == 0.0:
		_resume()


func _resume():
	$Focus.hide()
	$Book.hide()
	for item in hidden_hud:
		item.show()
	hidden_hud.clear()
	var dialing = player.phone and player.phone.dialing()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if dialing else Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false


func _process(delta):
	if not opened and progress == 0.0:
		$HUD.visible = not player.duty_sheet and not player.sleeping and not player.peephole.active and not (player.phone and player.phone.focused())
		return
	glyph_time = fmod(glyph_time + 30.0 * delta, 4096.0)
	paper.set_shader_param("glyph_tick", floor(glyph_time))
	if turn < 1.0:
		turn = move_toward(turn,1.0,delta/0.38)
		paper.set_shader_param("turn",smoothstep(0.0,1.0,turn))
	if not opened or progress < 1.0:
		progress = move_toward(progress,1.0 if opened else 0.0,delta/0.22)
		_layout()
		if progress == 0.0:
			_resume()


func _redraw():
	display.clock = player.clock.time_text
	display.percent = int(round(100*player.alertness))
	display.cans = player.energy_cans
	display.values = values
	paper.set_shader_param("current_identity", display.page == MAIN)
	display.update()
	active.render_target_update_mode = Viewport.UPDATE_ONCE
	$Book/Help.text = "A / D   Листать        W / S   Выбрать        Enter   Открыть        Esc   В игру"
	if display.confirm:
		$Book/Help.text = "W / S   Выбрать        Enter   Подтвердить        Backspace   Отмена        Esc   В игру"
	elif display.page == SETTINGS:
		$Book/Help.text = "A / D   Листать        W / S   Выбрать        −  +   Изменить        Enter   Сохранить        Esc   В игру"
	elif display.page == CONTROLS:
		$Book/Help.text = "A   Листать назад        Enter   В меню        Esc   В игру"


func _apply_settings():
	player.sensitivity = values[0]/100.0
	GAME_SETTINGS.apply_volume(values[1])


func _save():
	if not dirty:
		return
	if GAME_SETTINGS.save(values) != OK:
		push_warning("Не удалось сохранить настройки")
	else:
		dirty = false


func _page(index):
	if index<MAIN or index>CONTROLS or index==display.page or display.confirm:
		return
	_save()
	var direction = sign(index-display.page)
	if display.page == MAIN:
		main_selection = display.selected
	var last = active
	active = other
	other = last
	display = active.get_node("Print")
	display.page = index
	display.confirm = false
	display.selected = main_selection if index==MAIN else 0
	dragging = -1
	turn = 0.0
	paper.set_shader_param("current",active.get_texture())
	paper.set_shader_param("previous",other.get_texture())
	paper.set_shader_param("previous_identity",other.get_node("Print").page == MAIN)
	paper.set_shader_param("direction",direction)
	paper.set_shader_param("turn",0.0)
	_redraw()
	$Paper.play()


func _back():
	if display.confirm:
		display.confirm = false
		display.selected = 3
		_redraw()
	elif display.page == MAIN:
		_close()
	else:
		_page(MAIN)


func _accept():
	$Key.play()
	if display.confirm:
		if display.selected == 1:
			_save()
			get_tree().paused = false
			get_tree().change_scene("res://menu/MainMenu.tscn")
		else:
			_back()
	elif display.page != MAIN:
		_page(MAIN)
	elif display.selected == 0:
		_close()
	elif display.selected == 3:
		display.confirm = true
		display.selected = 0
		_redraw()
	else:
		_page(display.selected)


func _adjust(i,value):
	values[i] = clamp(int(round(value)),10 if i==0 else 0,300 if i==0 else 100)
	dirty = true
	_apply_settings()
	_redraw()


func _slide(x):
	var t = clamp((x-546)/286.0,0.0,1.0)
	_adjust(dragging,10+5*round(58*t) if dragging==0 else 100*t)


func _row(p):
	if p.x<501 or p.x>880:
		return -1
	if display.confirm:
		for i in range(2):
			if abs(p.y-245-66*i)<28:
				return i
	elif display.page==MAIN:
		for i in range(SPREAD.ROWS.size()):
			if abs(p.y-SPREAD.ROWS[i])<29:
				return i
	elif display.page==SETTINGS:
		for i in range(2):
			if abs(p.y-191-114*i)<43:
				return i
		if abs(p.y-401)<29:
			return 2
	return -1


func _pointer(event):
	var p = $Book.get_global_transform().affine_inverse().xform(event.position)
	if event is InputEventMouseButton and not event.pressed:
		dragging = -1
		return
	if dragging>=0:
		_slide(p.x)
		return
	var row = _row(p)
	if row>=0 and display.selected!=row:
		display.selected = row
		$Rollover.play()
		_redraw()
	if event is InputEventMouseMotion:
		return
	match event.button_index:
		BUTTON_RIGHT: _back()
		BUTTON_WHEEL_UP: _page(display.page-1)
		BUTTON_WHEEL_DOWN: _page(display.page+1)
		BUTTON_LEFT:
			if row>=0 and display.page==SETTINGS and row<2:
				if p.y<194+114*row:
					return
				if p.x<540 or p.x>838:
					_adjust(row,values[row]+(5 if p.x>838 else -5))
				else:
					dragging=row
					_slide(p.x)
			elif row>=0:
				_accept()
			elif p.y>=0 and p.y<=544:
				var edge = 148 if p.y>480 else 34
				if p.x>=0 and p.x<edge:
					_page(display.page-1)
				elif p.x<=920 and p.x>920-edge:
					_page(display.page+1)


func _input(event):
	if event.is_action_pressed("ui_cancel"):
		get_tree().set_input_as_handled()
		if player.duty_sheet:
			player.duty_sheet.close()
			return
		if opened:
			_close()
		else:
			_open()
		return
	if not opened and progress==0:
		return
	get_tree().set_input_as_handled()
	if not opened or progress<1 or turn<1:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_pointer(event)
	elif event is InputEventKey and event.pressed:
		var code = event.physical_scancode if event.physical_scancode else event.scancode
		match code:
			KEY_LEFT, KEY_PAGEUP, KEY_A: _page(display.page-1)
			KEY_RIGHT, KEY_PAGEDOWN, KEY_D: _page(display.page+1)
			KEY_UP, KEY_DOWN, KEY_W, KEY_S:
				var count = 2 if display.confirm else [4,3,0][display.page]
				if count:
					display.selected = posmod(display.selected+(1 if code in [KEY_DOWN,KEY_S] else -1),count)
					$Rollover.play()
					_redraw()
			KEY_MINUS, KEY_KP_SUBTRACT, KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				var i = display.selected
				if display.page==SETTINGS and i<2:
					_adjust(i,values[i]+(-5 if code in [KEY_MINUS,KEY_KP_SUBTRACT] else 5))
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if not event.echo:
					_accept()
			KEY_BACKSPACE:
				if not event.echo:
					_back()
