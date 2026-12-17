extends Spatial

# A single material keeps the displays synchronized, including after a pause.
var elapsed = 0.0
onready var display = $Entrance/Face.mesh.material


func _ready():
	_refresh()


func _process(delta):
	var previous = int(elapsed)
	elapsed += delta
	if int(elapsed) != previous:
		_refresh()


func _refresh():
	var seconds = (3600 + int(elapsed)) % 86400
	display.set_shader_param("clock_time", Vector3(seconds / 3600, (seconds / 60) % 60, seconds % 60))

