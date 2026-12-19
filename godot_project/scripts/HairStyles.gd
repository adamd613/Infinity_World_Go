extends RefCounted
## One mesh per cut in the same 25 cm head space as the fitted gear.
const SIDES := 8

var vertex_count := 0

func create(cut: String, color: Color) -> MeshInstance3D:
	if cut not in ["swept", "topknot", "mohawk", "bob", "ponytail", "twin_braids", "long"]:
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(-6, 7):
		var x := i * 0.018
		var y := 0.264 - x*x*4.5
		var sweep := 0.05 if cut == "swept" else 0.0
		_lock(surface, Vector3(x-sweep, y-0.071, 0.113), Vector3(x, y+0.086, 0.01),
			Vector3(x, y-0.105, -0.123), 0.032)
	match cut:
		"mohawk":
			for i in range(-6, 7):
				var z := i * 0.018
				_lock(surface, Vector3(0,0.2,z), Vector3(0,0.329,z), Vector3(0,0.38-6*z*z,z-0.04),0.028)
		"topknot":
			for i in range(12):
				var edge := Vector3(cos(i*PI/6),0,sin(i*PI/6))*0.085
				_lock(surface, Vector3(0,0.252,-0.05), Vector3(0,0.313,-0.05)+edge, Vector3(0,0.365,-0.05),0.026)
		"bob", "long":
			for i in range(-12, 13):
				var edge := Vector3(sin(i*0.155),0,-cos(i*0.155))
				var length := 0.035 if cut == "bob" else -0.125
				_lock(surface, edge*0.065+Vector3.UP*0.26, edge*0.176+Vector3.UP*0.16, edge*0.123+Vector3.UP*(length+0.012*sin(i*3.0)),0.031)
		"ponytail", "twin_braids":
			var twin := cut == "twin_braids"
			for side in ([-1.0,1.0] if twin else [0.0]):
				for i in range(3):
					_lock(surface, Vector3(side*0.09,0.207,-0.08), Vector3(side*0.18,0.16,-0.12 if twin else -0.28),
						Vector3(side*0.134,-0.116,0.063 if twin else -0.147),0.022,i*TAU/3)
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.67
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = mat
	return instance

# Tapered quadratic locks with an optional three-strand twist.
func _lock(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, radius: float, phase := -1.0) -> void:
	var steps := 32 if phase >= 0 else 10
	var axis := Vector3.RIGHT
	for j in range(steps+1):
		var t := float(j)/steps
		var tangent := (b-a).lerp(c-b,t).normalized()
		var other := tangent.cross(axis).normalized()
		axis = other.cross(tangent)
		var center := a.lerp(b,t).lerp(b.lerp(c,t),t)
		if phase >= 0:
			center += axis.rotated(tangent,phase+t*TAU*3)*0.017*(1-t*t)
		var r := radius*pow(sin(PI*t),0.47)
		for k in range(SIDES):
			var normal := axis.rotated(tangent,k*TAU/SIDES)
			var shade := 0.78 if k%2 else 1.0
			st.set_color(Color(shade,shade,shade))
			st.set_normal(normal)
			st.add_vertex(center + normal*r)
			if j > 0:
				var cur := vertex_count+j*SIDES+k
				var next := cur+1 if k<SIDES-1 else cur-SIDES+1
				for index in [cur-SIDES,cur,next,next,next-SIDES,cur-SIDES]:
					st.add_index(index)
	vertex_count += (steps+1)*SIDES
