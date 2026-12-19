extends KinematicBody

export var width = 1.12
export var steel = false
export var locked = false
export var room_number = ""
export var room_name = ""
const PLAQUE = preload("res://map/Plaque.tscn")
const WOOD_OPEN = preload("res://audio/source/doors/wood_move1.wav")
const WOOD_CLOSE = preload("res://audio/source/doors/door_wood_close1.wav")
const METAL_OPEN = preload("res://audio/source/doors/door_metal_thin_open1.wav")
const METAL_CLOSE = preload("res://audio/source/doors/door_metal_thin_close2.wav")
const LATCH = preload("res://audio/source/doors/door_latch1.wav")
const LOCKED_SOUND = preload("res://audio/source/doors/door_locked2.wav")
var rest_angle = 0.0
var progress = 0.0
var first_swing = null
var latch_pressed = false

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


func handle_in_reach(player_position, distance):
	var side = 1.0 if to_local(player_position).z >= 0.0 else -1.0
	var diff = grip_pose(side).origin - player_position
	return Vector2(diff.x, diff.z).length() <= distance


func try_locked():
	if locked and not $Handle/Latch.playing:
		$Handle/Latch.stream = LOCKED_SOUND
		$Handle/Latch.play()


func depress(amount):
	if amount >= 0.85 and not latch_pressed:
		latch_pressed = true
		$Handle/Latch.stream = LATCH
		$Handle/Latch.play()
	elif amount <= 0.1:
		latch_pressed = false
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
	if previous == 0.0 or progress == 0.0:
		var opening = previous == 0.0
		if steel:
			$Handle/Sound.stream = METAL_OPEN if opening else METAL_CLOSE
		else:
			$Handle/Sound.stream = WOOD_OPEN if opening else WOOD_CLOSE
		$Handle/Sound.play()

func save_state():
	return {"progress": progress, "first_swing": first_swing, "locked": locked}


func restore_state(data, _player):
	progress = clamp(float(data.get("progress", 0.0)), 0.0, 1.0)
	first_swing = data.get("first_swing", null)
	if first_swing != null:
		rotation.y = rest_angle + float(first_swing) * progress
	locked = data.get("locked", locked)
	depress(0.0)
