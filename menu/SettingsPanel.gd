extends PanelContainer

signal back
const STYLE = preload("res://menu/MenuStyle.gd")
const TAB_NAMES = ["Общие", "Управление", "Графика", "Звук"]
var tab = 0
var binding_action = ""
var bind_buttons = {}
var tab_buttons = []
var status
var heading
var back_button
onready var rows = $Layout/Scroll/Rows


func _ready():
	heading = STYLE.label("НАСТРОЙКИ", 32)
	$Layout/Header.add_child(heading)
	$Layout/Header.add_child(STYLE.spacer())
	back_button = STYLE.button("Назад", 20)
	back_button.rect_min_size.x = 130
	$Layout/Header.add_child(back_button)
	back_button.connect("pressed", self, "_back")
	for index in range(TAB_NAMES.size()):
		var button = STYLE.button(TAB_NAMES[index], 21)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.toggle_mode = true
		$Layout/Tabs.add_child(button)
		button.connect("pressed", self, "_select_tab", [index])
		tab_buttons.append(button)
	status = STYLE.label("Настройки сохраняются автоматически", 17, STYLE.MUTED)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	$Layout/Footer.add_child(status)
	Settings.connect("language_changed", self, "_language_changed")
	Settings.wire_controls($Layout/Header)
	Settings.wire_controls($Layout/Tabs)
	_build()


func open():
	binding_action = ""
	show()
	_build()
	tab_buttons[tab].grab_focus()


func _back():
	if not binding_action.empty():
		_cancel_binding()
		return
	emit_signal("back")


func _select_tab(index):
	_cancel_binding()
	tab = index
	_build()


func _language_changed():
	if visible:
		_build()


func _clear_rows():
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	bind_buttons.clear()


func _build():
	_clear_rows()
	for index in range(tab_buttons.size()):
		tab_buttons[index].set_pressed_no_signal(index == tab)
		tab_buttons[index].modulate = Color.white if index == tab else Color(0.78, 0.79, 0.73)
	status.text = "Настройки сохраняются автоматически"
	match tab:
		0:
			_section("Язык игры")
			_option("Локализация", "language", ["Русский", "English"], ["ru", "en"])
			_note("Язык меню, интерфейса и подсказок меняется сразу.")
		1:
			_section("Мышь")
			_slider("Чувствительность мыши", "sensitivity", 10, 300, 5, "%")
			_toggle("Инверсия мыши по вертикали", "invert_y")
			_section("Назначение клавиш")
			_note("Нажмите на клавишу в списке, затем на новую клавишу или кнопку мыши.")
			for action in Settings.ACTIONS:
				_bind_row(action[0], action[1])
			var reset = STYLE.button("Сбросить управление")
			reset.connect("pressed", self, "_reset_bindings")
			rows.add_child(reset)
		2:
			_section("Экран")
			_toggle("Полноэкранный режим", "fullscreen")
			var resolutions = []
			var indices = []
			for index in range(Settings.RESOLUTIONS.size()):
				var res = Settings.RESOLUTIONS[index]
				resolutions.append("%d × %d" % [res.x,res.y])
				indices.append(index)
			_option("Разрешение окна", "resolution", resolutions, indices)
			_toggle("Вертикальная синхронизация", "vsync")
			_section("Изображение")
			_option("Качество графики", "quality", ["Низкое", "Среднее", "Высокое"], [0,1,2])
			_slider("Поле зрения", "fov", 60, 100, 1, "°")
			_toggle("Размытие при поворотах", "motion_blur")
		3:
			_section("Громкость")
			_slider("Общая громкость", "master", 0, 100, 1, "%")
			_slider("Звуковые эффекты", "effects", 0, 100, 1, "%")
			_slider("Звуки окружения", "ambience", 0, 100, 1, "%")
			_slider("Звуки интерфейса", "interface", 0, 100, 1, "%")
			_slider("Телефон и голоса", "dialogue", 0, 100, 1, "%")
	$Layout/Scroll.scroll_vertical = 0
	Settings.wire_controls(rows)


func _section(text):
	var label = STYLE.label(text, 23, STYLE.GOLD)
	label.rect_min_size.y = 31
	rows.add_child(label)


func _note(text):
	var label = STYLE.label(text, 17, STYLE.MUTED)
	label.autowrap = true
	label.rect_min_size.y = 30
	rows.add_child(label)


func _row(text):
	var row = HBoxContainer.new()
	row.rect_min_size.y = 35
	row.add_constant_override("separation", 20)
	var label = STYLE.label(text)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	rows.add_child(row)
	return row


func _slider(text, key, minimum, maximum, step, unit):
	var row = _row(text)
	var slider = HSlider.new()
	slider.rect_min_size = Vector2(330,26)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = Settings.values[key]
	row.add_child(slider)
	var value = STYLE.label("%d%s" % [slider.value, unit], 20, STYLE.GOLD)
	value.rect_min_size.x = 72
	value.align = Label.ALIGN_RIGHT
	row.add_child(value)
	slider.connect("value_changed", self, "_slider_changed", [key, unit, value])


func _slider_changed(value, key, unit, label):
	label.text = "%d%s" % [value,unit]
	Settings.set_value(key, int(value))


func _toggle(text, key):
	var row = _row(text)
	var button = STYLE.button("Вкл." if Settings.values[key] else "Выкл.", 20)
	button.rect_min_size.x = 175
	row.add_child(button)
	button.connect("pressed", self, "_toggle_changed", [key, button])


func _toggle_changed(key, button):
	Settings.set_value(key, not Settings.values[key])
	button.text = "Вкл." if Settings.values[key] else "Выкл."


func _option(text, key, labels, choices):
	var row = _row(text)
	var option = OptionButton.new()
	option.rect_min_size = Vector2(315,38)
	option.add_font_override("font", STYLE.font(20))
	for label in labels:
		option.add_item(tr(label))
	option.select(max(0, choices.find(Settings.values[key])))
	row.add_child(option)
	option.connect("item_selected", self, "_option_changed", [key, choices])


func _option_changed(index, key, choices):
	Settings.set_value(key, choices[index])


func _bind_row(action, text):
	var row = _row(text)
	var button = STYLE.button(Settings.key_label(action), 20)
	button.rect_min_size = Vector2(220,36)
	button.connect("pressed", self, "_begin_binding", [action])
	row.add_child(button)
	bind_buttons[action] = button


func _begin_binding(action):
	_cancel_binding()
	binding_action = action
	bind_buttons[action].text = "Нажмите клавишу..."
	status.text = "Esc — отмена назначения"


func _cancel_binding():
	if not binding_action.empty() and bind_buttons.has(binding_action):
		bind_buttons[binding_action].text = Settings.key_label(binding_action)
	binding_action = ""
	if is_instance_valid(status):
		status.text = "Настройки сохраняются автоматически"


func capture_binding(event):
	if binding_action.empty() or not visible:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_ESCAPE or event.physical_scancode == KEY_ESCAPE:
			_cancel_binding()
		else:
			Settings.rebind(binding_action, event)
			_cancel_binding()
			_refresh_bindings()
		return true
	if event is InputEventMouseButton and event.pressed:
		if binding_action == "pause":
			status.text = "Выберите клавишу клавиатуры"
			return true
		Settings.rebind(binding_action, event)
		_cancel_binding()
		_refresh_bindings()
		return true
	return true


func _refresh_bindings():
	for action in bind_buttons:
		bind_buttons[action].text = Settings.key_label(action)


func _reset_bindings():
	_cancel_binding()
	Settings.reset_bindings()
	_refresh_bindings()
