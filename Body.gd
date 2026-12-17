extends Spatial

# Layer 3 is the complete reflection. Layer 5 adds the visible body to the FPS camera.
const REFLECTION = 4
const FIRST_PERSON = 16
const IDLE = preload("res://animations/Idle.anim")
const WALK = preload("res://animations/Walking.anim")
const RUN = preload("res://animations/Running.anim")
const JUMP = preload("res://animations/JumpingUp.anim")
const TAKEOFF = 16.0 / 30.0
var jumping = false
var jump_time = 0.0
var jump_weight = 0.0
var recovery = 0.0
var joints = []
var idle_time = 0.0
var move_weight = 0.0
var run_weight = 0.0
var cycle = 0.0

onready var player = get_parent()
var pendulum = 0.0
var speed = 0.0
var limbs = []
onready var torch_model = $"../HeldTorch"
onready var hand = find_node("RightHand", true, false)


func _ready():
	for i in range(IDLE.get_track_count()):
		var path = IDLE.track_get_path(i)
		assert(WALK.track_get_path(i) == path and RUN.track_get_path(i) == path)
		assert(JUMP.track_get_path(i) == path)
		joints.append(get_node(path))
	for part in [$Hips, $Hips/Spine, $Hips/Spine/Chest, $Hips/Bayonet]:
		part.layers = REFLECTION | FIRST_PERSON
	for side in ["Left", "Right"]:
		var nodes = []
		for part in ["Arm", "ForeArm", "UpLeg", "Leg", "Hand", "Foot"]:
			var segment = find_node(side + part, true, false)
			segment.layers = REFLECTION | FIRST_PERSON
			nodes.append(segment)
		limbs.append(nodes)
	for part in torch_model.get_children():
		if part is MeshInstance:
			part.layers = REFLECTION
	for piece in ["Sleeve", "Cuff", "Hem"]:
		torch_model.get_node(piece).hide()


func start_jump():
	jumping = true
	recovery = 0.0


func _update_jump(delta):
	if jumping and player.is_on_floor():
		jumping = false
		recovery = 0.18
	if jumping:
		# The clip ends at the apex. Unfold the legs as downward speed increases.
		var rise = clamp(player.velocity.y / player.JUMP_SPEED, -1.0, 1.0)
		var apex = 1.0 - abs(rise)
		var first = TAKEOFF - 0.10 if rise > 0 else TAKEOFF
		jump_time = lerp(first, JUMP.length, apex)
		jump_weight = move_toward(jump_weight, 1.0, delta / 0.09)
	elif recovery > 0:
		recovery = max(0.0, recovery - delta)
		var t = 1.0 - recovery / 0.18
		jump_time = TAKEOFF - 0.11 * sin(PI * t)
		jump_weight = 1.0 - smoothstep(0.16, 1.0, t)


func _locomotion(delta):
	_update_jump(delta)
	if player.seat_progress < 1.0:
		idle_time = fmod(idle_time + delta, IDLE.length)
	var velocity = player.velocity
	var travel = Vector2(velocity.x, velocity.z).length()
	var moving = travel > 0.2 and player.is_on_floor() and not player.seat and not player.peephole.active
	move_weight = move_toward(move_weight, 1.0 if moving else 0.0, delta * 6.0)
	if moving:
		run_weight = move_toward(run_weight, smoothstep(player.WALK_SPEED, player.RUN_SPEED, travel), delta * 5.0)
		cycle = player.step_phase * 0.5
	# Left heel strike falls at frame 8 of the walk and between 4 and 5 of the run.
	var walk_time = fmod(cycle + 7.0 / 25.0, 1.0) * WALK.length
	var run_time = fmod(cycle + 0.25, 1.0) * RUN.length
	var weight = smoothstep(0.0, 1.0, move_weight)
	for i in range(joints.size()):
		var pose = Transform()
		if weight < 1:
			pose = _sample(IDLE, i, idle_time)
		if weight > 0:
			var stride = _sample(RUN, i, run_time) if run_weight == 1 else _sample(WALK, i, walk_time)
			if run_weight > 0 and run_weight < 1:
				stride = stride.interpolate_with(_sample(RUN, i, run_time), run_weight)
			pose = stride if weight == 1 else pose.interpolate_with(stride, weight)
		if jump_weight > 0:
			pose = pose.interpolate_with(_sample(JUMP, i, jump_time), jump_weight)
		joints[i].transform = pose

	# Keep the running lean from putting the collar under the first-person camera.
	var look_down = smoothstep(0.55, 1.42, -player.camera.rotation.x)
	var lean = weight * lerp(0.08, 0.41, run_weight)
	$Hips/Spine.rotation.x -= look_down * lerp(lean, 0.24, jump_weight)


func _sample(clip, track, time):
	var key = clip.transform_track_interpolate(track, time)
	return Transform(Basis(key[1]), key[0])


func _reach_phone(parts, wrist, weight):
	# Solve the left elbow from the shoulder and the grip on the receiver.
	var shoulder = parts[0].global_transform.origin
	var reach = wrist - shoulder
	var axis = reach.normalized()
	var upper = parts[1].translation.length()
	var lower = parts[4].translation.length()
	var distance = clamp(reach.length(), abs(upper - lower) + 0.001, upper + lower - 0.001)
	var along = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var pole = global_transform.basis.xform(Vector3(0.35,-1,0.65))
	var outward = (pole - axis * pole.dot(axis)).normalized()
	var elbow = shoulder + axis * along + outward * sqrt(max(0.0, upper * upper - along * along))
	var normal = axis.cross(outward).normalized()
	for i in range(2):
		var x = (elbow - shoulder if i == 0 else wrist - elbow).normalized()
		var target = Basis(x, normal.cross(x), normal)
		parts[i].global_transform.basis = parts[i].global_transform.basis.slerp(target, weight)


func _process(delta):
	_locomotion(delta)
	var phase = player.step_phase * PI
	var strength = player.bob_strength
	var swing = sin(phase) * strength
	var seat = player.seat_progress
	$Hips.translation.y -= 0.46 * seat
	$Hips/Spine/Chest/Neck/Head.rotation.x -= player.camera.rotation.x * 0.57
	$Hips/Spine/Chest/Neck/Head.rotation.y += player.camera.rotation.y * 0.75
	for i in range(2):
		var s = 1 - i * 2
		var parts = limbs[i]
		var torch = player.flashlight.progress if i == 1 else 0.0
		var drink = 1.0 if i == 0 and player.drink_time > 0 else 0.0
		var call = player.phone if i == 0 else null
		var hold = max(torch, drink)
		# The close-up flashlight hand and can are already attached to the camera.
		var layers = REFLECTION if hold > 0 or call else REFLECTION | FIRST_PERSON
		parts[0].layers = layers
		parts[1].layers = layers
		parts[4].layers = layers
		if i == 0:
			parts[4].visible = not call or call.lift < 0.68
		if call:
			_reach_phone(parts, call.get_node("Receiver/Hand/Wrist").global_transform.origin, smoothstep(0.0,0.68,call.lift))
		elif torch > 0:
			# Follow the beam with the forearm, leaving the wrist free to bend.
			var upper = global_transform.basis * Basis(Vector3(-0.25, 0, 1.37))
			var aim = player.flashlight.global_transform.basis
			var forearm = aim * Basis(Vector3.RIGHT, 0.28) * Basis(Vector3.UP, -PI / 2)
			parts[0].global_transform.basis = parts[0].global_transform.basis.slerp(upper, torch)
			parts[1].global_transform.basis = parts[1].global_transform.basis.slerp(forearm, torch)
		elif drink > 0:
			parts[0].transform.basis = parts[0].transform.basis.slerp(Basis(Vector3(-0.4,0,-s * 1.40)), hold)
			parts[1].transform.basis = Basis(Vector3.UP, -2.21)
		if seat > 0:
			parts[2].transform.basis = parts[2].transform.basis.slerp(Basis(Vector3.RIGHT, -1.53), seat)
			parts[3].transform.basis = parts[3].transform.basis.slerp(Basis(Vector3.RIGHT, 1.53), seat)
			parts[5].transform.basis = parts[5].transform.basis.slerp(Basis(), seat)
	# A damped hinge lets the sheath keep swinging after a stop.
	var target = -0.15 - 0.27 * swing - 1.18 * seat
	var equipped = player.flashlight.progress > 0.0
	hand.visible = not equipped
	torch_model.visible = equipped
	if equipped:
		# Anchor the closed grip at the animated forearm instead of the flat hand.
		var aim = player.flashlight.global_transform.basis
		var draw = smoothstep(0.0, 0.92, player.flashlight.progress)
		var orientation = aim * Basis(Vector3.RIGHT, -0.9 * (1.0 - draw))
		var wrist = hand.global_transform.origin
		torch_model.global_transform = Transform(orientation, wrist - orientation.xform(torch_model.get_node("Wrist").translation))
		torch_model.get_node("Thumb").rotation = player.camera.get_node("Hand/Thumb").rotation
		torch_model.get_node("Switch").translation.y = player.camera.get_node("Hand/Switch").translation.y
	var steps = max(1, int(ceil(delta * 90)))
	var dt = delta / steps
	for i in range(steps):
		speed += ((target - pendulum) * 128.0 - 8.5 * speed) * dt
		pendulum += speed * dt
	$Hips/Bayonet.rotation = Vector3(pendulum, 0, 0.12 + 0.08 * swing)
