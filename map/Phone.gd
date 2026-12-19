extends StaticBody

enum { IDLE, LIFT, DIAL, RING, TALK, RETURN }
const DIAL_TONE = preload("res://audio/phone_dial.ogg")
const RING_TONE = preload("res://audio/phone_ring.ogg")
const VOICE = preload("res://audio/phone_voice.ogg")
const REACH = 1.0
const DIGITS = "123456789*0#"

var state = IDLE
var player = null
var number = ""
var focus = 0.0
var lift = 0.0
var wait = 0.0
var pressed = -1
var press_time = 0.0
var hovered = -1
onready var rest = $Receiver.transform
onready var closeup = $Camera.transform
onready var keys = $Panel/Keys.get_children()
onready var hint = $UI/Hint


func _ready():
	VOICE.loop = false
	$Line.connect("finished", self, "_finished")
	$Cord.follow($Receiver/Plug.global_transform.origin)
	set_process(false)


func horizontal_offset(pos):
	var diff = pos - global_transform.origin
	return Vector3(diff.x,0,diff.z)


func in_reach(actor):
	return actor.seat != null or horizontal_offset(actor.global_transform.origin).length() <= REACH + 0.001


func constrain(pos, movement, delta):
	var offset = horizontal_offset(pos)
	var goal = (offset + movement * delta).limit_length(REACH)
	return (goal - offset) / delta


func prompt():
	return Settings.prompt("interact", "Снять трубку")


func interact(actor):
	if state != IDLE or not actor.is_on_floor():
		return
	if not in_reach(actor):
		return
	player = actor
	player.phone = self
	player.velocity = Vector3.ZERO
	player.bob_strength = 0.0
	player.get_node("Effects/Prompt").hide()
	player.blur.hide()
	player.eyelids.hide()
	state = LIFT
	number = ""
	$Panel/Number.text = "----"
	$Camera.global_transform = player.camera.global_transform
	$Camera.fov = player.camera.fov
	$Camera.make_current()
	$ReceiverClick.play()
	hint.visible = true
	hint.text = Settings.prompt("interact", "Положить трубку")
	set_process(true)


func focused():
	return focus > 0.0 or state == LIFT


func dialing():
	return state == DIAL


func _play(stream, volume):
	$Line.stream = stream
	$Line.volume_db = volume
	$Line.play()


func _finished():
	if state == TALK:
		hang_up()


func hang_up():
	if state == RETURN or state == IDLE:
		return
	$Line.stop()
	state = RETURN
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hint.hide()
	hovered = -1


func _key_at(screen):
	var origin = $Panel.to_local($Camera.project_ray_origin(screen))
	var direction = $Panel.global_transform.basis.xform_inv($Camera.project_ray_normal(screen))
	var point = Plane(Vector3.BACK, 0.0186).intersects_ray(origin, direction)
	if point != null:
		for i in range(keys.size()):
			var d = point - keys[i].translation
			if abs(d.x) < 0.021 and abs(d.y) < 0.018:
				return i
	return -1


func _unhandled_input(event):
	if state != DIAL:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		hovered = _key_at(event.position)
		if event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT and hovered >= 0:
			_press(hovered)
			get_tree().set_input_as_handled()


func _press(index):
	pressed = index
	press_time = 0.1
	$Click.play()
	var digit = DIGITS[index]
	if digit == "*":
		number = ""
	elif digit == "#":
		number = number.left(max(0,number.length()-1))
	else:
		number += digit
	$Panel/Number.text = number + "----".substr(number.length())
	if number.empty():
		_play(DIAL_TONE, -15.0)
	else:
		$Line.stop()
	if number.length() == 4:
		state = RING
		wait = 3.1
		hovered = -1
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		_play(RING_TONE, -10.0)
		hint.text = tr("Вызов") + "  " + number + "       " + Settings.prompt("interact", "Положить трубку")


func _update_camera(delta):
	var zoom = state == LIFT or state == DIAL
	if not zoom and focus == 0:
		return
	focus = move_toward(focus, 1.0 if zoom else 0.0, delta / 0.48)
	var t = smoothstep(0.0,1.0,focus)
	# Swing over the desk without rolling the keypad upside down.
	var start = player.camera.global_transform
	var target = global_transform * closeup
	var from = start.basis.get_euler()
	var to = target.basis.get_euler()
	var angles = Vector3(lerp(from.x,to.x,t),lerp_angle(from.y,to.y,t),from.z*(1.0-t))
	var center = to_global(Vector3(0,0.077,0))
	var distance = lerp(start.origin.distance_to(center),target.origin.distance_to(center),t)
	var basis = Basis(angles)
	var orbit = center + basis.z * distance
	var position = start.origin.linear_interpolate(target.origin,t)
	$Camera.global_transform = Transform(basis,position.linear_interpolate(orbit,sin(PI*t)))
	$Camera.fov = lerp(player.camera.fov,48.0,t)
	if not zoom and focus == 0.0:
		player.camera.make_current()


func _update_receiver(delta):
	lift = move_toward(lift,0.0 if state == RETURN else 1.0,delta / 0.65)
	var t = smoothstep(0.0,1.0,lift)
	var head = player.get_node("Body/Hips/Spine/Chest/Neck/Head").global_transform
	# Local -Z is the earpiece. The other cup points down toward the mouth.
	var axis = Vector3(0,-0.83,0.558).normalized()
	var basis = Basis(Vector3.RIGHT.cross(axis),Vector3.RIGHT,axis)
	var ear = head * Transform(basis,Vector3(0.104,0.067,0) + axis * 0.089)
	var pose = (global_transform * rest).interpolate_with(ear,t)
	pose.origin.y += sin(PI * t) * 0.19
	$Receiver.global_transform = pose
	$Receiver/Hand.visible = lift >= 0.68
	$Cord.follow($Receiver/Plug.global_transform.origin)


func _process(delta):
	if state == IDLE:
		return
	_update_camera(delta)
	_update_receiver(delta)
	press_time = max(0.0, press_time - delta)
	for i in range(keys.size()):
		var down = pressed == i and press_time > 0
		keys[i].translation.z = 0.008 if down else 0.012
		keys[i].get_node("Digit").modulate = Color("ffcd64") if hovered == i else Color("fff7da")
	if state == LIFT and lift == 1.0:
		state = DIAL
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_play(DIAL_TONE, -15.0)
		hint.text = tr("ЛКМ") + "   " + tr("Набрать 4 цифры") + "       *   " + tr("Очистить") + "       #   " + tr("Стереть") + "       " + Settings.prompt("interact", "Положить трубку")
	elif state == RING:
		wait -= delta
		if wait <= 0.0:
			state = TALK
			_play(VOICE, -1.5)
			hint.text = tr("На линии") + "  " + number + "       " + Settings.prompt("interact", "Положить трубку")
	elif state == RETURN and lift == 0.0 and focus == 0.0:
		player.camera.make_current()
		$Receiver.transform = rest
		number = ""
		$Panel/Number.text = "----"
		$ReceiverClick.play()
		state = IDLE
		player.phone = null
		player = null
		set_process(false)
