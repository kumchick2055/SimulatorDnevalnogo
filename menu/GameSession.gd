extends Spatial

func _ready():
	Settings.apply_scene(self)
	var fresh = Saves.attach(self)
	if fresh and Saves.active_slot >= 0:
		# Save the new game only once the real gameplay frame has been rendered.
		yield(VisualServer, "frame_post_draw")
		if is_inside_tree() and Saves.game == self:
			Saves.save_current()


func _process(delta):
	Saves.tick(delta)


func _exit_tree():
	Saves.detach(self)
