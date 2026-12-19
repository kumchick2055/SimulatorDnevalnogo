extends KinematicBody

const WALK_SPEED = 4.5
const CROUCH_SPEED = 2.0
const CROUCH_DROP = 0.48
const CROUCH_TIME = 0.24
var crouch_progress = 0.0
var crouch = 0.0
const RUN_SPEED = 7.5
const GRAVITY = 20.0
const JUMP_SPEED = 6.0
const MIN_LANDING_SPEED = 2.0
const STEPS = [
	preload("res://audio/source/player/footsteps/tile1.wav"),
	preload("res://audio/source/player/footsteps/tile2.wav"),
	preload("res://audio/source/player/footsteps/tile3.wav"),
	preload("res://audio/source/player/footsteps/tile4.wav"),
]
const MAX_ROLL = 0.045
const LEAN_DISTANCE = 0.42
const LEAN_ROLL = PI * 13.0 / 180.0
const LEAN_TIME = 0.21
var lean = 0.0
var lean_right = false
var turn_roll = 0.0
var eye_shape = SphereShape.new()
var eye_query = PhysicsShapeQueryParameters.new()
const SEATED_YAW = PI * 105.0 / 180.0
var blink_wait = rand_range(5.0, 9.0)
var blink_time = 0.0
var blink_duration = 0.0

var sensitivity = 1.0
var invert_y = false
var motion_blur_enabled = true
var velocity = Vector3.ZERO
var step_phase = 0.75
var step_index = 0
var bob_strength = 0.0
var turn_motion = 0.0
var look_motion = Vector2.ZERO
var seat = null
var phone = null
var duty_sheet = null
var standing_position = Vector3.ZERO
var sitting = false
var seat_progress = 0.0
var start_yaw = 0.0
var start_pitch = 0.0
var drink_time = 0.0
var energy_cans = 0
var held_laundry = null
var holding_can = false
var can_lift = 0.0
var energy_left = 0.0
const DRINK_CLIP = preload("res://animations/Drinking.anim")
const DRINK_SPEED = 1.10
const CAN_DRAW_TIME = 0.26
const AWAKE_SECONDS = 1800.0
const REST_SECONDS = 1800.0
const SLEEP_RATE = 60.0
const DRINK_RESTORE = 0.35
var alertness = 2.0 / 3.0
var drowsiness = 0.0
var sleeping = false
var sleep_fade = 0.0
onready var clock = $"../Barracks/HallClocks"

onready var camera = $Camera
onready var rest_position = camera.translation
onready var standing_eye = rest_position.y
onready var capsule = $CollisionShape
onready var standing_height = capsule.shape.height
onready var standing_center = capsule.translation.y
onready var footsteps = $Footsteps
onready var landing = $Landing
onready var flashlight = $Flashlight
onready var blur = $Effects/TurnBlur
onready var peephole = $PeepholeView
onready var eyelids = $Effects/Blink
onready var grip = $DoorGrip


func _ready():
	clock.connect("time_advanced", self, "_advance_time")
	eye_shape.radius = 0.12
	eye_query.set_shape(eye_shape)
	eye_query.exclude = [get_rid()]
	eye_query.collision_mask = collision_mask


# Rebuild the upright rotation so repeated turns cannot accumulate scale
# error in the camera and the arm joints used for quaternion interpolation.
func turn_yaw(angle):
	transform.basis = Basis(Vector3.UP, rotation.y + angle)


func can_carry_laundry():
	return not held_laundry and not holding_can and drink_time == 0.0 and not phone and not duty_sheet and not grip.holding and not sleeping


func _unhandled_input(event):
	if duty_sheet:
		duty_sheet.handle_input(event)
		return
	if sleeping or sleep_fade > 0.0:
		return
	if phone and phone.focused():
		return
	if peephole.active:
		peephole.handle_input(event)
		return
	if held_laundry and event.is_action_pressed("use_item"):
		held_laundry.request_throw()
		get_tree().set_input_as_handled()
		return
	if not held_laundry and not phone and not grip.holding and drink_time == 0.0 and (not seat or (sitting and seat_progress == 1.0)):
		if event.is_action_pressed("energy_slot") and energy_cans > 0:
			holding_can = not holding_can
		elif holding_can and event.is_action_pressed("use_item"):
			holding_can = false
			energy_cans -= 1
			drink_time = DRINK_CLIP.length
			$Effects/Prompt.hide()
	if event.is_action_pressed("flashlight"):
		flashlight.toggle()
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if grip.holding:
			grip.move_handle(event.relative.y * sensitivity / 300.0)
			return
		if seat and seat_progress < 1.0:
			return
		var motion = event.relative * deg2rad(0.1 * sensitivity)
		if invert_y:
			motion.y = -motion.y
		if seat:
			var yaw = camera.rotation.y
			camera.rotation.y = clamp(yaw - motion.x, -SEATED_YAW, SEATED_YAW)
			motion.x = yaw - camera.rotation.y
		else:
			turn_yaw(-motion.x)
		turn_motion += motion.x
		var pitch = camera.rotation.x
		camera.rotation.x = clamp(pitch - motion.y, deg2rad(-89), deg2rad(89))
		look_motion += Vector2(motion.x, pitch - camera.rotation.x)


func _process(delta):
	if duty_sheet:
		eyelids.hide()
		blur.hide()
		return
	if peephole.active or (phone and phone.focused()):
		eyelids.hide()
		blink_time = 0.0
		return
	var fatigue = 1.0 - smoothstep(0.0, 0.34, alertness)
	drowsiness = move_toward(drowsiness, fatigue, delta / 0.85)
	_update_blink(delta)
	var sweep = (look_motion * (0.008 / max(delta, 0.001))).limit_length(0.065) if motion_blur_enabled else Vector2.ZERO
	look_motion = Vector2.ZERO
	blur.visible = (drowsiness > 0.0 or sweep.length_squared() > 0.000002) and sleep_fade < 1.0
	if blur.visible:
		blur.material.set_shader_param("sweep", sweep)
		blur.material.set_shader_param("fatigue", drowsiness)
	var target_roll = clamp(-turn_motion * 0.012 / max(delta, 0.001), -MAX_ROLL, MAX_ROLL)
	turn_motion = 0.0
	turn_roll = lerp(turn_roll, target_roll, 1.0 - exp(-10.0 * delta))

	var sway = cos(step_phase * PI) * 0.025
	var lift = -cos(step_phase * TAU) * 0.032
	camera.translation = rest_position + Vector3(sway, lift, 0) * bob_strength
	# Lean over the chest when looking down, staying inside the collision capsule.
	camera.translation.z -= 0.30 * smoothstep(0.0, deg2rad(77), -camera.rotation.x)
	camera.translation.y -= (0.46 - CROUCH_DROP * crouch) * smoothstep(0.0, 1.0, seat_progress)
	_update_lean(delta)
	camera.rotation.z = turn_roll - LEAN_ROLL * lean

	if grip.holding:
		grip.follow_view(delta)
	flashlight.update_pose(delta, Vector3(sway, lift, 0) * bob_strength)


func _update_lean(delta):
	var target = 0.0
	if not seat and not phone and not grip.holding:
		target = float(lean_right) - Input.get_action_strength("lean_left")
	lean = move_toward(lean, target, delta / LEAN_TIME)
	if lean == 0.0:
		return

	# Sweep from inside the capsule, even when turning or looking down mid-lean.
	var offset = camera.translation - rest_position
	offset += Vector3(LEAN_DISTANCE * lean, -0.11 * lean * lean, 0.0)
	eye_query.transform = Transform(Basis(), to_global(rest_position))
	var sweep = get_world().direct_space_state.cast_motion(eye_query, global_transform.basis * offset)
	var safe = sweep[0] if sweep.size() else 0.0
	camera.translation = rest_position + offset * safe
	lean *= safe


func _blink(duration):
	blink_duration = duration
	blink_time = duration
	blink_wait = rand_range(5.0, 9.0)


func _update_blink(delta):
	var closure = 0.0
	if sleeping or sleep_fade > 0.0:
		sleep_fade = move_toward(sleep_fade, 1.0 if sleeping else 0.0, delta / 0.46)
		closure = smoothstep(0.0, 1.0, sleep_fade)
	elif blink_time > 0.0:
		blink_time = max(0.0, blink_time - delta)
		var t = 1.0 - blink_time / blink_duration
		closure = smoothstep(0.0, 0.39, t) - smoothstep(0.53, 1.0, t)
	else:
		blink_wait -= delta
		if blink_wait <= 0.0:
			_blink(lerp(0.19, 0.48, drowsiness))
	eyelids.visible = closure > 0.0 or drowsiness > 0.0
	if eyelids.visible:
		eyelids.material.set_shader_param("closure", closure)
		eyelids.material.set_shader_param("droop", drowsiness)


func _advance_time(seconds):
	energy_left = max(0.0, energy_left - seconds)
	if sleeping:
		alertness = min(1.0, alertness + seconds / REST_SECONDS)
		if alertness >= 1.0:
			_set_sleep(false)
	else:
		alertness = max(0.0, alertness - seconds / AWAKE_SECONDS)


func _set_sleep(value):
	sleeping = value
	clock.rate = clock.BASE_RATE * (SLEEP_RATE if sleeping else 1.0)
	blink_time = 0.0
	blink_wait = rand_range(5.0, 9.0)
	$Effects/Prompt.hide()


func _physics_process(delta):
	_update_energy(delta)
	if duty_sheet:
		return
	# Decide what E does once per press, so passing a door mid-lean won't grab it.
	var use_pressed = Input.is_action_just_pressed("interact")
	if use_pressed or not Input.is_action_pressed("interact"):
		lean_right = false
	var rest_pressed = Input.is_action_just_pressed("sleep")
	if holding_can and (use_pressed or (seat and rest_pressed)):
		holding_can = false
		can_lift = 0.0
		$Camera/Can.hide()
		$HeldCan.hide()
	if sleeping or sleep_fade > 0.0:
		if sleeping and (rest_pressed or use_pressed):
			_set_sleep(false)
		return
	if peephole.active:
		return
	if grip.holding:
		_move(delta)
		return
	if phone:
		if use_pressed:
			phone.hang_up()
		if phone.focused() or seat:
			return
		_move(delta)
		return
	var eye = camera.global_transform
	var hit = get_world().direct_space_state.intersect_ray(eye.origin, eye.origin - eye.basis.z * 2.6, [self], 3, true, true)
	var at_phone = hit and hit.collider.is_in_group("telephone")
	var at_sheet = hit and hit.collider.is_in_group("duty_sheet")
	var leaf = hit.collider if hit and hit.collider.has_method("grip_pose") else null
	var locked_door = leaf and leaf.locked and leaf.handle_in_reach(global_transform.origin, grip.REACH)
	grip.aim(leaf if not seat and drink_time <= 0.0 and not holding_can else null)
	if seat:
		if drink_time > 0.0:
			return
		var settled = sitting and seat_progress == 1.0
		var can_dial = at_phone and settled
		var can_read = at_sheet and settled and hit.collider.in_reach(self)
		var can_sleep = settled and alertness < 0.995
		$Effects/Prompt.visible = settled
		if settled:
			var action = hit.collider.prompt() if can_dial or can_read else Settings.prompt("interact", "Встать")
			$Effects/Prompt.text = action + ("      " + Settings.prompt("sleep", "Задремать") if can_sleep else "")
		if can_sleep and rest_pressed:
			_set_sleep(true)
			return
		if use_pressed and sitting:
			if can_dial or can_read:
				hit.collider.interact(self)
				return
			sitting = false
		_update_seat(delta)
		return
	if at_phone and not hit.collider.in_reach(self):
		$Effects/Prompt.text = tr("Подойдите ближе к телефону")
		$Effects/Prompt.show()
		if use_pressed:
			lean_right = true
		_move(delta)
		return
	if at_sheet and not hit.collider.in_reach(self):
		$Effects/Prompt.text = tr("Подойдите ближе к листу")
		$Effects/Prompt.show()
		_move(delta)
		return
	if hit and hit.collider.is_in_group("drawer"):
		hit.collider = hit.collider.get_parent().get_parent()
	peephole.aim(hit)
	if hit and hit.collider.has_method("remove_laundry") and drink_time <= 0.0:
		if Input.is_action_just_pressed("laundry_remove"):
			hit.collider.remove_laundry(self)
	if hit and hit.collider.has_method("prompt"):
		$Effects/Prompt.text = hit.collider.prompt_for(self) if hit.collider.has_method("prompt_for") else hit.collider.prompt()
		$Effects/Prompt.visible = not $Effects/Prompt.text.empty()
	elif peephole.hole:
		$Effects/Prompt.text = Settings.prompt("interact", "Посмотреть в глазок")
	elif locked_door:
		$Effects/Prompt.text = Settings.prompt("interact", "Проверить ручку")
		$Effects/Prompt.show()
	elif hit and hit.collider.is_in_group("duty_chair") and is_on_floor():
		$Effects/Prompt.text = Settings.prompt("interact", "Сесть на стул")
		$Effects/Prompt.show()
	if drink_time > 0.0:
		$Effects/Prompt.hide()
		if use_pressed:
			lean_right = true
	elif use_pressed:
		if peephole.hole:
			peephole.enter()
			return
		if locked_door:
			leaf.try_locked()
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
			if phone or duty_sheet:
				return
		elif not grip.holding:
			lean_right = true
	_move(delta)


func _update_crouch(delta):
	var target = 1.0 if Input.is_action_pressed("crouch") else 0.0
	if target == crouch_progress:
		return
	# Sweeping the current capsule upward tests the full space needed to stand.
	if target == 0.0 and test_move(global_transform, Vector3.UP * CROUCH_DROP * crouch):
		return
	crouch_progress = move_toward(crouch_progress, target, delta / CROUCH_TIME)
	crouch = smoothstep(0.0, 1.0, crouch_progress)
	var drop = CROUCH_DROP * crouch
	capsule.shape.height = standing_height - drop
	capsule.translation.y = standing_center - drop * 0.5
	rest_position.y = standing_eye - drop


func _move(delta):
	_update_crouch(delta)
	var direction = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var run_speed = RUN_SPEED * (1.2 if energy_left > 0.0 else 1.0)
	run_speed = lerp(WALK_SPEED, run_speed, smoothstep(0.0, 0.20, alertness))
	var speed = run_speed if Input.is_action_pressed("sprint") else WALK_SPEED
	if crouch > 0.0:
		speed = lerp(WALK_SPEED, CROUCH_SPEED, crouch)
	var movement = transform.basis * Vector3(direction.x, 0, direction.y) * speed
	if phone:
		movement = phone.constrain(global_transform.origin, movement, delta)
	elif grip.holding:
		movement = grip.walk(direction,delta)
	velocity.x = movement.x
	velocity.z = movement.z
	velocity.y -= GRAVITY * delta
	if not phone and not grip.holding and crouch == 0.0 and is_on_floor() and Input.is_action_just_pressed("jump"):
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
		if impact > 0.3:
			$LandingImpact.volume_db = lerp(-23.0, -12.0, impact)
			$LandingImpact.play()
		# The landing replaces the first footfall.
		step_phase = 0.0
		return
	var travel = translation - start
	_update_steps(Vector2(travel.x, travel.z).length(), delta)


func _update_energy(delta):
	# A click during the draw waits for the can to reach the holding pose.
	if drink_time == 0.0 or drink_time == DRINK_CLIP.length:
		can_lift = move_toward(can_lift, 1.0 if holding_can or drink_time > 0.0 else 0.0, delta / CAN_DRAW_TIME)
	if drink_time > 0.0 and (can_lift == 1.0 or drink_time < DRINK_CLIP.length):
		if drink_time == DRINK_CLIP.length:
			$Drink.play()
		drink_time = max(0.0, drink_time - delta * DRINK_SPEED)
		can_lift = min(1.0, drink_time / (CAN_DRAW_TIME * DRINK_SPEED))
		if drink_time == 0.0:
			alertness = min(1.0, alertness + DRINK_RESTORE)
			energy_left = 30.0
	$Effects/Energy.visible = energy_left > 0 and not peephole.active and not sleeping
	if $Effects/Energy.visible:
		$Effects/Energy.text = tr("Бег +20%%   ·   %d с") % int(ceil(energy_left))


func _update_seat(delta):
	var settling = sitting and seat_progress < 1.0
	seat_progress = move_toward(seat_progress, 1.0 if sitting else 0.0, delta / 0.42)
	var blend = smoothstep(0.0, 1.0, seat_progress)
	global_transform.origin = standing_position.linear_interpolate(seat.global_transform.origin, blend)
	if settling:
		rotation.y = lerp_angle(start_yaw, seat.global_transform.basis.get_euler().y, blend)
		camera.rotation.x = lerp(start_pitch, deg2rad(-20), blend)
	if not sitting and seat_progress == 0.0:
		turn_yaw(camera.rotation.y)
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
	step_phase += distance / lerp(lerp(1.9, 2.25, running), 1.15, crouch)
	if floor(step_phase) != previous:
		step_phase = fmod(step_phase, 2.0)
		footsteps.stream = STEPS[step_index]
		footsteps.volume_db = 1.0 + 1.5 * running - 9.0 * crouch
		footsteps.pitch_scale = 1.0 + running * 0.08
		footsteps.play()
		step_index = (step_index + 1) % STEPS.size()

func save_state():
	return {
		"transform": global_transform, "camera_rotation": camera.rotation,
		"velocity": velocity, "crouch_progress": crouch_progress,
		"alertness": alertness, "energy_cans": energy_cans,
		"energy_left": energy_left, "holding_can": holding_can,
		"drink_time": drink_time, "can_lift": can_lift,
		"flashlight": flashlight.equipped, "flashlight_progress": flashlight.progress,
		"seat": str(get_parent().get_path_to(seat)) if is_instance_valid(seat) else "",
		"standing_position": standing_position, "sitting": sitting,
		"seat_progress": seat_progress, "start_yaw": start_yaw,
		"start_pitch": start_pitch, "sleeping": sleeping, "sleep_fade": sleep_fade
	}


func restore_state(data):
	global_transform = data.get("transform", global_transform)
	camera.rotation = data.get("camera_rotation", Vector3.ZERO)
	camera.rotation.z = 0.0
	velocity = data.get("velocity", Vector3.ZERO)
	crouch_progress = clamp(float(data.get("crouch_progress", 0.0)), 0.0, 1.0)
	crouch = smoothstep(0.0, 1.0, crouch_progress)
	var drop = CROUCH_DROP * crouch
	capsule.shape.height = standing_height - drop
	capsule.translation.y = standing_center - drop * 0.5
	rest_position.y = standing_eye - drop
	alertness = clamp(float(data.get("alertness", alertness)), 0.0, 1.0)
	energy_cans = max(0, int(data.get("energy_cans", 0)))
	energy_left = max(0.0, float(data.get("energy_left", 0.0)))
	holding_can = data.get("holding_can", false) and energy_cans > 0
	drink_time = clamp(float(data.get("drink_time", 0.0)), 0.0, DRINK_CLIP.length)
	can_lift = clamp(float(data.get("can_lift", 0.0)), 0.0, 1.0)
	var seat_path = str(data.get("seat", ""))
	seat = get_parent().get_node_or_null(NodePath(seat_path)) if not seat_path.empty() else null
	if seat:
		standing_position = data.get("standing_position", global_transform.origin)
		sitting = data.get("sitting", true)
		seat_progress = clamp(float(data.get("seat_progress", 1.0)), 0.0, 1.0)
		start_yaw = float(data.get("start_yaw", rotation.y))
		start_pitch = float(data.get("start_pitch", camera.rotation.x))
		_set_sleep(data.get("sleeping", false))
		sleep_fade = clamp(float(data.get("sleep_fade", 0.0)), 0.0, 1.0)
	else:
		turn_yaw(camera.rotation.y)
		camera.rotation.y = 0.0
	camera.translation = rest_position
	camera.translation.y -= (0.46 - CROUCH_DROP * crouch) * smoothstep(0.0, 1.0, seat_progress)
	camera.make_current()
	flashlight.equipped = data.get("flashlight", false)
	flashlight.progress = clamp(float(data.get("flashlight_progress", 0.0)), 0.0, 1.0)
	flashlight.visible = flashlight.progress >= flashlight.SWITCH_POINT
	flashlight.global_transform = camera.global_transform.translated(flashlight.LIGHT_OFFSET)
	flashlight.update_pose(0.0, Vector3.ZERO)
	drowsiness = 1.0 - smoothstep(0.0, 0.34, alertness)
