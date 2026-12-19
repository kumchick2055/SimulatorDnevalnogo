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
var progress = 0.0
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
	if room_name.empty():
		return
	for side in [1, -1]:
		var plaque = PLAQUE.instance()
		plaque.translation = Vector3(width * 0.5, 1.8, side * 0.041)
		plaque.rotation.y = 0.0 if side == 1 else PI
		add_child(plaque)
		plaque.set_text(room_number, room_name)


func grip_pose(side):
	var lever = $Handle/Front if side > 0 else $Handle/Back
	var pose = lever.global_transform.translated(Vector3(-0.02,0,0))
	if side < 0:
		pose.basis *= Basis(Vector3.UP, PI)
	return pose


func depress(amount):
	for lever in [$Handle/Front, $Handle/Back]:
		lever.rotation.z = amount * 0.32
		lever.translation.x = -0.065 * cos(lever.rotation.z)
		lever.translation.y = 0.04 - 0.065 * sin(lever.rotation.z)


func pull_direction(side):
	return 1.0 if first_swing == null else -sign(first_swing) * side


func drag(player_position, side, change):
	if locked or change == 0:
		return
	var swing = -side * PI / 2 if first_swing == null else first_swing
	var goal = clamp(progress + change * pull_direction(side), 0.0, 1.0)
	var origin = to_local(player_position)
	var previous = progress
	# Check the swept arc even for fast mouse movements.
	while progress != goal:
		var next = move_toward(progress, goal, 0.008)
		var point = origin.rotated(Vector3.UP, (previous - next) * swing)
		var gap = Vector2(point.x - clamp(point.x, 0.0, width), point.z)
		if gap.length() < 0.384:
			break
		progress = next
	if progress == previous:
		return
	first_swing = swing
	rotation.y = rest_angle + swing * progress
	if not steel and (previous == 0.0 or progress == 0.0):
		$Handle/Sound.stream = OPEN_SOUND if previous == 0.0 else CLOSE_SOUND
		$Handle/Sound.play()
