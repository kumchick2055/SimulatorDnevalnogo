extends KinematicBody

const WALK_SPEED = 4.5
const RUN_SPEED = 7.5
const GRAVITY = 20.0
const JUMP_SPEED = 6.0
const MIN_LANDING_SPEED = 2.0
const STEPS = [
	preload("res://audio/step1.wav"),
	preload("res://audio/step2.wav"),
	preload("res://audio/step3.wav"),
	preload("res://audio/step4.wav"),
	preload("res://audio/step5.wav"),
	preload("res://audio/step6.wav"),
	preload("res://audio/step7.wav"),
	preload("res://audio/step8.wav"),
]
const MAX_ROLL = 0.045

var sensitivity = 1.0
var velocity = Vector3.ZERO
var step_phase = 0.75
var step_index = 0
var bob_strength = 0.0
var turn_motion = 0.0

onready var camera = $Camera
onready var rest_position = camera.translation
onready var footsteps = $Footsteps
onready var landing = $Landing


func _unhandled_input(event):
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion = event.relative * deg2rad(0.1 * sensitivity)
		rotate_y(-motion.x)
		turn_motion += motion.x
		camera.rotation.x = clamp(camera.rotation.x - motion.y, deg2rad(-89), deg2rad(89))


func _process(delta):
	var target_roll = clamp(-turn_motion * 0.012 / max(delta, 0.001), -MAX_ROLL, MAX_ROLL)
	turn_motion = 0.0
	camera.rotation.z = lerp(camera.rotation.z, target_roll, 1.0 - exp(-10.0 * delta))

	var sway = cos(step_phase * PI) * 0.025
	var lift = -cos(step_phase * TAU) * 0.032
	camera.translation = rest_position + Vector3(sway, lift, 0) * bob_strength


func _physics_process(delta):
	var direction = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed = RUN_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var movement = transform.basis * Vector3(direction.x, 0, direction.y) * speed
	velocity.x = movement.x
	velocity.z = movement.z
	velocity.y -= GRAVITY * delta
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_SPEED
	var start = translation
	var was_grounded = is_on_floor()
	var fall_speed = -velocity.y
	velocity = move_and_slide(velocity, Vector3.UP)
	if not was_grounded and is_on_floor() and fall_speed >= MIN_LANDING_SPEED:
		var impact = clamp((fall_speed - MIN_LANDING_SPEED) / 7.0, 0.0, 1.0)
		landing.volume_db = lerp(-12.0, 0.0, impact)
		landing.pitch_scale = lerp(1.08, 0.92, impact)
		landing.play()
		# The landing replaces the first footfall.
		step_phase = 0.0
		return
	var travel = translation - start
	_update_steps(Vector2(travel.x, travel.z).length(), delta)


func _update_steps(distance, delta):
	var speed = distance / delta
	if not is_on_floor() or speed < 0.2:
		bob_strength = move_toward(bob_strength, 0.0, delta * 8.0)
		if bob_strength == 0.0:
			step_phase = 0.75
		return

	var running = clamp((speed - WALK_SPEED) / (RUN_SPEED - WALK_SPEED), 0.0, 1.0)
	var strength = min(speed / WALK_SPEED, 1.0) + running * 0.4
	bob_strength = move_toward(bob_strength, strength, delta * 9.0)
	# One phase unit per footfall, two per full stride.
	var previous = floor(step_phase)
	step_phase += distance / lerp(1.9, 2.25, running)
	if floor(step_phase) != previous:
		step_phase = fmod(step_phase, 2.0)
		footsteps.stream = STEPS[step_index]
		footsteps.pitch_scale = 1.0 + running * 0.08
		footsteps.play()
		step_index = (step_index + 1) % STEPS.size()
