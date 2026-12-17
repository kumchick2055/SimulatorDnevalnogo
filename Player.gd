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
const SEATED_YAW = PI * 105.0 / 180.0
var blink_wait = rand_range(5.0, 9.0)
var blink_time = 0.0
var blink_duration = 0.0

var sensitivity = 1.0
var velocity = Vector3.ZERO
var step_phase = 0.75
var step_index = 0
var bob_strength = 0.0
var turn_motion = 0.0
var look_motion = Vector2.ZERO
var seat = null
var phone = null
var standing_position = Vector3.ZERO
var sitting = false
var seat_progress = 0.0
var start_yaw = 0.0
var start_pitch = 0.0
var drink_time = 0.0
var energy_left = 0.0

onready var camera = $Camera
onready var rest_position = camera.translation
onready var footsteps = $Footsteps
onready var landing = $Landing
onready var flashlight = $Flashlight
onready var blur = $Effects/TurnBlur
onready var peephole = $PeepholeView
onready var eyelids = $Effects/Blink


func _unhandled_input(event):
	if phone and phone.focused():
		return
	if peephole.active:
		peephole.handle_input(event)
		return
	if event.is_action_pressed("flashlight"):
		flashlight.toggle()
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if seat and seat_progress < 1.0:
			return
		var motion = event.relative * deg2rad(0.1 * sensitivity)
		if seat:
			var yaw = camera.rotation.y
			camera.rotation.y = clamp(yaw - motion.x, -SEATED_YAW, SEATED_YAW)
			motion.x = yaw - camera.rotation.y
		else:
			rotate_y(-motion.x)
		turn_motion += motion.x
		var pitch = camera.rotation.x
		camera.rotation.x = clamp(pitch - motion.y, deg2rad(-89), deg2rad(89))
		look_motion += Vector2(motion.x, pitch - camera.rotation.x)


func _process(delta):
	if peephole.active or (phone and phone.focused()):
		eyelids.hide()
		blink_time = 0.0
		return
	_update_blink(delta)
	var sweep = (look_motion * (0.008 / max(delta, 0.001))).limit_length(0.065)
	look_motion = Vector2.ZERO
	blur.visible = sweep.length_squared() > 0.000002
	if blur.visible:
		blur.material.set_shader_param("sweep", sweep)
	var target_roll = clamp(-turn_motion * 0.012 / max(delta, 0.001), -MAX_ROLL, MAX_ROLL)
	turn_motion = 0.0
	camera.rotation.z = lerp(camera.rotation.z, target_roll, 1.0 - exp(-10.0 * delta))

	var sway = cos(step_phase * PI) * 0.025
	var lift = -cos(step_phase * TAU) * 0.032
	camera.translation = rest_position + Vector3(sway, lift, 0) * bob_strength
	# Lean over the chest when looking down, staying inside the collision capsule.
	camera.translation.z -= 0.30 * smoothstep(0.0, deg2rad(77), -camera.rotation.x)
	camera.translation.y -= 0.46 * smoothstep(0.0, 1.0, seat_progress)

	flashlight.update_pose(delta, Vector3(sway, lift, 0) * bob_strength)


func _blink(duration):
	blink_duration = duration
	blink_time = duration
	blink_wait = rand_range(5.0, 9.0)


func _update_blink(delta):
	if blink_time <= 0.0:
		blink_wait -= delta
		if blink_wait > 0.0:
			return
		_blink(0.19)
	blink_time = max(0.0, blink_time - delta)
	eyelids.visible = blink_time > 0.0
	var t = 1.0 - blink_time / blink_duration
	var closure = smoothstep(0.0, 0.39, t) - smoothstep(0.53, 1.0, t)
	eyelids.material.set_shader_param("closure", closure)


func _physics_process(delta):
	_update_energy(delta)
	if peephole.active:
		return
	if phone:
		if Input.is_action_just_pressed("interact"):
			phone.hang_up()
		if phone.focused() or seat:
			return
		_move(delta)
		return
	var eye = camera.global_transform
	var hit = get_world().direct_space_state.intersect_ray(eye.origin, eye.origin - eye.basis.z * 2.6, [self], 3, true, true)
	var at_phone = hit and hit.collider.is_in_group("telephone")
	if seat:
		var can_dial = at_phone and sitting and seat_progress == 1.0
		$Effects/Prompt.visible = can_dial
		if can_dial:
			$Effects/Prompt.text = hit.collider.prompt()
		if Input.is_action_just_pressed("interact") and sitting:
			if can_dial:
				hit.collider.interact(self)
				return
			sitting = false
		_update_seat(delta)
		return
	if at_phone and not hit.collider.in_reach(self):
		$Effects/Prompt.text = "Подойдите ближе к телефону"
		$Effects/Prompt.show()
		_move(delta)
		return
	if hit and hit.collider.is_in_group("drawer"):
		hit.collider = hit.collider.get_parent().get_parent()
	peephole.aim(hit)
	if hit and hit.collider.has_method("prompt"):
		$Effects/Prompt.text = hit.collider.prompt()
		$Effects/Prompt.visible = not $Effects/Prompt.text.empty()
	elif peephole.hole:
		$Effects/Prompt.text = "E   Посмотреть в глазок"
	if drink_time > 0.0:
		$Effects/Prompt.hide()
	elif Input.is_action_just_pressed("interact"):
		if peephole.hole:
			peephole.enter()
			return
		if hit and hit.collider.is_in_group("duty_chair") and is_on_floor():
			seat = hit.collider
			standing_position = global_transform.origin
			start_yaw = rotation.y
			start_pitch = camera.rotation.x
			sitting = true
			_blink(0.42)
			velocity = Vector3.ZERO
			bob_strength = 0.0
			step_phase = 0.75
			return
		if hit and hit.collider.has_method("interact"):
			hit.collider.interact(self)
			if phone:
				return
	_move(delta)


func _move(delta):
	var direction = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var run_speed = RUN_SPEED * (1.2 if energy_left > 0.0 else 1.0)
	var speed = run_speed if Input.is_action_pressed("sprint") else WALK_SPEED
	var movement = transform.basis * Vector3(direction.x, 0, direction.y) * speed
	if phone:
		movement = phone.constrain(global_transform.origin, movement, delta)
	velocity.x = movement.x
	velocity.z = movement.z
	velocity.y -= GRAVITY * delta
	if not phone and is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_SPEED
		$Body.start_jump()
	var start = translation
	var was_grounded = is_on_floor()
	var fall_speed = -velocity.y
	velocity = move_and_slide(velocity, Vector3.UP)
	if phone and phone.horizontal_offset(global_transform.origin).length() > phone.REACH + 0.001:
		# Collision sliding can deflect a tangential step outside the cord radius.
		translation.x = start.x
		translation.z = start.z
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


func drink_energy():
	drink_time = 1.8
	$Effects/Prompt.hide()
	$Drink.play()


func _update_energy(delta):
	energy_left = max(0.0, energy_left - delta)
	if drink_time > 0.0:
		drink_time = max(0.0, drink_time - delta)
		var t = 1.8 - drink_time
		var lift = smoothstep(0.0, 0.46, t) - smoothstep(1.38, 1.8, t)
		var tilt = smoothstep(0.37, 0.84, t) - smoothstep(1.25, 1.59, t)
		$Camera/Can.visible = drink_time > 0.0
		$Camera/Can.translation = Vector3(-0.15 + 0.095 * lift, -0.37 + 0.27 * lift, -0.32 + 0.16 * tilt)
		$Camera/Can.rotation_degrees = Vector3(103 * tilt, 0, -13)
		if drink_time == 0.0:
			energy_left = 30.0
	$Effects/Energy.visible = energy_left > 0 and not peephole.active
	if $Effects/Energy.visible:
		$Effects/Energy.text = "Бег +20%%   ·   %d с" % int(ceil(energy_left))


func _update_seat(delta):
	var settling = sitting and seat_progress < 1.0
	seat_progress = move_toward(seat_progress, 1.0 if sitting else 0.0, delta / 0.42)
	var blend = smoothstep(0.0, 1.0, seat_progress)
	global_transform.origin = standing_position.linear_interpolate(seat.global_transform.origin, blend)
	if settling:
		rotation.y = lerp_angle(start_yaw, seat.global_transform.basis.get_euler().y, blend)
		camera.rotation.x = lerp(start_pitch, deg2rad(-20), blend)
	if not sitting and seat_progress == 0.0:
		rotate_y(camera.rotation.y)
		camera.rotation.y = 0.0
		seat = null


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
