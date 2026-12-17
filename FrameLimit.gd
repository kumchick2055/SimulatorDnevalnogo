extends Timer


func _ready():
	connect("timeout", self, "_update_limit")
	_update_limit()


func _update_limit():
	var hz = OS.get_screen_refresh_rate(OS.current_screen)
	Engine.target_fps = int(round(hz)) if hz > 0 else 60
