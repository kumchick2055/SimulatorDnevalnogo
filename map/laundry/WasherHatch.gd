extends StaticBody

onready var machine = get_parent().get_parent()


func prompt():
	return Settings.prompt("interact", "Закрыть люк" if machine.opened else "Открыть люк")


func interact(_player):
	machine.toggle_hatch()
