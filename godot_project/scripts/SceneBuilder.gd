extends Node3D
class_name SceneBuilder

@export var tile_size: float = 2.0

var unit_scene_container: Node3D
var static_scene_container: Node3D
var light_container: Node3D
var env_node: WorldEnvironment
var sun_light: DirectionalLight3D

var units_by_id: Dictionary = {}
var prop_mesh_cache: Dictionary = {}
var kits_loaded: bool = false
var current_scene_id: String = ""

var dynamic_torch_lights: Array[Dictionary] = []

const PROP_KIT_PATHS := [
	"res://assets/props/biome_dungeon.glb",
	"res://assets/props/biome_gothic_castle.glb",
	"res://assets/props/biome_interior.glb",
	"res://assets/props/biome_tavern.glb",
	"res://assets/props/biome_tactical.glb",
	"res://assets/props/biome_wilderness.glb",
	"res://assets/props/biome_wilderness_extra.glb",
	"res://assets/props/biome_nautical.glb",
	"res://assets/props/biome_arcane_scifi.glb",
	"res://assets/props/biome_urban_cyber.glb",
	"res://assets/props/interactables_kit.glb",
]

const OBSTACLE_MESH_MAP := {
	"pillar": "prop_pillar_gothic",
	"pillar_temple": "prop_pillar_temple",
	"statue": "prop_statue",
	"gargoyle": "prop_statue_gargoyle",
	"sarcophagus": "prop_sarcophagus",
	"coffin": "prop_coffin_gothic",
	"rubble": "prop_rubble",
	"crystal": "prop_crystal",
	"obelisk": "prop_obelisk",
	"barricade": "prop_barricade",
	"table": "prop_table",
	"crate": "prop_crate",
	"barrel": "prop_barrel",
	"bookshelf": "prop_bookshelf",
	"tent": "prop_tent",
	"tree": "prop_tree_dead",
	"rock": "prop_rock_crag",
	"boulder": "prop_snow_boulder",
	"bush": "prop_bush",
	"stalagmite": "prop_stalagmite",
	"banner": "prop_banner",
	"altar": "prop_altar_lectern",
	"brazier": "prop_brazier_pedestal",
	"candelabra": "prop_gothic_candelabra",
	"throne": "prop_royal_throne",
	"archway": "prop_archway",
}

const INTERACTABLE_MESH_MAP := {
	"chest": "it_chest_base",
	"door": "it_door_frame",
	"lever": "it_lever_base",
	"altar": "it_altar",
	"brazier": "it_brazier",
	"bookstand": "it_bookstand",
	"campfire": "it_campfire",
	"portal": "it_portal_arch",
	"well": "it_well",
	"sign": "it_sign",
	"pressure_plate": "it_pressure_plate_base",
	"push_block": "it_push_block",
	"rune_pillar": "it_rune_pillar",
	"crystal_beacon": "it_crystal_beacon",
	"mirror_prism": "it_mirror_prism_base",
	"cracked_wall": "it_cracked_wall",
	"drawbridge": "it_drawbridge_frame",
	"chime_bell": "it_chime_bell_frame",
	"sluice_valve": "it_sluice_valve_base",
	"keyhole_pedestal": "it_keyhole_pedestal",
}


func _ready() -> void:
	static_scene_container = Node3D.new()
	static_scene_container.name = "StaticScene"
	add_child(static_scene_container)

	unit_scene_container = Node3D.new()
	unit_scene_container.name = "Units"
	add_child(unit_scene_container)

	light_container = Node3D.new()
	light_container.name = "MoodLights"
	add_child(light_container)

	_setup_environment()
	_cache_prop_kits()


func _setup_environment() -> void:
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.035, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.21, 0.30)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.20
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.09, 0.14)
	env.fog_density = 0.014
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(0.66, 0.76, 0.98)
	sun_light.light_energy = 1.05
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	add_child(sun_light)


func _cache_prop_kits() -> void:
	if kits_loaded:
		return
	kits_loaded = true
	for kit_path in PROP_KIT_PATHS:
		if not ResourceLoader.exists(kit_path):
			continue
		var packed: Variant = load(kit_path)
		if not (packed is PackedScene):
			continue
		var inst := (packed as PackedScene).instantiate()
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		for m in meshes:
			if m is MeshInstance3D and (m as MeshInstance3D).mesh != null:
				var mi := m as MeshInstance3D
				var key := mi.name.to_lower()
				if not prop_mesh_cache.has(key):
					prop_mesh_cache[key] = mi.mesh
		inst.queue_free()


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for item in dynamic_torch_lights:
		var l: OmniLight3D = item.get("light")
		if is_instance_valid(l):
			var phase: float = item.get("phase", 0.0)
			var base_e: float = item.get("energy", 3.6)
			l.light_energy = base_e * (0.90 + 0.16 * sin(t * 7.2 + phase) + 0.08 * cos(t * 13.7 + phase * 1.7))


func apply_game_state(state: Dictionary, walked_paths: Dictionary, active_id: String) -> void:
	var scene: Dictionary = state.get("scene", {})
	if scene.is_empty():
		return

	var sid := str(scene.get("id", ""))
	if sid != current_scene_id or static_scene_container.get_child_count() == 0:
		current_scene_id = sid
		_rebuild_static_world(scene)

	_sync_entities(state, walked_paths, active_id)


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _rebuild_static_world(scene: Dictionary) -> void:
	_clear_children(static_scene_container)
	_clear_children(light_container)
	dynamic_torch_lights.clear()

	var w := maxi(8, int(scene.get("width", 18)))
	var d := maxi(8, int(scene.get("depth", 18)))
	var theme := str(scene.get("theme", "crypt")).to_lower()
	var is_camp := bool(scene.get("isCamp", false))

	var pal := _palette_for_theme(theme, is_camp)
	env_node.environment.background_color = pal["sky"]
	env_node.environment.ambient_light_color = pal["ambient"]
	env_node.environment.fog_light_color = pal["fog"]
	sun_light.light_color = pal["sun"]
	sun_light.light_energy = 1.25 if is_camp else 1.05

	# Tiled stone/earth floor via MultiMeshInstance3D for high FPS
	var tile_mm := MultiMesh.new()
	tile_mm.transform_format = MultiMesh.TRANSFORM_3D
	tile_mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3(tile_size * 0.985, 0.22, tile_size * 0.985)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.vertex_color_use_as_albedo = true
	floor_mat.roughness = 0.86
	floor_mat.metallic = 0.05
	box.material = floor_mat
	tile_mm.mesh = box
	tile_mm.instance_count = w * d

	var heights: Variant = scene.get("heights", [])
	var idx_counter := 0
	for z in range(d):
		for x in range(w):
			var elev := 0
			if typeof(heights) == TYPE_ARRAY and idx_counter < heights.size():
				elev = int(heights[idx_counter])
			var y_top := elev * 0.45 - 0.11
			var xf := Transform3D(Basis(), Vector3((x + 0.5) * tile_size, y_top, (z + 0.5) * tile_size))
			tile_mm.set_instance_transform(idx_counter, xf)
			var checker: bool = ((x + z) % 2) == 0
			var c: Color = pal["floor_a"] if checker else pal["floor_b"]
			if elev > 0:
				c = c.lightened(0.14)
			elif elev < 0:
				c = c.darkened(0.24)
			tile_mm.set_instance_color(idx_counter, c)
			idx_counter += 1

	var mm_inst := MultiMeshInstance3D.new()
	mm_inst.multimesh = tile_mm
	static_scene_container.add_child(mm_inst)

	# Obstacles
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = pal["wall"]
	wall_mat.roughness = 0.88

	var obstacles: Variant = scene.get("obstacles", [])
	if typeof(obstacles) == TYPE_ARRAY:
		for obs in obstacles:
			if typeof(obs) != TYPE_DICTIONARY:
				continue
			_spawn_obstacle(obs, wall_mat)

	# Interactables
	var interactables: Variant = scene.get("interactables", [])
	if typeof(interactables) == TYPE_ARRAY:
		for it in interactables:
			if typeof(it) != TYPE_DICTIONARY:
				continue
			if bool(it.get("hidden", false)):
				continue
			_spawn_interactable(it)

	# Camp perimeter warm lantern glow + Crypt ambient sconces
	if is_camp:
		_add_torch_light(Vector3(w * 0.5 * tile_size, 2.8, d * 0.5 * tile_size), Color(1.0, 0.68, 0.32), 6.5, 22.0)
		_add_torch_light(Vector3(w * 0.45 * tile_size, 2.6, d * 0.65 * tile_size), Color(1.0, 0.62, 0.28), 5.0, 18.0)
	else:
		_add_torch_light(Vector3(w * 0.25 * tile_size, 3.0, d * 0.75 * tile_size), pal["torch"], 4.2, 16.0)
		_add_torch_light(Vector3(w * 0.75 * tile_size, 3.0, d * 0.25 * tile_size), pal["torch"], 4.2, 16.0)


func _spawn_obstacle(obs: Dictionary, fallback_wall_mat: StandardMaterial3D) -> void:
	var kind := str(obs.get("type", "wall")).to_lower()
	var ox := float(obs.get("x", 0))
	var oz := float(obs.get("z", 0))
	var ow := maxf(1.0, float(obs.get("w", 1)))
	var od := maxf(1.0, float(obs.get("d", 1)))
	var oh := float(obs.get("h", 0.0))
	var rot_deg := float(obs.get("rot", 0.0))

	var pos := Vector3((ox + ow * 0.5) * tile_size, 0.0, (oz + od * 0.5) * tile_size)
	var mesh_key: String = OBSTACLE_MESH_MAP.get(kind, "")

	if not mesh_key.is_empty() and prop_mesh_cache.has(mesh_key) and ow <= 2.0 and od <= 2.0:
		var mi := MeshInstance3D.new()
		mi.mesh = prop_mesh_cache[mesh_key]
		mi.position = pos
		mi.rotation_degrees.y = rot_deg
		var aabb := mi.mesh.get_aabb()
		if aabb.size.y > 0.05:
			var target_prop_h := oh if oh > 0.2 else (2.4 if "pillar" in kind or "statue" in kind or "tree" in kind else 1.35)
			var s := clampf(target_prop_h / aabb.size.y, 0.5, 2.5)
			mi.scale = Vector3.ONE * s
			mi.position.y = -aabb.position.y * s
		static_scene_container.add_child(mi)
		return

	# Architectural wall / multi-tile stone block fallback
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var h := oh if oh > 0.2 else (2.5 if kind == "wall" else 1.2)
	bm.size = Vector3(ow * tile_size * 0.96, h, od * tile_size * 0.96)
	bm.material = fallback_wall_mat
	wall.mesh = bm
	wall.position = Vector3(pos.x, h * 0.5, pos.z)
	static_scene_container.add_child(wall)


func _spawn_interactable(it: Dictionary) -> void:
	var it_id := str(it.get("id", ""))
	var kind := str(it.get("type", "chest")).to_lower()
	var ix := float(it.get("x", 0))
	var iz := float(it.get("z", 0))
	var rot_deg := float(it.get("rot", 0))
	var pos := Vector3((ix + 0.5) * tile_size, 0.0, (iz + 0.5) * tile_size)

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_deg

	var mesh_key: String = INTERACTABLE_MESH_MAP.get(kind, "it_chest_base")
	if prop_mesh_cache.has(mesh_key):
		var mi := MeshInstance3D.new()
		mi.mesh = prop_mesh_cache[mesh_key]
		var aabb := mi.mesh.get_aabb()
		if aabb.size.y > 0.05:
			var target_h := 2.3 if kind in ["portal", "door", "rune_pillar"] else 1.25
			var s := clampf(target_h / aabb.size.y, 0.5, 2.2)
			mi.scale = Vector3.ONE * s
			mi.position.y = -aabb.position.y * s
		holder.add_child(mi)
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.9, 0.9)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.position.y = 0.45
		holder.add_child(mi)

	# Clickable collider + label
	var body := StaticBody3D.new()
	body.set_meta("interactable_id", it_id)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 1.5, 1.2)
	cs.shape = shape
	cs.position.y = 0.75
	body.add_child(cs)
	holder.add_child(body)

	var lbl := Label3D.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.85, 0.0)
	lbl.text = str(it.get("name", kind.capitalize()))
	lbl.font_size = 28
	lbl.pixel_size = 0.0046
	lbl.modulate = Color(0.55, 0.88, 0.98)
	holder.add_child(lbl)

	static_scene_container.add_child(holder)

	if kind in ["brazier", "campfire", "portal", "crystal_beacon"]:
		var col := Color(0.35, 0.85, 1.0) if kind in ["portal", "crystal_beacon"] else Color(1.0, 0.58, 0.20)
		_add_torch_light(pos + Vector3(0.0, 1.5, 0.0), col, 4.5, 12.0)


func _add_torch_light(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	light_container.add_child(l)
	dynamic_torch_lights.append({"light": l, "energy": energy, "phase": randf() * TAU})


func _sync_entities(state: Dictionary, walked_paths: Dictionary, active_id: String) -> void:
	var entities: Dictionary = state.get("entities", {})
	var scene: Dictionary = state.get("scene", {})
	var is_camp := bool(scene.get("isCamp", false))
	var in_combat := bool(state.get("combat", {}).get("active", false))

	var keep_ids := {}
	for eid in entities.keys():
		var ent: Dictionary = entities[eid]
		if is_camp and str(ent.get("faction", "")) != "party":
			continue
		keep_ids[eid] = true

	# Remove units no longer in scene
	for existing_id in units_by_id.keys().duplicate():
		if not keep_ids.has(existing_id):
			var old_u: UnitController = units_by_id[existing_id]
			if is_instance_valid(old_u):
				old_u.queue_free()
			units_by_id.erase(existing_id)

	# Spawn or update units
	for eid in keep_ids.keys():
		var ent: Dictionary = entities[eid]
		var path_cells: Array = []
		if walked_paths.has(eid) and typeof(walked_paths[eid]) == TYPE_ARRAY:
			path_cells = walked_paths[eid]
		if units_by_id.has(eid) and is_instance_valid(units_by_id[eid]):
			var u: UnitController = units_by_id[eid]
			u.update_from_state(ent, path_cells, in_combat)
			u.set_selected(eid == active_id)
		else:
			var nu := UnitController.new()
			unit_scene_container.add_child(nu)
			nu.setup(ent, tile_size)
			nu.set_selected(eid == active_id)
			units_by_id[eid] = nu


func _palette_for_theme(theme: String, is_camp: bool) -> Dictionary:
	if is_camp or "tavern" in theme:
		return {
			"sky": Color(0.06, 0.05, 0.05),
			"ambient": Color(0.36, 0.29, 0.23),
			"fog": Color(0.11, 0.08, 0.06),
			"sun": Color(0.95, 0.80, 0.62),
			"floor_a": Color(0.22, 0.17, 0.13),
			"floor_b": Color(0.18, 0.14, 0.11),
			"wall": Color(0.15, 0.12, 0.10),
			"torch": Color(1.0, 0.65, 0.28),
		}
	if "forest" in theme or "plains" in theme or "swamp" in theme:
		return {
			"sky": Color(0.04, 0.06, 0.07),
			"ambient": Color(0.20, 0.26, 0.22),
			"fog": Color(0.08, 0.12, 0.10),
			"sun": Color(0.84, 0.90, 0.78),
			"floor_a": Color(0.15, 0.20, 0.14),
			"floor_b": Color(0.12, 0.17, 0.11),
			"wall": Color(0.18, 0.17, 0.15),
			"torch": Color(0.96, 0.70, 0.34),
		}
	return {
		"sky": Color(0.03, 0.03, 0.05),
		"ambient": Color(0.17, 0.20, 0.30),
		"fog": Color(0.07, 0.08, 0.13),
		"sun": Color(0.68, 0.78, 0.98),
		"floor_a": Color(0.16, 0.17, 0.21),
		"floor_b": Color(0.12, 0.13, 0.17),
		"wall": Color(0.11, 0.12, 0.15),
		"torch": Color(0.98, 0.62, 0.24),
	}
