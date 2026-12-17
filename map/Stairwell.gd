extends Spatial

export var emergency = false
const RAIL = "293437"
const STONE = "93918a"
const PAINT = "e0d9c8"
const BRASS = "cb994e"
var builder = SurfaceTool.new()


func _box(center, size, tint, angle = 0.0):
	var cube = CubeMesh.new()
	cube.size = size
	var arrays = cube.get_mesh_arrays()
	var basis = Basis(Vector3.RIGHT, angle)
	for i in arrays[Mesh.ARRAY_INDEX]:
		builder.add_color(Color(tint))
		builder.add_normal(basis.xform(arrays[Mesh.ARRAY_NORMAL][i]))
		builder.add_vertex(center + basis.xform(arrays[Mesh.ARRAY_VERTEX][i]))


func _light(pos, tint, energy, radius):
	var light = OmniLight.new()
	$Landing.add_child(light)
	light.translation = pos
	light.light_color = Color(tint)
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.48
	light.shadow_enabled = true
	light.shadow_reverse_cull_face = true


func _panel(pos, size, material):
	var panel = MeshInstance.new()
	panel.mesh = CubeMesh.new()
	panel.mesh.size = size
	panel.material_override = material
	$Landing.add_child(panel)
	panel.translation = pos


func _ready():
	# Detached sets keep the staircases clear of the rooms behind the doors.
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(preload("res://map/Plaster.tres"))
	var side = -1 if emergency else 1
	var paint = "85674f" if emergency else "487a78"
	_box(Vector3(0,-0.1,-0.9), Vector3(5,0.2,2.4),STONE)
	_box(Vector3(0,4.35,-3.45),Vector3(5,0.16,7.8),PAINT)
	_box(Vector3(0,-2.36,-4.7),Vector3(5,0.16,5.6),STONE)
	_box(Vector3(0,1.97,-6.45),Vector3(5,0.18,1.7),STONE)
	for s in [-1,1]:
		_box(Vector3(s*2.52,1,-3.45),Vector3(0.16,6.8,7.8),PAINT)
		_box(Vector3(s*2.43,-0.54,-3.45),Vector3(0.035,3.8,7.8),paint)
		_box(Vector3(s*2.42,1.36,-3.45),Vector3(0.045,0.055,7.8),RAIL)
		_box(Vector3(s*2.413,0.065,-0.89),Vector3(0.075,0.13,2.4),RAIL)
	_box(Vector3(0,1,-7.35),Vector3(5,6.8,0.2),PAINT)
	_box(Vector3(0,0.45,-7.23),Vector3(5,5.7,0.05),paint)
	for s in [-1,1]:
		var x = 1.22 * side * s
		for i in range(12):
			var z = -2.25 - i*0.3
			var y = (i+1)*0.172*s
			_box(Vector3(x,y-0.134,z), Vector3(2.36,0.268,0.302),STONE)
			_box(Vector3(x,y,z+0.125), Vector3(2.36,0.019,0.05),"c6c3b6")
			if i % 3 == 0:
				_box(Vector3(x,y+0.014,z+0.077),Vector3(2.36,0.009,0.035),BRASS)
			for k in [0.105,2.29]:
				_box(Vector3(side*s*k,y+0.49,z),Vector3(0.033,1.01,0.033),RAIL)
		for k in [0.105,2.29]:
			_box(Vector3(side*s*k,1.005+s*1.118,-3.9),Vector3(0.085,0.08,4.16),"854830",atan(0.172*s/0.3))
		_box(Vector3(side*s*0.105,0.48,-2.12),Vector3(0.09,1.12,0.09),RAIL)
	# Service pipes, fuse box and floor marker.
	for i in range(3):
		_box(Vector3(2.307*side,1.98,-1.23-i*0.13),Vector3(0.07,4.1,0.07),"775349" if emergency else "868e86")
	_box(Vector3(-2.31*side,1.56,-1.65),Vector3(0.21,0.89,0.66),"586462")
	_box(Vector3(-2.19*side,1.56,-1.65),Vector3(0.04,0.83,0.6),"949d95")
	for i in range(4):
		_box(Vector3(-2.16*side,1.76-i*0.045,-1.65),Vector3(0.02,0.014,0.34),RAIL)
	_box(Vector3(-1.19*side,1.15,-7.13),Vector3(1.65,2.7,0.15),RAIL)
	_box(Vector3(-0.57*side,1.17,-7.015),Vector3(0.17,0.05,0.11),BRASS)
	_box(Vector3(0,4.13,-2.05),Vector3(1.22,0.15,0.4),RAIL)
	_box(Vector3(0,3.16,-7.1),Vector3(2.21,1.83,0.12),RAIL)
	for x in [-1,0,1]:
		_box(Vector3(x,3.16,-6.98),Vector3(0.063,1.7,0.06),PAINT)
	_box(Vector3(0,3.47,-6.98),Vector3(2.05,0.065,0.06),PAINT)
	builder.index()
	var shell = MeshInstance.new()
	shell.mesh = builder.commit()
	$Landing.add_child(shell)
	builder = null
	_panel(Vector3(0,3.16,-7.026),Vector3(2.04,1.68,0.02),preload("res://map/Night.tres"))
	_panel(Vector3(0,0.001,-0.9),Vector3(4.79,0.012,2.36),preload("res://map/Floor.tres"))
	var lamp = SpatialMaterial.new()
	lamp.flags_unshaded = true
	lamp.albedo_color = Color("ffc879" if emergency else "e5faff")
	_panel(Vector3(0,4.04,-2.05),Vector3(1.13,0.04,0.32),lamp)
	_light(Vector3(0,3.73,-2.05),"ffbb72" if emergency else "e4f1ff",1.65,7)
	_light(Vector3(-side*1.28,0.8,-5.7),"ffa660" if emergency else "9cc6ff",0.79,4.6)
	_light(Vector3(side,3.4,-5.8),"8dabee",0.84,4.8)

