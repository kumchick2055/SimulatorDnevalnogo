extends ImmediateGeometry

const SEGMENTS = 216
const COILS = 24
const SIDES = 5
var last_tip = Vector3(100,100,100)


func follow(plug):
	var tip = to_local(plug)
	if tip.distance_squared_to(last_tip) < 0.000001:
		return
	last_tip = tip
	var length = tip.length()
	var radius = lerp(0.009, 0.004, smoothstep(0.5, 1.25, length))
	var bow = lerp(0.17, 0.055, smoothstep(0.2, 1.35, length))
	var a = Vector3(-bow,0.01,0.05)
	var b = tip + Vector3(-bow,-0.15,0.15)
	b.y = max(b.y, -0.024)
	var axis = Vector3.BACK
	var centers = []
	var axes = []
	for i in range(SEGMENTS + 1):
		var t = float(i) / SEGMENTS
		var point = 3.0*t*(1-t)*((1-t)*a + t*b) + t*t*t*tip
		var tangent = (a*(1-t)*(1-t) + 2.0*t*(1-t)*(b-a) + t*t*(tip-b)).normalized()
		var up = tangent.cross(axis).normalized()
		axis = up.cross(tangent).normalized()
		var angle = TAU * COILS * t
		var ring = axis * cos(angle) + up * sin(angle)
		point += ring * radius * min(1.0, min(t,1.0-t)*14)
		centers.append(point)
		axes.append(ring)

	# Sweep a round cable along the helix so it stays visible edge-on.
	var normals = []
	for i in range(SEGMENTS + 1):
		var along = centers[min(i+1,SEGMENTS)] - centers[max(i-1,0)]
		normals.append(along.cross(axes[i]).normalized())
		axes[i] = normals[i].cross(along).normalized()
	clear()
	for side in range(SIDES):
		begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var a_angle = TAU * side / SIDES
		var b_angle = TAU * (side+1) / SIDES
		var u = Vector2(cos(a_angle),sin(a_angle))
		var v = Vector2(cos(b_angle),sin(b_angle))
		for i in range(SEGMENTS + 1):
			var n = axes[i]*u.x + normals[i]*u.y
			set_normal(n)
			add_vertex(centers[i] + n*0.0019)
			n = axes[i]*v.x + normals[i]*v.y
			set_normal(n)
			add_vertex(centers[i] + n*0.0019)
		end()
