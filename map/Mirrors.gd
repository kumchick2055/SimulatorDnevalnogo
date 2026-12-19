extends Spatial

export var hall = false
onready var player = get_node_or_null("../../Player")
onready var view = $Reflection
onready var cam = $Reflection/Camera
onready var glass = $Mirror1/Glass.material_override


func _ready():
	if not player:
		set_process(false)
		return
	glass.set_shader_param("reflection", view.get_texture())
	glass.set_shader_param("center", global_transform.origin)
	glass.set_shader_param("tangent", -global_transform.basis.x.normalized())
	cam.look_at(cam.global_transform.origin + global_transform.basis.z, Vector3.UP)


func _process(_delta):
	var eye = player.camera.global_transform
	var normal = global_transform.basis.z.normalized()
	var offset = eye.origin - global_transform.origin
	var dist = offset.dot(normal)
	var lateral = offset.dot(-global_transform.basis.x.normalized())
	var outside = abs(lateral) > 8.0 if hall else eye.origin.z > -2.13 or eye.origin.z < -8.6
	if dist < 0.05 or dist > 6.25 or outside or player.peephole.active or eye.basis.z.dot(normal) < -0.7:
		view.render_target_update_mode = Viewport.UPDATE_DISABLED
		return
	$Fill.light_energy = 0.85 if hall or player.flashlight.visible else 0.19
	view.render_target_update_mode = Viewport.UPDATE_ALWAYS
	cam.global_transform.origin = eye.origin - normal * (2 * dist)
	cam.set_frustum(glass.get_shader_param("extent").y, Vector2(-lateral,-offset.y), dist, 220.0)
