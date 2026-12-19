extends Node3D
## Decorative geometry only. The scene grid supplies collision and picking.
const Data = preload("res://scripts/RealmData.gd")
var materials := {}
var rotors: Array[Node3D] = []
var storm: OmniLight3D
var next_flash := 4.0

func _process(delta: float) -> void:
	for rotor in rotors:
		if rotor.name == "Reactor":
			rotor.rotate_y(delta * 1.2)
		else:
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

func sky(env: Environment, preset: String, brightness: float, orbit := false) -> void:
	var profile: Dictionary = Data.SKY[preset]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/RealmSky.gdshader")
	for field in ["zenith", "horizon", "ground", "sunColor", "cloudColor"]:
		mat.set_shader_parameter(str(field).to_snake_case(), Color(profile[field]))
	mat.set_shader_parameter("cloud_density", profile.cloudDensity)
	mat.set_shader_parameter("stars", profile.starIntensity)
	mat.set_shader_parameter("mode", profile.celestialMode)
	mat.set_shader_parameter("exposure", brightness)
	mat.set_shader_parameter("orbit", orbit)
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
	for side: int in [-1,1]:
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


# Local set pieces the original renderer constructed from geometry instead of GLBs.
# Use the obstacle footprint for ground surfaces, even when the map rotates a prop.
func local_prop(kind: String, pos: Vector3, extent: Vector3, yaw: float) -> bool:
	if kind in ["water", "lava", "pit", "ice_crevasse"]:
		var patch := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(extent.x, extent.z)
		if not materials.has(kind):
			if kind in ["pit", "ice_crevasse"]:
				var dark := StandardMaterial3D.new()
				dark.albedo_color = Color("080810") if kind == "pit" else Color("1b516e")
				dark.roughness = 0.26
				materials[kind] = dark
			else:
				var flow := ShaderMaterial.new()
				flow.shader = preload("res://scripts/Sea.gdshader")
				flow.set_shader_parameter("deep", Color("271011") if kind == "lava" else Color("053456"))
				flow.set_shader_parameter("crest", Color("ff851b") if kind == "lava" else Color("319f9c"))
				flow.set_shader_parameter("molten", kind == "lava")
				materials[kind] = flow
		plane.material = materials[kind]
		patch.mesh = plane
		patch.position = pos + Vector3.UP * 0.034
		add_child(patch)
		return true
	if kind in ["cannon", "ballista_turret", "harpoon_ballista"]:
		kind = "turret_emplacement"
	if kind not in ["ship_railing","giant_cupcake","jellybean_cluster","drone_pad","sand_dune_crest","collapse_trap","rope_bridge","skyscraper","arcology_spire","holo_billboard","candy_cane","lollipop_tree","gingerbread_wall","frosting_fountain","sewer_grate","sewer_valve","ship_wheel","mine_cart","coal_cart","water_trough","grain_silo","beach_shack"]:
		return false
	var root := Node3D.new()
	root.name = kind
	root.position = pos
	root.rotation_degrees.y = yaw
	add_child(root)
	var h := extent.y if extent.y > 0.1 else 1.45
	var wood := Color("79452d")
	var metal := Color("394353")
	var gold := Color("e2ab58")
	var cream := Color("fff0ca")
	var berry := Color("c62454")
	match kind:
		"ship_railing":
			for x in [-0.83,0.83]:
				_part(root,Vector3(x,0.52,0),Vector3(0.17,1.04,0.17),wood)
				_part(root,Vector3(x,1.04,0),Vector3(0.21,0.1,0.21),gold)
			for y in [0.4,0.94]:
				_part(root,Vector3.UP*y,Vector3(2.0,0.13,0.14),wood)
		"giant_cupcake":
			_part(root,Vector3.UP*0.43,Vector3(1.28,0.86,1.28),berry,"trunk")
			for i in 3:
				var size := 1.54-i*0.35
				_part(root,Vector3.UP*(0.9+i*0.25),Vector3(size,0.52,size),cream,"round")
			_part(root,Vector3.UP*1.73,Vector3.ONE*0.36,berry,"round")
		"jellybean_cluster":
			for i in 5:
				_part(root,Vector3(0.41*cos(i*2.5),0.14,0.46*sin(i*2.5)),Vector3(0.54,0.31,0.34),[berry,gold,Color("4cc5ca")][i%3],"round").rotation.y = i
		"drone_pad":
			_part(root,Vector3.UP*0.06,Vector3(1.82,0.12,1.82),metal,"trunk")
			for x in [-0.37,0.37]:
				_part(root,Vector3(x,0.13,0),Vector3(0.13,0.025,1.04),Color.CYAN,"box",true)
			_part(root,Vector3.UP*0.13,Vector3(0.75,0.025,0.13),Color.CYAN,"box",true)
		"sand_dune_crest":
			_part(root,Vector3.ZERO,Vector3(extent.x,0.68,extent.z),Color("dcac6c"),"round")
		"collapse_trap", "rope_bridge":
			for i in 6:
				_part(root,Vector3(0,0.05,(i-2.5)*extent.z/6),Vector3(extent.x,0.08,extent.z*0.15),wood)
			for side: int in [-1,1]:
				_part(root,Vector3(side*extent.x*0.4,0.105,0),Vector3(0.06,0.045,extent.z),gold)
		"skyscraper", "arcology_spire":
			var neon := kind == "arcology_spire"
			var light := Color("48e9ff") if neon else Color("ffc66a")
			var w := minf(extent.x, extent.z) * 0.82
			_part(root, Vector3.UP*h*0.46, Vector3(w,h*0.92,w), Color("14203c") if neon else metal)
			for i in 5:
				_part(root, Vector3.UP*h*(0.22+0.14*i), Vector3(w+0.03,0.075,w+0.03), light, "box", true)
			_part(root, Vector3.UP*h*0.96, Vector3(w*0.65,h*0.10,w*0.65), metal)
			if neon:
				_part(root, Vector3.UP*h*1.12, Vector3(0.22,h*0.34,0.22), light, "spire", true)
		"holo_billboard":
			_part(root, Vector3.UP*h*0.4, Vector3(0.16,h*0.8,0.16), metal)
			_part(root, Vector3.UP*h*0.76, Vector3(1.8,0.94,0.12), Color("522376"))
			for i in 3:
				_part(root, Vector3(-i*0.14,h*0.76+0.25-i*0.25,0),Vector3(1.44-i*0.28,0.08,0.15),Color("ed49d7") if i == 0 else Color("68dcff"),"box",true)
		"grain_silo":
			_part(root, Vector3.UP*h*0.4, Vector3(1.6,h*0.8,1.6), Color("a88765"), "trunk")
			_part(root, Vector3.UP*h*0.9, Vector3(1.75,h*0.25,1.75), Color("913630"), "spire")
			for y in [0.2, 0.68]:
				_part(root, Vector3.UP*h*y, Vector3(1.62,0.1,1.62), metal, "trunk")
		"ship_wheel", "sewer_valve":
			var timber := kind == "ship_wheel"
			var y := h*0.61
			_part(root, Vector3(0,y/2,-0.15), Vector3(0.18,y,0.18), wood if timber else metal)
			var ring := _part(root,Vector3.UP*y, Vector3.ONE, gold if timber else berry)
			var torus := TorusMesh.new()
			torus.inner_radius = 0.33
			torus.outer_radius = 0.41
			ring.mesh = torus
			ring.rotation.x = PI/2
			for i in 4:
				_part(root,Vector3.UP*y,Vector3(0.055,1.02 if timber else 0.75,0.069),wood if timber else berry).rotation.z = i*PI/4
			_part(root, Vector3.UP*y, Vector3.ONE*0.21, gold, "round")
		"mine_cart", "coal_cart", "water_trough":
			var trough := kind == "water_trough"
			var y := 0.33 if trough else 0.57
			_part(root, Vector3.UP*y, Vector3(1.46,0.56,0.78), wood if trough else metal)
			if trough:
				_part(root, Vector3.UP*(y+0.28), Vector3(1.31,0.02,0.65), Color("378794"))
			else:
				for x in [-0.48,0.48]:
					for z in [-0.41,0.41]:
						_part(root,Vector3(x,0.21,z),Vector3(0.44,0.12,0.44),wood,"trunk").rotation.x = PI/2
				for i in 5:
					_part(root,Vector3(-0.48+i*0.24,y+0.26,sin(i*2)*0.13),Vector3(0.46,0.45,0.4),Color("21222d"),"round")
		"sewer_grate":
			root.rotation.y = 0
			_part(root,Vector3.UP*0.025,Vector3(extent.x,0.04,extent.z),Color("090b14"))
			for i in 7:
				_part(root,Vector3(extent.x*(i-3)/7,0.06,0),Vector3(0.08,0.05,extent.z),metal)
		"beach_shack":
			_part(root,Vector3.UP*h*0.33,Vector3(1.64,h*0.66,1.42),wood)
			_part(root,Vector3.UP*h*0.30+Vector3.BACK*0.72,Vector3(0.56,h*0.6,0.04),Color("36252a"))
			for side: int in [-1,1]:
				_part(root,Vector3(side*0.45,h*0.76,0),Vector3(1.18,0.18,1.82),gold).rotation.z = -side*0.5
		"candy_cane", "lollipop_tree":
			var top := h*0.74
			for i in 8:
				_part(root,Vector3.UP*top*(i+0.5)/8,Vector3(0.23,top/8+0.01,0.23),berry if i%2 else cream,"trunk")
			if kind == "candy_cane":
				for i in 11:
					var a := PI*i/10
					_part(root,Vector3(0.33*(1-cos(a)),top+sin(a)*0.33,0),Vector3.ONE*0.24,berry if i%4<2 else cream,"round")
			else:
				_part(root,Vector3.UP*top,Vector3(1.15,1.15,0.45),berry,"round")
				_part(root,Vector3(0,top,0.18),Vector3(0.77,0.77,0.2),cream,"round")
				_part(root,Vector3(0,top,0.26),Vector3(0.39,0.39,0.14),berry,"round")
		"gingerbread_wall":
			root.rotation.y = 0
			_part(root,Vector3.UP*h/2,Vector3(extent.x,h,extent.z),Color("a9562c"))
			_part(root,Vector3.UP*h,Vector3(extent.x+0.04,0.16,extent.z+0.04),cream)
			for i in 5:
				_part(root,Vector3((i-2)*extent.x/5,h+0.08,0),Vector3.ONE*0.27,berry if i%2 else gold,"round")
		"frosting_fountain":
			_part(root,Vector3.UP*h/2,Vector3(0.32,h,0.32),cream,"trunk")
			for i in 3:
				var width := 1.64-0.48*i
				_part(root,Vector3.UP*h*(0.14+i*0.34),Vector3(width,0.27,width),Color("ff95b5"),"round")
			_part(root,Vector3.UP*h,Vector3.ONE*0.41,berry,"round")
	return true


## Local coordinates let hatches share the same frame on exits and usable fixtures.
func ship_fixture(parent: Node3D, kind: String, pos: Vector3, yaw: float, span: float) -> bool:
	if kind in ["cannon", "ballista_turret", "harpoon_ballista"]:
		kind = "turret_emplacement"
	if kind not in ["ship_railing", "warp_core", "sci_fi_console", "airlock_door", "turret_emplacement", "portal", "door", "altar", "torch", "candle", "archway"]:
		return false
	var mount := Node3D.new()
	parent.add_child(mount)
	mount.position = pos
	mount.rotation_degrees.y = -yaw
	var casing := Color("485c70")
	var rim := Color("97acbd")
	var dark := Color("202c3b")
	var led := Color("53d9ff")
	match kind:
		"warp_core":
			for i in 16:
				var angle := TAU*i/16
				var stripe := Vector3(0,0.027,1.48).rotated(Vector3.UP,angle)
				_part(mount,stripe,Vector3(0.53,0.025,0.16),AMBER if i%4==0 else rim,"box",i%4==0).rotation.y = angle
			_drum(mount, Vector3(0,1.48,0), 0.38, 0.38, 2.8, led, true)
			for y in [0.2, 2.78]:
				_drum(mount, Vector3(0,y,0), 0.85, 0.85, 0.4, dark)
				_drum(mount, Vector3(0,y,0), 0.86, 0.86, 0.09, AMBER, true)
			for i in 6:
				var brace := Vector3(0.68,1.46,0).rotated(Vector3.UP, i * TAU/6)
				_part(mount, brace, Vector3(0.14,2.5,0.14), rim)
			var rotor := Node3D.new()
			rotor.name = "Reactor"
			mount.add_child(rotor)
			rotors.append(rotor)
			for i in 3:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.88
				ring.outer_radius = 0.97
				var coil := MeshInstance3D.new()
				coil.mesh = ring
				coil.material_override = materials[led.to_html() + str(true)]
				coil.position.y = 1.1 + 0.4*i
				coil.rotation.x = 0.28
				rotor.add_child(coil)
		"sci_fi_console":
			_part(mount, Vector3(0,0.5,0), Vector3(1.25,1,0.62), dark)
			_part(mount, Vector3(0,1.08,0), Vector3(1.65,0.16,0.81), casing).rotation.x = -0.35
			_part(mount, Vector3(0,1.17,0), Vector3(1.4,0.02,0.58), led, "box", true).rotation.x = -0.35
			for x in [-0.67,0.67]:
				_part(mount, Vector3(x,0.57,0), Vector3(0.09,0.94,0.7), rim)
		"ship_railing":
			_part(mount, Vector3(0,0.39,0), Vector3(span,0.78,1.26), dark)
			_part(mount, Vector3(0,0.67,0), Vector3(span*0.97,0.59,1.09), casing)
			_part(mount, Vector3(0,0.96,0), Vector3(span*0.96,0.12,1.1), rim)
			_part(mount, Vector3(0,0.62,0), Vector3(span*0.68,0.055,1.12), led, "box", true)
			_part(mount, Vector3(0,0.32,0), Vector3(span*0.55,0.075,1.29), AMBER, "box", true)
		"turret_emplacement":
			_part(mount, Vector3(0,0.19,0), Vector3(span,0.38,1.4), dark)
			_drum(mount, Vector3(0,0.44,0), 0.72,0.82,0.3,casing)
			_part(mount, Vector3(0,0.36,0), Vector3(0.9,0.72,0.9), dark, "trunk")
			_part(mount, Vector3(0,0.85,0), Vector3(0.82,0.52,0.96), casing)
			for x in [-0.23,0.23]:
				_part(mount, Vector3(x,0.9,-0.76), Vector3(0.16,0.16,0.85), rim)
				_part(mount, Vector3(x,0.9,-1.19), Vector3(0.1,0.1,0.03), led, "box", true)
		"altar","torch","candle":
			_part(mount, Vector3(0,0.5,0), Vector3(0.48,1,0.48), casing)
			_part(mount, Vector3(0,1,0), Vector3(0.58,0.12,0.58), led, "box", true)
		_:
			for side: int in [-1,1]:
				_part(mount, Vector3(side*0.86,1.15,0), Vector3(0.25,2.3,0.55), casing)
				_part(mount, Vector3(side*0.78,1.28,0), Vector3(0.05,1.64,0.57), led, "box", true)
				if kind == "airlock_door":
					_part(mount, Vector3(side*0.37,1.1,0), Vector3(0.72,2.2,0.23), dark)
			_part(mount, Vector3(0,2.27,0), Vector3(2,0.26,0.56), rim)
			_part(mount, Vector3(0,2.26,0), Vector3(0.58,0.07,0.59), led, "box", true)
	return true


const ARMOR := Color("8291a2")
const JOINT := Color("192534")
const ICE := Color("55d7ff")
const AMBER := Color("ff992b")

func _drum(root: Node3D, p: Vector3, top: float, bottom: float, length: float, color: Color, glow := false) -> MeshInstance3D:
	var m := _part(root, p, Vector3.ONE, color, "box", glow)
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 16
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = length
	m.mesh = cylinder
	return m


## A swept, bevelled hull section. Each station is (z, half-beam, crown height).
func _shell(root: Node3D, stations: Array[Vector3], color: Color) -> void:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[Vector3] = []
	for section in stations:
		var w := section.y
		var h := section.z
		var row: Array[Vector3] = []
		for edge in [Vector2(-0.65,1), Vector2(0.65,1), Vector2(1,0.36), Vector2(0.91,-0.56), Vector2(0.58,-1), Vector2(-0.58,-1), Vector2(-0.91,-0.56), Vector2(-1,0.36)]:
			row.append(Vector3(edge.x*w,edge.y*h,section.x))
		if previous:
			for i in row.size():
				var j := (i+1)%row.size()
				for v in [previous[i],row[i],row[j],previous[i],row[j],previous[j]]:
					strip.add_vertex(v)
		previous = row
	strip.generate_normals()
	var hull := MeshInstance3D.new()
	hull.mesh = strip.commit()
	var alloy := StandardMaterial3D.new()
	alloy.albedo_color = color.lightened(0.18)
	alloy.albedo_texture = preload("res://assets/textures/realms/space_color.webp")
	alloy.uv1_triplanar = true
	alloy.uv1_scale = Vector3.ONE * 0.125
	alloy.normal_enabled = true
	alloy.normal_texture = preload("res://assets/textures/realms/space_normal.webp")
	alloy.normal_scale = 0.4
	alloy.metallic = 0.38
	alloy.roughness = 0.37
	alloy.cull_mode = BaseMaterial3D.CULL_DISABLED
	hull.material_override = alloy
	root.add_child(hull)


func starship(bounds: Rect2, tile: float, heights: Array, width: int) -> void:
	var vessel := Node3D.new()
	vessel.name = "Cruiser"
	add_child(vessel)
	vessel.position = Vector3(bounds.get_center().x*tile,0,bounds.position.y*tile)
	var beam := bounds.size.x * tile * 0.5
	var length := bounds.size.y * tile
	var keel := Node3D.new()
	vessel.add_child(keel)
	keel.position.y = -0.72
	_shell(keel,[Vector3(-5,0.05,0.04),Vector3(-1,3.5,0.9),Vector3(7,beam+0.82,0.7),Vector3(length-4,beam+1.3,0.63),Vector3(length+0.8,beam-1,0.65),Vector3(length+1,0.01,0.01)],JOINT)
	# A wraparound observation canopy over the bow sensor bank.
	for i in range(-3,4):
		var bay := Node3D.new()
		vessel.add_child(bay)
		bay.rotation.y = -i*0.31
		bay.position = Vector3(0,0,5.7) + Vector3(0,0,-6.75).rotated(Vector3.UP,bay.rotation.y)
		_part(bay,Vector3(0,0.65,0),Vector3(2.22,1.65,1.3),ARMOR)
		_part(bay,Vector3(0,2.12,-0.25),Vector3(2.24,1.52,0.28),Color("0d3049")).rotation.x = -0.32
		_part(bay,Vector3(0,2.94,-0.5),Vector3(2.32,0.29,0.68),ARMOR)
		_part(bay,Vector3(0,1.5,0.17),Vector3(1.89,0.07,0.19),ICE,"box",true)
		_part(bay,Vector3(1.03,2.1,-0.22),Vector3(0.16,1.8,0.54),JOINT).rotation.x = -0.32
	if length < 14 or beam < 5:
		return
	for side: int in [-1,1]:
		var engine := Node3D.new()
		vessel.add_child(engine)
		engine.position = Vector3(side*(beam+2.15),-0.72,length*0.44)
		var run := length*0.57
		_shell(engine,[Vector3(-5,0.04,0.04),Vector3(0,1.58,1.3),Vector3(run*0.42,2.28,1.58),Vector3(run-2,2.05,1.37),Vector3(run,1.65,1.14)],ARMOR)
		var wing := Node3D.new()
		engine.add_child(wing)
		wing.position = Vector3(side*1.2,-0.94,run*0.17)
		wing.rotation.y = side*0.46
		wing.rotation.z = side*0.18
		_shell(wing,[Vector3(0,0.06,0.04),Vector3(run*0.48,2.02,0.44),Vector3(run*0.69,0.54,0.28),Vector3(run*0.71,0.02,0.03)],Color("65768b"))
		_part(wing,Vector3(side*1.51,0.45,run*0.54),Vector3(0.25,0.22,run*0.25),JOINT).rotation.y = -side*0.23
		_part(wing,Vector3(side*1.5,0.57,run*0.54),Vector3(0.12,0.055,run*0.22),AMBER,"box",true).rotation.y = -side*0.23
		_part(engine,Vector3(-side*1.6,0,run*0.48),Vector3(3.6,1.22,run*0.91),JOINT)
		_part(engine,Vector3(0,1.54,run*0.46),Vector3(1.86,0.2,run*0.62),JOINT)
		for j in 9:
			_part(engine,Vector3(0,1.67,run*(0.2+0.044*j)),Vector3(1.64,0.11,0.21),ARMOR).rotation.x = -0.3
		for offset in [-1,1]:
			_part(engine,Vector3(offset,1.57,run*0.46),Vector3(0.075,0.09,run*0.62),ICE,"box",true)
		_part(engine,Vector3(0,1.46,run*0.76),Vector3(2.49,0.12,0.65),Color("cf541b"))
		for j in 3:
			_drum(engine,Vector3(0,0,run+j*0.46),1.38,1.52,0.48,JOINT if j%2==0 else ARMOR).rotation.x = PI/2
		_drum(engine,Vector3(0,0,run+1.21),1.17,1.09,0.22,ICE,true).rotation.x = PI/2
		_drum(engine,Vector3(0,0,run+2.56),0.05,0.91,2.64,Color("358aff"),true).rotation.x = PI/2
		# Raised command deck edge, with paired guidance tracks along the interior.
		for z in range(4,int(bounds.size.y)-1):
			var row := (int(bounds.position.y)+z)*width
			var x := int(bounds.get_center().x)+side*2
			var level := float(heights[row+x])
			if level < 1:
				continue
			var y := level*0.45+0.012
			var along := (z+0.5)*tile
			_part(vessel, Vector3(side*2.63,y,along), Vector3(0.11,0.016,tile*0.98),ARMOR)
			_part(vessel, Vector3(side*2.76,y,along), Vector3(0.05,0.017,tile*0.63),AMBER,"box",true)
			if z%3 == 1:
				_part(vessel, Vector3(side*2.14,y,along), Vector3(0.12,0.02,0.8),ICE,"box",true).rotation.y = side*0.65
		var spine := Node3D.new()
		vessel.add_child(spine)
		spine.position = Vector3(side*(beam+0.16),-0.43,6)
		_shell(spine,[Vector3(-2,0.04,0.04),Vector3(2,1.06,1.62),Vector3(length-10,1.35,1.87),Vector3(length-6,0.01,0.01)],Color("506177"))
		_part(spine,Vector3(0,1.46,(length-10)*0.5),Vector3(0.14,0.14,length-13),ICE,"box",true)
