extends Node3D
class_name SceneBuilder

const Realms = preload("res://scripts/RealmData.gd")
const Scenery = preload("res://scripts/RealmScenery.gd")

signal scene_rebuilt(focus_pos: Vector3)
signal camera_shake_requested(amount: float)
signal focus_requested(world_pos: Vector3)

@export var tile_size: float = 2.0

var unit_scene_container: Node3D
var combat_marks := Node3D.new()
var _mark_planes := {}
const IMPACT_MARKS := ["blood", "scorch", "frost", "acid", "crater"]
const MAX_COMBAT_MARKS := 40
var vision_container: Node3D
var prop_marker_container: Node3D
## Shadow over cells outside the light (shared/light.ts), and the torch that moves with its bearer.
var darkness_decal: Decal
var _darkness_sig := 0
var _dark_cells := PackedFloat32Array()
var _dark_w := 0
var _dark_d := 0
var _dark_img: Image
var _dark_tex: ImageTexture
var _last_torch_px := Vector2(-999, -999)
const TORCH_BRIGHT := 3.0
const TORCH_DIM := 5.0
const DARK_ALPHA := 0.62
const DIM_ALPHA := 0.24
const DIM_CONE_SCALE := 0.65
## Obstacles as of the last static rebuild, to spot props that were just destroyed.
var last_obstacles: Array = []
## Cells that block line of sight (mirrors SIGHT_BLOCKERS in shared/grid.ts).
var sight_cells: Dictionary = {}
## Mirrors shared/stealth.ts: what enemies see of a hidden hero.
const VISION_HALF_ANGLE := 55.0
const VISION_CONE_HIDDEN := 4.5
const VISION_NEAR_HIDDEN := 1.5
var static_scene_container: Node3D
var light_container: Node3D
var surface_container: Node3D
## Red danger zones of boss wind-ups.
var telegraph_container: Node3D
var telegraph_signature := 0
var env_node: WorldEnvironment
var sun_light: DirectionalLight3D
var vfx_manager: VfxManager

var units_by_id: Dictionary = {}
var prop_mesh_cache: Dictionary = {}
var fixture_poses := {}
var biome_mat_cache: Dictionary = {}
var weathered_stone_mat: StandardMaterial3D
var weathered_wood_mat: StandardMaterial3D
var kits_loaded: bool = false
var terrain_heights: Array = []
var static_signature := 0

## Stair cells between two heights: cell -> {lo, hi, dir (toward the high side)}.
var stair_cells: Dictionary = {}


func ground_y(x: int, z: int) -> float:
	var i := z * scene_width + x
	if x < 0 or x >= scene_width or i < 0 or i >= terrain_heights.size():
		return 0.0
	# Halfway up a flight of stairs, so heroes climb them instead of hopping a ledge.
	var st: Variant = stair_cells.get(Vector2i(x, z))
	if st != null:
		return (float(st.lo) + float(st.hi)) * 0.5 * 0.45
	return float(terrain_heights[i]) * 0.45


func _raw_height(x: int, z: int) -> int:
	var i := z * scene_width + x
	if x < 0 or z < 0 or x >= scene_width or i >= terrain_heights.size():
		return -999
	return int(terrain_heights[i])


## Finds which stair cells join two heights, and which way they climb.
func _find_stair_cells(scene: Dictionary) -> void:
	stair_cells.clear()
	var obstacles: Variant = scene.get("obstacles", [])
	if typeof(obstacles) != TYPE_ARRAY:
		return
	for obs in obstacles:
		if typeof(obs) != TYPE_DICTIONARY or str(obs.get("type", "")) != "stairs":
			continue
		for dx in range(maxi(1, int(obs.get("w", 1)))):
			for dz in range(maxi(1, int(obs.get("d", 1)))):
				var c := Vector2i(int(obs.get("x", 0)) + dx, int(obs.get("z", 0)) + dz)
				var own := _raw_height(c.x, c.y)
				if own == -999:
					continue
				# Opposite landings determine the run. Side walls often share the high elevation.
				var preferred := Vector2i(Vector2.UP.rotated(deg_to_rad(float(obs.get("rot", 0)))).round())
				for dir: Vector2i in [preferred, -preferred, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
					var lo := _raw_height(c.x - dir.x, c.y - dir.y)
					var hi := _raw_height(c.x + dir.x, c.y + dir.y)
					if lo >= -2 and lo <= own and hi >= own and hi > lo:
						stair_cells[c] = {"lo": lo, "hi": hi, "dir": dir}
						break


func get_world_y(wx: float, wz: float) -> float:
	return ground_y(floori(wx / tile_size), floori(wz / tile_size))


var current_scene_id: String = ""
var scene_width: int = 18
var scene_depth: int = 18
var hovered_entity_id: String = ""
var hovered_interactable_id: String = ""
var interactables_by_id: Dictionary = {}
## Exit labels, for the hold-Alt highlight.
var exit_labels: Array[Label3D] = []
## Hold-Alt highlight is on.
var reveal_all := false
var nav_grid: AStarGrid2D = AStarGrid2D.new()
var hazard_cells: Dictionary = {}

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

## Obstacle types whose kit model has another name.
const OBSTACLE_ALIASES := {
	"glowing_spore_pod": "mushroom",
	"hay_bale": "haystack",
	"neon_kiosk": "cyber_kiosk",
	"plasma_generator": "warp_core",
	"gothic_mirror": "wing_reliquary",
	"blood_chalice_pedestal": "holy_font",
	"iron_ladder": "climbable_ladder",
	"mountain_cairn": "rock_crag",
	"sun_bleached_skull": "bone_pile",
	"drainage_culvert": "iron_portcullis",
	"airship_dock": "wooden_watchtower",
	"drawbridge_winch": "steampunk_gear",
	"ship_anchor": "anchor",
	"alpine_pine": "tree_pine",
	"mountain_peak_crag": "rock_crag",
	"mountain_shrine": "altar_lectern",
	"sandstone_pillar": "pillar_temple",
	"frozen_relic": "frozen_pillar",
	"vampire_throne": "royal_throne",
	"heraldic_banner": "banner_war_standard",
	"prairie_cart": "merchant_wagon",
	"sludge_barrel": "oil_barrel",
	"steam_pipe": "steampunk_pipe",
	"clockwork_gear": "steampunk_gear",
	"clockwork_kiosk": "steampunk_gear",
	"aether_coil": "lightning_conduit",
	"sewer_pipe_junction": "steampunk_pipe",
	"newsstand": "market_stall",
	"thorn_briar": "bramble_wall",
	"turret_emplacement": "ballista_turret",
	"winged_reliquary": "wing_reliquary",
	"sci_fi_console": "console",
	"statue_gargoyle_perch": "statue_gargoyle",
	"collapsed_column": "rubble",
	"chandelier_fallen": "rubble",
	"runic_monolith": "ancient_menhir",
	"stasis_obelisk": "obelisk",
	"obsidian_spire": "obelisk",
	"hellfire_pillar": "pillar_temple",
	"magma_vent": "rock_lava",
	"lava_geyser": "rock_lava",
	"ice_throne": "royal_throne",
	"med_pod": "warp_core",
	"cryo_pod": "warp_core",
	"conduit_pipe": "steampunk_pipe",
	"steam_boiler": "steampunk_gear",
	"crane_gantry": "timber_post",
	"cargo_net": "haystack",
	"harpoon_ballista": "ballista_turret",
	"security_turret": "ballista_turret",
	"airlock_door": "iron_portcullis",
	"holo_command_table": "holo_command_table",
	"palm_tree": "tree_palm",
	"pine_tree": "tree_pine",
	"oak_tree": "tree_oak",
	"street_lantern": "street_light",
	"wind_turbine_aeolian": "windmill",
	"coral": "coral_reef",
	"cauldron": "witch_cauldron",
	"portcullis": "iron_portcullis",
	"castle_portcullis": "iron_portcullis",
	"fence": "split_rail_fence",
	"ladder": "climbable_ladder",
}

## How tall kit props stand (metres), when the obstacle doesn't say.
const PROP_HEIGHTS := {
	"wooden_watchtower": 4.2, "ship_mast": 4.0, "palm_tree": 4.2, "pine_tree": 4.4, "oak_tree": 4.0, "street_lantern": 2.8, "street_light": 2.8, "wind_turbine_aeolian": 4.2, "tiki_torch": 1.9, "windmill": 4.2, "totem_pole": 3.0, "ancient_menhir": 2.8,
	"runic_monolith": 2.8, "obsidian_spire": 3.0, "banner_war_standard": 2.6, "wardrobe": 2.0, "bookshelf": 2.1,
	"prison_bars": 2.3, "iron_maiden": 2.2, "gibbet_cage": 2.4, "soul_cage": 2.2, "suit_of_armor": 2.0,
	"server_mainframe": 2.2, "camp_tent_pavilion": 2.4, "merchant_wagon": 1.9, "market_stall": 2.2,
	"siege_catapult": 2.0, "crane_gantry": 3.0, "royal_throne": 1.9, "ice_throne": 1.9, "holy_font": 1.2,
	"bed": 0.8, "pew_bench": 0.9, "study_desk": 1.0, "bar_counter": 1.15, "alchemist_workbench": 1.1,
	"planning_map_table": 1.0, "blacksmith_anvil": 0.9, "training_dummy": 1.8, "treasure_hoard": 0.9,
	"bone_pile": 0.6, "arcane_circle": 0.15, "spike_grate": 0.25, "hollow_log": 0.8, "mushroom": 1.6,
	"hearth_oven": 1.8, "weapon_rack": 1.7, "potion_rack": 1.8, "wine_rack": 1.9, "statue_gargoyle_perch": 2.2,
	"celestial_orrery": 2.0, "warp_core": 2.6, "cryo_pod": 2.1, "med_pod": 1.6, "gothic_candelabra": 2.0,
	"lightning_conduit": 2.6, "frozen_pillar": 2.6, "cannon": 1.1, "ballista_turret": 1.5, "harpoon_ballista": 1.5,
	"ship_wheel": 1.6, "ship_anchor": 1.8, "ship_railing": 1.1, "steam_boiler": 2.0, "conduit_pipe": 1.4,
	"winged_reliquary": 1.8, "incense_burner": 1.2, "cyber_kiosk": 2.1, "scarecrow": 2.0, "saguaro_cactus": 2.6,
	"tree_oak": 4.0, "tree_pine": 4.4, "tree_palm": 4.2, "altar_lectern": 1.3, "airlock_door": 2.6,
}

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
	combat_marks.name = "CombatMarks"
	add_child(combat_marks)
	GameBridge.campaign_changed.connect(_clear_children.bind(combat_marks))
	static_scene_container = Node3D.new()
	static_scene_container.name = "StaticScene"
	add_child(static_scene_container)

	surface_container = Node3D.new()
	surface_container.name = "Surfaces"
	add_child(surface_container)

	telegraph_container = Node3D.new()
	telegraph_container.name = "Telegraphs"
	add_child(telegraph_container)

	unit_scene_container = Node3D.new()
	unit_scene_container.name = "Units"
	add_child(unit_scene_container)

	vision_container = Node3D.new()
	vision_container.name = "VisionCones"
	add_child(vision_container)

	light_container = Node3D.new()
	light_container.name = "MoodLights"
	add_child(light_container)

	vfx_manager = VfxManager.new()
	vfx_manager.name = "VfxManager"
	add_child(vfx_manager)

	_setup_environment()
	_init_pbr_materials()
	_cache_prop_kits()


func _setup_environment() -> void:
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.21, 0.30)
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.62
	env.glow_bloom = 0.22
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.09, 0.14)
	env.fog_density = 0.011
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.16, 0.19, 0.28)
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(0.68, 0.78, 0.98)
	sun_light.light_energy = 1.15
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.6
	sun_light.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	add_child(sun_light)


func _load_pbr_biome_mat(folder: String, prefix: String, tint: Color, uv_scale: float = 0.42) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	var base := "res://assets/textures/biomes/%s/T_%s" % [folder, prefix]
	var diff_p := base + "_diff.png"
	var nor_p := base + "_nor.png"
	var rough_p := base + "_rough.png"
	if ResourceLoader.exists(diff_p):
		mat.albedo_texture = load(diff_p)
	if ResourceLoader.exists(nor_p):
		mat.normal_enabled = true
		mat.normal_texture = load(nor_p)
		mat.normal_scale = 0.85
	if ResourceLoader.exists(rough_p):
		mat.roughness_texture = load(rough_p)
		mat.roughness = 0.92
	else:
		mat.roughness = 0.85
	return mat


func _init_pbr_materials() -> void:
	biome_mat_cache["crypt_floor"] = _load_pbr_biome_mat("crypt_floor", "crypt_floor", Color(0.82, 0.85, 0.94))
	biome_mat_cache["crypt_wall"] = _load_pbr_biome_mat("crypt_wall", "crypt_wall", Color(0.76, 0.78, 0.86), 0.36)
	biome_mat_cache["wood_floor"] = _load_pbr_biome_mat("wood_floor", "wood_floor", Color(0.88, 0.78, 0.68))
	biome_mat_cache["forest_ground"] = _load_pbr_biome_mat("forest_ground", "forest_ground", Color(0.76, 0.84, 0.74))
	biome_mat_cache["abyss_floor"] = _load_pbr_biome_mat("abyss_floor", "abyss_floor", Color(0.80, 0.72, 0.84))

	weathered_stone_mat = biome_mat_cache["crypt_wall"].duplicate()
	weathered_stone_mat.albedo_color = Color(0.68, 0.70, 0.76)

	weathered_wood_mat = biome_mat_cache["wood_floor"].duplicate()
	weathered_wood_mat.albedo_color = Color(0.78, 0.66, 0.54)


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
				# Godot treats _wheel as a vehicle import suffix and strips it.
				if key == "it_sluice_valve":
					key = "it_sluice_valve_wheel"
				if not prop_mesh_cache.has(key):
					# Keep the kit's distinct metal, paint, glow and foliage surfaces.
					# Add triplanar detail only to the matching wood and stone.
					var mesh := mi.mesh.duplicate() as Mesh
					for surface in mesh.get_surface_count():
						var src := mesh.surface_get_material(surface) as StandardMaterial3D
						if not src:
							continue
						var wood := src.resource_name.begins_with("Wood") or src.resource_name.begins_with("Bark")
						if not wood and not src.resource_name.begins_with("Stone"):
							continue
						var detail := weathered_wood_mat if wood else weathered_stone_mat
						var mat := src.duplicate() as StandardMaterial3D
						mat.normal_enabled = detail.normal_enabled
						mat.normal_texture = detail.normal_texture
						mat.normal_scale = 0.52
						mat.roughness_texture = detail.roughness_texture
						mat.uv1_triplanar = true
						mat.uv1_scale = Vector3.ONE * 0.9
						mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
						mesh.surface_set_material(surface, mat)
					prop_mesh_cache[key] = mesh
		inst.queue_free()


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	_update_torch_shadow()
	if is_instance_valid(prop_marker_container):
		var show := aiming_single_target()
		if prop_marker_container.visible != show:
			prop_marker_container.visible = show
		if show:
			var pulse := 0.55 + 0.35 * sin(t * 5.0)
			for m in prop_marker_container.get_children():
				((m as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = pulse
	for item in dynamic_torch_lights:
		var l: OmniLight3D = item.get("light")
		if is_instance_valid(l):
			var phase: float = item.get("phase", 0.0)
			var base_e: float = item.get("energy", 3.6)
			l.light_energy = base_e * (0.90 + 0.16 * sin(t * 7.2 + phase) + 0.08 * cos(t * 13.7 + phase * 1.7))


func build_landing_diorama() -> Vector3:
	current_scene_id = "__landing_diorama__"
	_clear_children(static_scene_container)
	_clear_children(surface_container)
	_clear_children(light_container)
	_clear_children(unit_scene_container)
	units_by_id.clear()
	interactables_by_id.clear()
	exit_labels.clear()
	hovered_entity_id = ""
	hovered_interactable_id = ""
	dynamic_torch_lights.clear()

	# A forest clearing at night: moonlight, thick fog swallowing the edges, one campfire.
	var env := env_node.environment
	env.background_mode = Environment.BG_COLOR
	env.sky = null
	env.volumetric_fog_density = 0.012
	env.background_color = Color(0.015, 0.02, 0.04)
	env.ambient_light_color = Color(0.11, 0.14, 0.24)
	env.fog_light_color = Color(0.035, 0.045, 0.08)
	env.fog_density = 0.075
	env.volumetric_fog_albedo = Color(0.10, 0.12, 0.20)
	sun_light.light_color = Color(0.52, 0.62, 0.92)
	sun_light.light_energy = 0.32

	var ground := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 26.0
	gm.bottom_radius = 26.0
	gm.height = 0.2
	gm.radial_segments = 48
	var gmat: StandardMaterial3D = (biome_mat_cache.get("forest_ground", biome_mat_cache["crypt_floor"]) as StandardMaterial3D).duplicate()
	gmat.uv1_scale = Vector3(14.0, 14.0, 14.0)
	gm.material = gmat
	ground.mesh = gm
	ground.position = Vector3(0.0, -0.1, 0.0)
	static_scene_container.add_child(ground)

	# The camp: fire in the middle, a tent and supplies to one side.
	_place_cached_prop("it_campfire", Vector3.ZERO, 0.0, 0.55, null)
	_add_torch_light(Vector3(0.0, 0.9, 0.0), Color(1.0, 0.56, 0.22), 5.2, 9.5, true)
	if vfx_manager:
		# The flames themselves: a dense, short-lived core of soft glow above the logs.
		var flame := vfx_manager.create_fire_particles(Color(1.0, 0.45, 0.12), 0.22)
		flame.amount = 40
		flame.lifetime = 0.55
		flame.draw_pass_1 = VfxManager.glow_sprite_mesh(0.34, Color.WHITE, 1.4)
		flame.position = Vector3(0.0, 0.2, 0.0)
		light_container.add_child(flame)
	_place_cached_prop("prop_tent", Vector3(-2.9, 0.0, -2.4), 40.0, 2.0, null)
	_place_cached_prop("prop_crate", Vector3(-1.2, 0.0, -3.3), 15.0, 0.6, null)
	_place_cached_prop("prop_barrel", Vector3(-0.5, 0.0, -3.6), 0.0, 0.8, null)
	_place_cached_prop("prop_rock_crag", Vector3(2.6, 0.0, -2.2), 70.0, 0.7, null)

	# A ring of dead trees, rocks and brush that fades into the fog.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	for i in 34:
		var ang := float(i) / 34.0 * TAU + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(6.0, 14.0)
		var pos := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var roll := rng.randf()
		if roll < 0.55:
			_place_cached_prop("prop_tree_dead", pos, rng.randf_range(0.0, 360.0), rng.randf_range(3.6, 5.6), null)
		elif roll < 0.78:
			_place_cached_prop("prop_bush", pos, rng.randf_range(0.0, 360.0), rng.randf_range(0.7, 1.2), null)
		else:
			_place_cached_prop("prop_rock_crag", pos, rng.randf_range(0.0, 360.0), rng.randf_range(0.6, 1.4), null)

	# The company resting around the fire, each turned toward it.
	var heroes := [
		{"id": "diorama_brannoc", "name": "Brannoc Ironvow", "archetype": "vanguard", "ang": 2.35},
		{"id": "diorama_sable", "name": "Sable Wren", "archetype": "shadowblade", "ang": 0.55},
		{"id": "diorama_ilyra", "name": "Ilyra Vey", "archetype": "mage", "ang": 4.15},
		{"id": "diorama_kaelan", "name": "Kaelan Bramblethorne", "archetype": "ranger", "ang": 5.35},
	]
	for h: Dictionary in heroes:
		var ang: float = h["ang"]
		var ent := {"id": h["id"], "name": h["name"], "faction": "party", "archetype": h["archetype"], "x": 0, "z": 0, "hp": 12, "maxHp": 12}
		var u := UnitController.new()
		unit_scene_container.add_child(u)
		u.setup(ent, tile_size)
		u.global_position = Vector3(cos(ang) * 1.75, 0.0, sin(ang) * 1.75)
		u.look_at(Vector3.ZERO, Vector3.UP)
		u.set_overhead_enabled(false)
		u.set_selected(false)
		if str(h["id"]) in ["diorama_ilyra", "diorama_kaelan"]:
			u.set_rest_idle("idle_sit")
		units_by_id[h["id"]] = u

	_spawn_ambient_motes(8, 8, "camp", true)
	(light_container.get_child(light_container.get_child_count() - 1) as Node3D).position = Vector3(0.0, 1.35, 0.0)
	return Vector3(0.0, 0.0, 0.0)


func apply_game_state(state: Dictionary, walked_paths: Dictionary, active_id: String) -> void:
	var scene: Dictionary = state.get("scene", {})
	if scene.is_empty():
		return
	var combat_v: Variant = state.get("combat", {})
	var tgs: Array = (combat_v as Dictionary).get("telegraphs", []) if typeof(combat_v) == TYPE_DICTIONARY else []
	_render_telegraphs(tgs)

	var sid := str(scene.get("id", ""))
	var changed_scene := (sid != current_scene_id or static_scene_container.get_child_count() == 0)
	var signature := hash([scene.get("obstacles"), scene.get("interactables"), scene.get("heights"), scene.get("exits"), scene.get("theme"), scene.get("isCamp"), scene.get("ambient"), scene.get("floorColor"), GameBridge.time_of_day(int(state.get("hour", 9)))])
	if changed_scene:
		_clear_children(combat_marks)
		fixture_poses.clear()
		current_scene_id = sid
		_clear_children(unit_scene_container)
		units_by_id.clear()
	if changed_scene or static_signature != signature:
		static_signature = signature
		if not changed_scene:
			_play_prop_breaks(last_obstacles, scene.get("obstacles", []))
		last_obstacles = (scene.get("obstacles", []) as Array).duplicate(true) if typeof(scene.get("obstacles")) == TYPE_ARRAY else []
		_rebuild_static_world(scene)

	_rebuild_surfaces(scene)
	_rebuild_darkness(scene)
	_sync_entities(state, walked_paths if not changed_scene else {}, active_id)

	if changed_scene:
		var focus := Vector3(int(scene.get("width", 14)) * 0.5 * tile_size, 0.0, int(scene.get("depth", 14)) * 0.5 * tile_size)
		if units_by_id.has(active_id) and is_instance_valid(units_by_id[active_id]):
			focus = (units_by_id[active_id] as UnitController).global_position
		scene_rebuilt.emit(focus)


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _rebuild_static_world(scene: Dictionary) -> void:
	_clear_children(static_scene_container)
	_clear_children(light_container)
	dynamic_torch_lights.clear()
	interactables_by_id.clear()
	exit_labels.clear()
	hovered_interactable_id = ""

	var w := maxi(8, int(scene.get("width", 18)))
	var d := maxi(8, int(scene.get("depth", 18)))
	scene_width = w
	scene_depth = d
	nav_grid = AStarGrid2D.new()
	sight_cells.clear()
	nav_grid.region = Rect2i(0, 0, w, d)
	nav_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav_grid.update()
	var theme := str(scene.get("theme", "crypt")).to_lower()
	var is_camp := bool(scene.get("isCamp", false))

	var amb: Dictionary = Realms.THEMES.get(theme, Realms.THEMES.crypt).duplicate()
	if scene.get("ambient") is Dictionary:
		for key in scene.ambient:
			if scene.ambient[key] != null:
				amb[key] = scene.ambient[key]
	var pal := _palette_for_theme(theme, is_camp, amb)
	var scenery := Scenery.new()
	scenery.name = "RealmScenery"
	static_scene_container.add_child(scenery)
	var center := Vector3(w,0,d) * tile_size * 0.5
	var sky_id := str(amb.skyPreset)
	var vista := str(amb.landmarkVista)
	if not Realms.SKY.has(sky_id):
		sky_id = Realms.THEMES.get(theme, Realms.THEMES.crypt).skyPreset
	if vista == "auto":
		vista = Realms.THEMES.get(theme, Realms.THEMES.crypt).landmarkVista
	var exposure := 1.0
	# The hour of the world clock lights open-air areas: warm at dawn and dusk, moonlit at night.
	var sun_energy := 0.7 if is_camp else clampf(float(amb.sunIntensity), 0.45, 2.2)
	var outdoors := not is_camp and RegEx.create_from_string("crypt|cave|cavern|sewer|dungeon|catacomb|tomb|mine|abyss|vault|underdark|barrow|tavern|temple|castle|astral|space").search(theme) == null
	if outdoors:
		var tod := GameBridge.time_of_day(int(GameBridge.game_state.get("hour", 9)))
		if tod == "night" or tod == "evening":
			var moon := Color(0.55, 0.66, 0.95)
			pal.sun = pal.sun.lerp(moon, 0.7)
			pal.ambient = pal.ambient.lerp(Color(0.16, 0.2, 0.34), 0.6)
			pal.sky = pal.sky.lerp(Color(0.02, 0.03, 0.07), 0.7)
			pal.fog = pal.fog.lerp(Color(0.04, 0.05, 0.1), 0.6)
			exposure = 0.25
			if sky_id in ["sunlit_day", "golden_sunset"]:
				sky_id = "moonlit_night"
			sun_energy = 0.55 if tod == "night" else 0.75
		elif tod == "dawn" or tod == "dusk":
			var ember := Color(1.0, 0.62, 0.38)
			pal.sun = pal.sun.lerp(ember, 0.55)
			pal.ambient = pal.ambient.lerp(Color(0.36, 0.26, 0.26), 0.35)
			pal.sky = pal.sky.lerp(Color(0.2, 0.09, 0.07), 0.5)
			sun_energy = 0.9
	var fog_scale := float({"clear":0.24, "misty":0.68, "dense":1.0, "spectral":0.84}.get(amb.fogLevel, 0.7))
	var density := 0.011 if is_camp else clampf(float(amb.fogDensity),0.0,0.035) * fog_scale
	env_node.environment.fog_density = density
	env_node.environment.volumetric_fog_density = density * 0.72
	if is_camp:
		env_node.environment.background_mode = Environment.BG_COLOR
		env_node.environment.sky = null
	else:
		scenery.sky(env_node.environment, sky_id, exposure, theme == "space")
		var preset: Dictionary = Realms.SKY[sky_id]
		pal.sun = pal.sun.lerp(Color(preset.sunColor),0.24)
		pal.fog = pal.fog.lerp(Color(preset.horizon),0.28 * exposure)
		if amb.fogLevel == "spectral":
			pal.fog = pal.fog.lerp(Color("7754ad"),0.35)
		if theme != "space" or vista != "floating_monoliths":
			scenery.vista(vista, center, pal.fog)
		scenery.lighting(center, pal.sun, bool(amb.get("godRays",amb.hasGodRays)), amb.weather == "heavy_storm")
		_add_weather(str(amb.weather), w, d)
	env_node.environment.background_color = pal["sky"]
	env_node.environment.ambient_light_color = pal["ambient"]
	env_node.environment.fog_light_color = pal["fog"]
	env_node.environment.volumetric_fog_albedo = pal["fog"].lightened(0.25)
	sun_light.light_color = pal["sun"]
	sun_light.light_energy = sun_energy

	var ship := theme in ["sky","ocean","space"]
	var floor_pbr := _realm_floor(theme) if not is_camp or ship else biome_mat_cache["forest_ground"] as StandardMaterial3D
	if theme in ["forest", "plains", "swamp", "village"] and not is_camp:
		# Break up the painted pattern with a second, finer layer of forest litter.
		floor_pbr = floor_pbr.duplicate()
		floor_pbr.uv1_scale = Vector3.ONE / 10.5
		floor_pbr.albedo_color = Color("98a88e") if theme != "swamp" else Color("d0ddcb")
		floor_pbr.detail_enabled = true
		floor_pbr.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
		floor_pbr.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		floor_pbr.detail_albedo = biome_mat_cache.forest_ground.albedo_texture
		floor_pbr.detail_normal = biome_mat_cache.forest_ground.normal_texture
		floor_pbr.uv2_triplanar = true
		floor_pbr.uv2_world_triplanar = true
		floor_pbr.uv2_scale = Vector3.ONE / 3.1
	var custom := str(scene.get("floorColor", ""))
	if not is_camp and not custom.is_empty() and custom != amb.floor:
		floor_pbr = floor_pbr.duplicate()
		floor_pbr.albedo_color = floor_pbr.albedo_color.lerp(Color.from_string(custom, Color.WHITE),0.32)
	var wall_source := "crypt_wall"
	if theme in ["tavern", "ocean", "sky", "village"]:
		wall_source = "wood_floor"
	elif theme in ["volcano", "abyssal", "cavern"]:
		wall_source = "abyss_floor"
	elif theme in ["space", "cyberpunk", "steampunk", "glacier", "astral", "celestial"]:
		wall_source = theme
	var wall_pbr := biome_mat_cache[wall_source].duplicate() as StandardMaterial3D
	wall_pbr.albedo_color = wall_pbr.albedo_color.lerp(Color(amb.groundColor).lightened(0.25),0.52)
	if theme in ["cyberpunk","space","steampunk"]:
		wall_pbr.metallic = 0.56
	if theme in ["ocean","sky","island"]:
		scenery.sea(center, theme == "sky", pal.sun)

	var tile_mm := MultiMesh.new()
	tile_mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(tile_size * 0.999, 1.2, tile_size * 0.99)
	box.material = floor_pbr
	tile_mm.mesh = box
	tile_mm.instance_count = w * d

	var heights: Variant = scene.get("heights", [])
	terrain_heights = heights if heights is Array else []
	_find_stair_cells(scene)
	var elevated_ship := ship and terrain_heights.any(func(h): return int(h) > 0)
	var placed := 0
	var deck_bounds := Rect2()
	var idx_counter := 0
	for z in range(d):
		for x in range(w):
			var elev := 0
			if typeof(heights) == TYPE_ARRAY and idx_counter < heights.size():
				elev = int(heights[idx_counter])
			# Under a flight of stairs the floor sits at the bottom, so the steps show.
			if stair_cells.has(Vector2i(x, z)):
				elev = int(stair_cells[Vector2i(x, z)].lo)
			elif elevated_ship and elev <= 0:
				nav_grid.set_point_solid(Vector2i(x,z))
				idx_counter += 1
				continue
			if elevated_ship:
				var cell := Rect2(x,z,1,1)
				deck_bounds = deck_bounds.merge(cell) if placed else cell
			var y_top := elev * 0.45 - 0.6
			var xf := Transform3D(Basis(), Vector3((x + 0.5) * tile_size, y_top, (z + 0.5) * tile_size))
			tile_mm.set_instance_transform(placed, xf)
			placed += 1
			idx_counter += 1
	tile_mm.visible_instance_count = placed
	if elevated_ship and theme == "space" and placed > 0:
		scenery.starship(deck_bounds, tile_size, terrain_heights, w)
	elif elevated_ship and placed > 0:
		var mid := deck_bounds.get_center() * tile_size
		scenery.rig(Vector3(mid.x,0,mid.y), deck_bounds.size.x*tile_size/2, deck_bounds.size.y*tile_size/2, theme == "sky")

	var mm_inst := MultiMeshInstance3D.new()
	mm_inst.multimesh = tile_mm
	static_scene_container.add_child(mm_inst)

	# Obstacles
	var obstacles: Variant = scene.get("obstacles", [])
	prop_marker_container = Node3D.new()
	prop_marker_container.name = "BreakableMarkers"
	prop_marker_container.visible = false
	static_scene_container.add_child(prop_marker_container)
	if typeof(obstacles) == TYPE_ARRAY:
		for obs in obstacles:
			if str(obs.get("type", "")) in GameBridge.breakable_props:
				_add_prop_marker(int(obs.get("x", 0)), int(obs.get("z", 0)))
	if typeof(obstacles) == TYPE_ARRAY:
		for obs in obstacles:
			if typeof(obs) != TYPE_DICTIONARY:
				continue
			var ox := int(obs.get("x", 0))
			var oz := int(obs.get("z", 0))
			var ow := maxi(1, int(obs.get("w", 1)))
			var od := maxi(1, int(obs.get("d", 1)))
			var kind := str(obs.get("type", "wall"))
			var difficult := kind in GameBridge.difficult_terrain
			var passable := difficult or kind in ["stairs", "climbable_ladder", "archway", "ancient_root_arch"]
			for dx in range(ow):
				for dz in range(od):
					var cell := Vector2i(ox + dx, oz + dz)
					if kind in GameBridge.sight_blockers:
						sight_cells[cell] = true
					if nav_grid.is_in_boundsv(cell):
						if not passable:
							nav_grid.set_point_solid(cell, true)
						elif difficult:
							nav_grid.set_point_weight_scale(cell, 2.0)
			# Deck cutouts reveal the sea beneath the ship.
			if kind == "space_void" or (kind == "water" and elevated_ship):
				continue
			_spawn_obstacle(obs, wall_pbr, passable, theme, scenery)

	if theme in ["forest", "swamp", "plains", "village"] and not is_camp:
		_dress_verges(scene, theme)
		if theme in ["forest", "swamp"]:
			_tree_line(scene, theme)

	_dress_floor(scene, theme)

	# Interactables
	var interactables: Variant = scene.get("interactables", [])
	if typeof(interactables) == TYPE_ARRAY:
		for it in interactables:
			if typeof(it) != TYPE_DICTIONARY or bool(it.get("hidden", false)):
				continue
			var kind := str(it.get("type", ""))
			var status := str(it.get("state", ""))
			if kind == "cracked_wall" and status in ["used", "open"]:
				continue
			_spawn_interactable(it, scenery if theme == "space" else null)

	# Exit Portals
	var exits: Variant = scene.get("exits", [])
	if typeof(exits) == TYPE_ARRAY:
		for ex in exits:
			if typeof(ex) == TYPE_DICTIONARY:
				_spawn_exit(ex, w, d, scenery if theme == "space" else null)

	# Camp hearth light or atmospheric dungeon sconces
	if is_camp:
		var camp_mid := Vector3(w * 0.5 * tile_size, 2.8, d * 0.5 * tile_size)
		_add_torch_light(camp_mid, Color(1.0, 0.64, 0.30), 4.2, 15.0, false)
	else:
		_add_torch_light(Vector3(w * 0.28 * tile_size, 3.0, d * 0.72 * tile_size), pal["torch"], 4.6, 18.0, false)
		_add_torch_light(Vector3(w * 0.72 * tile_size, 3.0, d * 0.28 * tile_size), pal["torch"], 4.6, 18.0, false)
	if is_camp:
		_spawn_ambient_motes(w, d, theme, is_camp)


# Extend the canopy beyond the far banks without putting trees on paths.
func _tree_line(scene: Dictionary, theme: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("canopy" + str(scene.get("id", "")))
	var tree: Mesh = prop_mesh_cache.get(_kit_key("tree", theme, ""))
	if tree == null:
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = tree
	batch.instance_count = (scene_width + scene_depth) * 2
	var tree_height := maxf(0.1, tree.get_aabb().size.y)
	var i := 0
	for side in [-1,1]:
		for step in scene_width + scene_depth:
			var horizontal := step < scene_width
			var along := (step if horizontal else step-scene_width) + rng.randf()
			var offset := rng.randf_range(1.3,3.4)
			var edge := -offset if side < 0 else (scene_depth if horizontal else scene_width)+offset
			var pos := (Vector3(along,0,edge) if horizontal else Vector3(edge,0,along))*tile_size
			var factor := rng.randf_range(3.9,7.0)/tree_height
			pos.y = -tree.get_aabb().position.y*factor - 0.4
			batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*factor),pos))
			i += 1
	var layer := MultiMeshInstance3D.new()
	layer.multimesh = batch
	static_scene_container.add_child(layer)


# A single instanced mesh for each layer keeps the walkable centre of each
# tile clear and keeps the same clumps in place across saves and door changes.
func _dress_verges(scene: Dictionary, theme: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(scene.get("id", "")))
	var excluded := {}
	for item in scene.get("interactables", []) + scene.get("exits", []) + scene.get("surfaces", []):
		excluded[Vector2i(int(item.x), int(item.z))] = true
	for key: String in ["prop_bush", "prop_rock_crag", "prop_mushroom"]:
		if not prop_mesh_cache.has(key):
			continue
		var transforms: Array[Transform3D] = []
		var mesh: Mesh = prop_mesh_cache[key]
		var bounds := mesh.get_aabb()
		for z in scene_depth:
			for x in scene_width:
				var cell := Vector2i(x,z)
				if nav_grid.is_point_solid(cell) or excluded.has(cell) or stair_cells.has(cell):
					continue
				var margin := mini(mini(x, z), mini(scene_width - x - 1, scene_depth - z - 1))
				var density := 0.65 if margin <= 1 else 0.17
				if theme == "village":
					density *= 0.38
				if key != "prop_bush":
					density *= 0.36
				if rng.randf() > density:
					continue
				var radius := rng.randf_range(0.11,0.28) if margin > 1 else rng.randf_range(0.22,0.55)
				var scale_factor := radius / maxf(0.1, bounds.size.y)
				var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor)
				var pos := Vector3(x + (0.15 if rng.randf() < 0.5 else 0.85), 0, z+rng.randf_range(0.12,0.88))*tile_size
				pos.y = ground_y(x,z) - bounds.position.y*scale_factor
				transforms.append(Transform3D(basis,pos))
		if transforms.is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i, transforms[i])
		var layer := MultiMeshInstance3D.new()
		layer.multimesh = batch
		static_scene_container.add_child(layer)


func _place_cached_prop(mesh_key: String, pos: Vector3, rot_deg: float, target_h: float, override_mat: Material) -> bool:
	if not prop_mesh_cache.has(mesh_key):
		return false
	var mi := MeshInstance3D.new()
	mi.mesh = prop_mesh_cache[mesh_key]
	if override_mat != null:
		mi.material_override = override_mat
	mi.position = pos
	mi.rotation_degrees.y = rot_deg
	var aabb := mi.mesh.get_aabb()
	if aabb.size.y > 0.05:
		var s := clampf(target_h / aabb.size.y, 0.5, 2.6)
		mi.scale = Vector3.ONE * s
		mi.position.y = pos.y - aabb.position.y * s
	static_scene_container.add_child(mi)
	return true


static func _kit_key(kind: String, theme: String, style: String) -> String:
	match kind:
		"desert_oasis_well": return "it_well"
		"grand_chandelier": return "it_hanging_chandelier"
		"tree":
			if theme in ["volcano","cavern","crypt","swamp","abyssal","sanguine","sewer"]:
				return "prop_tree_dead"
			if theme in ["island","ocean","desert"]:
				return "prop_tree_palm"
			return "prop_tree_pine" if theme in ["glacier","mountain"] else "prop_tree_oak"
		"pillar":
			if style == "timber" or theme == "tavern":
				return "prop_timber_post"
			if theme in ["space","cyberpunk","steampunk","astral"]:
				return "prop_pillar_tech"
			if theme in ["temple","desert","ruins","celestial"]:
				return "prop_pillar_temple"
		"rock":
			if theme in ["volcano","abyssal"]:
				return "prop_rock_lava"
			if theme in ["glacier","mountain"]:
				return "prop_rock_ice"
		"tent":
			if theme == "desert":
				return "prop_desert_tent"
	return OBSTACLE_MESH_MAP.get(kind, "prop_" + str(OBSTACLE_ALIASES.get(kind, kind)))


func _spawn_obstacle(obs: Dictionary, wall_mat: StandardMaterial3D, passable: bool, theme: String, scenery: Scenery) -> void:
	var kind := str(obs.get("type", "wall")).to_lower()
	var ox := float(obs.get("x", 0))
	var oz := float(obs.get("z", 0))
	var ow := maxf(1.0, float(obs.get("w", 1)))
	var od := maxf(1.0, float(obs.get("d", 1)))
	var oh := float(obs.get("h", 0.0))
	var rot_deg := float(obs.get("rot", 0.0))

	var pos := Vector3((ox + ow * 0.5) * tile_size, ground_y(int(ox), int(oz)), (oz + od * 0.5) * tile_size)
	if theme == "space" and scenery.ship_fixture(scenery, kind, pos, rot_deg, tile_size):
		return
	if scenery.local_prop(kind, pos, Vector3(ow * tile_size, oh, od * tile_size), rot_deg):
		return
	var mesh_key := _kit_key(kind, theme, str(obs.get("wallStyle", "")))
	if prop_mesh_cache.has(mesh_key) and kind != "stairs":
		var tgt_h := oh if oh > 0.2 else float(PROP_HEIGHTS.get(kind, 3.5 if kind == "tree" else 1.35))
		if passable and kind not in ["archway", "climbable_ladder", "ancient_root_arch"]:
			tgt_h = minf(tgt_h, 0.6)
		if _place_cached_prop(mesh_key, pos, rot_deg, tgt_h, null):
			return

	if kind == "stairs":
		_spawn_stair_flight(obs, _realm_floor("space") if theme == "space" else weathered_stone_mat, scenery if theme == "space" else null)
		return
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var h := oh if oh > 0.2 else (2.5 if kind == "wall" else 1.2)
	if passable:
		h = 0.08
		if kind in ["archway", "ancient_root_arch"]:
			if _place_cached_prop("it_portal_arch", pos, rot_deg, 2.8, weathered_stone_mat):
				return
			pos.y += 2.7
			h = 0.35
	bm.size = Vector3(ow * tile_size * 0.98, h, od * tile_size * 0.98)
	bm.material = wall_mat
	wall.mesh = bm
	wall.position = Vector3(pos.x, pos.y + h * 0.5, pos.z)
	static_scene_container.add_child(wall)


## A real flight of stone steps (with low side walls) across each stair cell, from the lower
## floor up to the higher one, so it reads as a way up rather than a slab on the ground.
func _spawn_stair_flight(obs: Dictionary, surface: Material, ship: Scenery) -> bool:
	var drew := false
	for dx in range(maxi(1, int(obs.get("w", 1)))):
		for dz in range(maxi(1, int(obs.get("d", 1)))):
			var c := Vector2i(int(obs.get("x", 0)) + dx, int(obs.get("z", 0)) + dz)
			if not stair_cells.has(c):
				continue
			drew = true
			var st: Dictionary = stair_cells[c]
			var y_lo := float(st.lo) * 0.45
			var y_hi := float(st.hi) * 0.45
			var dir: Vector2i = st.dir
			var fwd := Vector3(dir.x, 0, dir.y)
			var side := Vector3(-dir.y, 0, dir.x)
			var center := Vector3((c.x + 0.5) * tile_size, 0.0, (c.y + 0.5) * tile_size)
			var steps := maxi(3, int(round((y_hi - y_lo) / 0.15)))
			var run := tile_size / steps
			for i in range(steps):
				var top := y_lo + (y_hi - y_lo) * float(i + 1) / steps
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				var depth := tile_size - run * i
				bm.size = Vector3(absf(side.x) * tile_size * 0.86 + absf(fwd.x) * depth, top - y_lo + 0.02, absf(side.z) * tile_size * 0.86 + absf(fwd.z) * depth)
				bm.material = surface
				mi.mesh = bm
				# Each step is a block reaching back to the top, so the flight looks solid from the side.
				var mid_along := -tile_size * 0.5 + run * i + depth * 0.5
				mi.position = center + fwd * mid_along + Vector3(0, y_lo + (top - y_lo) * 0.5, 0)
				static_scene_container.add_child(mi)
				if ship:
					var lip := center + fwd * (run*i-tile_size*0.5+0.04) + Vector3.UP*(top+0.018)
					ship._part(ship, lip, side.abs()*tile_size*0.75+fwd.abs()*0.07+Vector3.UP*0.03, Color("ffae36"), "box", true)
			# Low walls along both sides, sloping with the steps.
			for sgn in [-1.0, 1.0]:
				var wall := MeshInstance3D.new()
				var wm := BoxMesh.new()
				var rise := y_hi - y_lo
				var slope_len := sqrt(tile_size * tile_size + rise * rise)
				wm.size = Vector3(0.12, 0.28, slope_len)
				wm.material = surface
				wall.mesh = wm
				var wpos: Vector3 = center + side * (tile_size * 0.47 * sgn) + Vector3(0, y_lo + rise * 0.5 + 0.14, 0)
				wall.transform = Transform3D(Basis.looking_at(fwd * tile_size + Vector3(0, rise, 0), Vector3.UP), wpos)
				static_scene_container.add_child(wall)
	return drew


const CHANDELIER_Y := 2.7


func _flat_mat(col: Color, emissive: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = 0.6
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


## Small things on the floor: found traps (bear trap, tripwire, rune mine) and fallen bodies.
## Spent traps lie sprung or dark. These used to draw as chests.
func _build_floor_fixture(holder: Node3D, kind: String, spent: bool) -> void:
	var iron := _flat_mat(Color(0.22, 0.20, 0.19), 0.0, 0.75)
	match kind:
		"bear_trap":
			var plate := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.18
			cm.bottom_radius = 0.2
			cm.height = 0.04
			plate.mesh = cm
			plate.material_override = iron
			plate.position.y = 0.03
			holder.add_child(plate)
			# Two toothed jaws: open flat, or snapped shut.
			for sgn in [-1.0, 1.0]:
				var jaw := Node3D.new()
				jaw.position = Vector3(0, 0.04, 0)
				jaw.rotation.x = sgn * (0.15 if not spent else 1.35)
				holder.add_child(jaw)
				var arc := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.30
				tm.outer_radius = 0.34
				arc.mesh = tm
				arc.material_override = iron
				arc.scale = Vector3(1.0, 0.4, 0.5)
				arc.position = Vector3(0, 0, sgn * 0.17)
				jaw.add_child(arc)
				for i in range(5):
					_add_box(jaw, Vector3(0.03, 0.08, 0.03), Vector3(-0.24 + i * 0.12, 0.04, sgn * 0.02), iron)
		"tripwire":
			for sgn in [-1.0, 1.0]:
				_add_box(holder, Vector3(0.06, 0.3, 0.06), Vector3(sgn * 0.62, 0.15, 0), _flat_mat(Color(0.36, 0.26, 0.16)))
			if not spent:
				_add_box(holder, Vector3(1.24, 0.012, 0.012), Vector3(0, 0.2, 0), _flat_mat(Color(0.95, 0.78, 0.40), 1.2, 0.8))
			else:
				_add_box(holder, Vector3(0.4, 0.012, 0.012), Vector3(-0.42, 0.02, 0.05), _flat_mat(Color(0.7, 0.6, 0.35), 0.0, 0.8), 0.4)
		"arcane_mine":
			var disc := MeshInstance3D.new()
			var dm := CylinderMesh.new()
			dm.top_radius = 0.34
			dm.bottom_radius = 0.38
			dm.height = 0.05
			disc.mesh = dm
			disc.material_override = _flat_mat(Color(0.16, 0.14, 0.22))
			disc.position.y = 0.03
			holder.add_child(disc)
			var rune := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.2
			rm.outer_radius = 0.27
			rune.mesh = rm
			rune.scale = Vector3(1, 0.1, 1)
			rune.position.y = 0.07
			rune.material_override = _flat_mat(Color(0.75, 0.35, 1.0) if not spent else Color(0.25, 0.2, 0.3), 0.0 if spent else 2.5)
			holder.add_child(rune)
			if not spent:
				var gl := OmniLight3D.new()
				gl.light_color = Color(0.75, 0.40, 1.0)
				gl.light_energy = 0.9
				gl.omni_range = 2.2
				gl.position.y = 0.3
				holder.add_child(gl)
		"corpse":
			# A body under a torn cloak: torso, head and limbs lying on their side.
			var cloth := _flat_mat(Color(0.20, 0.17, 0.15))
			var skin := _flat_mat(Color(0.62, 0.56, 0.50))
			var body := Node3D.new()
			body.rotation.y = 0.6
			holder.add_child(body)
			var torso := MeshInstance3D.new()
			var cap := CapsuleMesh.new()
			cap.radius = 0.2
			cap.height = 0.85
			torso.mesh = cap
			torso.material_override = cloth
			torso.rotation.z = PI * 0.5
			torso.position = Vector3(0, 0.17, 0)
			body.add_child(torso)
			var head := MeshInstance3D.new()
			var hs := SphereMesh.new()
			hs.radius = 0.12
			hs.height = 0.24
			head.mesh = hs
			head.material_override = skin
			head.position = Vector3(0.55, 0.14, 0.04)
			body.add_child(head)
			for sgn in [-1.0, 1.0]:
				_add_box(body, Vector3(0.5, 0.1, 0.1), Vector3(-0.6, 0.07, sgn * 0.1), cloth, sgn * 0.15)
				_add_box(body, Vector3(0.4, 0.08, 0.08), Vector3(0.05, 0.07, sgn * 0.3), cloth, sgn * 0.6)
			# The cloak spread on the floor.
			_add_box(body, Vector3(1.1, 0.02, 0.7), Vector3(-0.05, 0.015, 0), _flat_mat(Color(0.14, 0.10, 0.09)))


## An iron ring of candles hanging on chains above the floor (shoot it to drop it), or its wreck.
func _build_chandelier(holder: Node3D, hanging: bool, lit: bool) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.14, 0.13)
	iron.metallic = 0.7
	iron.roughness = 0.45
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color(0.93, 0.88, 0.74)
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.72, 0.30)
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.62, 0.22)
	flame.emission_energy_multiplier = 3.0
	var y := CHANDELIER_Y if hanging else 0.08
	var tilt := 0.0 if hanging else 0.35
	var rig := Node3D.new()
	rig.position.y = y
	rig.rotation.x = tilt
	holder.add_child(rig)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.56
	tm.outer_radius = 0.66
	ring.mesh = tm
	ring.material_override = iron
	rig.add_child(ring)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.05
	hm.bottom_radius = 0.12
	hm.height = 0.35
	hub.mesh = hm
	hub.material_override = iron
	rig.add_child(hub)
	for i in range(6):
		var a := TAU * i / 6.0
		var p := Vector3(cos(a) * 0.61, 0.0, sin(a) * 0.61)
		var spoke := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.04, 0.04, 0.6)
		spoke.mesh = sm
		spoke.material_override = iron
		spoke.position = p * 0.5
		spoke.rotation.y = -a + PI * 0.5
		rig.add_child(spoke)
		var candle := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.05
		cm.height = 0.2 if hanging else 0.12
		candle.mesh = cm
		candle.material_override = wax
		candle.position = p + Vector3(0, 0.12, 0)
		rig.add_child(candle)
		if hanging and lit:
			var f := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.035
			fm.height = 0.1
			f.mesh = fm
			f.material_override = flame
			f.position = p + Vector3(0, 0.26, 0)
			rig.add_child(f)
	if hanging:
		# Chains up into the dark, so it clearly hangs and has something to cut.
		for i in range(3):
			var a2 := TAU * i / 3.0
			var chain := MeshInstance3D.new()
			var chm := CylinderMesh.new()
			chm.top_radius = 0.018
			chm.bottom_radius = 0.018
			chm.height = 3.0
			chain.mesh = chm
			chain.material_override = iron
			var base := Vector3(cos(a2) * 0.6, CHANDELIER_Y, sin(a2) * 0.6)
			var top := Vector3(0, CHANDELIER_Y + 2.8, 0)
			chain.transform = Transform3D(Basis(Quaternion(Vector3.UP, (top - base).normalized())), (base + top) * 0.5)
			holder.add_child(chain)
		if lit:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.70, 0.38)
			light.light_energy = 2.4
			light.omni_range = 7.0
			light.position.y = CHANDELIER_Y
			holder.add_child(light)
		# A faint ring on the floor marks where it would land.
		var mark := MeshInstance3D.new()
		var mm := TorusMesh.new()
		mm.inner_radius = 0.9
		mm.outer_radius = 1.0
		mark.mesh = mm
		mark.position.y = 0.04
		mark.scale = Vector3(1.0, 0.05, 1.0)
		var mmat := StandardMaterial3D.new()
		mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mmat.albedo_color = Color(1.0, 0.62, 0.25, 0.35)
		mark.material_override = mmat
		holder.add_child(mark)


# The second mesh in each original kit is authored around its hinge.
const FIXTURE_PARTS := {
	"chest": ["it_chest_lid", Vector3(0, 0.34, -0.20)],
	"door": ["it_door_leaf", Vector3(-0.38, 0, 0)],
	"lever": ["it_lever_arm", Vector3(0, 0.24, 0)],
	"pressure_plate": ["it_pressure_plate_pad", Vector3.ZERO],
	"mirror_prism": ["it_mirror_prism_mirror", Vector3.ZERO],
	"drawbridge": ["it_drawbridge_leaf", Vector3(0, 0.04, 0.40)],
	"chime_bell": ["it_chime_bell_swing", Vector3(0, 1.16, 0)],
	"sluice_valve": ["it_sluice_valve_wheel", Vector3(0, 0.74, 0)],
}


func _attach_fixture_part(base: MeshInstance3D, it: Dictionary) -> void:
	var kind := str(it.get("type", ""))
	if not FIXTURE_PARTS.has(kind):
		return
	var def: Array = FIXTURE_PARTS[kind]
	if not prop_mesh_cache.has(def[0]):
		return
	var part := MeshInstance3D.new()
	part.mesh = prop_mesh_cache[def[0]]
	part.position = def[1]
	base.add_child(part)
	var id := str(it.get("id", ""))
	var active := str(it.get("state", "")) in ["open", "used", "active", "lit", "looted"]
	var angle := float(it.get("rot", 0))
	var pose := Vector2(float(active), angle)
	var old: Vector2 = fixture_poses.get(id, pose)
	fixture_poses[id] = pose
	var prop := "rotation_degrees:x"
	var ends := Vector2.ZERO
	match kind:
		"chest": ends.y = -104
		"door":
			prop = "rotation_degrees:y"
			ends.y = -98
		"lever": ends = Vector2(-40, 40)
		"pressure_plate":
			prop = "position:y"
			ends.y = -0.045
		"drawbridge": ends.y = -90
		"sluice_valve":
			prop = "rotation_degrees:y"
			ends.y = 270
		"mirror_prism":
			# The holder already carries the new orientation.
			if angle != old.y:
				part.rotation.y = -PI / 2
				part.create_tween().tween_property(part, "rotation:y", 0.0, 0.32)
			return
		"chime_bell":
			if active and old != pose:
				var swing := part.create_tween().set_trans(Tween.TRANS_SINE)
				for tilt in [32, -21, 12, -5, 0]:
					swing.tween_property(part, "rotation_degrees:z", float(tilt), 0.15)
			return
	part.set_indexed(NodePath(prop), lerpf(ends.x, ends.y, old.x))
	if old.x != pose.x:
		part.create_tween().set_trans(Tween.TRANS_SINE).tween_property(part, NodePath(prop), lerpf(ends.x, ends.y, pose.x), 0.36)


func _spawn_interactable(it: Dictionary, ship: Scenery = null) -> void:
	var it_id := str(it.get("id", ""))
	var kind := str(it.get("type", "chest")).to_lower()
	var ix := float(it.get("x", 0))
	var iz := float(it.get("z", 0))
	var rot_deg := float(it.get("rot", 0))
	var pos := Vector3((ix + 0.5) * tile_size, ground_y(int(ix), int(iz)), (iz + 0.5) * tile_size)

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_deg

	var mesh_key: String = INTERACTABLE_MESH_MAP.get(kind, "it_" + kind if prop_mesh_cache.has("it_" + kind) else ("prop_" + kind if prop_mesh_cache.has("prop_" + kind) else "it_chest_base"))
	var hanging := kind == "hanging_chandelier" and str(it.get("state", "")) != "used"
	if ship and ship.ship_fixture(holder, kind, Vector3.ZERO, 0, tile_size):
		pass
	elif kind == "hanging_chandelier":
		_build_chandelier(holder, hanging, str(it.get("state", "")) != "unlit")
	elif kind in ["bear_trap", "tripwire", "arcane_mine", "corpse"]:
		_build_floor_fixture(holder, kind, str(it.get("state", "")) in ["used", "disarmed", "open"])
	elif prop_mesh_cache.has(mesh_key):
		var mi := MeshInstance3D.new()
		mi.mesh = prop_mesh_cache[mesh_key]
		if kind == "chest" and not it.get("blocksMovement", true):
			mi.scale = Vector3(0.55, 0.35, 0.55)
			mi.position.x = tile_size * 0.28
		var aabb := mi.mesh.get_aabb()
		if aabb.size.y > 0.05:
			var target_h := 2.3 if kind in ["portal", "door", "rune_pillar"] else 1.25
			var s := clampf(target_h / aabb.size.y, 0.5, 2.2)
			mi.scale *= s
			mi.position.y = -aabb.position.y * mi.scale.y
		holder.add_child(mi)
		_attach_fixture_part(mi, it)

	var body := StaticBody3D.new()
	body.set_meta("interactable_id", it_id)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 1.5, 1.2)
	cs.shape = shape
	cs.position.y = 0.75
	if hanging:
		# Click the chandelier itself, up in the air.
		shape.size = Vector3(1.4, 1.2, 1.4)
		cs.position.y = CHANDELIER_Y
	body.add_child(cs)
	holder.add_child(body)

	var lbl := Label3D.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, CHANDELIER_Y + 1.1 if hanging else 1.95, 0.0)
	lbl.text = str(it.get("name", kind.capitalize()))
	lbl.font_size = 28
	lbl.pixel_size = 0.0046
	lbl.modulate = Color(1.0, 0.45, 0.40) if kind in ["bear_trap", "tripwire", "arcane_mine"] else (Color(0.78, 0.74, 0.68) if kind == "corpse" else Color(0.55, 0.88, 0.98))
	holder.add_child(lbl)

	var halo := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.74
	hm.bottom_radius = 0.78
	hm.height = 0.025
	halo.mesh = hm
	halo.position = Vector3(0.0, 0.03, 0.0)
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.albedo_color = Color(0.42, 0.92, 0.84, 0.42)
	halo.material_override = hmat
	halo.visible = false
	holder.add_child(halo)

	# Names show on hover or while Alt is held (BG3-style), not as small text all over the map.
	# Found traps keep theirs: they are a warning.
	var always := kind in ["bear_trap", "tripwire", "arcane_mine"] and str(it.get("state", "")) != "used"
	lbl.visible = always
	interactables_by_id[it_id] = {"holder": holder, "label": lbl, "ring": halo, "data": it, "base_col": lbl.modulate, "always": always}
	static_scene_container.add_child(holder)

	if kind in ["brazier", "campfire", "portal", "crystal_beacon"]:
		var col := Color(0.35, 0.85, 1.0) if kind in ["portal", "crystal_beacon"] else Color(1.0, 0.58, 0.20)
		_add_torch_light(pos + Vector3(0.0, 1.2, 0.0), col, 5.4, 15.0, true)


func _spawn_exit(ex: Dictionary, w: int, d: int, ship: Scenery = null) -> void:
	var ex_id := str(ex.get("id", ex.get("label", "exit")))
	var side := str(ex.get("side", "")).to_lower()
	var gx := int(ex.get("x", w / 2))
	var gz := int(ex.get("z", 1))
	if not side in ["north", "south", "east", "west"]:
		# Older saves: infer the edge from the position.
		var best := gz
		side = "north"
		if d - 1 - gz < best:
			best = d - 1 - gz
			side = "south"
		if gx < best:
			best = gx
			side = "west"
		if w - 1 - gx < best:
			side = "east"
	var kind := str(ex.get("kind", "portal")).to_lower()
	var is_return := bool(ex.get("isReturn", false))
	var pos := Vector3((gx + 0.5) * tile_size, ground_y(gx, gz), (gz + 0.5) * tile_size)
	# Unit vector pointing out of the map through this edge, and a facing so arches/doors span the passage.
	var outward := Vector3(0, 0, -1)
	match side:
		"south":
			outward = Vector3(0, 0, 1)
		"west":
			outward = Vector3(-1, 0, 0)
		"east":
			outward = Vector3(1, 0, 0)
	var rot_deg := 90.0 if side in ["east", "west"] else 0.0

	var tag := "EXIT"
	var label_col := Color(0.45, 0.95, 1.0)
	if ship:
		tag = "AIRLOCK"
		ship.ship_fixture(ship, "archway", pos, rot_deg, tile_size)
		_spawn_exit_veil(pos, outward, label_col, 1.46, 2.14)
		_spawn_exit_beyond(pos, outward, _realm_floor("space"))
	else:
		match kind:
			"door":
				tag = "DOORWAY"
				label_col = Color(1.0, 0.82, 0.55)
				if not _place_cached_prop("it_door_frame", pos, rot_deg, 2.4, weathered_wood_mat):
					_place_cached_prop("prop_archway", pos, rot_deg, 2.6, weathered_stone_mat)
				_spawn_exit_veil(pos, outward, Color(1.0, 0.70, 0.36), 1.45, 2.15)
				_spawn_exit_beyond(pos, outward, weathered_stone_mat)
				_add_torch_light(pos + Vector3(0, 2.0, 0) - outward * 0.4, Color(1.0, 0.66, 0.32), 2.6, 8.0, false)
			"stairs":
				tag = "STAIRS"
				label_col = Color(0.85, 0.88, 0.95)
				_place_cached_prop("prop_archway", pos, rot_deg, 2.6, weathered_stone_mat)
				_spawn_exit_steps(pos, outward)
				_spawn_exit_veil(pos, outward, Color(0.80, 0.86, 1.0), 1.5, 2.2)
				_add_torch_light(pos + Vector3(0, 1.6, 0), Color(0.95, 0.78, 0.55), 2.0, 7.0, false)
			"path":
				tag = "TRAIL"
				label_col = Color(0.86, 0.95, 0.62)
				_spawn_exit_trail(pos, outward, rot_deg)
				_spawn_exit_beyond(pos, outward, null)
			_:
				tag = "PORTAL"
				_place_cached_prop("it_portal_arch", pos, rot_deg, 2.4, weathered_stone_mat)
				_spawn_exit_veil(pos, outward, Color(0.38, 0.88, 1.0), 1.5, 2.2)
				_add_torch_light(pos + Vector3(0, 1.5, 0), Color(0.38, 0.88, 1.0), 4.8, 13.0, true)
	# Every travel point gets the same ground cue: a glowing ring and chevrons flowing out through it.
	_spawn_exit_marker(pos, outward, label_col)

	var body := StaticBody3D.new()
	body.set_meta("exit_id", ex_id)
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.5, 2.2, 1.5)
	cs.shape = shape
	cs.position.y = 1.1
	body.add_child(cs)

	var lbl := Label3D.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 2.65 if kind != "path" else 2.0, 0.0)
	lbl.text = "%s%s\n%s · click to travel" % ["« " if is_return else "➜ ", str(ex.get("label", "Travel")), tag]
	lbl.font_size = 30
	lbl.pixel_size = 0.0046
	lbl.modulate = label_col
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0, 0, 0, 0.85)
	lbl.no_depth_test = true
	body.add_child(lbl)
	exit_labels.append(lbl)
	static_scene_container.add_child(body)


## A glowing threshold filling the doorway, brighter at the floor and shimmering, so the frame reads as
## an opening onto somewhere else rather than an empty frame.
func _spawn_exit_veil(pos: Vector3, outward: Vector3, col: Color, width: float, height: float) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(width, height)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 tint : source_color;
void fragment() {
	float up = 1.0 - UV.y;
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float shimmer = 0.82 + 0.18 * sin(TIME * 2.2 + UV.y * 9.0 + UV.x * 3.0);
	float a = (0.75 * (1.0 - smoothstep(0.0, 0.85, up)) + 0.12) * edge * shimmer;
	ALBEDO = tint.rgb * a;
	ALPHA = a;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", col)
	qm.material = mat
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, height * 0.5 + 0.02, 0)
	# The quad faces along the passage, spanning the doorway.
	mi.rotation.y = atan2(outward.x, outward.z)
	static_scene_container.add_child(mi)


## The floor carries on past the map edge and fades into darkness, so the exit reads as leading away.
func _spawn_exit_beyond(pos: Vector3, outward: Vector3, floor_mat: Material) -> void:
	if floor_mat == null or not (floor_mat is StandardMaterial3D):
		return
	var along := absf(outward.x) > 0.5
	var seg := tile_size * 0.5
	for i in range(5):
		var m := (floor_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		var k := 0.6 - i * 0.14
		m.albedo_color = Color(m.albedo_color.r * k, m.albedo_color.g * k, m.albedo_color.b * k)
		var slab := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(seg if along else tile_size * 0.9, 0.12, tile_size * 0.9 if along else seg)
		bm.material = m
		slab.mesh = bm
		slab.position = pos + outward * (tile_size * 0.5 + seg * (i + 0.5)) + Vector3(0, -0.06 - i * 0.02, 0)
		static_scene_container.add_child(slab)


## The shared travel cue: a soft ring on the exit cell and three chevrons sliding outward through it.
func _spawn_exit_marker(pos: Vector3, outward: Vector3, col: Color) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = tile_size * 0.40
	tm.outer_radius = tile_size * 0.47
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.75)
	tm.material = rmat
	ring.mesh = tm
	ring.scale = Vector3(1, 0.08, 1)
	ring.position = pos + Vector3(0, 0.05, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	static_scene_container.add_child(ring)
	var pulse := ring.create_tween().set_loops()
	pulse.tween_property(rmat, "albedo_color:a", 0.25, 0.9).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(rmat, "albedo_color:a", 0.8, 0.9).set_trans(Tween.TRANS_SINE)

	# Chevrons flowing outward along a strip from the cell through the threshold.
	var strip := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(tile_size * 0.55, tile_size * 1.3)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 tint : source_color;
void fragment() {
	// UV.y runs outward. Three chevrons per strip, scrolling outward.
	float v = fract(UV.y * 3.0 - TIME * 0.9);
	float x = abs(UV.x - 0.5) * 2.0;
	float d = abs((v - 0.25) - (1.0 - x) * 0.45);
	float line = 1.0 - smoothstep(0.05, 0.12, d);
	float fade = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.75, 1.0, UV.y));
	float a = line * fade * step(x, 0.95);
	ALBEDO = tint.rgb * a * 1.4;
	ALPHA = a;
}
"""
	var cmat := ShaderMaterial.new()
	cmat.shader = sh
	cmat.set_shader_parameter("tint", col)
	pm.material = cmat
	strip.mesh = pm
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.position = pos + outward * (tile_size * 0.1) + Vector3(0, 0.06, 0)
	strip.rotation.y = atan2(outward.x, outward.z)
	static_scene_container.add_child(strip)


## Stone steps dropping away past a stair exit, so it reads as leading down and out of the map.
func _spawn_exit_steps(pos: Vector3, outward: Vector3) -> void:
	for i in range(3):
		var step := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var along := absf(outward.x) > 0.5
		bm.size = Vector3(0.35 if along else 1.3, 0.18, 1.3 if along else 0.35)
		bm.material = weathered_stone_mat
		step.mesh = bm
		step.position = pos + outward * (0.35 + i * 0.32) + Vector3(0, -0.09 - i * 0.18, 0)
		static_scene_container.add_child(step)


## An implied path: worn stepping stones running off the edge, a signpost, and a faint glow on the ground.
func _spawn_exit_trail(pos: Vector3, outward: Vector3, rot_deg: float) -> void:
	var stone_mat := weathered_stone_mat.duplicate() as StandardMaterial3D
	stone_mat.albedo_color = Color(0.62, 0.58, 0.50)
	var side_vec := Vector3(outward.z, 0, -outward.x)
	for i in range(4):
		var stone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.26 - i * 0.03
		cm.bottom_radius = cm.top_radius + 0.04
		cm.height = 0.06
		cm.material = stone_mat
		stone.mesh = cm
		var wobble := 0.18 if i % 2 == 0 else -0.18
		# Stepping stones lead away beyond the exit square, so the square itself reads as clear ground.
		stone.position = pos + outward * (0.6 + i * 0.5) + side_vec * wobble + Vector3(0, 0.03, 0)
		static_scene_container.add_child(stone)
	_place_cached_prop("it_sign", pos + outward * 0.55 + side_vec * 0.8, rot_deg, 1.3, weathered_wood_mat)
	var glow := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.9
	gm.bottom_radius = 0.9
	gm.height = 0.02
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(0.95, 0.88, 0.55, 0.16)
	gm.material = gmat
	glow.mesh = gm
	glow.position = pos + Vector3(0, 0.025, 0)
	static_scene_container.add_child(glow)


func _rebuild_surfaces(scene: Dictionary) -> void:
	_clear_children(surface_container)
	hazard_cells.clear()
	var surfaces: Variant = scene.get("surfaces", [])
	if typeof(surfaces) != TYPE_ARRAY:
		return
	for s in surfaces:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var sx := int(s.get("x", 0))
		var sz := int(s.get("z", 0))
		var kind := str(s.get("type", "fire"))
		if kind.to_lower() in ["fire", "poison", "oil", "electrified_water", "acid"]:
			hazard_cells["%d,%d" % [sx, sz]] = kind.to_lower()
		var pos := Vector3((float(sx) + 0.5) * tile_size, ground_y(int(sx), int(sz)), (float(sz) + 0.5) * tile_size)
		surface_container.add_child(vfx_manager.create_surface_patch(pos, kind, tile_size))


## True when a unit can walk straight from `a` to `b`: every sample along the segment, widened by
## `clearance` to either side, is on the map, not solid, not a hazard and at the same floor height.
## Used to smooth walked paths so units cut across open floor instead of zig-zagging tile to tile.
func segment_walkable(a: Vector3, b: Vector3, clearance: float = 0.38, allowed_hazards: Dictionary = {}) -> bool:
	var seg := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := seg.length()
	if length < 0.01:
		return true
	var dir := seg / length
	var side := Vector3(-dir.z, 0.0, dir.x) * clearance
	var start_cell := Vector2i(int(floor(a.x / tile_size)), int(floor(a.z / tile_size)))
	var base_h := ground_y(start_cell.x, start_cell.y) if nav_grid.is_in_boundsv(start_cell) else 0.0
	var n := int(ceil(length / 0.2))
	for i in range(n + 1):
		var p := a + dir * (length * float(i) / n)
		for off: Vector3 in [Vector3.ZERO, side, -side]:
			var q := p + off
			var cell := Vector2i(int(floor(q.x / tile_size)), int(floor(q.z / tile_size)))
			if not nav_grid.is_in_boundsv(cell) or nav_grid.is_point_solid(cell):
				return false
			if absf(ground_y(cell.x, cell.y) - base_h) > 0.05:
				return false
			var hk := "%d,%d" % [cell.x, cell.y]
			if hazard_cells.has(hk) and not allowed_hazards.has(hk):
				return false
	return true


func compute_local_path(from_cell: Vector2i, to_cell: Vector2i) -> Dictionary:
	if not nav_grid.is_in_boundsv(from_cell) or not nav_grid.is_in_boundsv(to_cell):
		return {"cells": [], "dist_ft": 0, "hazard": ""}
	var pts: PackedVector2Array = nav_grid.get_id_path(from_cell, to_cell, false)
	var cells: Array[Dictionary] = []
	var hazard_hit := ""
	for p: Vector2 in pts:
		var ix := int(p.x)
		var iz := int(p.y)
		cells.append({"x": ix, "z": iz})
		var hk := "%d,%d" % [ix, iz]
		if hazard_hit.is_empty() and hazard_cells.has(hk):
			hazard_hit = str(hazard_cells[hk])
	var steps := maxi(0, cells.size() - 1)
	return {"cells": cells, "dist_ft": steps * 5, "hazard": hazard_hit}


func set_hovered_entity(eid: String) -> void:
	if eid == hovered_entity_id:
		return
	if not hovered_entity_id.is_empty() and units_by_id.has(hovered_entity_id) and is_instance_valid(units_by_id[hovered_entity_id]):
		(units_by_id[hovered_entity_id] as UnitController).set_hovered(false)
	hovered_entity_id = eid
	if not eid.is_empty() and units_by_id.has(eid) and is_instance_valid(units_by_id[eid]):
		(units_by_id[eid] as UnitController).set_hovered(true)


## Hold Alt: every interactable shows its ring and a bigger, always-on-top label; exit labels grow too.
func is_walkable_cell(cell: Vector2i) -> bool:
	return nav_grid != null and nav_grid.is_in_boundsv(cell) and not nav_grid.is_point_solid(cell)


func set_reveal_all(on: bool) -> void:
	reveal_all = on
	for it_id: Variant in interactables_by_id.keys():
		var entry: Dictionary = interactables_by_id[it_id]
		var hovered := str(it_id) == hovered_interactable_id
		var ring: Variant = entry.get("ring")
		if is_instance_valid(ring):
			(ring as MeshInstance3D).visible = on or hovered
		var lbl: Variant = entry.get("label")
		if is_instance_valid(lbl):
			var l := lbl as Label3D
			l.no_depth_test = on
			l.outline_size = 10 if on else 0
			l.outline_modulate = Color(0, 0, 0, 0.85)
			l.scale = Vector3.ONE * (1.35 if on else (1.12 if hovered else 1.0))
			l.modulate = Color(0.98, 0.86, 0.45) if (on or hovered) else entry.get("base_col", Color(0.55, 0.88, 0.98))
			l.visible = on or hovered or bool(entry.get("always", false))
	for l in exit_labels:
		if is_instance_valid(l):
			l.scale = Vector3.ONE * (1.3 if on else 1.0)


func set_hovered_interactable(it_id: String) -> void:
	if it_id == hovered_interactable_id:
		return
	if not hovered_interactable_id.is_empty() and interactables_by_id.has(hovered_interactable_id):
		var prev: Dictionary = interactables_by_id[hovered_interactable_id]
		var pring: Variant = prev.get("ring")
		if is_instance_valid(pring):
			(pring as MeshInstance3D).visible = false
		var plbl: Variant = prev.get("label")
		if is_instance_valid(plbl):
			(plbl as Label3D).modulate = prev.get("base_col", Color(0.55, 0.88, 0.98))
			(plbl as Label3D).scale = Vector3.ONE
			(plbl as Label3D).visible = reveal_all or bool(prev.get("always", false))
	hovered_interactable_id = it_id
	if not it_id.is_empty() and interactables_by_id.has(it_id):
		var cur: Dictionary = interactables_by_id[it_id]
		var cring: Variant = cur.get("ring")
		if is_instance_valid(cring):
			(cring as MeshInstance3D).visible = true
		var clbl: Variant = cur.get("label")
		if is_instance_valid(clbl):
			(clbl as Label3D).modulate = Color(0.98, 0.86, 0.45)
			(clbl as Label3D).scale = Vector3.ONE * 1.12
			(clbl as Label3D).visible = true
	if reveal_all:
		set_reveal_all(true)


func _spawn_ambient_motes(w: int, d: int, theme: String, is_camp: bool) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 52
	particles.lifetime = 6.5
	particles.preprocess = 3.0
	particles.position = Vector3(float(w) * tile_size * 0.5, 1.35, float(d) * tile_size * 0.5)
	particles.visibility_aabb = AABB(Vector3(-float(w) * tile_size, -3.0, -float(d) * tile_size), Vector3(float(w) * tile_size * 2.0, 8.0, float(d) * tile_size * 2.0))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(float(w) * tile_size * 0.46, 1.4, float(d) * tile_size * 0.46)
	pmat.gravity = Vector3(0.0, 0.14, 0.0)
	pmat.initial_velocity_min = 0.06
	pmat.initial_velocity_max = 0.24
	pmat.direction = Vector3(0.15, 1.0, 0.12)
	pmat.spread = 35.0
	pmat.scale_min = 0.6
	pmat.scale_max = 1.35
	particles.process_material = pmat

	var qm := QuadMesh.new()
	qm.size = Vector2(0.13, 0.13)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = VfxManager.soft_dot_texture()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if is_camp or "tavern" in theme or "volcano" in theme:
		mat.albedo_color = Color(1.0, 0.72, 0.34, 0.48)
	elif "forest" in theme or "swamp" in theme:
		mat.albedo_color = Color(0.62, 0.92, 0.68, 0.40)
	elif "abyss" in theme or "sanguine" in theme or "astral" in theme:
		mat.albedo_color = Color(0.82, 0.48, 0.95, 0.42)
	else:
		mat.albedo_color = Color(0.76, 0.84, 0.98, 0.34)
	qm.material = mat
	particles.draw_pass_1 = qm
	light_container.add_child(particles)


func _add_torch_light(pos: Vector3, col: Color, energy: float, rng: float, with_embers: bool) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	light_container.add_child(l)
	dynamic_torch_lights.append({"light": l, "energy": energy, "phase": randf() * TAU})
	if with_embers and vfx_manager:
		var embers := vfx_manager.create_fire_particles(col, 0.30)
		embers.position = pos - Vector3(0, 0.35, 0)
		light_container.add_child(embers)


func _sync_entities(state: Dictionary, walked_paths: Dictionary, active_id: String) -> void:
	var entities: Dictionary = state.get("entities", {})
	var scene: Dictionary = state.get("scene", {})
	var is_camp := bool(scene.get("isCamp", false))
	var in_combat := bool(state.get("combat", {}).get("active", false))

	# In dark places one hero carries a torch: the party leader, or the first conscious member.
	var theme := str(scene.get("theme", "")).to_lower()
	var is_dark := not is_camp and RegEx.create_from_string("crypt|cave|cavern|sewer|dungeon|catacomb|tomb|mine|abyss|vault|underdark|barrow").search(theme) != null
	var torchbearer := ""
	if is_dark:
		var party_ids: Array = state.get("partyIds", [])
		var lead := str(state.get("leaderId", ""))
		var order: Array = ([lead] if lead in party_ids else []) + party_ids
		for pid in order:
			var pe: Dictionary = entities.get(pid, {})
			if not pe.is_empty() and int(pe.get("hp", 1)) > 0:
				torchbearer = str(pid)
				break

	var keep_ids := {}
	for eid in entities.keys():
		var ent: Dictionary = entities[eid]
		if is_camp and str(ent.get("faction", "")) != "party":
			continue
		if not is_camp and eid in state.get("campPartyIds", []):
			continue
		keep_ids[eid] = true

	for existing_id in units_by_id.keys().duplicate():
		if not keep_ids.has(existing_id):
			var old_u: UnitController = units_by_id[existing_id]
			if is_instance_valid(old_u):
				old_u.queue_free()
			units_by_id.erase(existing_id)

	for eid in keep_ids.keys():
		var ent: Dictionary = entities[eid]
		var path_cells: Array = []
		if walked_paths.has(eid) and typeof(walked_paths[eid]) == TYPE_ARRAY:
			path_cells = walked_paths[eid]
		if units_by_id.has(eid) and is_instance_valid(units_by_id[eid]):
			var u: UnitController = units_by_id[eid]
			u.update_from_state(ent, path_cells, in_combat)
			u.set_rest_idle("idle_sit" if is_camp and str(ent.get("faction", "")) == "party" else "idle")
			u.set_torchbearer(eid == torchbearer)
			if typeof(ent.get("equipment")) == TYPE_DICTIONARY:
				u.set_gear_visuals(ent["equipment"])
			u.set_selected(eid == active_id)
		else:
			var nu := UnitController.new()
			nu.terrain = self
			unit_scene_container.add_child(nu)
			nu.setup(ent, tile_size)
			nu.set_rest_idle("idle_sit" if is_camp and str(ent.get("faction", "")) == "party" else "idle")
			nu.set_torchbearer(eid == torchbearer)
			if typeof(ent.get("equipment")) == TYPE_DICTIONARY:
				nu.set_gear_visuals(ent["equipment"])
			nu.set_selected(eid == active_id)
			units_by_id[eid] = nu
	if is_camp:
		_face_the_fire.call_deferred(state, walked_paths)
	_update_vision_cones(state)


## At camp, everyone sitting in the ring turns to the fire.
func _face_the_fire(state: Dictionary, walked_paths: Dictionary) -> void:
	for it in state.get("scene", {}).get("interactables", []):
		if typeof(it) == TYPE_DICTIONARY and str(it.get("type", "")) in ["campfire", "brazier"]:
			var fire := Vector3((int(it.x) + 0.5) * tile_size, 0.0, (int(it.z) + 0.5) * tile_size)
			for eid in units_by_id:
				var u: UnitController = units_by_id[eid]
				var ent: Dictionary = state.get("entities", {}).get(eid, {})
				if is_instance_valid(u) and str(ent.get("faction", "")) == "party" and u.path_queue.is_empty() and not walked_paths.has(eid):
					u.face_point(Vector3(fire.x, u.global_position.y, fire.z), 0.6)
			return


## While a hero is hidden outside combat, show each enemy's sight: the cone it watches and the small
## circle around it where it hears footsteps. Walking into either gets the hero spotted.
func _update_vision_cones(state: Dictionary) -> void:
	for c in vision_container.get_children():
		c.queue_free()
	var entities: Dictionary = state.get("entities", {})
	if bool(state.get("combat", {}).get("active", false)) or bool(state.get("scene", {}).get("isCamp", false)):
		return
	var sneaking := false
	for pid in state.get("partyIds", []):
		for cond: Variant in entities.get(pid, {}).get("conditions", []):
			if typeof(cond) == TYPE_DICTIONARY and str(cond.get("id", "")) == "hidden":
				sneaking = true
	if not sneaking:
		return
	for eid in entities.keys():
		var en: Dictionary = entities[eid]
		if int(en.get("hp", 0)) <= 0 or not (str(en.get("faction", "")) == "enemy" or str(en.get("disposition", "")) == "hostile"):
			continue
		if not en.has("facing"):
			continue
		var cx := (int(en.get("x", 0)) + 0.5) * tile_size
		var cz := (int(en.get("z", 0)) + 0.5) * tile_size
		var y := ground_y(int(en.get("x", 0)), int(en.get("z", 0))) + 0.06
		var mesh := _vision_mesh(float(en["facing"]), Vector2(int(en.get("x", 0)) + 0.5, int(en.get("z", 0)) + 0.5), bool(en.get("darkvision", false)))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = Vector3(cx, y, cz)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vision_container.add_child(mi)


## How far sight reaches from `origin` (in cells) along `deg` before a blocking cell, up to `max_cells`.
func _sight_reach(origin: Vector2, deg: float, max_cells: float, darkvision: bool = true) -> float:
	var r := deg_to_rad(deg)
	var step := Vector2(sin(r), -cos(r)) * 0.2
	var p := origin
	var travelled := 0.0
	var start_cell := Vector2i(floori(origin.x), floori(origin.y))
	while travelled < max_cells:
		p += step
		travelled += 0.2
		var cell := Vector2i(floori(p.x), floori(p.y))
		if cell != start_cell and sight_cells.has(cell):
			return maxf(0.0, travelled - 0.2)
		if travelled > VISION_NEAR_HIDDEN:
			# Sight fades out in darkness: nothing past a dark cell, and dim light shortens the reach.
			var seen := mini(2, light_at(cell.x, cell.y) + (1 if darkvision else 0))
			if seen == 0 or (seen == 1 and travelled > max_cells * DIM_CONE_SCALE):
				return maxf(0.0, travelled - 0.2)
	return max_cells


## Light at a cell (0 dark, 1 dim, 2 bright): the scene's light map plus the party's torch.
func light_at(cx: int, cz: int) -> int:
	var scene: Dictionary = GameBridge.game_state.get("scene", {})
	var lm := str(scene.get("lightMap", ""))
	if lm.is_empty():
		return 2
	var w := int(scene.get("width", 0))
	var i := cz * w + cx
	var v := int(lm[i]) if cx >= 0 and cz >= 0 and cx < w and i < lm.length() else 2
	var torch: Variant = scene.get("torch")
	if typeof(torch) == TYPE_DICTIONARY:
		var dist := Vector2(cx - int(torch.x), cz - int(torch.z)).length()
		v = maxi(v, 2 if dist <= TORCH_BRIGHT else (1 if dist <= TORCH_DIM else 0))
	return v


## Shadow on the ground where the light map says dim or dark: a decal over the whole board, so it
## follows stairs and floors, with a soft circle cut out around the torchbearer as they walk.
const DARK_PX := 3  # texture pixels per cell

func _rebuild_darkness(scene: Dictionary) -> void:
	var lm := str(scene.get("lightMap", ""))
	var sig := hash([lm, scene.get("id"), scene.get("width"), scene.get("depth")])
	if sig == _darkness_sig and (lm.is_empty() or is_instance_valid(darkness_decal)):
		return
	_darkness_sig = sig
	if is_instance_valid(darkness_decal):
		darkness_decal.queue_free()
	darkness_decal = null
	_dark_cells = PackedFloat32Array()
	var w := int(scene.get("width", 0))
	var d := int(scene.get("depth", 0))
	if lm.is_empty() or w <= 0 or d <= 0 or lm.length() < w * d:
		return
	_dark_w = w
	_dark_d = d
	_dark_cells.resize(w * d)
	for i in w * d:
		var v := int(lm[i])
		_dark_cells[i] = DARK_ALPHA if v == 0 else (DIM_ALPHA if v == 1 else 0.0)
	var top := 0.0
	for h in terrain_heights:
		top = maxf(top, float(h) * 0.45)
	darkness_decal = Decal.new()
	darkness_decal.name = "Darkness"
	darkness_decal.size = Vector3(w * tile_size, top + 8.0, d * tile_size)
	darkness_decal.position = Vector3(w * tile_size * 0.5, top * 0.5 + 1.0, d * tile_size * 0.5)
	darkness_decal.normal_fade = 0.55
	darkness_decal.upper_fade = 0.0
	darkness_decal.lower_fade = 0.0
	darkness_decal.albedo_mix = 1.0
	_dark_img = Image.create(w * DARK_PX, d * DARK_PX, false, Image.FORMAT_RGBA8)
	_dark_tex = null
	_last_torch_px = Vector2(-999, -999)
	add_child(darkness_decal)
	_update_torch_shadow(true)


func _update_torch_shadow(force: bool = false) -> void:
	if not is_instance_valid(darkness_decal) or _dark_img == null:
		return
	var torch: Variant = GameBridge.game_state.get("scene", {}).get("torch")
	var tpos := Vector2(-999, -999)
	if typeof(torch) == TYPE_DICTIONARY:
		var bearer := str(torch.get("bearerId", ""))
		tpos = Vector2(int(torch.x) + 0.5, int(torch.z) + 0.5)
		if units_by_id.has(bearer) and is_instance_valid(units_by_id[bearer]):
			var gp := (units_by_id[bearer] as Node3D).global_position
			tpos = Vector2(gp.x, gp.z) / tile_size
	if not force and tpos.distance_to(_last_torch_px) < 0.2:
		return
	_last_torch_px = tpos
	var pw := _dark_w * DARK_PX
	var ph := _dark_d * DARK_PX
	var data := PackedByteArray()
	data.resize(pw * ph * 4)
	for py in ph:
		var cz := py / DARK_PX
		var wz := (py + 0.5) / DARK_PX
		for px in pw:
			var cx := px / DARK_PX
			var a := _dark_cells[cz * _dark_w + cx]
			if a > 0.0 and tpos.x > -100.0:
				var dist := Vector2((px + 0.5) / DARK_PX, wz).distance_to(tpos)
				var t := clampf((dist - TORCH_BRIGHT * 0.85) / (TORCH_BRIGHT * 0.35), 0.0, 1.0)
				var lit := DIM_ALPHA * t
				var u := clampf((dist - TORCH_DIM * 0.9) / (TORCH_DIM * 0.25), 0.0, 1.0)
				a = minf(a, lerpf(lit, a, u))
			var o := (py * pw + px) * 4
			data[o + 3] = int(a * 255.0)
	_dark_img.set_data(pw, ph, false, Image.FORMAT_RGBA8, data)
	if _dark_tex == null:
		_dark_tex = ImageTexture.create_from_image(_dark_img)
		darkness_decal.texture_albedo = _dark_tex
	else:
		_dark_tex.update(_dark_img)


## True while the player is choosing a target for a single-target attack, when props can be struck.
func aiming_single_target() -> bool:
	if GameBridge.pending_action != "ability":
		return false
	var spec: Dictionary = GameBridge.abilities.get(GameBridge.pending_ability_id, {})
	return spec.get("target") != "tile" and int(spec.get("radius", 0)) <= 0 and str(spec.get("kind", "")) in ["attack", "save"]


func breakable_prop_at(cx: int, cz: int) -> Dictionary:
	for obs in GameBridge.game_state.get("scene", {}).get("obstacles", []):
		if str(obs.get("type", "")) in GameBridge.breakable_props and int(obs.get("x", -1)) == cx and int(obs.get("z", -1)) == cz:
			return obs
	return {}


func _add_prop_marker(cx: int, cz: int) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = tile_size * 0.36
	tm.outer_radius = tile_size * 0.44
	tm.rings = 32
	ring.mesh = tm
	ring.scale = Vector3(1, 0.06, 1)
	ring.position = Vector3((cx + 0.5) * tile_size, ground_y(cx, cz) + 0.05, (cz + 0.5) * tile_size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.45, 0.25, 0.8)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop_marker_container.add_child(ring)


## Splinters, sparks or a fireball where a breakable prop was just destroyed.
func _play_prop_breaks(before: Array, after: Variant) -> void:
	if vfx_manager == null or typeof(after) != TYPE_ARRAY:
		return
	var remaining := {}
	for o in after:
		remaining["%s|%d|%d" % [o.get("type", ""), int(o.get("x", 0)), int(o.get("z", 0))]] = true
	var biggest := 0.0
	for o in before:
		var kind := str(o.get("type", ""))
		var cx := int(o.get("x", 0))
		var cz := int(o.get("z", 0))
		if kind in GameBridge.breakable_props and not remaining.has("%s|%d|%d" % [kind, cx, cz]):
			var wp := Vector3((cx + 0.5) * tile_size, ground_y(cx, cz), (cz + 0.5) * tile_size)
			vfx_manager.spawn_prop_break(wp, kind)
			biggest = maxf(biggest, 0.7 if kind == "explosive_barrel" else (0.45 if kind == "oil_barrel" else 0.2))
	if biggest > 0.0:
		camera_shake_requested.emit(biggest)


func _vision_mesh(facing_deg: float, origin: Vector2, darkvision: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cone_col := Color(1.0, 0.36, 0.22, 0.24)
	var edge_col := Color(1.0, 0.36, 0.22, 0.04)
	var near_col := Color(1.0, 0.30, 0.20, 0.38)
	# Directions use the stealth convention: 0 = -z, 90 = +x.
	var dir := func(deg: float) -> Vector3:
		var r := deg_to_rad(deg)
		return Vector3(sin(r), 0.0, -cos(r))
	var steps := 36
	for i in steps:
		var a0: float = facing_deg - VISION_HALF_ANGLE + (2.0 * VISION_HALF_ANGLE) * i / steps
		var a1: float = facing_deg - VISION_HALF_ANGLE + (2.0 * VISION_HALF_ANGLE) * (i + 1) / steps
		var r0 := _sight_reach(origin, a0, VISION_CONE_HIDDEN, darkvision) * tile_size
		var r1 := _sight_reach(origin, a1, VISION_CONE_HIDDEN, darkvision) * tile_size
		st.set_color(cone_col)
		st.add_vertex(Vector3.ZERO)
		st.set_color(cone_col.lerp(edge_col, r1 / (VISION_CONE_HIDDEN * tile_size)))
		st.add_vertex(dir.call(a1) * r1)
		st.set_color(cone_col.lerp(edge_col, r0 / (VISION_CONE_HIDDEN * tile_size)))
		st.add_vertex(dir.call(a0) * r0)
	var r_near := VISION_NEAR_HIDDEN * tile_size
	for i in 24:
		st.set_color(near_col)
		st.add_vertex(Vector3.ZERO)
		st.set_color(Color(near_col, 0.05))
		st.add_vertex(dir.call(360.0 * (i + 1) / 24.0) * r_near)
		st.add_vertex(dir.call(360.0 * i / 24.0) * r_near)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	st.set_material(mat)
	return st.commit()


func apply_graphics_settings(bloom: bool, fog: bool, shadows: bool) -> void:
	if env_node and env_node.environment:
		env_node.environment.glow_enabled = bloom
		env_node.environment.fog_enabled = fog
		env_node.environment.volumetric_fog_enabled = fog
	if sun_light:
		sun_light.shadow_enabled = shadows


func _mark_plane(kind: String) -> PlaneMesh:
	if not _mark_planes.has(kind):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/textures/marks/%s.webp" % kind)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = 1.0
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		plane.material = mat
		_mark_planes[kind] = plane
	return _mark_planes[kind]


func _place_mark(parent: Node3D, kind: String, cell: Vector2i, angle: float, diameter: float) -> void:
	var mark := MeshInstance3D.new()
	mark.mesh = _mark_plane(kind)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lift := 0.021 if parent == combat_marks else 0.012
	mark.position = Vector3((cell.x+0.5)*tile_size,ground_y(cell.x,cell.y)+lift,(cell.y+0.5)*tile_size)
	mark.rotation.y = angle
	mark.scale = Vector3(diameter,1,diameter)
	parent.add_child(mark)


func _dress_floor(scene: Dictionary, theme: String) -> void:
	var palette := ["cracks", "grime", "moss", "ash_drift"]
	match theme:
		"volcano","abyssal": palette = ["ash_drift","scorch_old","cracks"]
		"mountain","glacier": palette = ["frost_rime","cracks","frost_rime"]
		"crypt","sanguine","ruins","sewer": palette = ["blood_old","cracks","grime","rune_etched"]
		"cyberpunk","space","steampunk": palette = ["scorch_old","grime"]
		"astral","temple","celestial": palette = ["rune_etched","grime"]
		"forest","plains","island","swamp": palette = ["moss","moss","grime"]
		"ocean","sky","tavern": palette = ["grime"]
		"dessert": return
	var layer := Node3D.new()
	layer.name = "StoryMarks"
	static_scene_container.add_child(layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(scene.get("id", theme)))
	var occupied := {}
	for group in ["interactables","exits","obstacles"]:
		if not scene.get(group) is Array:
			continue
		for obj in scene[group]:
			if obj is Dictionary:
				occupied[Vector2i(int(obj.get("x",0)),int(obj.get("z",0)))] = true
	var limit := mini(36,scene_width*scene_depth/10)
	for attempt in limit*6:
		var c := Vector2i(rng.randi_range(1,scene_width-2),rng.randi_range(1,scene_depth-2))
		if occupied.has(c) or stair_cells.has(c) or nav_grid.is_point_solid(c) or nav_grid.get_point_weight_scale(c)>1 or ground_y(c.x,c.y)<=-0.9:
			continue
		occupied[c] = true
		var kind: String = palette[rng.randi_range(0,palette.size()-1)]
		_place_mark(layer,kind,c,rng.randf_range(0,TAU),tile_size*rng.randf_range(0.52,0.98))
		if layer.get_child_count() >= limit:
			break


func _stamp_impact(cell: Vector2i, kind: String) -> void:
	if kind not in IMPACT_MARKS or not nav_grid.is_in_boundsv(cell) or nav_grid.is_point_solid(cell) or stair_cells.has(cell) or ground_y(cell.x,cell.y) <= -0.9:
		return
	if combat_marks.get_child_count() >= MAX_COMBAT_MARKS:
		var oldest := combat_marks.get_child(0)
		combat_marks.remove_child(oldest)
		oldest.queue_free()
	_place_mark(combat_marks,kind,cell,randf_range(0,TAU),tile_size*(1.2 if kind=="crater" else 0.93))


func trigger_action_vfx(floating_texts: Array, action_anims: Array) -> void:
	var seq_scene_id := current_scene_id
	var any_crit := false
	for ft in floating_texts:
		if typeof(ft) == TYPE_DICTIONARY:
			var ft_s := str(ft.get("text", "")).to_upper()
			if "CRIT" in ft_s or "!" in ft_s:
				any_crit = true

	var step_idx := 0
	# When the first blow lands; damage numbers and camera shake wait for it.
	var first_impact := {"t": 0.22}
	for aa in action_anims:
		if typeof(aa) != TYPE_DICTIONARY:
			continue
		var beat_delay := float(step_idx) * 0.42
		step_idx += 1
		var eid := str(aa.get("entityId", ""))
		var atype := str(aa.get("actionType", "attack"))
		var tx := int(aa.get("targetX", 0))
		var tz := int(aa.get("targetZ", 0))
		var to_pos := Vector3((float(tx) + 0.5) * tile_size, ground_y(tx, tz), (float(tz) + 0.5) * tile_size)
		var target_eid := str(aa.get("targetId", ""))
		if target_eid.is_empty():
			var best_d := 1.4
			for cand_v: Variant in units_by_id.keys():
				var cand_id := str(cand_v)
				if cand_id == eid:
					continue
				var cu: UnitController = units_by_id[cand_id]
				if not is_instance_valid(cu):
					continue
				if cu.grid_x == tx and cu.grid_z == tz:
					target_eid = cand_id
					break
				var d := Vector2(cu.global_position.x - to_pos.x, cu.global_position.z - to_pos.z).length()
				if d < best_d:
					best_d = d
					target_eid = cand_id

		var is_first := step_idx == 1
		if atype not in ["heal", "hit", "dodge", "flee"] and units_by_id.has(target_eid) and is_instance_valid(units_by_id[target_eid]):
			var killed: UnitController = units_by_id[target_eid]
			if killed.is_downed and killed.death_hold > 0.0:
				killed.death_hold = maxf(killed.death_hold, beat_delay + 1.2)
		var launch_beat := func() -> void:
			if current_scene_id != seq_scene_id:
				return
			var from_pos := to_pos
			var imp_delay := 0.22 if atype in ["attack", "melee"] else 0.08
			if units_by_id.has(eid) and is_instance_valid(units_by_id[eid]):
				var u: UnitController = units_by_id[eid]
				from_pos = u.global_position
				if step_idx > 1:
					focus_requested.emit(from_pos)
				var clip := "hit" if atype == "hit" else ("cast" if atype in ["cast", "heal"] else ("interact" if atype == "interact" else ("dodge" if atype in ["dodge", "flee"] else "attack")))
				u.play_one_shot(clip, to_pos)
				if atype not in ["hit", "dodge", "flee"]:
					imp_delay = u.last_impact_delay

			if atype in ["cast", "spell"]:
				# The spell leaves the hands on the release frame, then flies to the target.
				var travel := clampf(from_pos.distance_to(to_pos) / 22.0, 0.12, 0.45)
				if is_first:
					first_impact.t = imp_delay + travel
				get_tree().create_timer(imp_delay).timeout.connect(func() -> void:
					if current_scene_id == seq_scene_id and is_instance_valid(vfx_manager):
						vfx_manager.spawn_action_vfx(from_pos, to_pos, atype)
				)
				if not target_eid.is_empty():
					get_tree().create_timer(imp_delay + travel).timeout.connect(func() -> void:
						if current_scene_id == seq_scene_id and units_by_id.has(target_eid) and is_instance_valid(units_by_id[target_eid]):
							var tu: UnitController = units_by_id[target_eid]
							tu.play_one_shot("hit", from_pos)
							tu.trigger_hit_impact(from_pos, any_crit)
							if tu.is_downed and tu.death_hold > 0.0:
								tu.death_hold = 0.12
					)
			else:
				if is_first:
					first_impact.t = imp_delay
				get_tree().create_timer(imp_delay).timeout.connect(func() -> void:
					if current_scene_id != seq_scene_id or not is_instance_valid(vfx_manager):
						return
					vfx_manager.spawn_action_vfx(from_pos, to_pos, atype)
					if atype != "heal" and not target_eid.is_empty() and units_by_id.has(target_eid) and is_instance_valid(units_by_id[target_eid]):
						var tu: UnitController = units_by_id[target_eid]
						tu.play_one_shot("hit", from_pos)
						tu.trigger_hit_impact(from_pos, any_crit)
						if tu.is_downed and tu.death_hold > 0.0:
							tu.death_hold = 0.12
				)

		if beat_delay <= 0.01:
			launch_beat.call()
		else:
			get_tree().create_timer(beat_delay).timeout.connect(launch_beat)

	var ft_delay := float(first_impact.t) if not action_anims.is_empty() else 0.0
	for ft in floating_texts:
		if typeof(ft) != TYPE_DICTIONARY:
			continue
		var ft_txt := str(ft.get("text", ""))
		var fx := float(ft.get("x", 0))
		var fz := float(ft.get("z", 0))
		var wx := (fx + 0.5) * tile_size
		var wz := (fz + 0.5) * tile_size
		var wy := ground_y(roundi(fx), roundi(fz))
		var col_s := str(ft.get("color", "#facc15"))
		var mark := str(ft.get("mark", ""))
		var impact_cell := Vector2i(roundi(fx),roundi(fz))
		if ft_delay > 0.01:
			get_tree().create_timer(ft_delay).timeout.connect(func() -> void:
				if current_scene_id == seq_scene_id and is_instance_valid(vfx_manager):
					_stamp_impact(impact_cell, mark)
					vfx_manager.spawn_floating_text(Vector3(wx, wy, wz), ft_txt, col_s)
			)
		else:
			_stamp_impact(impact_cell, mark)
			vfx_manager.spawn_floating_text(Vector3(wx, wy, wz), ft_txt, col_s)

	if not action_anims.is_empty():
		get_tree().create_timer(maxf(0.05, ft_delay)).timeout.connect(func() -> void:
			if current_scene_id != seq_scene_id:
				return
			camera_shake_requested.emit(0.62 if any_crit else 0.34)
			if any_crit and not GameBridge.reduce_motion:
				Engine.time_scale = 0.24
				get_tree().create_timer(0.055, true, false, true).timeout.connect(func() -> void:
					Engine.time_scale = 1.0
				)
		)


func _realm_floor(theme: String) -> StandardMaterial3D:
	if not Realms.THEMES.has(theme):
		return biome_mat_cache.crypt_floor
	if not biome_mat_cache.has(theme):
		var path := "res://assets/textures/realms/" + theme
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(path + "_color.webp")
		mat.normal_enabled = true
		mat.normal_texture = load(path + "_normal.webp")
		mat.normal_scale = 0.55 if theme in ["space","temple"] else 0.85
		var orm := load(path + "_orm.webp") as Texture2D
		mat.ao_enabled = true
		mat.ao_texture = orm
		mat.roughness_texture = orm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = float(Realms.THEMES[theme].metal)
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE / (tile_size * (8.0 if theme == "city" else (4.0 if theme == "space" else 2.0)))
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if theme == "sky":
			mat.albedo_color = Color("ffdaa2")
		biome_mat_cache[theme] = mat
	return biome_mat_cache[theme]


func _add_weather(weather: String, w: int, depth: int) -> void:
	if weather == "none" or not Realms.WEATHER.has(weather):
		return
	var profile: Dictionary = Realms.WEATHER[weather]
	var mode: String = profile.mode
	var falling := mode in ["rain","snow","petals"]
	var rain := mode == "rain"
	var motes := CPUParticles3D.new()
	motes.name = "Weather_" + weather
	motes.position = Vector3(w*tile_size/2, 9 if falling else 1, depth*tile_size/2)
	motes.amount = clampi(int(w*depth*float(profile.countScale)*(3 if rain else 0.65)),40,2700)
	motes.lifetime = 1.15 if rain else (2.0 if mode == "spray" else 7.5)
	motes.preprocess = motes.lifetime
	motes.visibility_aabb = AABB(Vector3(-w-5,-14,-depth-5),Vector3(2*w+10,28,2*depth+10))
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(w*tile_size*0.52,0.5 if falling else 1.2,depth*tile_size*0.52)
	motes.direction = Vector3(0.18,-1,0.1) if falling else Vector3(0.3,1,0.2)
	motes.spread = 4 if rain else 24
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 9.0 if rain else (1.55 if falling else 0.31)
	match mode:
		"sandstorm":
			motes.direction = Vector3(1,0.08,0.25)
			motes.initial_velocity_min = 5
			motes.lifetime = 3
			motes.preprocess = 3
		"spray":
			motes.gravity = Vector3.DOWN * 4
			motes.initial_velocity_min = 2.5
		"fireflies", "arcane":
			motes.spread = 110
			motes.angular_velocity_max = 90
		"petals":
			motes.direction.x = 0.55
			motes.angular_velocity_min = 40
			motes.angular_velocity_max = 180
	motes.initial_velocity_max = motes.initial_velocity_min * 1.45
	motes.scale_amount_min = 0.48
	var ramp := Gradient.new()
	var a := Color(profile.colorA)
	var b := Color(profile.colorB)
	ramp.offsets = PackedFloat32Array([0,0.12,0.72,1])
	ramp.colors = PackedColorArray([Color(a,0), Color(a,0.72), Color(b,0.55), Color(b,0)])
	motes.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.015,0.36) if rain else Vector2.ONE * float(profile.particleSize)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	if not rain:
		mat.albedo_texture = VfxManager.soft_dot_texture()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if mode in ["fireflies", "arcane", "embers"]:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = mat
	motes.mesh = mesh
	static_scene_container.add_child(motes)


func _palette_for_theme(theme: String, is_camp: bool, amb: Dictionary) -> Dictionary:
	if is_camp:
		return {"sky":Color("05080f"), "ambient":Color("2b3045"), "fog":Color("0d0f19"), "sun":Color("94a8e6"), "torch":Color("ff9e47")}
	var sky := Color(amb.skyColor)
	var floor_color := Color(amb.groundColor)
	var sun := Color(amb.sunColor)
	if theme == "sanguine":
		sun = sun.lerp(Color("ffdfc8"),0.69)
		floor_color = Color("665366")
	elif theme == "space":
		sun = sun.lerp(Color("dfeeff"),0.66)
		floor_color = Color("8097b3")
		return {"sky":sky, "ambient":floor_color, "fog":Color(amb.fogColor), "sun":sun, "torch":Color("92dfff")}
	return {"sky":sky, "ambient":floor_color.lerp(sky,0.32), "fog":Color(amb.fogColor),
		"sun":sun, "torch":sun.lerp(Color("ffa452"),0.66 if theme != "cyberpunk" else 0.1)}


var _aoe_node: MeshInstance3D
var _aoe_key := ""

## Area-of-effect template: the cells an area ability would hit around (cx, cz), draped on the
## ground. Orange when it can be cast there, grey when out of range. radius < 0 hides it.
func show_aoe_template(cx: int, cz: int, radius: int, in_range: bool) -> void:
	var key := "%d,%d,%d,%s" % [cx, cz, radius, in_range]
	if key == _aoe_key:
		return
	_aoe_key = key
	if _aoe_node == null or not is_instance_valid(_aoe_node):
		_aoe_node = MeshInstance3D.new()
		_aoe_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.no_depth_test = false
		_aoe_node.material_override = mat
		add_child(_aoe_node)
	if radius < 0:
		_aoe_node.visible = false
		return
	var col := Color(0.98, 0.45, 0.12, 0.30) if in_range else Color(0.55, 0.55, 0.6, 0.20)
	var center := Color(1.0, 0.62, 0.22, 0.50) if in_range else Color(0.65, 0.65, 0.7, 0.30)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := 0.04 * tile_size
	for z in range(cz - radius, cz + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			var y := ground_y(x, z) + 0.06
			var x0 := float(x) * tile_size + inset
			var x1 := float(x + 1) * tile_size - inset
			var z0 := float(z) * tile_size + inset
			var z1 := float(z + 1) * tile_size - inset
			st.set_color(center if x == cx and z == cz else col)
			for v in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
				st.add_vertex(v)
	_aoe_node.mesh = st.commit()
	_aoe_node.visible = true


## Boss wind-ups: every cell the blow will land on glows red and pulses, so heroes can get clear.
func _render_telegraphs(tgs: Array) -> void:
	var sig := hash(tgs)
	if sig == telegraph_signature:
		return
	telegraph_signature = sig
	_clear_children(telegraph_container)
	for t_v: Variant in tgs:
		if typeof(t_v) != TYPE_DICTIONARY:
			continue
		var t: Dictionary = t_v
		var cx := int(t.get("x", 0))
		var cz := int(t.get("z", 0))
		var r := int(t.get("radius", 2))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.12, 0.08, 0.3)
		mat.no_depth_test = false
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var gx := cx + dx
				var gz := cz + dz
				if gx < 0 or gz < 0 or gx >= scene_width or gz >= scene_depth:
					continue
				var tile := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(tile_size * 0.94, 0.03, tile_size * 0.94)
				bm.material = mat
				tile.mesh = bm
				tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tile.position = Vector3((gx + 0.5) * tile_size, ground_y(gx, gz) + 0.06, (gz + 0.5) * tile_size)
				telegraph_container.add_child(tile)
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.text = "⚠ INCOMING: get clear"
		lbl.font_size = 52
		lbl.pixel_size = 0.0048
		lbl.outline_size = 10
		lbl.modulate = Color(1.0, 0.45, 0.35)
		lbl.position = Vector3((cx + 0.5) * tile_size, ground_y(cx, cz) + 1.2, (cz + 0.5) * tile_size)
		telegraph_container.add_child(lbl)
		# Bound to the label, so the pulse stops when the zone is cleared.
		var pulse := lbl.create_tween().set_loops()
		pulse.tween_property(mat, "albedo_color:a", 0.5, 0.55).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(mat, "albedo_color:a", 0.18, 0.55).set_trans(Tween.TRANS_SINE)
