extends CharacterBody3D
class_name UnitController

var entity_id: String = ""
var entity_name: String = ""
var faction: String = "party"
var grid_x: int = 0
var grid_z: int = 0
var tile_size: float = 2.0

var model_root: Node3D
var anim_player: AnimationPlayer
var clip_map: Dictionary = {}
var current_clip: String = ""
var one_shot_timer: float = 0.0

var nameplate: Label3D
var selection_ring: MeshInstance3D

var path_queue: Array[Vector3] = []
var walk_speed: float = 4.2
var current_speed: float = 0.0
var peak_speed: float = 0.0
var max_frame_jump: float = 0.0
var footstep_accum: float = 0.0
var is_downed: bool = false
var is_in_combat: bool = false


func setup(ent: Dictionary, in_tile_size: float = 2.0) -> void:
	tile_size = in_tile_size
	entity_id = str(ent.get("id", ""))
	entity_name = str(ent.get("name", "Unit"))
	faction = str(ent.get("faction", "party"))
	grid_x = int(ent.get("x", 0))
	grid_z = int(ent.get("z", 0))
	global_position = Vector3((grid_x + 0.5) * tile_size, 0.0, (grid_z + 0.5) * tile_size)

	# Clickable physics capsule
	var body := StaticBody3D.new()
	body.set_meta("entity_id", entity_id)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.9
	cs.shape = cap
	cs.position = Vector3(0.0, 0.95, 0.0)
	body.add_child(cs)
	add_child(body)

	# Selection ring under feet
	selection_ring = MeshInstance3D.new()
	var torus := CylinderMesh.new()
	torus.top_radius = 0.68
	torus.bottom_radius = 0.72
	torus.height = 0.025
	selection_ring.mesh = torus
	selection_ring.position = Vector3(0.0, 0.02, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if faction == "party":
		ring_mat.albedo_color = Color(0.95, 0.82, 0.35, 0.85)
	elif faction == "enemy" or str(ent.get("disposition", "")) == "hostile":
		ring_mat.albedo_color = Color(0.88, 0.22, 0.22, 0.80)
	else:
		ring_mat.albedo_color = Color(0.28, 0.78, 0.62, 0.75)
	selection_ring.material_override = ring_mat
	selection_ring.visible = (faction == "party")
	add_child(selection_ring)

	# Floating 3D Nameplate
	nameplate = Label3D.new()
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.position = Vector3(0.0, 2.35, 0.0)
	nameplate.pixel_size = 0.0052
	nameplate.outline_size = 6
	nameplate.font_size = 34
	add_child(nameplate)

	# Instantiate GLB model
	var asset_path := _resolve_model_path(ent)
	if not asset_path.is_empty() and ResourceLoader.exists(asset_path):
		var packed: Variant = load(asset_path)
		if packed is PackedScene:
			var inst := (packed as PackedScene).instantiate()
			model_root = Node3D.new()
			model_root.name = "ModelPivot"
			inst.rotation.y = PI
			model_root.add_child(inst)
			add_child(model_root)
			if "/assets/characters/" in asset_path:
				_apply_legacy_tunic_tint(ent)
			_normalize_model(ent)
			_bind_animations()

	if model_root == null:
		var fallback := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.35
		cm.height = 1.6
		fallback.mesh = cm
		fallback.position = Vector3(0.0, 0.85, 0.0)
		add_child(fallback)

	update_from_state(ent, [], false)


func _apply_legacy_tunic_tint(ent: Dictionary) -> void:
	if model_root == null:
		return
	var mat := StandardMaterial3D.new()
	var col_hex := str(ent.get("color", "#4a5d6e"))
	mat.albedo_color = Color.from_string(col_hex, Color(0.32, 0.38, 0.44)).darkened(0.25)
	mat.roughness = 0.78
	mat.metallic = 0.08
	var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if m is MeshInstance3D:
			(m as MeshInstance3D).material_override = mat


func _resolve_model_path(ent: Dictionary) -> String:
	var n := str(ent.get("name", "")).to_lower()
	var aid := str(ent.get("id", "")).to_lower()
	var tmpl := str(ent.get("template", "")).to_lower()
	var arch := str(ent.get("archetype", "")).to_lower()
	var race := str(ent.get("race", "")).to_lower()

	var override_key := ""
	var combined := n + " " + aid + " " + tmpl
	if "brannoc" in combined:
		override_key = "brannoc_ironvow"
	elif "sable" in combined:
		override_key = "sable_wren"
	elif "ilyra" in combined:
		override_key = "ilyra_vey"
	elif "oswin" in combined:
		override_key = "oswin_thale"
	elif "kaelan" in combined:
		override_key = "kaelan_bramblethorne"
	elif "lyra" in combined or "valka" in combined or race == "halfling" or race == "gnome":
		override_key = "lyra_featherquill"
	elif "malakor" in combined or arch == "warlock":
		override_key = "malakor_the_bound"
	elif "jian" in combined or arch == "monk":
		override_key = "master_jian"
	elif "dragon" in combined:
		override_key = "ancient_dragon"
	elif "beholder" in combined:
		override_key = "beholder"
	elif "mind_flayer" in combined or "ulitharid" in combined:
		override_key = "mind_flayer"
	elif "lich" in combined or "cultist" in combined or "priest" in combined or "necromancer" in combined:
		override_key = "sepulcher_lich"
	elif "skeleton" in combined or "bone" in combined or "ghoul" in combined or "zombie" in combined or "guardian" in combined:
		override_key = "skeleton_warrior"
	elif "vampire" in combined or "shadowblade" in combined:
		override_key = "vampire_spawn"
	elif "hag" in combined:
		override_key = "mire_hag"
	elif "goblin" in combined or "kobold" in combined:
		override_key = "goblin_raider"
	elif "troll" in combined or "ogre" in combined:
		override_key = "cavern_troll"
	elif "demon" in combined or "fiend" in combined or "devil" in combined:
		override_key = "abyssal_demon"
	elif "owlbear" in combined:
		override_key = "owlbear"
	elif arch == "vanguard":
		override_key = "brannoc_ironvow"
	elif arch == "shadowblade":
		override_key = "sable_wren"
	elif arch == "arcanist":
		override_key = "ilyra_vey"
	elif arch == "warden":
		override_key = "oswin_thale"
	elif arch == "ranger":
		override_key = "kaelan_bramblethorne"
	elif arch == "bard":
		override_key = "lyra_featherquill"

	if not override_key.is_empty():
		var p := "res://assets/overrides/%s.glb" % override_key
		if ResourceLoader.exists(p):
			return p

	if not tmpl.is_empty():
		var cp := "res://assets/creatures/%s.glb" % tmpl
		if ResourceLoader.exists(cp):
			return cp

	var legacy_char := "res://assets/characters/humanoid_average.glb"
	if ResourceLoader.exists(legacy_char):
		return legacy_char
	return ""


func _normalize_model(ent: Dictionary) -> void:
	if model_root == null:
		return
	var target_h := 1.82
	var comb := (str(ent.get("name", "")) + " " + str(ent.get("template", "")) + " " + str(ent.get("race", ""))).to_lower()
	if "halfling" in comb or "gnome" in comb or "goblin" in comb or "valka" in comb or "lyra" in comb:
		target_h = 1.25
	elif "troll" in comb or "owlbear" in comb or "demon" in comb:
		target_h = 2.45
	elif "dragon" in comb:
		target_h = 2.85

	var min_y := 99999.0
	var max_y := -99999.0
	var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if m is MeshInstance3D and m.mesh != null:
			var aabb := (m as MeshInstance3D).get_aabb()
			var xf: Transform3D = model_root.global_transform.affine_inverse() * (m as Node3D).global_transform
			for i in range(8):
				var pt := xf * aabb.get_endpoint(i)
				min_y = minf(min_y, pt.y)
				max_y = maxf(max_y, pt.y)

	var raw_h := max_y - min_y
	if raw_h > 0.05 and raw_h < 50.0:
		var scale_f := target_h / raw_h
		model_root.scale = Vector3.ONE * scale_f
		model_root.position.y = -min_y * scale_f
	nameplate.position.y = target_h + 0.48


func _bind_animations() -> void:
	if model_root == null:
		return
	var players := model_root.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	anim_player = players[0] as AnimationPlayer
	if anim_player == null:
		return

	var list := anim_player.get_animation_list()
	for raw_name in list:
		var low := String(raw_name).to_lower()
		if "idle_glance" in low:
			clip_map["idle_glance"] = raw_name
		elif "idle_shift" in low:
			clip_map["idle_shift"] = raw_name
		elif "idle_combat" in low:
			clip_map["idle_combat"] = raw_name
		elif "idle" in low and not clip_map.has("idle"):
			clip_map["idle"] = raw_name
		elif "walk" in low:
			clip_map["walk"] = raw_name
		elif "run" in low or "jog" in low:
			clip_map["run"] = raw_name
		elif "attack" in low:
			clip_map["attack"] = raw_name
		elif "cast" in low or "spell" in low:
			clip_map["cast"] = raw_name
		elif "interact" in low:
			clip_map["interact"] = raw_name
		elif "hit" in low or "flinch" in low:
			clip_map["hit"] = raw_name
		elif "downed" in low or "death" in low:
			clip_map["downed"] = raw_name

	for loop_key in ["idle", "idle_combat", "walk", "run"]:
		if clip_map.has(loop_key):
			var anim := anim_player.get_animation(clip_map[loop_key])
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR

	_play_canonical("idle")


func _play_canonical(key: String) -> void:
	if anim_player == null:
		return
	var chosen_key := key
	if not clip_map.has(chosen_key):
		if chosen_key == "idle_combat" and clip_map.has("idle"):
			chosen_key = "idle"
		elif chosen_key == "run" and clip_map.has("walk"):
			chosen_key = "walk"
		elif chosen_key in ["attack", "cast", "interact", "hit"]:
			return
		else:
			return
	var raw: StringName = clip_map[chosen_key]
	if current_clip != String(raw) or not anim_player.is_playing():
		current_clip = String(raw)
		anim_player.play(raw, 0.16)


func play_one_shot(canonical_key: String, face_world: Vector3 = Vector3.INF) -> void:
	if is_downed:
		return
	if face_world != Vector3.INF:
		var dx := face_world.x - global_position.x
		var dz := face_world.z - global_position.z
		if absf(dx) + absf(dz) > 0.05:
			rotation.y = atan2(-dx, -dz)
	if anim_player == null or not clip_map.has(canonical_key):
		return
	var raw: StringName = clip_map[canonical_key]
	var anim := anim_player.get_animation(raw)
	if anim:
		anim.loop_mode = Animation.LOOP_NONE
		one_shot_timer = maxf(0.45, anim.length - 0.05)
	current_clip = String(raw)
	anim_player.play(raw, 0.10)


func snap_to_grid(gx: int, gz: int) -> void:
	grid_x = gx
	grid_z = gz
	path_queue.clear()
	current_speed = 0.0
	one_shot_timer = 0.0
	global_position = Vector3((gx + 0.5) * tile_size, 0.0, (gz + 0.5) * tile_size)
	_play_canonical("idle_combat" if is_in_combat else "idle")


func update_from_state(ent: Dictionary, path_cells: Array, in_combat: bool) -> void:
	is_in_combat = in_combat
	var hp := int(ent.get("hp", 0))
	var max_hp := maxi(1, int(ent.get("maxHp", 10)))
	is_downed = (hp <= 0)
	nameplate.text = "%s\n[%d/%d]" % [str(ent.get("name", "Unit")), hp, max_hp]
	if faction == "party":
		nameplate.modulate = Color(0.96, 0.86, 0.50) if not is_downed else Color(0.65, 0.65, 0.70)
	elif faction == "enemy" or str(ent.get("disposition", "")) == "hostile":
		nameplate.modulate = Color(0.95, 0.36, 0.36)
	else:
		nameplate.modulate = Color(0.45, 0.88, 0.68)

	var new_x := int(ent.get("x", grid_x))
	var new_z := int(ent.get("z", grid_z))
	grid_x = new_x
	grid_z = new_z

	if path_cells.size() >= 2:
		path_queue.clear()
		for i in range(1, path_cells.size()):
			var cell: Variant = path_cells[i]
			if typeof(cell) == TYPE_DICTIONARY:
				var wx := (int(cell.get("x", new_x)) + 0.5) * tile_size
				var wz := (int(cell.get("z", new_z)) + 0.5) * tile_size
				path_queue.append(Vector3(wx, 0.0, wz))
	elif path_queue.is_empty():
		var dest := Vector3((new_x + 0.5) * tile_size, 0.0, (new_z + 0.5) * tile_size)
		if global_position.distance_to(dest) > 0.15 and global_position.distance_to(dest) < tile_size * 8.0:
			path_queue = [dest]
		else:
			global_position = dest

	if is_downed:
		_play_canonical("downed")


func set_selected(selected: bool) -> void:
	if selection_ring:
		selection_ring.visible = selected


func get_visual_bounds_summary() -> Dictionary:
	var min_y := 99999.0
	var max_y := -99999.0
	if model_root:
		var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
		for m in meshes:
			if m is MeshInstance3D and (m as MeshInstance3D).mesh != null:
				var aabb := (m as MeshInstance3D).get_aabb()
				var xf: Transform3D = (m as Node3D).global_transform
				for i in range(8):
					var p := xf * aabb.get_endpoint(i)
					min_y = minf(min_y, p.y)
					max_y = maxf(max_y, p.y)
	var dz := max_y - min_y if max_y > min_y else 0.0
	return {
		"name": entity_name,
		"upright": (dz >= 0.75 and absf(global_rotation.x) < 0.25 and absf(global_rotation.z) < 0.25),
		"height": dz,
		"peak_speed": peak_speed,
		"max_jump": max_frame_jump,
	}


func _physics_process(delta: float) -> void:
	if is_downed:
		current_speed = 0.0
		_play_canonical("downed")
		return

	if one_shot_timer > 0.0:
		one_shot_timer -= delta
		if one_shot_timer <= 0.0:
			_play_canonical("idle_combat" if is_in_combat else "idle")
		return

	if not path_queue.is_empty():
		var target := path_queue[0]
		var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
		var dist := to_target.length()
		if dist < 0.08:
			global_position = Vector3(target.x, 0.0, target.z)
			path_queue.remove_at(0)
			if path_queue.is_empty():
				current_speed = 0.0
				_play_canonical("idle_combat" if is_in_combat else "idle")
			return

		var dir := to_target / dist
		var step_dist := minf(dist, walk_speed * delta)
		var prev_pos := global_position
		global_position += dir * step_dist
		max_frame_jump = maxf(max_frame_jump, prev_pos.distance_to(global_position))
		current_speed = step_dist / maxf(delta, 0.0001)
		peak_speed = maxf(peak_speed, current_speed)

		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 12.0))
		_play_canonical("walk")

		footstep_accum += delta
		if footstep_accum >= 0.38:
			footstep_accum = 0.0
			AudioManager.play_sfx("SFX_Footstep")
	else:
		current_speed = 0.0
		if current_clip in ["walk", "run", ""]:
			_play_canonical("idle_combat" if is_in_combat else "idle")
