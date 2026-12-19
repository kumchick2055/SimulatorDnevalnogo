extends Spatial

const REACH = 0.96
const RELEASE = 1.32
const REACH_TIME = 0.28
var door = null
var side = 1.0
var holding = false
var reach = 0.0
var pull = 0.0
var walk_turn = 0.0
var last_released = null
onready var player = get_parent()
onready var hint = $UI/Hint


func _ready():
	set_as_toplevel(true)


func _distance(leaf, face):
	var diff = leaf.grip_pose(face).origin - player.global_transform.origin
	return Vector2(diff.x,diff.z).length()


func aim(leaf):
	var candidate = null
	var face = 1.0
	if leaf and not leaf.locked and player.is_on_floor():
		face = 1.0 if leaf.to_local(player.global_transform.origin).z >= 0 else -1.0
		if _distance(leaf, face) <= REACH:
			candidate = leaf
	if candidate != last_released:
		last_released = null
	hint.visible = candidate != null
	if not candidate:
		_release()
		return
	hint.text = tr("Зажмите %s  ·  Двигайте мышь вверх или вниз") % Settings.key_label("interact")
	if Input.is_action_just_pressed("interact"):
		last_released = null
		holding = true
		pull = 0.0
	if candidate != last_released:
		door = candidate
		side = face


func _release():
	if door:
		door.depress(0.0)
	if holding:
		last_released = door
		player.turn_yaw(player.camera.rotation.y)
		player.camera.rotation.y = 0.0
	holding = false
	door = null
	hint.hide()
	pull = 0.0
	walk_turn = 0.0


func _physics_process(delta):
	var active = door != null
	reach = move_toward(reach, 1.0 if active else 0.0, delta / REACH_TIME)
	if not active:
		return
	if holding:
		if not Input.is_action_pressed("interact") or _distance(door, side) > RELEASE:
			_release()
			return
		var amount = smoothstep(0.73, 1.0, reach)
		door.depress(amount)
		var opening = door.pull_direction(side) > 0
		hint.text = (tr("%s / мышь вниз — открыть     %s / вверх — закрыть") % [Settings.key_label("move_back"), Settings.key_label("move_forward")]) if opening else (tr("%s / мышь вверх — открыть     %s / вниз — закрыть") % [Settings.key_label("move_forward"), Settings.key_label("move_back")])
		if reach == 1.0:
			var change = clamp(pull, -delta * 2.4, delta * 2.4)
			var before = door.progress
			door.drag(player.global_transform.origin, side, change + walk_turn)
			if walk_turn != 0.0:
				player.turn_yaw((door.progress - before) * -side * door.pull_direction(side) * PI / 2)
				walk_turn = 0.0
			if before == door.progress and change * door.pull_direction(side) > 0 and before < 1:
				hint.text = "Отступите назад, чтобы пропустить дверь"
			pull = 0.0 if before == door.progress else pull - change
	global_transform = door.grip_pose(side)


func move_handle(change):
	if sign(change) != sign(pull):
		pull = 0.0
	pull = clamp(pull + change, -1.0, 1.0)


func walk(direction, delta):
	if reach < 1.0:
		return Vector3.ZERO
	# Follow the hinge arc when stepping back, keeping the handle in reach.
	var offset = player.global_transform.origin - door.global_transform.origin
	offset.y = 0
	var sign_open = door.pull_direction(side)
	var goal = clamp(door.progress + direction.y * sign_open * delta * 1.25, 0.0, 1.0)
	walk_turn = (goal - door.progress) * sign_open
	var step = offset.rotated(Vector3.UP, -side * walk_turn * PI / 2) - offset
	return step / delta + player.transform.basis.x * direction.x * 1.45


func follow_view(delta):
	# Aim slightly above the handle, from the neutral eye position so the
	# downward camera lean cannot push the target behind the eye.
	var target = global_transform.origin - door.global_transform.basis.x * 0.09
	var diff = player.to_local(target) - player.rest_position
	var yaw = clamp(atan2(-diff.x,-diff.z), -1.45, 1.45)
	var pitch = atan2(diff.y + 0.045,Vector2(diff.x,diff.z).length())
	var t = 1.0 - exp(-10.0 * delta)
	player.camera.rotation.y = lerp_angle(player.camera.rotation.y,yaw,t)
	player.camera.rotation.x = lerp(player.camera.rotation.x,pitch,t)
