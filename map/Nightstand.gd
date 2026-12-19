extends StaticBody

export var stocked = false
var opened = false
var slide = 0.0


func _ready():
	$Drawer/Can.visible = stocked
	set_physics_process(false)


func prompt():
	if not opened:
		return "E   Открыть тумбочку"
	if slide < 1.0:
		return ""
	if stocked:
		return "E   Забрать энергетик"
	return "E   Закрыть тумбочку"


func interact(player):
	if opened and stocked:
		if slide == 1.0:
			stocked = false
			$Drawer/Can.hide()
			player.energy_cans += 1
		return
	opened = not opened
	$Slide.pitch_scale = 1.0 if opened else 0.88
	$Slide.play()
	set_physics_process(true)


func _physics_process(delta):
	var target = 1.0 if opened else 0.0
	slide = move_toward(slide, target, delta / 0.34)
	$Drawer.translation.z = smoothstep(0.0, 1.0, slide) * 0.345
	if slide == target:
		set_physics_process(false)
