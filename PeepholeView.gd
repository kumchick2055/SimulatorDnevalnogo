extends Camera

const SWITCH = 0.70
var active = false
var hole = null
var progress = 0.0
var leaving = false
var pan = Vector2.ZERO
var initial = Transform()
var approach = Transform()
var saved_light = false
var saved_hand = false

onready var player = get_parent()
onready var effect = $"../Effects/Lens"
onready var prompt = $"../Effects/Prompt"


func aim(hit):
	hole = null
	if hit and player.is_on_floor():
		var marker = hit.collider.get_parent().get_node_or_null("Peephole")
		if marker and marker.to_local(hit.position).length() < 0.135 and marker.to_local(player.camera.global_transform.origin).z > 0:
			hole = marker
	prompt.visible = hole != null


func enter():
	initial = player.camera.global_transform
	approach = hole.global_transform.translated(Vector3(0,0,0.117))
	global_transform = initial
	fov = player.camera.fov
	pan = Vector2.ZERO
	active = true
	leaving = false
	progress = 0.0
	saved_hand = player.camera.get_node("Hand").visible
	saved_light = player.flashlight.visible
	player.camera.get_node("Hand").hide()
	player.velocity = Vector3.ZERO
	player.blur.hide()
	prompt.hide()
	effect.show()
	make_current()
	$Sound.play()


func handle_input(event):
	if event.is_action_pressed("interact"):
		leaving = true
	elif event is InputEventMouseMotion and progress >= SWITCH and not leaving:
		pan -= event.relative * deg2rad(0.065 * player.sensitivity)
		pan.x = clamp(pan.x,-0.36,0.36)
		pan.y = clamp(pan.y,-0.24,0.24)


func _process(delta):
	if not active:
		return
	progress = move_toward(progress,0.0 if leaving else 1.0,delta * (1.45 if leaving else 1.0))
	var looking = progress >= SWITCH
	var fade = 1.0 - smoothstep(0.74,1.0,progress) if looking else smoothstep(0.49,0.67,progress)
	effect.material.set_shader_param("fade",fade)
	effect.material.set_shader_param("looking",looking)
	hole.get_node("Landing").visible = looking
	player.flashlight.visible = saved_light and not looking
	if looking:
		fov = 126.0
		global_transform = hole.get_node("Landing/View").global_transform * Transform(Basis(Vector3(pan.y,pan.x,0)),Vector3.ZERO)
	else:
		var t = smoothstep(0.0,0.56,progress)
		fov = lerp(player.camera.fov,53.0,t)
		global_transform = initial.interpolate_with(approach,t)
	if leaving and progress == 0.0:
		player.camera.make_current()
		player.camera.get_node("Hand").visible = saved_hand
		effect.hide()
		active = false
		hole = null
