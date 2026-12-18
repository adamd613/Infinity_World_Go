extends Node3D
## One instanced mesh per active condition family. Local coordinates keep the
## effects attached during movement, jumps and camera cuts.
const ALIASES := {
	"entangled":"rooted", "restrained":"rooted", "dazed":"stunned", "paralyzed":"stunned",
	"sanctified":"blessed", "holy_branded":"blessed", "iron_bulwark":"warded",
	"shadow_clone":"warded", "shielded":"warded", "enraged":"raged", "frenzied":"raged",
	"call_of_the_wild":"hasted", "empowered":"dipped", "marked":"hexed",
	"death_marked":"hexed", "cursed":"hexed", "viciously_mocked":"hexed"
}
const COLORS := {
	"burning":"ff6828", "poisoned":"a7ee50", "frozen":"8ae7ff", "rooted":"9cbd56",
	"stunned":"ffde64", "blessed":"fff3a3", "warded":"549fff", "raged":"ef283c",
	"hasted":"36e6d5", "dipped":"ff9d31", "hexed":"cd5aff"
}
var layers := {}
var elapsed := 0.0

func sync(ids: Array, height: float) -> void:
	scale = Vector3.ONE * height / 1.82
	var wanted := {}
	for raw in ids:
		var id := str(raw).to_lower().strip_edges()
		var key: String = ALIASES.get(id, id)
		if COLORS.has(key):
			wanted[key] = true
			if not layers.has(key):
				layers[key] = _create_layer(key)
	for key in layers.keys():
		if not wanted.has(key):
			var layer: MultiMeshInstance3D = layers[key]
			layer.visible = false
			layer.queue_free()
			layers.erase(key)
	set_process(not layers.is_empty())

func _create_layer(key: String) -> MultiMeshInstance3D:
	var shape: PrimitiveMesh
	if key in ["poisoned", "blessed", "dipped"]:
		var pearl := SphereMesh.new()
		pearl.radial_segments = 8
		pearl.rings = 4
		shape = pearl
	elif key in ["warded", "hasted", "rooted"]:
		shape = BoxMesh.new()
	else:
		var shard := CylinderMesh.new()
		shard.radial_segments = 4
		shard.top_radius = 0
		shard.bottom_radius = 0.5
		shard.height = 1
		shape = shard
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(COLORS[key])
	if key == "warded":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.56
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 0.75
	shape.material = mat
	var layer := MultiMeshInstance3D.new()
	layer.name = key
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = shape
	var count := 6 if key in ["stunned", "hexed"] else 14
	batch.instance_count = maxi(3, roundi(count * float(Prefs.get_v("particle_density"))))
	layer.multimesh = batch
	add_child(layer)
	return layer

func _process(delta: float) -> void:
	if not GameBridge.reduce_motion:
		elapsed += delta
	for key in layers:
		var batch: MultiMesh = layers[key].multimesh
		for i in batch.instance_count:
			var a := TAU * i / batch.instance_count
			var phase := fposmod(i * 0.618 + elapsed * (1.35 if key == "burning" else 0.55), 1.0)
			var size := Vector3.ONE * 0.065
			var radius := 0.49
			var y := 0.1 + phase * 1.45
			var tilt := 0.0
			match key:
				"burning", "raged":
					radius += sin(i * 13.0 + elapsed * 5.0) * 0.08
					size = Vector3(0.105, 0.42 if key == "burning" else 0.23, 0.105) * (1.0 - phase)
					if key == "raged":
						a += elapsed * 3.0
				"poisoned", "blessed":
					a += elapsed * 0.75
					size *= sin(PI * phase) * (1.7 if key == "poisoned" else 1.0)
					if key == "blessed":
						y += 0.55
				"frozen", "rooted":
					y = 0.16 + 0.04 * sin(a * 3.0)
					tilt = 0.42 if key == "frozen" else -0.55
					size = Vector3(0.18, 0.46 + y, 0.16) if key == "frozen" else Vector3(0.06, 0.38, 0.07)
				"stunned", "hexed":
					a += elapsed * (2.4 if key == "stunned" else -1.4)
					radius = 0.34
					y = 2.04 + sin(a * 2.0) * 0.07
					tilt = PI if key == "hexed" else a
					size = Vector3(0.12, 0.18, 0.12)
				"warded", "hasted":
					a += elapsed * (1.3 if key == "warded" else 4.0)
					y = 0.87 + 0.35 * sin(a + elapsed) if key == "warded" else 0.19 + 0.05 * (i % 3)
					size = Vector3(0.11, 0.11, 0.02) if key == "warded" else Vector3(0.23, 0.024, 0.024)
				"dipped":
					radius = 0.6
					y = 0.86 + sin(a + elapsed * 4.0) * 0.11
					a = (PI if i % 2 else 0.0) + phase * 0.5 + 1.32
					size *= 1.0 - phase
			var rot := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt)
			if key == "warded":
				rot *= Basis(Vector3.BACK, PI * 0.25)
			var point := Vector3(sin(a) * radius, y, cos(a) * radius)
			batch.set_instance_transform(i, Transform3D(rot * Basis.from_scale(size), point))
