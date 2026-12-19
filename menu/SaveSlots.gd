extends PanelContainer

signal back
signal slot_selected(slot, operation)
const STYLE = preload("res://menu/MenuStyle.gd")
var mode = "start"
var pending_slot = -1
var pending_operation = ""
var heading
var status
var first_button
onready var cards = $Layout/Cards
onready var confirm = $Confirm


func _ready():
	heading = STYLE.label("СОХРАНЕНИЯ", 32)
	$Layout/Header.add_child(heading)
	$Layout/Header.add_child(STYLE.spacer())
	var back_button = STYLE.button("Назад", 20)
	back_button.rect_min_size.x = 130
	$Layout/Header.add_child(back_button)
	back_button.connect("pressed", self, "_back")
	status = STYLE.label("", 17, STYLE.MUTED)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	$Layout/Footer.add_child(status)
	confirm.connect("confirmed", self, "_confirmed")
	Settings.wire_controls($Layout/Header)


func open(operation = "start"):
	mode = operation
	show()
	refresh()
	if is_instance_valid(first_button):
		first_button.grab_focus()


func _back():
	emit_signal("back")


func cancel_confirmation():
	if confirm.visible:
		confirm.hide()
		return true
	return false


func refresh():
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	first_button = null
	heading.text = "СОХРАНИТЬ ИГРУ" if mode == "save" else ("ЗАГРУЗИТЬ ИГРУ" if mode == "load" else "СОХРАНЕНИЯ")
	status.text = "Выберите слот для сохранения" if mode == "save" else ("Выберите сохранение" if mode == "load" else "Выберите сохранение или начните новую игру")
	for slot in range(Saves.SLOT_COUNT):
		_card(slot, Saves.read_slot(slot))
	Settings.wire_controls(cards)


func _card(slot, data):
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	panel.rect_min_size = Vector2(0,212)
	panel.add_stylebox_override("panel", STYLE.box(Color(0.10,0.11,0.09,0.98), Color(0.37,0.38,0.32), 8))
	cards.add_child(panel)
	var content = VBoxContainer.new()
	content.add_constant_override("separation", 3)
	panel.add_child(content)
	var title = STYLE.label((tr("Слот %02d") % (slot+1)) + ("   ·   " + tr("Текущий") if slot == Saves.active_slot and mode != "start" else ""), 19, STYLE.GOLD)
	content.add_child(title)
	var image = TextureRect.new()
	image.rect_min_size.y = 104
	image.size_flags_vertical = SIZE_EXPAND_FILL
	image.expand = true
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(image)
	var placeholder = ColorRect.new()
	placeholder.color = Color(0.055,0.06,0.05,1)
	placeholder.anchor_right = 1.0
	placeholder.anchor_bottom = 1.0
	placeholder.mouse_filter = MOUSE_FILTER_IGNORE
	image.add_child(placeholder)
	var no_image = STYLE.label("Пустой слот" if not Saves.exists(slot) else "Нет данных", 18, STYLE.MUTED)
	no_image.anchor_right = 1.0
	no_image.anchor_bottom = 1.0
	no_image.align = Label.ALIGN_CENTER
	no_image.valign = Label.VALIGN_CENTER
	placeholder.add_child(no_image)
	if data != null:
		image.texture = Saves.preview(data)
		placeholder.visible = image.texture == null
		var metadata = HBoxContainer.new()
		content.add_child(metadata)
		var time = STYLE.label(tr("В игре %s") % data.get("clock", "01:00"), 17)
		metadata.add_child(time)
		metadata.add_child(STYLE.spacer())
		metadata.add_child(STYLE.label(Saves.formatted_duration(data.get("play_time", 0)), 17, STYLE.MUTED))
		var progress_row = HBoxContainer.new()
		content.add_child(progress_row)
		var progress = ProgressBar.new()
		progress.min_value = 0
		progress.max_value = 100
		progress.value = 100.0 * float(data.get("progress", 0.0))
		progress.percent_visible = false
		progress.rect_min_size.y = 8
		progress.size_flags_horizontal = SIZE_EXPAND_FILL
		progress.add_stylebox_override("bg", STYLE.box(Color(0.15,0.16,0.13), Color(0.15,0.16,0.13), 0))
		progress.add_stylebox_override("fg", STYLE.box(STYLE.GOLD, STYLE.GOLD, 0))
		progress_row.add_child(progress)
		progress_row.add_child(STYLE.label(tr("Дежурство %d%%") % int(round(progress.value)), 16, STYLE.MUTED))
		title.hint_tooltip = Saves.formatted_date(data.get("saved_at", 0))
	else:
		var empty = STYLE.label("Свободен" if not Saves.exists(slot) else "Сохранение недоступно", 17, STYLE.MUTED)
		content.add_child(empty)
		var spacer = Control.new()
		spacer.rect_min_size.y = 18
		content.add_child(spacer)
	var actions = HBoxContainer.new()
	actions.add_constant_override("separation", 4)
	content.add_child(actions)
	if mode == "save":
		_action(actions, "Сохранить", slot, "save")
	elif data != null:
		_action(actions, "Продолжить" if mode == "start" else "Загрузить", slot, "load")
		if mode == "start":
			_action(actions, "Новая игра", slot, "new")
	elif mode == "start":
		_action(actions, "Новая игра", slot, "new")
	else:
		var unavailable = STYLE.button("Пусто", 18)
		unavailable.disabled = true
		unavailable.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(unavailable)


func _action(parent, text, slot, operation):
	var button = STYLE.button(text, 18)
	button.rect_min_size.y = 35
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.connect("pressed", self, "_choose", [slot,operation])
	parent.add_child(button)
	if not is_instance_valid(first_button):
		first_button = button


func _choose(slot, operation):
	if operation in ["new", "save"] and Saves.exists(slot):
		pending_slot = slot
		pending_operation = operation
		confirm.dialog_text = tr("Заменить сохранение в этом слоте?")
		confirm.get_ok().text = tr("Заменить")
		confirm.get_cancel().text = tr("Отмена")
		confirm.popup_centered(Vector2(400,150))
	elif operation == "load" and mode == "load":
		pending_slot = slot
		pending_operation = operation
		confirm.dialog_text = tr("Загрузить сохранение? Несохранённые изменения будут потеряны.")
		confirm.get_ok().text = tr("Загрузить")
		confirm.get_cancel().text = tr("Отмена")
		confirm.popup_centered(Vector2(470,165))
	else:
		emit_signal("slot_selected", slot, operation)


func _confirmed():
	if pending_slot >= 0:
		emit_signal("slot_selected", pending_slot, pending_operation)
	pending_slot = -1
	pending_operation = ""
