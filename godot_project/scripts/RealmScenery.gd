extends Node3D
## Scenic geometry lives outside the movement grid, with no collision or picking.
const Data = preload("res://scripts/RealmData.gd")
var materials := {}
var rotors: Array[Node3D] = []
var storm: OmniLight3D
var next_flash := 4.0

func _process(delta: float) -> void:
	for rotor in rotors:
		rotor.rotate_z(delta * 5.0)
	if storm:
		next_flash -= delta
		storm.light_energy = 24 if next_flash < 0.12 or (next_flash > 0.22 and next_flash < 0.29) else 0
		if next_flash < 0:
			next_flash = randf_range(6, 15)

func _part(parent: Node3D, pos: Vector3, size: Vector3, color: Color, shape := "box", glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := color.to_html() + str(glow)
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if glow:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = 2.2
		materials[key] = mat
	match shape:
		"spire", "cone", "trunk":
			var c := CylinderMesh.new()
			c.height = 1
			c.radial_segments = 8
			c.top_radius = 0 if shape == "spire" else (0.17 if shape == "cone" else 0.45)
			mi.mesh = c
		"round":
			var ball := SphereMesh.new()
			ball.radial_segments = 12
			ball.rings = 6
			mi.mesh = ball
		_:
			mi.mesh = BoxMesh.new()
	mi.material_override = materials[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = size
	parent.add_child(mi)
	return mi

func sky(env: Environment, preset: String, brightness: float) -> void:
	var profile: Dictionary = Data.SKY[preset]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/RealmSky.gdshader")
	for field in ["zenith", "horizon", "ground", "sunColor", "cloudColor"]:
		mat.set_shader_parameter(str(field).to_snake_case(), Color(profile[field]))
	mat.set_shader_parameter("cloud_density", profile.cloudDensity)
	mat.set_shader_parameter("stars", profile.starIntensity)
	mat.set_shader_parameter("mode", profile.celestialMode)
	mat.set_shader_parameter("exposure", brightness)
	var dome := Sky.new()
	dome.sky_material = mat
	dome.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = dome
	env.background_mode = Environment.BG_SKY

func lighting(center: Vector3, color: Color, rays: bool, thunder: bool) -> void:
	if thunder:
		storm = OmniLight3D.new()
		storm.position = center + Vector3(0,9,0)
		storm.omni_range = 46
		storm.light_color = Color("abbfff")
		storm.light_energy = 0
		add_child(storm)
	if rays:
		for i in [-1,0,1]:
			var light := SpotLight3D.new()
			light.position = center + Vector3(i*5-5,13,i*3-4)
			light.rotation_degrees = Vector3(-59,-130,0)
			light.light_color = color
			light.spot_range = 21
			light.spot_angle = 5 + i
			light.light_energy = 3.5
			light.light_volumetric_fog_energy = 12
			add_child(light)

func sea(center: Vector3, clouds: bool, tint: Color) -> void:
	var plane := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(430,430)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/Sea.gdshader")
	mat.set_shader_parameter("clouds", clouds)
	mat.set_shader_parameter("deep", Color("385988") if clouds else Color("053456"))
	mat.set_shader_parameter("crest", Color("bad6ed").lerp(tint,0.15) if clouds else Color("21788a").lerp(tint,0.2))
	sheet.material = mat
	plane.mesh = sheet
	plane.position = center - Vector3.UP * (12.0 if clouds else 0.52)
	add_child(plane)
	if clouds:
		for i in 28:
			var a := i * 2.4
			var pos := center + Vector3(cos(a)*(21+i),-9 + i%5,sin(a)*(21+i))
			_part(self,pos,Vector3(15,4,9),Color("d9ecff"),"round")
			if i % 4 == 0:
				_part(self,pos,Vector3(6,9,6),Color("484464"),"spire").rotation.z = PI
				_part(self,pos+Vector3.UP*4.5,Vector3(6,1,6),Color("769867"),"trunk")

func rig(center: Vector3, half_width: float, half_depth: float, flying: bool) -> void:
	var brass := Color("d79745")
	var oak := Color("61361e")
	var bow := center - Vector3(0,0,half_depth)
	_part(self,bow,Vector3(.24,.28,6),oak).rotation.x = .18
	_part(self,bow+Vector3(0,.54,-3),Vector3(.42,.42,.42),Color("ffb04b"),"round",true)
	for side in [-1,1]:
		var anchor := center + Vector3(side*half_width,-.45,1)
		if not flying:
			_part(self,anchor,Vector3(.24,.3,half_depth*1.35),oak)
			continue
		for i in 5:
			var fin := anchor + Vector3(side*(2.0-i*.35),-.24,i*1.05)
			_part(self,fin,Vector3(8-i,.16,.96),brass if i==0 else Color("dcc49f")).rotation.z = side*.13
		var rotor := Node3D.new()
		rotor.position = anchor + Vector3(side*2,0,5.6)
		add_child(rotor)
		rotors.append(rotor)
		_part(rotor,Vector3.ZERO,Vector3(.68,.68,1),brass,"round")
		for blade in 3:
			var a := blade*TAU/3.0
			_part(rotor,Vector3(cos(a),sin(a),0),Vector3(2,.32,.12),oak).rotation.z = a

func vista(id: String, center: Vector3, tint: Color) -> void:
	if id == "none":
		return
	var root := Node3D.new()
	root.name = id
	root.position = Vector3(center.x,-3,-11)
	add_child(root)
	var rock := Color("33344d").lerp(tint,.26)
	var edge := rock.lightened(.15)
	var gold := Color("ffc378")
	match id:
		"distant_citadel", "cathedral_spires", "megacity_skyline":
			var city := id == "megacity_skyline"
			var church := id == "cathedral_spires"
			for i in range(-6,7):
				var h := 8.0 + (i*i*7)%9 if city else 7.0 + (6-absi(i))*.9 + (4 if i%3==0 else 0)
				var x := i*3.6
				_part(root,Vector3(x,h/2,0),Vector3(3.5,h,4),rock if i%2 else edge)
				if not city:
					_part(root,Vector3(x,h+2,0),Vector3(4,9 if church else 4,4),rock,"spire")
				for j in range(2,int(h)-1,2):
					_part(root,Vector3(x,j,2.02),Vector3(2.6 if city else .48,.25 if city else 1.2,.08),Color("46c8ff") if city else gold,"box",true)
		"erupting_caldera","mountain_range","waterfall_cliff":
			for i in range(-4,5):
				var h := 18.0-absi(i)*2.5
				_part(root,Vector3(i*7,h/2,-absi(i)*3),Vector3(18,h,16),rock,"cone")
				if id == "mountain_range":
					_part(root,Vector3(i*7,h,-absi(i)*3),Vector3(9,7,8),Color("d2e9ff"),"spire")
			if id != "mountain_range":
				var lava := id == "erupting_caldera"
				var color := Color("fb4c0b") if lava else Color("77cbe9")
				_part(root,Vector3(0,18,0),Vector3(6,.6,6),color,"trunk",true)
				for i in range(-2,3):
					_part(root,Vector3(i*.77,9,5.4),Vector3(.65,19,.4),color,"box",true).rotation.x = -.3
		"world_tree":
			_part(root,Vector3(0,8,0),Vector3(5,18,5),rock,"cone")
			for i in range(-3,4):
				_part(root,Vector3(i*1.5,12,0),Vector3(1,12,1),rock,"trunk").rotation.z = -i*.32
				_part(root,Vector3(i*3,19-absi(i)*1.8,i%2*2),Vector3(11,8,10),Color("408465").lightened(absi(i)*.07),"round")
		"colossal_statue":
			_part(root,Vector3(0,7,0),Vector3(9,16,7),edge,"cone")
			_part(root,Vector3(0,17,0),Vector3(4,5,4),edge,"round")
			_part(root,Vector3(0,13,0),Vector3(11,4,4),edge,"round")
			_part(root,Vector3(5,11,0),Vector3(.5,22,.5),gold)
			_part(root,Vector3(5,22,0),Vector3(2,2,2),gold,"round",true)
		"floating_monoliths":
			for i in range(-4,5):
				var shard := _part(root,Vector3(i*5,9+(i*i)%7,0),Vector3(2,8,2),edge)
				shard.rotation_degrees = Vector3(13,i*13,12*i)
				_part(shard,Vector3.ZERO,Vector3(1.03,.03,1.03),tint.lightened(.35),"box",true)
		"sunken_shipwreck_bay":
			root.rotation.z = -.3
			_part(root,Vector3(0,3,0),Vector3(19,5,5),Color("4d312b"),"round")
			for i in [-1,1]:
				_part(root,Vector3(i*4,8,0),Vector3(.36,16,.35),rock)
				_part(root,Vector3(i*4,12,0),Vector3(7,.32,.32),rock)
				_part(root,Vector3(i*4,10,.2),Vector3(6,4,.3),Color("c5b099"))
