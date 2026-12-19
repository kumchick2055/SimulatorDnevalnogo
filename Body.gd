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
const HOLD_CAN = preload("res://animations/EnergyHold.anim")
var hold_time = 0.0
var drink_joints = []
onready var view_can = $"../Camera/Can"
onready var held_can = $"../HeldCan"
onready var head = $Hips/Spine/Chest/Neck/Head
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
	# Both FBX cuts end with a head-relative and a first-person prop track.
	for i in range(HOLD_CAN.get_track_count()-2):
		assert(HOLD_CAN.track_get_path(i) == player.DRINK_CLIP.track_get_path(i))
		drink_joints.append(get_node(HOLD_CAN.track_get_path(i)))
	view_can.get_node("Sleeve").mesh = limbs[0][1].mesh
	for prop in [view_can,held_can]:
		for mesh in [prop,prop.get_node("Grip/Thumb")] + prop.get_children():
			if mesh is MeshInstance:
				mesh.layers = REFLECTION if prop == held_can else 2
				mesh.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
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


func _aim_joint(joint, target, weight):
	var start = joint.global_transform.basis.orthonormalized()
	joint.global_transform.basis = start.slerp(target.orthonormalized(), weight)


func _can_pose(delta):
	var blend = smoothstep(0.0,1.0,player.can_lift)
	view_can.visible = blend > 0.0
	held_can.visible = blend > 0.0
	if blend == 0.0:
		hold_time = 0.0
		return 1.0
	var sip = player.DRINK_CLIP
	var time = sip.length - player.drink_time if player.drink_time > 0.0 else 0.0
	var crossfade = smoothstep(0.0,0.16,time)
	if crossfade < 1.0:
		hold_time = fmod(hold_time + delta, HOLD_CAN.length)
	for i in range(HOLD_CAN.get_track_count()):
		var pose = _sample(HOLD_CAN,i,hold_time)
		if crossfade > 0.0:
			pose = pose.interpolate_with(_sample(sip,i,time),crossfade)
		if i < drink_joints.size():
			var joint = drink_joints[i]
			joint.transform = joint.transform.interpolate_with(pose,blend)
		elif i == drink_joints.size():
			held_can.global_transform = head.global_transform * pose
		else:
			pose.origin.y -= (1.0-blend)*0.31
			view_can.transform = pose

	# The view model uses the uniform sleeve and the same wrist socket as the mirror.
	var sleeve = view_can.get_node("Sleeve")
	var wrist = view_can.get_node("Grip/Wrist").global_transform.origin
	var x = player.camera.global_transform.basis.xform(Vector3(0.38,0.68,-0.63)).normalized()
	var z = x.cross(player.camera.global_transform.basis.y).normalized()
	sleeve.global_transform = Transform(Basis(x,z.cross(x),z),wrist - x*(limbs[0][4].translation.x - 0.012))
	# Let the clip drive the neck at lip contact without steering the actual camera.
	return 1.0 - smoothstep(0.0,0.5,time) * smoothstep(0.0,0.62,player.drink_time)


func _align_can(parts):
	# Preserve the recorded elbow plane while correcting the grip for the shorter can.
	var socket = held_can.get_node("Grip/Wrist").global_transform.origin
	var wrist = parts[4].global_transform.origin.linear_interpolate(socket,smoothstep(0.0,1.0,player.can_lift))
	var elbow = parts[1].global_transform.origin
	var shoulder = parts[0].global_transform.origin
	var reach = wrist - shoulder
	var axis = reach.normalized()
	var a = parts[1].translation.length()
	var b = parts[4].translation.length()
	var d = clamp(reach.length(),abs(a-b)+0.001,a+b-0.001)
	var along = (a*a-b*b+d*d)/(2.0*d)
	var pole = (elbow-shoulder).slide(axis).normalized()
	var goal = shoulder+axis*along+pole*sqrt(max(0.0,a*a-along*along))
	for i in range(2):
		var start = parts[i].global_transform.origin
		var from = (parts[1] if i==0 else parts[4]).global_transform.origin - start
		var to = (goal if i==0 else wrist)-start
		var normal = from.cross(to)
		if normal.length_squared()>0.00000001:
			parts[i].global_rotate(normal.normalized(),from.angle_to(to))
	held_can.global_translate(parts[4].global_transform.origin-socket)


func _reach_left(parts, wrist, weight, extend = false):
	# Solve the elbow from the shoulder and wrist positions.
	var shoulder = parts[0].global_transform.origin
	var reach = wrist - shoulder
	var axis = reach.normalized()
	var upper = parts[1].translation.length()
	var lower = parts[4].translation.length()
	var stretch = max(1.0, reach.length() / (upper + lower - 0.002)) if extend else 1.0
	upper *= stretch
	lower *= stretch
	var distance = clamp(reach.length(), abs(upper - lower) + 0.001, upper + lower - 0.001)
	var along = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var pole = global_transform.basis.xform(Vector3(0.35,-1,0.65))
	var outward = (pole - axis * pole.dot(axis)).normalized()
	var elbow = shoulder + axis * along + outward * sqrt(max(0.0, upper * upper - along * along))
	var normal = axis.cross(outward).normalized()
	for i in range(2):
		var x = (elbow - shoulder if i == 0 else wrist - elbow).normalized()
		var target = Basis(x, normal.cross(x), normal)
		_aim_joint(parts[i], target, weight)
	if extend:
		var factor = lerp(1.0, stretch, weight)
		var forearm = parts[1].global_transform.basis
		parts[0].scale.x = factor
		forearm.x *= factor
		parts[1].global_transform.basis = forearm


func _bend_leg(parts, shift, amount, side):
	# Keep the animated ankle in place and solve the knee in front of the hip.
	var hip = parts[2].global_transform.origin
	var ankle = parts[5].global_transform.origin - shift
	var boot = parts[5].global_transform.basis
	var upper = parts[3].translation.length()
	var lower = parts[5].translation.length()
	var axis = (ankle - hip).normalized()
	var distance = clamp(hip.distance_to(ankle), abs(upper-lower)+0.001, upper+lower-0.001)
	var along = (upper*upper - lower*lower + distance*distance) / (2.0*distance)
	var pole = global_transform.basis.xform(Vector3(side * 0.30, 0, 1))
	var knee = hip + axis*along + pole.slide(axis).normalized()*sqrt(max(0.0, upper*upper-along*along))
	var weight = smoothstep(0.0, 0.14, amount)
	for i in [2,3]:
		var bone = parts[i]
		var end = parts[3] if i == 2 else parts[5]
		var direction = end.global_transform.origin - bone.global_transform.origin
		var goal = (knee if i == 2 else ankle) - bone.global_transform.origin
		var turn_axis = direction.cross(goal)
		if turn_axis.length_squared() > 0.00000001:
			bone.global_rotate(turn_axis.normalized(), direction.angle_to(goal)*weight)
	parts[5].global_transform.basis = boot


func _process(delta):
	_locomotion(delta)
	var phase = player.step_phase * PI
	var strength = player.bob_strength
	var swing = sin(phase) * strength
	var seat = player.seat_progress
	$Hips.translation.y -= 0.46 * seat
	var crouch = player.crouch * (1.0 - seat)
	if crouch > 0.0:
		var shift = Vector3(0, -player.CROUCH_DROP, -0.11) * crouch
		$Hips.translation += shift
		$Hips/Spine.rotation.x += 0.18 * crouch
		for i in range(2):
			_bend_leg(limbs[i], global_transform.basis.xform(shift), crouch, 1 - i*2)
	if player.lean != 0.0:
		# Bend above the hips and keep the reflected head level with the view.
		var axis = player.global_transform.basis.z
		var bend = 0.59 * player.lean
		$Hips/Spine.global_rotate(axis, -bend)
		$Hips/Spine/Chest/Neck.global_rotate(axis, bend - player.LEAN_ROLL * player.lean)
	var look = _can_pose(delta)
	head.rotation.x -= player.camera.rotation.x * 0.57 * look
	head.rotation.y += player.camera.rotation.y * 0.75 * look
	for i in range(2):
		var s = 1 - i * 2
		var parts = limbs[i]
		var torch = player.flashlight.progress if i == 1 else 0.0
		var can = i == 0 and player.can_lift > 0.0
		var call = player.phone if i == 0 else null
		var layers = REFLECTION if torch > 0 or call or can else REFLECTION | FIRST_PERSON
		parts[0].layers = layers
		parts[1].layers = layers
		parts[4].layers = layers
		var grip = player.grip
		if crouch > 0.0 and not can:
			# Keep the relaxed hands above the knees. Item poses take priority below.
			var axis = player.global_transform.basis
			parts[0].global_rotate(axis.z, -s * 0.22 * crouch)
			parts[0].global_rotate(axis.x, 0.46 * crouch)
			parts[1].global_rotate(axis.x, 1.03 * crouch)
			parts[1].global_rotate(axis.y, -s * 0.52 * crouch)
		if i == 0:
			grip.get_node("Hand").visible = grip.reach >= 0.91 and not call and not can
			parts[4].visible = not can and (not call or call.lift < 0.68) and not grip.get_node("Hand").visible
		if call:
			_reach_left(parts, call.get_node("Receiver/Hand/Wrist").global_transform.origin, smoothstep(0.0,0.68,call.lift))
		elif can:
			_align_can(parts)
		elif i == 0 and grip.reach > 0:
			_reach_left(parts, grip.get_node("Hand/Wrist").global_transform.origin, smoothstep(0.0,0.91,grip.reach), true)
		elif torch > 0:
			# Follow the beam with the forearm, leaving the wrist free to bend.
			var upper = global_transform.basis * Basis(Vector3(-0.25, 0, 1.37))
			var aim = player.flashlight.global_transform.basis
			var forearm = aim * Basis(Vector3.RIGHT, 0.28) * Basis(Vector3.UP, -PI / 2)
			_aim_joint(parts[0], upper, torch)
			_aim_joint(parts[1], forearm, torch)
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
