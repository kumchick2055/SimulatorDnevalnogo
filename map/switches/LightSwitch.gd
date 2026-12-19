extends StaticBody

export(NodePath) var light_path
export(NodePath) var fixture_path
export(String) var room_name = ""
var enabled = true
onready var light = get_node(light_path)
onready var fixture = get_node(fixture_path)
onready var lit_material = fixture.mesh.surface_get_material(1)
onready var off_material = SpatialMaterial.new()


func _ready():
	off_material.albedo_color = Color(0.48, 0.52, 0.55)
	enabled = light.visible
	$Caption.text = room_name
	_update_light()


func prompt():
	return Settings.prompt("interact", "Выключить свет" if enabled else "Включить свет") + " · " + tr(room_name)


func interact(_player):
	enabled = not enabled
	_update_light()
	$Click.pitch_scale = 1.0 if enabled else 0.93
	$Click.play()


func _update_light():
	light.visible = enabled
	fixture.set_surface_material(1, lit_material if enabled else off_material)
	$Rocker.rotation_degrees.x = 0.0 if enabled else -16.0

func save_state():
	return {"enabled": enabled}


func restore_state(data, _player):
	enabled = data.get("enabled", enabled)
	_update_light()
