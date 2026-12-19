extends RigidBody

enum { ON_SURFACE, HELD, THROWN, IN_DRUM }
const HOLD_OFFSET = Vector3(0.0, -0.22, -0.70)
const THROW_SPEED = 5.2
const IMPACT_SOUNDS = [
	preload("res://audio/source/physics/body/body_medium_impact_soft1.wav"),
	preload("res://audio/source/physics/body/body_medium_impact_soft2.wav"),
	preload("res://audio/source/physics/body/body_medium_impact_soft3.wav")
]

var state = ON_SURFACE
var carrier = null
var throw_requested = false
var safe_fraction = 1.0
var stored_target = Transform()
var last_speed = 0.0
var sound_cooldown = 0.0


func _ready():
	connect("body_entered", self, "_impact")
	set_process(false)
	set_physics_process(false)


func prompt():
	return Settings.prompt("interact", "Взять вещь") if state != IN_DRUM else ""


func prompt_for(player):
	return Settings.prompt("use_item", "Бросить вещь") if player.held_laundry else prompt()


func interact(player):
	if state != IN_DRUM and state != HELD:
		pick_up(player)


func pick_up(player):
	if not player.can_carry_laundry():
		return false
	state = HELD
	carrier = player
	player.held_laundry = self
	throw_requested = false
	mode = MODE_KINEMATIC
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	add_collision_exception_with(player)
	$Rustle.play()
	set_process(true)
	set_physics_process(true)
	return true


func request_throw():
	if state == HELD:
		throw_requested = true


func _process(delta):
	if state == HELD and is_instance_valid(carrier):
		var eye = carrier.camera.global_transform
		var target = eye.xform(HOLD_OFFSET * safe_fraction)
		var weight = 1.0 - exp(-13.0 * delta)
		var pose = global_transform
		pose.origin = pose.origin.linear_interpolate(target, weight)
		pose.basis = pose.basis.orthonormalized().slerp(eye.basis.orthonormalized(), weight)
		global_transform = pose
	elif state == IN_DRUM:
		global_transform = global_transform.interpolate_with(stored_target, 1.0 - exp(-15.0 * delta))
		if global_transform.origin.distance_to(stored_target.origin) < 0.005:
			global_transform = stored_target
			set_process(false)


func _physics_process(delta):
	if state == HELD and is_instance_valid(carrier):
		var eye = carrier.camera.global_transform
		var aim = eye.xform(HOLD_OFFSET)
		var hit = get_world().direct_space_state.intersect_ray(eye.origin, aim, [self, carrier], 3)
		safe_fraction = 1.0
		if hit:
			safe_fraction = clamp((eye.origin.distance_to(hit.position) - 0.14) / HOLD_OFFSET.length(), 0.27, 1.0)
		if throw_requested:
			_throw()
	elif state == THROWN:
		last_speed = linear_velocity.length()
		sound_cooldown = max(0.0, sound_cooldown - delta)


func _throw():
	var player = carrier
	var eye = player.camera.global_transform
	var forward = -eye.basis.z.normalized()
	var space = get_world().direct_space_state
	var hit = space.intersect_ray(eye.origin, eye.origin + forward * 7.0, [self, player], 3)
	var obstruction = space.intersect_ray(eye.origin, global_transform.origin, [self, player], 3)
	if obstruction:
		global_transform.origin = eye.xform(HOLD_OFFSET * safe_fraction)
	var target = hit.position if hit else eye.origin + forward * 7.0
	var direction = (target - global_transform.origin).normalized()
	if direction.dot(forward) < 0.1:
		direction = forward
	var velocity = direction * THROW_SPEED + Vector3.UP * 0.6
	var drum_target = null
	if hit and hit.collider.has_method("drum_aim_point"):
		drum_target = hit.collider.drum_aim_point(eye.origin, forward)
	if drum_target != null:
		var travel = clamp(global_transform.origin.distance_to(drum_target) / THROW_SPEED, 0.16, 0.65)
		var gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
		velocity = (drum_target - global_transform.origin) / travel + Vector3.UP * gravity * travel * 0.5
	state = THROWN
	throw_requested = false
	carrier = null
	player.held_laundry = null
	mode = MODE_RIGID
	collision_layer = 2
	collision_mask = 3
	sleeping = false
	linear_velocity = velocity
	last_speed = velocity.length()
	sound_cooldown = 0.0
	angular_velocity = Vector3(0.6, 0.4, -0.35) if drum_target != null else Vector3(2.1, 1.4, -2.0)
	set_process(false)


func is_thrown():
	return state == THROWN


func store_in_drum(pose):
	if state != THROWN:
		return false
	state = IN_DRUM
	mode = MODE_KINEMATIC
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	stored_target = pose
	set_physics_process(false)
	set_process(true)
	return true


func _impact(_body):
	if state != THROWN or sound_cooldown > 0.0 or last_speed < 0.75:
		return
	sound_cooldown = 0.20
	$Impact.stream = IMPACT_SOUNDS[randi() % IMPACT_SOUNDS.size()]
	$Impact.unit_db = lerp(-19.0, -7.0, clamp(last_speed / 6.0, 0.0, 1.0))
	$Impact.pitch_scale = rand_range(0.94, 1.08)
	$Impact.play()

func save_state():
	return {
		"state": state, "transform": global_transform,
		"linear_velocity": linear_velocity, "angular_velocity": angular_velocity,
		"stored_target": stored_target, "sleeping": sleeping
	}


func restore_state(data, player):
	state = int(data.get("state", ON_SURFACE))
	global_transform = data.get("transform", global_transform)
	stored_target = data.get("stored_target", global_transform)
	carrier = null
	throw_requested = false
	if state == HELD or state == IN_DRUM:
		mode = MODE_KINEMATIC
		collision_layer = 0
		collision_mask = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		if state == HELD:
			carrier = player
			player.held_laundry = self
			add_collision_exception_with(player)
		else:
			global_transform = stored_target
		set_process(state == HELD)
		set_physics_process(state == HELD)
	else:
		mode = MODE_RIGID if state == THROWN else MODE_STATIC
		collision_layer = 2
		collision_mask = 3
		linear_velocity = data.get("linear_velocity", Vector3.ZERO)
		angular_velocity = data.get("angular_velocity", Vector3.ZERO)
		sleeping = data.get("sleeping", false)
		set_process(false)
		set_physics_process(state == THROWN)
