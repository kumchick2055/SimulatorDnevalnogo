extends SpotLight

const DRAW_SOUND = preload("res://audio/source/npc/metropolice/gear2.wav")
const STOW_SOUND = preload("res://audio/source/npc/metropolice/gear1.wav")
const SWITCH_SOUND = preload("res://audio/source/items/flashlight1.wav")
const LIGHT_OFFSET = Vector3(0.1, -0.12, 0)
const SWITCH_POINT = 0.84

var equipped = false
var progress = 0.0

onready var camera = $"../Camera"
onready var hand = $"../Camera/Hand"


func _ready():
	set_as_toplevel(true)
	global_transform = camera.global_transform.translated(LIGHT_OFFSET)


func toggle():
	equipped = not equipped
	$Handling.stream = DRAW_SOUND if equipped else STOW_SOUND
	$Handling.play()


func update_pose(delta, bob):
	# A single reversible timeline keeps a second key press continuous.
	progress = move_toward(progress, 1.0 if equipped else 0.0, delta / (0.46 if equipped else 0.39))
	if visible != (progress >= SWITCH_POINT):
		visible = progress >= SWITCH_POINT
		$Switch.stream = SWITCH_SOUND
		$Switch.pitch_scale = 1.0 if visible else 0.92
		$Switch.play()

	var target = camera.global_transform.translated(LIGHT_OFFSET)
	var beam = global_transform
	beam.basis = beam.basis.orthonormalized().slerp(target.basis.orthonormalized(), 1.0 - exp(-12.0 * delta))
	beam.origin = beam.origin.linear_interpolate(target.origin, 1.0 - exp(-38.0 * delta))
	global_transform = beam

	hand.visible = progress > 0.0
	if not hand.visible:
		return
	var down = 1.0 - smoothstep(0.0, 0.92, progress)
	var arc = sin(PI * progress)
	var lag = camera.global_transform.basis.xform_inv(-beam.basis.z)
	var offset = Vector3(0.245, -0.185, -0.375) + Vector3(0.09, -0.31, 0.06) * down
	offset += Vector3(-0.04, 0.012, -0.02) * arc - bob * 0.32
	hand.translation = offset * 0.38
	hand.rotation_degrees = Vector3(6 - 46 * down + 6 * arc + lag.y * 10, 12 + arc * 16 - lag.x * 10, -8 - arc * 24)
	var press = 1.0 - smoothstep(0.0, 0.14, abs(progress - SWITCH_POINT))
	hand.get_node("Thumb").rotation_degrees.x = -3.0 * press
	hand.get_node("Switch").translation.y = 0.029 - 0.002 * press
