extends StaticBody

const OPEN_SOUND = preload("res://audio/source/items/ammocrate_open.wav")
const CLOSE_SOUND = preload("res://audio/source/items/ammocrate_close.wav")
const HANDLE_SOUND = preload("res://audio/source/npc/metropolice/gear2.wav")
const CAPACITY = 3
var opened = false
var progress = 0.0
var loaded_items = []


func _ready():
	set_physics_process(false)


func prompt():
	if not opened:
		return Settings.prompt("interact", "Открыть люк")
	if progress < 1.0:
		return tr("Люк открывается")
	if loaded_items.size() == CAPACITY:
		return (tr("Барабан заполнен (%d/%d)") % [loaded_items.size(), CAPACITY]) + "   ·   " + Settings.prompt("laundry_remove", "Достать бельё")
	return Settings.prompt("use_item", "Бросить в барабан (%d/%d)") % [loaded_items.size(), CAPACITY]


func prompt_for(player):
	if opened and progress == 1.0 and not player.held_laundry:
		if not loaded_items.empty():
			return Settings.prompt("laundry_remove", "Достать бельё (%d/%d)") % [loaded_items.size(), CAPACITY]
		return tr("Возьмите вещь со стиралки")
	return prompt()


func interact(_player):
	if not opened:
		toggle_hatch()


func remove_laundry(player):
	if not opened or progress < 1.0 or loaded_items.empty():
		return
	var item = loaded_items.back()
	if item.pick_up(player):
		loaded_items.pop_back()
		$FullDrum.set_deferred("disabled", true)


func toggle_hatch():
	opened = not opened
	$HatchSound.stream = OPEN_SOUND if opened else CLOSE_SOUND
	$HatchSound.play()
	set_physics_process(true)


func drum_aim_point(origin, direction):
	if not opened or progress < 1.0 or loaded_items.size() >= CAPACITY:
		return null
	var local_origin = to_local(origin)
	var local_direction = global_transform.basis.xform_inv(direction)
	if local_origin.z <= 0.35 or local_direction.z >= -0.01:
		return null
	var distance = (0.35 - local_origin.z) / local_direction.z
	if distance < 0.0 or distance > 7.0:
		return null
	var point = local_origin + local_direction * distance
	if Vector2(point.x / 0.16, (point.y - 0.389) / 0.17).length() > 1.0:
		return null
	# Aim at the mouth, so the thrown bundle reaches it before settling inside.
	return to_global(Vector3(0, 0.389, 0.43))


func _collect_thrown_items():
	if loaded_items.size() >= CAPACITY:
		return
	for item in $Intake.get_overlapping_bodies():
		if not item.is_in_group("laundry_item") or not item.is_thrown():
			continue
		var point = to_local(item.global_transform.origin)
		var speed = global_transform.basis.xform_inv(item.linear_velocity)
		if point.z < 0.03 or point.z > 0.48 or speed.z >= -0.08:
			continue
		if Vector2(point.x / 0.18, (point.y - 0.389) / 0.19).length() > 1.0:
			continue
		var slot = $DrumClothes.get_child(loaded_items.size())
		if item.store_in_drum(slot.global_transform):
			loaded_items.append(item)
			$Handling.play()
		if loaded_items.size() >= CAPACITY:
			$FullDrum.set_deferred("disabled", false)
			return


func _physics_process(delta):
	var target = 1.0 if opened else 0.0
	progress = move_toward(progress, target, delta / 0.42)
	$Hinge.rotation_degrees.y = -106.0 * smoothstep(0.0, 1.0, progress)
	if progress == 1.0 and opened:
		_collect_thrown_items()
	elif progress == 0.0 and not opened:
		set_physics_process(false)

func save_state():
	var items = []
	for item in loaded_items:
		if is_instance_valid(item):
			items.append(str(get_path_to(item)))
	return {"opened": opened, "progress": progress, "items": items}


func restore_state(data, _player):
	opened = data.get("opened", false)
	progress = clamp(float(data.get("progress", 0.0)), 0.0, 1.0)
	$Hinge.rotation_degrees.y = -106.0 * smoothstep(0.0, 1.0, progress)


func restore_links(data, _player):
	loaded_items.clear()
	for path in data.get("items", []):
		var item = get_node_or_null(NodePath(path))
		if item:
			loaded_items.append(item)
	$FullDrum.disabled = loaded_items.size() < CAPACITY
	set_physics_process(opened or progress > 0.0)
