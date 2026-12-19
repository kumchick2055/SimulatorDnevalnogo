extends StaticBody

const OPEN_SOUND = preload("res://audio/source/items/ammocrate_open.wav")
const CLOSE_SOUND = preload("res://audio/source/items/ammocrate_close.wav")
const PICKUP_SOUND = preload("res://audio/source/physics/metal/soda_can_impact_soft1.wav")

export var stocked = false
var opened = false
var slide = 0.0


func _ready():
	$Drawer/Can.visible = stocked
	set_physics_process(false)


func prompt():
	if not opened:
		return Settings.prompt("interact", "Открыть тумбочку")
	if slide < 1.0:
		return ""
	if stocked:
		return Settings.prompt("interact", "Забрать энергетик")
	return Settings.prompt("interact", "Закрыть тумбочку")


func interact(player):
	if opened and stocked:
		if slide == 1.0:
			stocked = false
			$Drawer/Can.hide()
			player.energy_cans += 1
			$Slide.stream = PICKUP_SOUND
			$Slide.pitch_scale = 1.0
			$Slide.play()
		return
	opened = not opened
	$Slide.stream = OPEN_SOUND if opened else CLOSE_SOUND
	$Slide.pitch_scale = 1.0
	$Slide.play()
	set_physics_process(true)


func _physics_process(delta):
	var target = 1.0 if opened else 0.0
	slide = move_toward(slide, target, delta / 0.34)
	$Drawer.translation.z = smoothstep(0.0, 1.0, slide) * 0.345
	if slide == target:
		set_physics_process(false)

func save_state():
	return {"stocked": stocked, "opened": opened, "slide": slide}


func restore_state(data, _player):
	stocked = data.get("stocked", stocked)
	opened = data.get("opened", false)
	slide = clamp(float(data.get("slide", 0.0)), 0.0, 1.0)
	$Drawer/Can.visible = stocked
	$Drawer.translation.z = smoothstep(0.0, 1.0, slide) * 0.345
	set_physics_process(slide != (1.0 if opened else 0.0))
