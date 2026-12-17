extends KinematicBody

export var width = 1.12
export var steel = false
export var locked = false
export var room_number = ""
export var room_name = ""
const PLAQUE = preload("res://map/Plaque.tscn")
const OPEN_SOUND = preload("res://audio/door_open.wav")
const CLOSE_SOUND = preload("res://audio/door_close.wav")
var rest_angle = 0.0
var swing = 0.0
var opening = false
var progress = 0.0
var user = null

var first_swing = null

func _ready():
	rest_angle = rotation.y
	$Panel.scale.x = width
	$Panel.translation.x = width * 0.5
	$Collision.translation.x = width * 0.5
	$Collision.shape.extents = Vector3(width * 0.5, 1.165, 0.034)
	$Handle.translation.x = width - 0.12
	if steel:
		$Panel.material_override = preload("res://map/Steel.tres")
	set_physics_process(false)
	if room_name.empty():
		return
	for side in [1, -1]:
		var plaque = PLAQUE.instance()
		plaque.translation = Vector3(width * 0.5, 1.8, side * 0.041)
		plaque.rotation.y = 0.0 if side == 1 else PI
		add_child(plaque)
		plaque.set_text(room_number, room_name)


func interact(player):
	if locked:
		return
	user = player
	if progress == 0.0:
		if first_swing == null:
			# The leaf extends along +X, so negative yaw pulls it toward +Z.
			swing = -PI / 2 if to_local(player.global_transform.origin).z >= 0 else PI / 2
			first_swing = swing
		else:
			swing = first_swing
	opening = not opening
	set_physics_process(true)


func _physics_process(delta):
	var next = move_toward(progress, 1.0 if opening else 0.0, delta / 0.48)
	var angle = rest_angle + swing * smoothstep(0.0, 1.0, next)
	# Wait if someone is standing in the path of the leaf.
	var local = to_local(user.global_transform.origin).rotated(Vector3.UP, rotation.y - angle)
	var gap = Vector2(local.x - clamp(local.x, 0.0, width), local.z)
	if gap.length() < 0.385:
		return
	if not steel and progress != next:
		if progress == 0.0 or next == 0.0:
			$Handle/Sound.stream = OPEN_SOUND if opening else CLOSE_SOUND
			$Handle/Sound.play()
	progress = next
	rotation.y = angle
	if progress == 0.0 or progress == 1.0:
		set_physics_process(false)
