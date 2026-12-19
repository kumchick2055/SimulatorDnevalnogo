extends StaticBody

export(Array, String) var tasks = [
	"Проверить, что основной и запасной выходы закрыты.",
	"Проверить замки и печати на решётке КХО.",
	"Провести обход малого и большого ЦП.",
	"Проверить светомаскировку окон большого ЦП.",
	"Разбудить военнослужащих по графику на обороте листа."
]
export(Array) var roster = [
	["Иванов Артём Сергеевич", "02:00"],
	["Кузнецов Максим Андреевич", "03:00"],
	["Соколов Дмитрий Олегович", "04:00"],
	["Волков Илья Александрович", "05:00"],
	["Морозов Николай Викторович", "06:00"]
]
const REACH = 1.8
const PAGE_SIZE = Vector2(630, 891)
var player = null
var progress = 0.0
var closing = false
var back = false
var target_back = false
var turn = 1.0
onready var overlay = $Reader/Overlay
onready var paper = $Reader/Overlay/Paper


func _ready():
	for view in [$Front, $Back]:
		var page = view.get_node("Print")
		page.tasks = tasks
		page.roster = roster
		page.back = view == $Back
		page.update()
		view.render_target_update_mode = Viewport.UPDATE_ONCE
		view.get_texture().flags = Texture.FLAG_FILTER
	$PaperModel.material_override.albedo_texture = $Front.get_texture()
	paper.texture = $Front.get_texture()
	get_viewport().connect("size_changed", self, "_layout")
	Settings.connect("language_changed", self, "_refresh_pages")
	set_process(false)


func _refresh_pages():
	for view in [$Front,$Back]:
		view.get_node("Print").update()
		view.render_target_update_mode = Viewport.UPDATE_ONCE


func in_reach(actor):
	var diff = actor.global_transform.origin - global_transform.origin
	return Vector2(diff.x,diff.z).length() <= REACH


func prompt():
	return Settings.prompt("interact", "Посмотреть лист заданий")


func interact(actor):
	if player or not in_reach(actor) or actor.phone or actor.drink_time > 0.0:
		return
	if not actor.seat and not actor.is_on_floor():
		return
	player = actor
	actor.duty_sheet = self
	actor.velocity = Vector3.ZERO
	actor.bob_strength = 0.0
	actor.turn_motion = 0.0
	actor.look_motion = Vector2.ZERO
	actor.get_node("Effects/Prompt").hide()
	actor.blur.hide()
	actor.eyelids.hide()
	back = false
	target_back = false
	turn = 1.0
	closing = false
	progress = 0.0
	$PaperModel.hide()
	overlay.show()
	$Reader/Overlay/Hint.text = Settings.key_label("use_item") + " / " + Settings.prompt("laundry_remove", "Перевернуть") + "    ·    " + Settings.key_label("interact") + " / " + Settings.prompt("pause", "Положить лист")
	_layout()
	$Rustle.play()
	set_process(true)


func handle_input(event):
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		close()
	elif not closing and turn == 1.0 and progress == 1.0:
		if event.is_action_pressed("use_item") or event.is_action_pressed("laundry_remove") or event.is_action_pressed("jump"):
			_flip()
		elif event is InputEventKey and event.pressed and not event.echo:
			var code = event.physical_scancode if event.physical_scancode else event.scancode
			if code in [KEY_LEFT, KEY_RIGHT]:
				_flip()
	get_tree().set_input_as_handled()


func _flip():
	target_back = not back
	turn = 0.0
	$Rustle.play()


func close(immediate = false):
	if not player:
		return
	if immediate:
		_finish()
	elif not closing:
		closing = true
		$Rustle.play()


func _finish():
	overlay.hide()
	$PaperModel.show()
	if is_instance_valid(player):
		player.duty_sheet = null
	player = null
	set_process(false)


func _process(delta):
	progress = move_toward(progress, 0.0 if closing else 1.0, delta / 0.24)
	turn = move_toward(turn, 1.0, delta / 0.36)
	if turn == 1.0:
		back = target_back
	_layout()
	if closing and progress == 0.0:
		_finish()


func _layout():
	var size = get_viewport().get_visible_rect().size
	var scale = min((size.x - 44.0) / PAGE_SIZE.x, (size.y - 72.0) / PAGE_SIZE.y)
	var open_amount = smoothstep(0.0, 1.0, progress)
	var angle = PI * smoothstep(0.0, 1.0, turn)
	var width = max(0.012, abs(cos(angle)))
	var visible_back = target_back if turn >= 0.5 else back
	paper.texture = $Back.get_texture() if visible_back else $Front.get_texture()
	paper.rect_position = (size-PAGE_SIZE)*0.5 + Vector2(0, 90*(1.0-open_amount)-10)
	paper.rect_scale = Vector2(width, 1.0) * scale * lerp(0.84, 1.0, open_amount)
	var light = lerp(0.78,1.0,width)
	paper.modulate = Color(light,light,light,open_amount)
	$Reader/Overlay/Dim.color.a = 0.72 * open_amount
	$Reader/Overlay/Hint.modulate.a = open_amount
