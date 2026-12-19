extends Reference

const PATH = "user://settings.cfg"


static func read():
	var config = ConfigFile.new()
	config.load(PATH)
	return [
		clamp(int(round(float(config.get_value("mouse", "sensitivity", 1.0)) * 100)), 10, 300),
		clamp(int(config.get_value("audio", "volume", 100)), 0, 100)
	]


static func apply_volume(volume):
	AudioServer.set_bus_mute(0, volume == 0)
	if volume > 0:
		AudioServer.set_bus_volume_db(0, linear2db(volume / 100.0))


static func save(values):
	var config = ConfigFile.new()
	config.load(PATH)
	config.set_value("mouse", "sensitivity", values[0] / 100.0)
	config.set_value("audio", "volume", float(values[1]))
	return config.save(PATH)
