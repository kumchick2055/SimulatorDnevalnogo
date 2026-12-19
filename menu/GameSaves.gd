extends Node

const SLOT_COUNT = 6
const VERSION = 1
const MAGIC = 0x44534e31
const FOLDER = "user://saves"
const SHIFT_SECONDS = 5 * 3600

var active_slot = -1
var pending_slot = -1
var pending_data = null
var play_time = 0.0
var game = null
var quitting = false


func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	get_tree().set_auto_accept_quit(false)
	var directory = Directory.new()
	directory.make_dir_recursive(FOLDER)


func _path(slot):
	return FOLDER + "/slot_%d.save" % (slot+1)


func _valid_slot(slot):
	return slot >= 0 and slot < SLOT_COUNT


func _read(path):
	var file = File.new()
	if file.open(path, File.READ) != OK:
		return null
	if file.get_len() < 12 or file.get_len() > 8 * 1024 * 1024 or file.get_32() != MAGIC:
		file.close()
		return null
	var data = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version", 0) != VERSION:
		return null
	if not data.get("player", null) is Dictionary or not data.get("world", null) is Dictionary:
		return null
	return data


func read_slot(slot):
	if not _valid_slot(slot):
		return null
	var data = _read(_path(slot))
	return data if data != null else _read(_path(slot) + ".bak")


func exists(slot):
	var file = File.new()
	return _valid_slot(slot) and (file.file_exists(_path(slot)) or file.file_exists(_path(slot) + ".bak"))


func first_empty():
	for slot in range(SLOT_COUNT):
		if not exists(slot):
			return slot
	return -1


func prepare_new(slot):
	if not _valid_slot(slot):
		return false
	pending_slot = slot
	pending_data = null
	return true


func prepare_load(slot):
	var data = read_slot(slot)
	if data == null:
		return false
	pending_slot = slot
	pending_data = data
	return true


func cancel_pending():
	pending_slot = -1
	pending_data = null


func attach(scene):
	game = scene
	active_slot = pending_slot
	var data = pending_data
	pending_slot = -1
	pending_data = null
	play_time = 0.0
	if data != null:
		play_time = float(data.get("play_time", 0.0))
		_restore(scene, data)
	elif active_slot < 0:
		active_slot = first_empty()
	return data == null


func detach(scene):
	if game == scene:
		game = null


func tick(delta):
	play_time += delta


func screenshot(viewport):
	var image = viewport.get_texture().get_data()
	if not image or image.get_width() <= 0 or image.get_height() <= 0:
		return PoolByteArray()
	image.flip_y()
	var width = 384
	var height = max(1, int(round(width * float(image.get_height()) / image.get_width())))
	image.resize(width, height, Image.INTERPOLATE_LANCZOS)
	return image.save_png_to_buffer()


func preview(data):
	var bytes = data.get("preview", PoolByteArray())
	if typeof(bytes) != TYPE_RAW_ARRAY or bytes.size() == 0:
		return null
	var image = Image.new()
	if image.load_png_from_buffer(bytes) != OK:
		return null
	var texture = ImageTexture.new()
	texture.create_from_image(image, Texture.FLAG_FILTER)
	return texture


func save_current(image = PoolByteArray()):
	if not is_instance_valid(game) or not _valid_slot(active_slot):
		return ERR_UNCONFIGURED
	return save_to(active_slot, image)


func save_to(slot, image = PoolByteArray()):
	if not is_instance_valid(game) or not _valid_slot(slot):
		return ERR_UNCONFIGURED
	var player = game.get_node("Player")
	var barracks = game.get_node("Barracks")
	if typeof(image) != TYPE_RAW_ARRAY or image.size() == 0:
		image = screenshot(game.get_viewport())
	var clock = player.clock
	var world = {}
	_collect(barracks, barracks, world)
	var data = {
		"version": VERSION,
		"saved_at": OS.get_unix_time(),
		"clock": clock.time_text,
		"elapsed": clock.elapsed,
		"progress": clamp(clock.elapsed / SHIFT_SECONDS, 0.0, 1.0),
		"play_time": play_time,
		"preview": image,
		"player": player.save_state(),
		"world": world
	}
	var result = _write_atomic(slot, data)
	if result == OK:
		active_slot = slot
	return result


func _write_atomic(slot, data):
	var path = _path(slot)
	var temp = path + ".tmp"
	var backup = path + ".bak"
	var file = File.new()
	var result = file.open(temp, File.WRITE)
	if result != OK:
		return result
	file.store_32(MAGIC)
	file.store_var(data, false)
	result = file.get_error()
	file.close()
	if result != OK:
		return result
	var directory = Directory.new()
	if directory.file_exists(path):
		if directory.file_exists(backup):
			directory.remove(backup)
		result = directory.rename(path, backup)
		if result != OK:
			return result
	result = directory.rename(temp, path)
	if result != OK:
		if directory.file_exists(backup):
			directory.rename(backup, path)
		return result
	if directory.file_exists(backup):
		directory.remove(backup)
	return OK


func _collect(root, node, result):
	if node.has_method("save_state"):
		result[str(root.get_path_to(node))] = node.save_state()
	for child in node.get_children():
		_collect(root, child, result)


func _restore(scene, data):
	var player = scene.get_node("Player")
	var barracks = scene.get_node("Barracks")
	player.clock.elapsed = max(0.0, float(data.get("elapsed", 0.0)))
	player.clock._refresh()
	player.restore_state(data.player)
	# All persistent nodes already exist. Restore their own state, then resolve
	# links such as the clothes in a washing machine and the player's held item.
	for path in data.world:
		var node = barracks.get_node_or_null(NodePath(path))
		if node and node.has_method("restore_state"):
			node.restore_state(data.world[path], player)
	for path in data.world:
		var node = barracks.get_node_or_null(NodePath(path))
		if node and node.has_method("restore_links"):
			node.restore_links(data.world[path], player)


func formatted_duration(seconds):
	var total = int(max(0, seconds))
	return "%02d:%02d:%02d" % [total/3600, (total/60)%60, total%60]


func formatted_date(seconds):
	var date = OS.get_datetime_from_unix_time(int(seconds))
	return "%02d.%02d.%04d  %02d:%02d" % [date.day,date.month,date.year,date.hour,date.minute]


func request_quit():
	if quitting:
		return
	quitting = true
	if is_instance_valid(game):
		var pause = game.get_node_or_null("Pause")
		if not _valid_slot(active_slot):
			quitting = false
			if pause:
				pause._open()
				pause._show_slots("save")
			return
		var image = pause.saved_preview if pause and pause.opened else PoolByteArray()
		var result = save_current(image)
		if result != OK:
			quitting = false
			if pause:
				pause._open()
				pause._show_home()
				pause._report_save(result)
			return
	get_tree().quit()


func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST:
		request_quit()
