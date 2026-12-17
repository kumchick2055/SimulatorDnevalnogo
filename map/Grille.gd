tool
extends MultiMeshInstance

export var width = 1.4
export var height = 2.33
export var columns = 7
export var rows = 15
export var frame = 0.045
const BAR = 0.017


func _ready():
	# One draw call per panel, including the heavier perimeter rails.
	var bar = CubeMesh.new()
	bar.size = Vector3.ONE
	bar.material = preload("res://map/Steel.tres")
	var grid = MultiMesh.new()
	grid.transform_format = MultiMesh.TRANSFORM_3D
	grid.mesh = bar
	grid.instance_count = columns + rows + 2
	for i in range(columns + 1):
		var edge = i == 0 or i == columns
		var size = Vector3(frame if edge else BAR, height, frame if edge else BAR)
		var x = (width - frame) * (float(i) / columns - 0.5)
		grid.set_instance_transform(i, Transform(Basis().scaled(size), Vector3(x, height / 2, 0)))
	for j in range(rows + 1):
		var edge = j == 0 or j == rows
		var size = Vector3(width - 2 * frame, frame if edge else BAR, frame if edge else BAR)
		var y = frame / 2 + (height - frame) * float(j) / rows
		grid.set_instance_transform(columns + 1 + j, Transform(Basis().scaled(size), Vector3(0, y, 0)))
	multimesh = grid
