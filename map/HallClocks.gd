extends Spatial

signal time_advanced(seconds)

# Game seconds per real second. Physics and input stay in real time.
const BASE_RATE = 10.0
var rate = BASE_RATE
var elapsed = 0.0
var time_text = "01:00"
onready var display = $Entrance/Face.mesh.material


func _ready():
	_refresh()


func _physics_process(delta):
	var previous = _whole_seconds()
	var seconds = delta * rate
	elapsed += seconds
	if _whole_seconds() != previous:
		_refresh()
	emit_signal("time_advanced", seconds)


func _whole_seconds():
	# Six 1/60 s ticks at 10x can sum to just under a whole second.
	return int(elapsed + 0.000001)


func _refresh():
	var seconds = (3600 + _whole_seconds()) % 86400
	time_text = "%02d:%02d" % [seconds / 3600, (seconds / 60) % 60]
	display.set_shader_param("clock_time", Vector3(seconds / 3600, (seconds / 60) % 60, seconds % 60))

