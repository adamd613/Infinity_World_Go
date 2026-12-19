extends CharacterBody3D
class_name UnitController

signal arrived

var entity_id: String = ""
var entity_name: String = ""
var faction: String = "party"
var archetype_key: String = ""
var grid_x: int = 0
var grid_z: int = 0
var tile_size: float = 2.0

var model_root: Node3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var blend_tree: AnimationNodeBlendTree
var clip_map: Dictionary = {}
var current_clip: String = ""
var one_shot_timer: float = 0.0

var nameplate: Label3D
var hp_bar_root: Node3D
var hp_fill_pivot: Node3D
var hp_bar_fill: MeshInstance3D
var hp_bar_fill_mat: StandardMaterial3D
var selection_ring: MeshInstance3D
var ring_pulse_time: float = 0.0

var jump_time := 0.0
var jump_duration := 0.0
var jump_from := Vector3.ZERO
var jump_to := Vector3.ZERO
var path_queue: Array[Dictionary] = []
var walk_speed: float = 4.2
var current_speed: float = 0.0
var speed_blend: float = 0.0
var combat_blend: float = 0.0
var current_gait: String = "idle"
var peak_speed: float = 0.0
var max_frame_jump: float = 0.0
var footstep_accum: float = 0.0
var idle_fidget_timer: float = 5.5
var is_downed: bool = false
var was_downed: bool = false
var is_in_combat: bool = false
var is_selected_unit: bool = false
var is_hovered_unit: bool = false
var base_model_pos: Vector3 = Vector3.ZERO
var hit_alt: bool = false
var punch_alt: bool = false
var path_use_run: bool = false
var overhead_enabled: bool = true
var hp_ratio_now: float = 1.0
var face_tween: Tween
var head_look: HeadLook
## Seconds from the last play_one_shot until its blow lands (the clip's hit frame).
var last_impact_delay: float = 0.22
## A unit killed by a swing stays up until the blow lands (seconds left), then falls.
var death_hold: float = 0.0
## Units that turn this many radians or more before walking off pivot first instead of sliding round.
const TURN_IN_PLACE_ANGLE := 1.15


var terrain: SceneBuilder
## What this unit does when standing around out of combat: "idle", or "idle_sit" at camp.
var rest_idle: String = "idle"


func _idle_key() -> String:
	return "idle_combat" if is_in_combat else rest_idle


var torch: Node3D
var has_facing: bool = false
var facing_yaw: float = 0.0
var torch_light: OmniLight3D
var torch_flicker: float = 0.0


## Carry a lit torch in the left hand and idle with it raised (dark places). Off puts it away.
func set_torchbearer(on: bool) -> void:
	if on == (torch != null):
		if on:
			set_rest_idle("idle_torch")
		return
	if not on:
		if is_instance_valid(torch):
			torch.get_parent().queue_free()
		torch = null
		torch_light = null
		if rest_idle == "idle_torch":
			set_rest_idle("idle")
		return
	if model_root == null or not clip_map.has("idle_torch"):
		return
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty() or (skels[0] as Skeleton3D).find_bone("DEF-hand.L") < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "DEF-hand.L"
	skels[0].add_child(att)
	torch = Node3D.new()
	torch.name = "Torch"
	att.add_child(torch)
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.022
	cyl.height = 0.5
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.30, 0.19, 0.10)
	wood.roughness = 0.9
	cyl.material = wood
	stick.mesh = cyl
	stick.position.y = 0.12
	torch.add_child(stick)
	var head := MeshInstance3D.new()
	var wrap := CylinderMesh.new()
	wrap.top_radius = 0.045
	wrap.bottom_radius = 0.035
	wrap.height = 0.1
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.16, 0.10, 0.06)
	cloth.emission_enabled = true
	cloth.emission = Color(1.0, 0.45, 0.12)
	cloth.emission_energy_multiplier = 0.6
	wrap.material = cloth
	head.mesh = wrap
	head.position.y = 0.38
	torch.add_child(head)
	if terrain and terrain.vfx_manager:
		var flame := terrain.vfx_manager.create_fire_particles(Color(1.0, 0.62, 0.22), 0.05)
		flame.position.y = 0.44
		flame.amount = 24
		flame.local_coords = false
		torch.add_child(flame)
	torch_light = OmniLight3D.new()
	torch_light.light_color = Color(1.0, 0.66, 0.32)
	torch_light.light_energy = 2.3
	torch_light.omni_range = 7.0
	torch_light.omni_attenuation = 1.4
	torch_light.position.y = 0.5
	torch.add_child(torch_light)
	set_rest_idle("idle_torch")


## The torch follows the hand but stays upright and at real size, whatever the bone's axes and scale.
## What the hero wears shows on the model: a helm, hood, hat or circlet from the headgear kit for
## the head slot, and a glow at the weapon hand in the rarity's colour for magic weapons.
const HEADGEAR_RULES := [
	["horn", "hg_horned_helm"], ["wing", "hg_winged_helm"], ["hood|cowl", "hg_hood"],
	["goggle", "hg_brass_goggles"], ["visor", "hg_scifi_visor"], ["wizard|pointed|sorcer|mage", "hg_wizard_hat"],
	["tricorn|captain", "hg_tricorn"], ["beret|feather|cap\\b", "hg_feather_beret"],
	["antler", "hg_antler_crown"], ["halo", "hg_halo"],
	["circlet|crown|tiara|diadem|band|headband", "hg_circlet"], ["hat", "hg_wizard_hat"],
	["helm|helmet|coif|sallet|bascinet", "hg_helm"],
]
static var _headgear_meshes: Dictionary = {}
var gear_sig := ""
var unarmored_scale := Vector3.ONE
var headgear_scale := 1.0
## Head size and centre per model, measured once from the mesh: {offset (bone space), scale}.
static var _head_fits: Dictionary = {}
const HEAD_FIT := 1.0
var normalized_height := 1.82
var condition_fx: Node3D
var headgear: Node3D
var weapon_glow: Node3D


static func headgear_for(item_name: String) -> String:
	var n := item_name.to_lower()
	for rule: Array in HEADGEAR_RULES:
		if RegEx.create_from_string(str(rule[0])).search(n) != null:
			return str(rule[1])
	return ""


static func _headgear_mesh(key: String) -> Mesh:
	if _headgear_meshes.is_empty():
		var packed := load("res://assets/weapons/headgear_kit.glb") as PackedScene
		if packed:
			var inst := packed.instantiate()
			for n in inst.find_children("*", "MeshInstance3D", true, false):
				_headgear_meshes[str(n.name)] = (n as MeshInstance3D).mesh
			inst.free()
	return _headgear_meshes.get(key)


var look_cloth := "#3a3340"
## Built from CharacterLook when this unit wears one of the split bodies (empty otherwise).
var look: Dictionary = {}
var body_id := ""
var ent_info: Dictionary = {}
var held_items: Array[Node3D] = []
var hairstyle: MeshInstance3D
var features_root: Node3D
var body_morph: BodyMorph


func set_gear_visuals(equipment: Dictionary) -> void:
	var head: Dictionary = equipment.get("head", {}) if typeof(equipment.get("head")) == TYPE_DICTIONARY else {}
	var main: Dictionary = equipment.get("mainHand", {}) if typeof(equipment.get("mainHand")) == TYPE_DICTIONARY else {}
	var off: Dictionary = equipment.get("offHand", {}) if typeof(equipment.get("offHand")) == TYPE_DICTIONARY else {}
	var armor: Dictionary = equipment.get("armor", {}) if typeof(equipment.get("armor")) == TYPE_DICTIONARY else {}
	var sig := "%s|%s|%s|%s|%s" % [head.get("name", ""), main.get("name", ""), main.get("rarity", ""), off.get("name", ""), armor.get("name", "")]
	if sig == gear_sig or model_root == null:
		return
	gear_sig = sig
	if not body_id.is_empty():
		_set_held_gear(main, off)
		_set_armor_look(armor)
		var padding := float({"plate":1.065, "mail":1.04, "leather":1.02}.get(CharacterLook.armor_kind(armor), 1.0))
		model_root.scale = unarmored_scale * Vector3(padding,1.0,padding)
	if is_instance_valid(headgear):
		headgear.get_parent().queue_free()
	headgear = null
	if is_instance_valid(weapon_glow):
		weapon_glow.get_parent().queue_free()
	weapon_glow = null
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	var hg_key := headgear_for(str(head.get("name", "")))
	var mesh := _headgear_mesh(hg_key) if not hg_key.is_empty() else null
	if is_instance_valid(hairstyle):
		hairstyle.visible = mesh == null
	if mesh != null and sk.find_bone("DEF-head") >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "DEF-head"
		sk.add_child(att)
		headgear = Node3D.new()
		headgear.name = "Headgear"
		att.add_child(headgear)
		var fit := _head_fit(sk)
		headgear.position = fit.offset
		headgear_scale = fit.scale
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		# The kit is plain grey; give it the look of what it's made of so it sits with the model.
		var mat := StandardMaterial3D.new()
		if hg_key in ["hg_helm", "hg_horned_helm", "hg_winged_helm", "hg_scifi_visor"]:
			mat.albedo_color = Color(0.36, 0.37, 0.40)
			mat.metallic = 0.85
			mat.roughness = 0.38
		elif hg_key in ["hg_hood", "hg_wizard_hat", "hg_feather_beret", "hg_tricorn"]:
			var cloth := Color.from_string(str(look_cloth), Color(0.22, 0.2, 0.24))
			mat.albedo_color = cloth.darkened(0.35) if cloth.v > 0.5 else cloth
			mat.roughness = 0.92
		else:
			mat.albedo_color = Color(0.78, 0.62, 0.3)
			mat.metallic = 0.9
			mat.roughness = 0.3
		mi.material_override = mat
		if str(head.get("rarity", "common")) in ["rare", "epic", "very_rare", "legendary"]:
			mi.material_overlay = _rim_material(UIStyle.rarity_color(str(head.get("rarity", "common"))))
		headgear.add_child(mi)
	var rarity := str(main.get("rarity", "common"))
	if rarity in ["uncommon", "rare", "epic", "very_rare", "legendary"] and sk.find_bone("DEF-hand.R") >= 0 and terrain and terrain.vfx_manager:
		var att2 := BoneAttachment3D.new()
		att2.bone_name = "DEF-hand.R"
		sk.add_child(att2)
		weapon_glow = Node3D.new()
		weapon_glow.name = "WeaponGlow"
		att2.add_child(weapon_glow)
		var col := UIStyle.rarity_color(rarity)
		var wisps := terrain.vfx_manager.create_fire_particles(col, 0.07)
		wisps.amount = 10 if rarity == "uncommon" else (16 if rarity == "rare" else 24)
		wisps.local_coords = false
		weapon_glow.add_child(wisps)
		if rarity in ["epic", "very_rare", "legendary"]:
			var gl := OmniLight3D.new()
			gl.light_color = col
			gl.light_energy = 0.9
			gl.omni_range = 1.6
			weapon_glow.add_child(gl)


# ─────────────────────────────────────────────── split bodies

func _body_meta() -> Dictionary:
	return CharacterLook.meta().get(body_id, {})


## Skin, hair and outfit colours on the body's own texture.
func _apply_body_look() -> void:
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			if src == null or src.albedo_texture == null:
				continue
			mi.set_surface_override_material(i, CharacterLook.skin_material(src, look, _body_meta(), {}))


func _set_armor_look(armor: Dictionary) -> void:
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not is_instance_valid(mi):
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m:
				CharacterLook.apply_armor(m, armor)


func _skeleton() -> Skeleton3D:
	var skels := model_root.find_children("*", "Skeleton3D", true, false) if model_root else []
	return skels[0] as Skeleton3D if not skels.is_empty() else null


## Weapons and shields in the hands, from the equipment (or the class or trade's usual kit).
func _set_held_gear(main: Dictionary, off: Dictionary) -> void:
	for h in held_items:
		if is_instance_valid(h):
			h.queue_free()
	held_items.clear()
	var sk := _skeleton()
	if sk == null:
		return
	var main_key := CharacterLook.weapon_piece(main)
	var off_key := CharacterLook.offhand_piece(off)
	if main.is_empty() and off.is_empty():
		var d: Array = CharacterLook.default_weapons(ent_info)
		main_key = str(d[0])
		off_key = str(d[1])
	elif main_key in ["staff", "spear", "bow", "greatsword", "lantern_staff"]:
		off_key = ""  # two hands on it
	if main_key == "shield":
		main_key = "sword"
	var h_raw := float(_body_meta().get("height", 1.8))
	for pair: Array in [[main_key, "R"], [off_key, "L"]]:
		var key: String = pair[0]
		if key.is_empty():
			continue
		var side: String = pair[1]
		# Signature pieces were cut from a given hand; a right-hand blade in the left hand is mirrored.
		var src_side := "R"
		if CharacterLook.PROP_PIECES.has(key):
			src_side = str(CharacterLook.PROP_PIECES[key][1]).right(1)
		var pc := CharacterLook.piece(key)
		if pc.is_empty() or sk.find_bone("DEF-hand." + side) < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = "DEF-hand." + side
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		mi.mesh = pc[0]
		var xf: Transform3D = pc[1]
		if src_side != side:
			xf = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * xf
		mi.transform = Transform3D(_hand_frame(sk, side) * Basis.from_scale(Vector3.ONE * h_raw), Vector3.ZERO) * xf
		if CharacterLook.KIT_PIECES.has(key):
			var mat := StandardMaterial3D.new()
			if key in ["lute", "kit_shield"]:
				mat.albedo_color = Color(0.42, 0.28, 0.16)
				mat.roughness = 0.75
			else:
				mat.albedo_color = Color(0.55, 0.56, 0.6)
				mat.metallic = 0.85
				mat.roughness = 0.35
			mi.material_override = mat
		mi.name = "Held_" + key
		att.add_child(mi)
		held_items.append(att)


## The rig-independent hand frame the gear pieces are stored in (see tools/split_body_gear.py),
## as a basis in the hand bone's own space: Y along the forearm, Z toward the character's front.
func _hand_frame(sk: Skeleton3D, side: String) -> Basis:
	var hb := sk.find_bone("DEF-hand." + side)
	var fb := sk.find_bone("DEF-forearm." + side)
	var hand_rest := sk.get_bone_global_rest(hb)
	if fb < 0:
		return Basis.IDENTITY
	var y := (hand_rest.origin - sk.get_bone_global_rest(fb).origin).normalized()
	var fwd := Vector3(0, 0, 1)
	var z := (fwd - y * fwd.dot(y)).normalized()
	var x := y.cross(z)
	return hand_rest.basis.inverse() * Basis(x, y, z)


## Race features (elf ears, tusks, horns, a dragon snout, a dwarf's beard) and facial hair, fitted
## to the head like hats and moving with it.
func _add_head_features() -> void:
	var sk := _skeleton()
	if sk == null or sk.find_bone("DEF-head") < 0:
		return
	var keys: Array = (look.get("features", []) as Array).duplicate()
	var fh := str(look.get("facialHair", "none"))
	if fh != "none" and not keys.has("race_beard_dwarf"):
		keys.append("facial_hair_" + fh)
	var cut := str(look.get("hairStyle", ""))
	if keys.is_empty() and cut.is_empty():
		return
	var bi := sk.find_bone("DEF-head")
	var fit := _head_fit(sk)
	var att := BoneAttachment3D.new()
	att.bone_name = "DEF-head"
	sk.add_child(att)
	features_root = Node3D.new()
	features_root.name = "HeadFeatures"
	att.add_child(features_root)
	# Level and facing forward in the rest pose, then carried by the head bone from there on.
	var rest_global := sk.global_basis * sk.get_bone_global_rest(bi).basis
	var want := Basis(Vector3.UP, global_rotation.y + PI).scaled(Vector3.ONE * float(fit.scale))
	features_root.transform = Transform3D(rest_global.inverse() * want, fit.offset)
	var skin := Color.from_string(str(look.get("skin", "")), Color(0.8, 0.6, 0.5))
	var hair := Color.from_string(str(look.get("hair", "")), Color(0.2, 0.15, 0.1))
	if not cut.is_empty():
		hairstyle = preload("res://scripts/HairStyles.gd").new().create(cut, hair)
		if hairstyle:
			features_root.add_child(hairstyle)
			hairstyle.visible = not is_instance_valid(headgear)
	for k: String in keys:
		var mesh := _headgear_mesh(k)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var mat := StandardMaterial3D.new()
		if k.begins_with("facial_hair") or k == "race_beard_dwarf":
			mat.albedo_color = hair
			mat.roughness = 0.95
		elif k == "hg_horns":
			mat.albedo_color = Color(0.16, 0.12, 0.12)
			mat.roughness = 0.5
		elif k == "race_tusks_orc":
			mat.albedo_color = Color(0.9, 0.86, 0.74)
			mat.roughness = 0.4
		else:
			mat.albedo_color = skin
			mat.roughness = 0.7
		mi.material_override = mat
		mi.name = k
		features_root.add_child(mi)


## Where a hat sits on this model and how big it must be. The AI-made heads vary a lot in size and
## sit ahead of the neck bone, so measure the head from the mesh (vertices above the head bone, in
## the rest pose): its centre and width, and its top. Kit headgear is modelled for a 0.25 m wide head
## whose crown is 0.27 m above the neck.
func _head_fit(sk: Skeleton3D) -> Dictionary:
	var key := str(model_root.get_child(0).scene_file_path) if model_root.get_child_count() > 0 else str(get_instance_id())
	var world_scale := sk.global_basis.get_scale().x
	if _head_fits.has(key):
		var c: Dictionary = _head_fits[key]
		return {"offset": c.offset, "scale": float(c.width_skel) * world_scale * HEAD_FIT / 0.25}
	var bi := sk.find_bone("DEF-head")
	var bone_rest := sk.get_bone_global_rest(bi)
	var by := bone_rest.origin.y
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var top := -INF
	# Only the head itself counts: vertices skinned mostly to the head bone (or its children).
	# Everything above the neck used to count, so a quiver, raised weapon or shoulder spikes
	# widened the "head" and pulled the hat backwards off it.
	var head_bones := {bi: true}
	for b in sk.get_bone_count():
		var pb := sk.get_bone_parent(b)
		while pb >= 0:
			if pb == bi:
				head_bones[b] = true
				break
			pb = sk.get_bone_parent(pb)
	# GDScript lambdas copy captured locals, so collect the bounds in a dictionary.
	var bb := {"min_x": INF, "max_x": -INF, "min_z": INF, "max_z": -INF, "top": -INF}
	for pass_i in 2:
		_scan_head(sk, by, head_bones, pass_i == 1, func(p: Vector3) -> void:
			bb.min_x = minf(bb.min_x, p.x)
			bb.max_x = maxf(bb.max_x, p.x)
			bb.min_z = minf(bb.min_z, p.z)
			bb.max_z = maxf(bb.max_z, p.z)
			bb.top = maxf(bb.top, p.y)
		)
		if bb.top != -INF:
			break
	min_x = bb.min_x
	max_x = bb.max_x
	min_z = bb.min_z
	max_z = bb.max_z
	top = bb.top
	if top == -INF:
		return {"offset": Vector3.ZERO, "scale": world_scale}
	var width := maxf(max_x - min_x, max_z - min_z) * 0.92
	var scale_skel := width * HEAD_FIT / 0.25  # kit units -> skeleton units
	var anchor := Vector3((min_x + max_x) * 0.5, top - 0.27 * scale_skel, (min_z + max_z) * 0.5)
	var offset := bone_rest.affine_inverse() * anchor
	_head_fits[key] = {"offset": offset, "width_skel": width}
	return {"offset": offset, "scale": width * world_scale * HEAD_FIT / 0.25}


## Calls `visit` with each vertex (in skeleton space) that belongs to the head: skinned mostly to one
## of `bones`, or, with `any_above`, every vertex above the neck (for models without usable skin data).
func _scan_head(sk: Skeleton3D, by: float, bones: Dictionary, any_above: bool, visit: Callable) -> void:
	for n in sk.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not sk.is_ancestor_of(mi):
			continue
		var xf := sk.global_transform.affine_inverse() * mi.global_transform
		var skin := mi.skin
		for si in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var vb: Variant = arrays[Mesh.ARRAY_BONES]
			var vw: Variant = arrays[Mesh.ARRAY_WEIGHTS]
			var per := 0
			if not any_above and vb != null and vw != null and verts.size() > 0:
				per = int(vw.size() / verts.size())
			for vi in verts.size():
				var p := xf * verts[vi]
				if p.y < by:
					continue
				if not any_above:
					if per == 0:
						continue
					var best := -1
					var best_w := 0.0
					for k in per:
						var w := float(vw[vi * per + k])
						if w > best_w:
							best_w = w
							best = int(vb[vi * per + k])
					if best < 0:
						continue
					var bone := best
					if skin != null and best < skin.get_bind_count():
						bone = skin.get_bind_bone(best)
						if bone < 0:
							bone = sk.find_bone(skin.get_bind_name(best))
					if not bones.has(bone):
						continue
				visit.call(p)


## A soft rim of colour over a piece of gear, to mark magic items.
static func _rim_material(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint.rgb * 1.3;
	ALPHA = rim * 0.45;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", col)
	return m


func _update_gear() -> void:
	if not is_instance_valid(headgear):
		return
	# The kit is modelled in metres with +Z forward; keep it level and facing where the unit faces,
	# at real size whatever the skeleton's scale.
	headgear.global_basis = Basis(Vector3.UP, global_rotation.y + PI).scaled(Vector3.ONE * headgear_scale)


func _update_torch(delta: float) -> void:
	_update_gear()
	if not is_instance_valid(torch):
		return
	torch.global_basis = Basis.IDENTITY
	torch_flicker += delta * 9.0
	torch_light.light_energy = 2.3 + sin(torch_flicker) * 0.18 + sin(torch_flicker * 2.7) * 0.12


## Sit down by the fire (or stand back up). Takes effect at the next idle.
func set_rest_idle(key: String) -> void:
	if not clip_map.has(key):
		key = "idle"
	if rest_idle == key:
		return
	rest_idle = key
	if not is_moving() and not is_downed and one_shot_timer <= 0.0:
		_play_canonical(_idle_key())


func _height(x: int, z: int) -> float:
	return terrain.ground_y(x, z) if terrain else 0.0


func setup(ent: Dictionary, in_tile_size: float = 2.0) -> void:
	tile_size = in_tile_size
	entity_id = str(ent.get("id", ""))
	entity_name = str(ent.get("name", "Unit"))
	faction = str(ent.get("faction", "party"))
	archetype_key = str(ent.get("archetype", "")).to_lower()
	grid_x = int(ent.get("x", 0))
	grid_z = int(ent.get("z", 0))
	global_position = Vector3((grid_x + 0.5) * tile_size, _height(grid_x, grid_z), (grid_z + 0.5) * tile_size)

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
		ring_mat.albedo_color = UIStyle.faction_color("enemy", 0.80)
	else:
		ring_mat.albedo_color = UIStyle.faction_color("neutral", 0.75)
	selection_ring.material_override = ring_mat
	selection_ring.visible = (faction == "party")
	add_child(selection_ring)

	# Floating 3D Nameplate & Overhead HP Bar
	nameplate = Label3D.new()
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.position = Vector3(0.0, 2.38, 0.0)
	nameplate.pixel_size = 0.0052
	nameplate.outline_size = 6
	nameplate.font_size = 34
	add_child(nameplate)

	hp_bar_root = Node3D.new()
	hp_bar_root.position = Vector3(0.0, 2.15, 0.0)
	add_child(hp_bar_root)

	var bg_quad := MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(1.08, 0.11)
	bg_quad.mesh = bg_mesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.albedo_color = Color(0.04, 0.05, 0.08, 0.86)
	bg_quad.material_override = bg_mat
	hp_bar_root.add_child(bg_quad)

	hp_fill_pivot = Node3D.new()
	hp_fill_pivot.position = Vector3(-0.51, 0.0, 0.006)
	hp_bar_root.add_child(hp_fill_pivot)

	hp_bar_fill = MeshInstance3D.new()
	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(1.02, 0.066)
	hp_bar_fill.mesh = fill_mesh
	hp_bar_fill.position = Vector3(0.51, 0.0, 0.0)
	hp_bar_fill_mat = StandardMaterial3D.new()
	hp_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_bar_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hp_bar_fill_mat.render_priority = 1
	hp_bar_fill_mat.albedo_color = Color(0.22, 0.80, 0.48, 0.96)
	hp_bar_fill.material_override = hp_bar_fill_mat
	hp_fill_pivot.add_child(hp_bar_fill)

	# Instantiate GLB model
	ent_info = ent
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
			if not body_id.is_empty():
				_apply_body_look()
			_normalize_model(ent)
			if not body_id.is_empty():
				var w := float(CharacterLook.race_profile(str(look.race)).width) * (1.0 + float(look.build) * 0.1)
				model_root.scale *= Vector3(w, 1.0, w)
				unarmored_scale = model_root.scale
				if str(look.cloth) != "":
					look_cloth = str(look.cloth)
			elif ent.get("isPlayer", false):
				var look: Dictionary = ent.get("appearance", {})
				model_root.scale *= body_scale(str(look.get("bodyType", "average")))
				apply_tint(model_root, Color.from_string(str(look.get("cloth", "#ffffff")), Color.WHITE))
				if str(look.get("cloth", "")) != "":
					look_cloth = str(look.get("cloth"))
			base_model_pos = model_root.position
			_bind_animations()

	if model_root == null:
		var fallback := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.35
		cm.height = 1.6
		fallback.mesh = cm
		fallback.position = Vector3(0.0, 0.85, 0.0)
		add_child(fallback)

	idle_fidget_timer = randf_range(4.5, 9.0)
	update_from_state(ent, [], false)
	if not body_id.is_empty():
		_add_head_features()
		# People without listed gear still carry what their class or trade suggests.
		set_gear_visuals(ent.get("equipment", {}) if typeof(ent.get("equipment")) == TYPE_DICTIONARY else {})


static func body_scale(shape: String) -> Vector3:
	var width := float({"slender": 0.88, "muscular": 1.1, "bulky": 1.22}.get(shape, 1.0))
	return Vector3(width, 1, width)


static func apply_tint(root: Node, color: Color) -> void:
	if color == Color.WHITE:
		return
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for i in range(part.mesh.get_surface_count()):
			var source := part.get_active_material(i) as BaseMaterial3D
			if source:
				var custom := source.duplicate() as BaseMaterial3D
				custom.albedo_color *= Color.WHITE.lerp(color, 0.48)
				part.set_surface_override_material(i, custom)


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


## The model for this unit. Humanoids that match one of the split bodies use the bare body and
## get their race, colours and gear put on separately (see CharacterLook).
func _resolve_model_path(ent: Dictionary) -> String:
	var legacy := _resolve_legacy_model_path(ent)
	var key := legacy.get_file().get_basename() if "/assets/overrides/" in legacy else ""
	var in_party: bool = entity_id in GameBridge.game_state.get("partyIds", [])
	var app: Dictionary = ent.get("appearance", {}) if typeof(ent.get("appearance")) == TYPE_DICTIONARY else {}
	var chosen := str(app.get("body", ""))
	if (ent.get("isPlayer", false) or in_party) and CharacterLook.has_body(chosen):
		key = chosen
	if key.is_empty() or not CharacterLook.has_body(key):
		return legacy
	body_id = key
	if ent.get("isPlayer", false) or in_party:
		look = CharacterLook.resolve(ent, key)
	else:
		look = CharacterLook.for_npc(ent, key)
	return CharacterLook.BODY_PATH % key


func _resolve_legacy_model_path(ent: Dictionary) -> String:
	var n := str(ent.get("name", "")).to_lower()
	var aid := str(ent.get("id", "")).to_lower()
	var tmpl := str(ent.get("template", "")).to_lower()
	var arch := str(ent.get("archetype", "")).to_lower()
	var race := str(ent.get("race", "")).to_lower()

	var override_key := ""
	var combined := n + " " + aid + " " + tmpl
	var is_named_hero := false
	for hero_name in ["brannoc", "sable", "ilyra", "oswin", "kaelan", "lyra", "valka", "malakor", "jian"]:
		if hero_name in combined:
			is_named_hero = true
	var in_party: bool = entity_id in GameBridge.game_state.get("partyIds", [])
	if not ent.get("isPlayer", false) and not is_named_hero and not in_party:
		# NPCs and creatures: match what the DM wrote about them against the model catalog.
		var picked := CharacterCatalog.pick_model_path(ent, GameBridge.game_state, entity_id)
		if not picked.is_empty():
			return picked
	if ent.get("isPlayer", false) and arch in HeroStudioModal.CLASS_MODELS:
		override_key = HeroStudioModal.CLASS_MODELS[arch]
	elif "brannoc" in combined:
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
	elif "hunter" in combined or "ranger" in combined or "scout" in combined or "tracker" in combined or "explorer" in combined:
		override_key = "kaelan_bramblethorne"
	elif "thief" in combined or "rogue" in combined or "bandit" in combined or "assassin" in combined or "spy" in combined:
		override_key = "sable_wren"
	elif "guard" in combined or "knight" in combined or "soldier" in combined or "paladin" in combined or "captain" in combined or "mercenary" in combined:
		override_key = "brannoc_ironvow"
	elif "mage" in combined or "wizard" in combined or "scholar" in combined or "sage" in combined or "sorcerer" in combined or "scribe" in combined:
		override_key = "ilyra_vey"
	elif "merchant" in combined or "innkeeper" in combined or "villager" in combined or "cleric" in combined or "healer" in combined or "warden" in combined or "druid" in combined:
		override_key = "oswin_thale"
	elif "bard" in combined or "minstrel" in combined or "traveler" in combined or "captive" in combined or "prisoner" in combined:
		override_key = "lyra_featherquill"

	if not override_key.is_empty():
		var p := "res://assets/overrides/%s.glb" % override_key
		if ResourceLoader.exists(p):
			return p

	if not tmpl.is_empty():
		var cp := "res://assets/creatures/%s.glb" % tmpl
		if ResourceLoader.exists(cp):
			return cp

	var enemy_fallbacks: Array[String] = ["skeleton_warrior", "sepulcher_lich", "goblin_raider", "vampire_spawn"]
	var ally_fallbacks: Array[String] = ["kaelan_bramblethorne", "oswin_thale", "sable_wren", "lyra_featherquill"]
	var is_hostile := (faction == "enemy" or str(ent.get("disposition", "")) == "hostile")
	var pool: Array[String] = enemy_fallbacks if is_hostile else ally_fallbacks
	var pick_idx := int(abs(entity_id.hash())) % pool.size()
	var fallback_p := "res://assets/overrides/%s.glb" % pool[pick_idx]
	if ResourceLoader.exists(fallback_p):
		return fallback_p

	var legacy_char := "res://assets/characters/humanoid_average.glb"
	if ResourceLoader.exists(legacy_char):
		return legacy_char
	return ""


func _normalize_model(ent: Dictionary) -> void:
	if model_root == null:
		return
	var target_h := 1.82
	if not look.is_empty():
		target_h = float(look.height)
	var comb := (str(ent.get("name", "")) + " " + str(ent.get("template", "")) + " " + str(ent.get("race", ""))).to_lower()
	if not look.is_empty():
		pass
	elif "halfling" in comb or "gnome" in comb or "goblin" in comb or "valka" in comb or "lyra" in comb:
		target_h = 1.25
	elif "troll" in comb or "owlbear" in comb or "demon" in comb:
		target_h = 2.45
	elif "dragon" in comb and not ent.get("isPlayer", false):
		target_h = 2.85
	normalized_height = target_h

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
	nameplate.position.y = target_h + 0.56
	if hp_bar_root:
		hp_bar_root.position.y = target_h + 0.30


func _bind_animations() -> void:
	if model_root == null:
		return
	var players := model_root.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	anim_player = players[0] as AnimationPlayer
	if anim_player == null:
		return
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var hl := HeadLook.new()
		if hl.setup(skels[0] as Skeleton3D, self):
			skels[0].add_child(hl)
			head_look = hl
		if not look.is_empty() and not is_equal_approx(float(look.head) * float(CharacterLook.race_profile(str(look.race)).head), 1.0):
			var bm := BodyMorph.new()
			if bm.setup(skels[0] as Skeleton3D, float(look.head) * float(CharacterLook.race_profile(str(look.race)).head)):
				skels[0].add_child(bm)
				body_morph = bm

	var list := anim_player.get_animation_list()
	for raw_name in list:
		var low := String(raw_name).to_lower()
		if "idle_glance" in low:
			clip_map["idle_glance"] = raw_name
		elif "idle_shift" in low:
			clip_map["idle_shift"] = raw_name
		elif "idle_combat" in low:
			clip_map["idle_combat"] = raw_name
		elif "idle_torch" in low:
			clip_map["idle_torch"] = raw_name
		elif "idle_sit" in low:
			clip_map["idle_sit"] = raw_name
		elif "crouch_idle" in low:
			clip_map["crouch_idle"] = raw_name
		elif "crouch_walk" in low:
			clip_map["crouch_walk"] = raw_name
		elif "walk_formal" in low:
			clip_map["walk_formal"] = raw_name
		elif "attack_punch" in low:
			clip_map["attack_punch"] = raw_name
		elif "attack_jab" in low:
			clip_map["attack_jab"] = raw_name
		elif "shoot_bow" in low:
			clip_map["shoot_bow"] = raw_name
		elif "cast_channel" in low:
			clip_map["cast_channel"] = raw_name
		elif "roll_dodge" in low or low.ends_with("_roll"):
			clip_map["roll_dodge"] = raw_name
		elif "hit_head" in low:
			clip_map["hit_head"] = raw_name
		elif "pickup" in low:
			clip_map["pickup"] = raw_name
		elif "sprint" in low:
			clip_map["sprint"] = raw_name
		elif "idle" in low and not clip_map.has("idle"):
			clip_map["idle"] = raw_name
		elif "walk" in low and not clip_map.has("walk"):
			clip_map["walk"] = raw_name
		elif ("run" in low or "jog" in low) and not clip_map.has("run"):
			clip_map["run"] = raw_name
		elif "attack" in low and not clip_map.has("attack"):
			clip_map["attack"] = raw_name
		elif ("cast" in low or "spell" in low) and not clip_map.has("cast"):
			clip_map["cast"] = raw_name
		elif "interact" in low and not clip_map.has("interact"):
			clip_map["interact"] = raw_name
		elif ("hit" in low or "flinch" in low) and not clip_map.has("hit"):
			clip_map["hit"] = raw_name
		elif "death" in low:
			clip_map["downed"] = raw_name
		elif "downed" in low and not clip_map.has("downed"):
			clip_map["downed"] = raw_name

	for loop_key: String in ["idle", "idle_combat", "idle_glance", "idle_torch", "idle_sit", "walk", "walk_formal", "run", "sprint", "crouch_idle", "crouch_walk", "cast_channel"]:
		if clip_map.has(loop_key):
			var anim := anim_player.get_animation(clip_map[loop_key])
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR

	for once_key: String in ["idle_shift", "attack", "attack_punch", "attack_jab", "shoot_bow", "cast", "roll_dodge", "interact", "pickup", "hit", "hit_head", "downed"]:
		if clip_map.has(once_key):
			var anim := anim_player.get_animation(clip_map[once_key])
			if anim:
				anim.loop_mode = Animation.LOOP_NONE

	if _build_animation_tree():
		return
	_play_canonical("idle")


func _build_animation_tree() -> bool:
	if anim_player == null or model_root == null:
		return false
	if not clip_map.has("idle") or not clip_map.has("walk"):
		return false

	blend_tree = AnimationNodeBlendTree.new()

	var idle_anim := AnimationNodeAnimation.new()
	idle_anim.animation = clip_map["idle"]

	var combat_anim := AnimationNodeAnimation.new()
	combat_anim.animation = clip_map.get("idle_combat", clip_map["idle"])

	var walk_anim := AnimationNodeAnimation.new()
	walk_anim.animation = clip_map["walk"]

	var run_anim := AnimationNodeAnimation.new()
	run_anim.animation = clip_map.get("run", clip_map["walk"])

	var gait_trans := AnimationNodeTransition.new()
	gait_trans.xfade_time = 0.22
	gait_trans.input_count = 6
	gait_trans.set_input_name(0, "idle")
	gait_trans.set_input_name(1, "idle_combat")
	gait_trans.set_input_name(2, "walk")
	gait_trans.set_input_name(3, "run")
	gait_trans.set_input_name(4, "idle_sit")
	gait_trans.set_input_name(5, "idle_torch")

	var torch_anim := AnimationNodeAnimation.new()
	torch_anim.animation = clip_map.get("idle_torch", clip_map["idle"])

	var sit_anim := AnimationNodeAnimation.new()
	sit_anim.animation = clip_map.get("idle_sit", clip_map["idle"])

	var loco_scale := AnimationNodeTimeScale.new()

	var action_clip := AnimationNodeAnimation.new()
	action_clip.animation = clip_map.get("attack", clip_map["idle"])

	var action_oneshot := AnimationNodeOneShot.new()
	action_oneshot.fadein_time = 0.08
	action_oneshot.fadeout_time = 0.16

	var death_anim := AnimationNodeAnimation.new()
	death_anim.animation = clip_map.get("downed", clip_map["idle"])

	var alive_trans := AnimationNodeTransition.new()
	alive_trans.xfade_time = 0.20
	alive_trans.input_count = 2
	alive_trans.set_input_name(0, "alive")
	alive_trans.set_input_name(1, "downed")

	blend_tree.add_node("IdleAnim", idle_anim)
	blend_tree.add_node("CombatIdleAnim", combat_anim)
	blend_tree.add_node("WalkAnim", walk_anim)
	blend_tree.add_node("RunAnim", run_anim)
	blend_tree.add_node("SitAnim", sit_anim)
	blend_tree.add_node("TorchAnim", torch_anim)
	blend_tree.add_node("GaitTransition", gait_trans)
	blend_tree.add_node("LocomotionScale", loco_scale)
	blend_tree.add_node("ActionClip", action_clip)
	blend_tree.add_node("ActionOneShot", action_oneshot)
	blend_tree.add_node("DeathAnim", death_anim)
	blend_tree.add_node("AliveTransition", alive_trans)

	blend_tree.connect_node("GaitTransition", 0, "IdleAnim")
	blend_tree.connect_node("GaitTransition", 1, "CombatIdleAnim")
	blend_tree.connect_node("GaitTransition", 2, "WalkAnim")
	blend_tree.connect_node("GaitTransition", 3, "RunAnim")
	blend_tree.connect_node("GaitTransition", 4, "SitAnim")
	blend_tree.connect_node("GaitTransition", 5, "TorchAnim")
	blend_tree.connect_node("LocomotionScale", 0, "GaitTransition")
	blend_tree.connect_node("ActionOneShot", 0, "LocomotionScale")
	blend_tree.connect_node("ActionOneShot", 1, "ActionClip")
	blend_tree.connect_node("AliveTransition", 0, "ActionOneShot")
	blend_tree.connect_node("AliveTransition", 1, "DeathAnim")
	blend_tree.connect_node("output", 0, "AliveTransition")

	anim_tree = AnimationTree.new()
	anim_tree.name = "UnitAnimTree"
	model_root.add_child(anim_tree)
	anim_tree.tree_root = blend_tree
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.active = true
	anim_tree.set("parameters/GaitTransition/transition_request", "idle")
	anim_tree.set("parameters/LocomotionScale/scale", 1.0)
	anim_tree.set("parameters/AliveTransition/transition_request", "alive")
	# Start each unit at a different point of its idle so a crowd doesn't breathe in step.
	anim_tree.advance(randf_range(0.0, 2.5))
	current_gait = "idle"
	current_clip = "anim_tree:idle"
	return true


func _set_gait(gait_name: String, cadence: float = 1.0) -> void:
	if anim_tree != null and anim_tree.active:
		if current_gait != gait_name:
			current_gait = gait_name
			anim_tree.set("parameters/GaitTransition/transition_request", gait_name)
		anim_tree.set("parameters/LocomotionScale/scale", cadence)


func _play_canonical(key: String) -> void:
	if anim_tree != null and anim_tree.active:
		if key == "downed":
			if not was_downed:
				was_downed = true
				anim_tree.set("parameters/AliveTransition/transition_request", "downed")
			current_clip = "anim_tree:downed"
		else:
			if was_downed:
				was_downed = false
				anim_tree.set("parameters/AliveTransition/transition_request", "alive")
			if key in ["idle", "idle_combat", "walk", "run", "idle_sit", "idle_torch"]:
				_set_gait(key, 1.0)
			current_clip = "anim_tree:" + key
		return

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


# Move the visual only. Even creatures without a compatible clip telegraph their strike.
func lunge_toward(target: Vector3) -> void:
	if not model_root or is_downed:
		return
	var offset := target - global_position
	offset.y = 0
	if offset.length() < 0.1:
		return
	var reach := minf(0.48, offset.length() * 0.25)
	var direction := global_basis.inverse() * offset.normalized()
	var tw := create_tween().bind_node(model_root)
	tw.tween_property(model_root, "position", base_model_pos - direction * 0.1, last_impact_delay * 0.35)
	tw.tween_property(model_root, "position", base_model_pos + direction * reach, last_impact_delay * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(model_root, "position", base_model_pos, 0.24).set_trans(Tween.TRANS_SINE)


func play_one_shot(canonical_key: String, face_world: Vector3 = Vector3.INF) -> void:
	last_impact_delay = 0.28
	if is_downed and death_hold <= 0.0:
		return
	if face_world != Vector3.INF:
		var dx := face_world.x - global_position.x
		var dz := face_world.z - global_position.z
		if absf(dx) + absf(dz) > 0.05:
			_turn_to(atan2(-dx, -dz), 0.12)

	var chosen_key := canonical_key
	if chosen_key == "attack":
		if archetype_key == "monk" and clip_map.has("attack_punch"):
			punch_alt = not punch_alt
			chosen_key = "attack_punch" if (punch_alt or not clip_map.has("attack_jab")) else "attack_jab"
		elif archetype_key == "ranger" and face_world != Vector3.INF and global_position.distance_to(face_world) > 3.2 and clip_map.has("shoot_bow"):
			chosen_key = "shoot_bow"
	elif chosen_key == "hit":
		hit_alt = not hit_alt
		if hit_alt and clip_map.has("hit_head"):
			chosen_key = "hit_head"
	elif chosen_key == "dodge" or chosen_key == "flee":
		chosen_key = "roll_dodge" if clip_map.has("roll_dodge") else "hit"
	elif chosen_key == "interact" and not clip_map.has("interact") and clip_map.has("pickup"):
		chosen_key = "pickup"

	if anim_player == null or not clip_map.has(chosen_key):
		if canonical_key == "idle_glance" or canonical_key == "idle_shift":
			return
		chosen_key = canonical_key
		if anim_player == null or not clip_map.has(chosen_key):
			return

	var raw: StringName = clip_map[chosen_key]
	var anim := anim_player.get_animation(raw)
	var dur := 0.55
	if anim:
		anim.loop_mode = Animation.LOOP_NONE
		dur = maxf(0.42, anim.length - 0.04)
	# Where in the clip the blow lands: the weapon connects a little before the middle of a swing,
	# a jab lands early, a bow or spell releases about halfway. Plus the short turn to face the target.
	var hit_frac: float = {"attack_punch": 0.33, "attack_jab": 0.30, "shoot_bow": 0.55, "cast": 0.5, "interact": 0.45}.get(chosen_key, 0.42)
	last_impact_delay = clampf(0.08 + (anim.length if anim else 0.55) * float(hit_frac), 0.15, 0.95)

	if anim_tree != null and anim_tree.active and blend_tree != null:
		var ac := blend_tree.get_node("ActionClip") as AnimationNodeAnimation
		if ac:
			ac.animation = raw
			anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			one_shot_timer = dur if not (chosen_key in ["idle_glance", "idle_shift"]) else 0.0
			current_clip = "oneshot:" + chosen_key
			return

	one_shot_timer = dur
	current_clip = String(raw)
	anim_player.play(raw, 0.10)


## Turns smoothly to look at a world point (used to face a conversation partner).
## Turns the head toward a world point (Vector3.INF to look ahead again).
func look_at_point(world: Vector3) -> void:
	if head_look:
		head_look.target = world


func face_point(world: Vector3, dur: float = 0.35) -> void:
	var d := world - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		_turn_to(atan2(-d.x, -d.z), dur)


func _turn_to(target_yaw: float, dur: float) -> void:
	if face_tween and face_tween.is_valid():
		face_tween.kill()
	var from_yaw := rotation.y
	face_tween = create_tween()
	face_tween.tween_method(func(t: float) -> void: rotation.y = lerp_angle(from_yaw, target_yaw, t), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func trigger_hit_impact(from_world: Vector3, is_crit: bool = false) -> void:
	if model_root == null:
		return
	var away := Vector3(global_position.x - from_world.x, 0.0, global_position.z - from_world.z)
	if away.length() < 0.05:
		away = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	else:
		away = away.normalized()

	var knock_dist := 0.22 if is_crit else 0.12
	var tw := create_tween()
	tw.tween_property(model_root, "position", base_model_pos + away * knock_dist, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model_root, "position", base_model_pos, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(1.0, 0.85, 0.35, 0.55) if is_crit else Color(1.0, 0.25, 0.22, 0.45)

	var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
	var prior: Dictionary = {}
	for m in meshes:
		if m is MeshInstance3D:
			var mi := m as MeshInstance3D
			if not mi.has_meta("iw_flash"):
				prior[mi] = mi.material_overlay
			mi.set_meta("iw_flash", true)
			mi.material_overlay = flash_mat
	get_tree().create_timer(0.14).timeout.connect(func() -> void:
		for mi: Variant in prior.keys():
			if is_instance_valid(mi):
				(mi as MeshInstance3D).material_overlay = prior[mi]
				(mi as MeshInstance3D).remove_meta("iw_flash")
	)


func start_jump(destination: Vector3) -> void:
	jump_from = global_position
	jump_to = destination
	var travel := jump_to - jump_from
	if travel.length_squared() < 0.01:
		return
	one_shot_timer = 0.0
	current_speed = 0.0
	jump_time = 0.0
	jump_duration = clampf(0.44 + travel.length() * 0.05, 0.55, 1.05)
	rotation.y = atan2(-travel.x, -travel.z)
	selection_ring.visible = false
	_set_gait("run", 0.65)


func snap_to_grid(gx: int, gz: int) -> void:
	jump_duration = 0.0
	grid_x = gx
	grid_z = gz
	path_queue.clear()
	current_speed = 0.0
	speed_blend = 0.0
	one_shot_timer = 0.0
	global_position = Vector3((gx + 0.5) * tile_size, _height(gx, gz), (gz + 0.5) * tile_size)
	_set_gait(_idle_key(), 1.0)
	_play_canonical(_idle_key())


func update_from_state(ent: Dictionary, path_cells: Array, in_combat: bool) -> void:
	is_in_combat = in_combat
	# Sentries look where the server says (shared/stealth.ts): 0 = north (-z), 90 = east (+x).
	if ent.has("facing"):
		var f := deg_to_rad(float(ent["facing"]))
		facing_yaw = atan2(-sin(f), cos(f))
		has_facing = true
	var hp := int(ent.get("hp", 0))
	var max_hp := maxi(1, int(ent.get("maxHp", 10)))
	if hp <= 0 and not is_downed:
		# Give the attack that killed this unit a moment to land (trigger_action_vfx extends it).
		death_hold = 0.2
	is_downed = (hp <= 0)
	var cond_tags: Array[String] = []
	var condition_ids: Array[String] = []
	for key_name: String in ["statusEffects", "conditions"]:
		var raw_list: Variant = ent.get(key_name, [])
		if typeof(raw_list) == TYPE_ARRAY:
			for c_item: Variant in raw_list:
				# An elixir lasts all day: it belongs on the character sheet, not the nameplate.
				if typeof(c_item) == TYPE_DICTIONARY and str(c_item.get("id", "")) == "elixir":
					continue
				var c_str := str(c_item.get("name", c_item.get("id", "")) if typeof(c_item) == TYPE_DICTIONARY else c_item).strip_edges()
				condition_ids.append(str(c_item.get("id", c_str)) if c_item is Dictionary else c_str)
				# "Concentrating: Hex" reads as "HOLDING HEX" and goes first, so the caster's spell is never hidden.
				if c_str.begins_with("Concentrating: "):
					cond_tags.insert(0, "HOLDING " + c_str.substr(15).to_upper())
					continue
				if not c_str.is_empty():
					var upper_c := c_str.to_upper()
					if not (upper_c in cond_tags) and cond_tags.size() < 2:
						cond_tags.append(upper_c)
	var asleep := false
	for c_any: Variant in ent.get("conditions", []):
		if typeof(c_any) == TYPE_DICTIONARY and str(c_any.get("id", "")) == "asleep":
			asleep = true
	_set_asleep(asleep and hp > 0)
	if hp <= 0:
		condition_ids.clear()
	if not condition_ids.is_empty() and not condition_fx:
		condition_fx = preload("res://scripts/ConditionFX.gd").new()
		add_child(condition_fx)
	if condition_fx:
		condition_fx.sync(condition_ids, normalized_height)
	var plate := str(ent.get("name", "Unit"))
	if not cond_tags.is_empty():
		plate += "\n" + " · ".join(cond_tags)
	nameplate.text = plate
	var is_hostile := (faction == "enemy" or str(ent.get("disposition", "")) == "hostile")
	if faction == "party":
		nameplate.modulate = Color(0.96, 0.86, 0.50) if not is_downed else Color(0.65, 0.65, 0.70)
	elif is_hostile and str(ent.get("champion", "")) != "" and not is_downed:
		# Champions stand out: an orange-gold plate with a star.
		nameplate.modulate = Color(1.0, 0.62, 0.22)
		nameplate.text = "★ " + plate
	elif is_hostile:
		nameplate.modulate = Color(0.95, 0.36, 0.36) if not is_downed else Color(0.65, 0.50, 0.50)
	else:
		nameplate.modulate = Color(0.45, 0.88, 0.68)

	var hp_ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	hp_ratio_now = hp_ratio
	if hp_bar_root and hp_fill_pivot and hp_bar_fill_mat:
		if absf(hp_fill_pivot.scale.x - hp_ratio) > 0.001:
			var hp_tw := create_tween()
			hp_tw.tween_property(hp_fill_pivot, "scale:x", maxf(hp_ratio, 0.001), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if faction == "party":
			hp_bar_fill_mat.albedo_color = Color(0.95, 0.35, 0.28, 0.96) if hp_ratio < 0.35 and not GameBridge.colorblind_factions else UIStyle.faction_color("ally", 0.96)
		elif is_hostile:
			hp_bar_fill_mat.albedo_color = UIStyle.faction_color("enemy", 0.96)
		else:
			hp_bar_fill_mat.albedo_color = UIStyle.faction_color("neutral", 0.94)

	var new_x := int(ent.get("x", grid_x))
	var new_z := int(ent.get("z", grid_z))
	# The server advances logical positions before visual movement finishes.
	# Append consecutive routes so a second click never cuts through a wall.
	if path_cells.size() >= 2:
		var start: Dictionary = path_cells[0]
		var here := Vector2i(floori(global_position.x / tile_size), floori(global_position.z / tile_size))
		var redirect := is_moving() and absi(int(start.x) - here.x) <= 1 and absi(int(start.z) - here.y) <= 1 \
			and (int(start.x) != grid_x or int(start.z) != grid_z)
		if redirect:
			# A new order mid-walk: drop the rest of the old route and turn from where the body is.
			path_queue.clear()
		elif int(start.x) != grid_x or int(start.z) != grid_z:
			snap_to_grid(int(start.x), int(start.z))
		var fresh: Array[Dictionary] = []
		var allowed_haz := {}
		for i in range(1, path_cells.size()):
			var cell: Dictionary = path_cells[i]
			var point := Vector3((float(cell.x) + 0.5) * tile_size, _height(int(cell.x), int(cell.z)), (float(cell.z) + 0.5) * tile_size)
			fresh.append({"point": point, "jump": cell.get("jump", false)})
			allowed_haz["%d,%d" % [int(cell.x), int(cell.z)]] = true
		var from_pt: Vector3 = path_queue.back().point if not path_queue.is_empty() else global_position
		path_queue.append_array(_smooth_route(from_pt, fresh, allowed_haz))
		# Pick walk or run once for the whole route so the gait never downshifts mid-path.
		path_use_run = _remaining_path_distance() > 10.5
	elif new_x != grid_x or new_z != grid_z:
		# State corrections and teleports have no validated walking route.
		snap_to_grid(new_x, new_z)
	grid_x = new_x
	grid_z = new_z

	if is_downed:
		_play_canonical("downed")
	elif was_downed:
		_play_canonical(_idle_key())
	_refresh_overhead()


## Turns a tile-by-tile route into a natural walking line: drops waypoints that can be skipped
## in a straight line over open floor (string pulling), then rounds the remaining corners with a
## Catmull-Rom curve. Jumps and height changes keep their exact waypoints. Every smoothed piece is
## checked against the map, and falls back to the original corner if it would clip a wall.
func _smooth_route(from_pt: Vector3, route: Array[Dictionary], allowed_haz: Dictionary) -> Array[Dictionary]:
	if terrain == null or route.size() < 2:
		return route
	var out: Array[Dictionary] = []
	var run: Array[Vector3] = [from_pt]
	for wp: Dictionary in route:
		if wp.jump:
			out.append_array(_smooth_run(run, allowed_haz))
			out.append(wp)
			run = [wp.point as Vector3]
		else:
			run.append(wp.point)
	out.append_array(_smooth_run(run, allowed_haz))
	return out


func _smooth_run(run: Array[Vector3], allowed_haz: Dictionary) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	if run.size() < 2:
		return res
	# String pull: from each kept point, jump to the farthest point still in a clear straight line.
	var keep: Array[Vector3] = [run[0]]
	var i := 0
	while i < run.size() - 1:
		var j := run.size() - 1
		while j > i + 1 and not terrain.segment_walkable(run[i], run[j], 0.38, allowed_haz):
			j -= 1
		keep.append(run[j])
		i = j
	# Round the corners between kept points.
	for k in range(keep.size() - 1):
		var p0 := keep[maxi(k - 1, 0)]
		var p1 := keep[k]
		var p2 := keep[k + 1]
		var p3 := keep[mini(k + 2, keep.size() - 1)]
		var steps := clampi(int(p1.distance_to(p2) / 0.7), 1, 24)
		var samples: Array[Vector3] = []
		var prev := p1
		var ok := true
		for st in range(1, steps + 1):
			var t := float(st) / steps
			var q := p2 if st == steps else _catmull(p0, p1, p2, p3, t)
			q.y = p1.y if st < steps else p2.y
			if not terrain.segment_walkable(prev, q, 0.25, allowed_haz):
				ok = false
				break
			samples.append(q)
			prev = q
		if not ok:
			samples = [p2]
		for q in samples:
			res.append({"point": q, "jump": false})
	return res


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func is_moving() -> bool:
	return not path_queue.is_empty() or jump_duration > 0.0


func set_overhead_enabled(on: bool) -> void:
	overhead_enabled = on
	_refresh_overhead()


# BG3-style overhead: name on hover or selection, HP bar in combat or once damaged.
func _refresh_overhead() -> void:
	var focused := is_selected_unit or is_hovered_unit
	if nameplate:
		nameplate.visible = overhead_enabled and focused
	if hp_bar_root:
		hp_bar_root.visible = overhead_enabled and not is_downed and (is_in_combat or focused or hp_ratio_now < 0.999)


func set_selected(selected: bool) -> void:
	is_selected_unit = selected
	_refresh_selection_ring()


func set_hovered(hovered: bool) -> void:
	is_hovered_unit = hovered
	_refresh_selection_ring()


func _refresh_selection_ring() -> void:
	_refresh_overhead()
	if not selection_ring:
		return
	selection_ring.visible = jump_duration <= 0.0 and (is_selected_unit or is_hovered_unit)
	var s := 1.12 if is_hovered_unit else 1.0
	selection_ring.scale = Vector3(s, 1.0, s)


func get_anim_debug_state() -> Dictionary:
	return {
		"name": entity_name,
		"anim_tree": (anim_tree != null and anim_tree.active),
		"clip_count": clip_map.size(),
		"speed_blend": speed_blend,
		"current_gait": current_gait,
		"current_clip": current_clip,
	}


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


func _remaining_path_distance() -> float:
	if path_queue.is_empty():
		return 0.0
	var total := global_position.distance_to(path_queue[0].point)
	for i in range(path_queue.size() - 1):
		total += path_queue[i].point.distance_to(path_queue[i + 1].point)
	return total


## A magically sleeping unit drifts little "z"s above its head until it wakes.
var _zzz: Label3D
var _zzz_t := 0.0


func _set_asleep(on: bool) -> void:
	if on and _zzz == null:
		_zzz = Label3D.new()
		_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_zzz.no_depth_test = true
		_zzz.font_size = 44
		_zzz.outline_size = 8
		_zzz.pixel_size = 0.006
		_zzz.modulate = Color(0.62, 0.78, 1.0)
		_zzz.text = "z"
		add_child(_zzz)
		_zzz_t = 0.0
	elif not on and _zzz != null:
		_zzz.queue_free()
		_zzz = null


func _tick_zzz(delta: float) -> void:
	if _zzz == null:
		return
	_zzz_t = fmod(_zzz_t + delta, 2.4)
	var k := _zzz_t / 2.4
	_zzz.text = ["z", "z Z", "z Z z"][mini(2, int(k * 3.0))]
	_zzz.position = Vector3(0.35 + k * 0.25, nameplate.position.y + 0.25 + k * 0.45, 0.0)
	_zzz.modulate.a = 1.0 - maxf(0.0, k - 0.75) * 4.0


func _process(delta: float) -> void:
	_tick_zzz(delta)
	_update_torch(delta)
	# Motion runs at render rate so movement stays smooth on high refresh displays.
	_tick_motion(delta)
	if hp_bar_root and hp_bar_root.visible:
		var vp := get_viewport()
		if vp:
			var cam := vp.get_camera_3d()
			if cam:
				hp_bar_root.global_basis = cam.global_basis


## Eases onto the height of the cell underfoot: a quick step up or down at each ledge, like
## taking a stair, and settles exactly on the waypoint's height on arrival.
func _follow_ground(delta: float, target_y: float, dist_left: float, dir: Vector3) -> void:
	var gy := target_y
	if terrain:
		# Step up slightly before the ledge (so feet don't clip into it), step down just after.
		var here := terrain.get_world_y(global_position.x, global_position.z)
		var ahead := terrain.get_world_y(global_position.x + dir.x * 0.28, global_position.z + dir.z * 0.28)
		gy = maxf(here, ahead) if ahead > here else here
	if dist_left < 0.05:
		gy = target_y
	var rate := 16.0 if gy > global_position.y else 11.0
	global_position.y = lerpf(global_position.y, gy, minf(1.0, delta * rate))


func _tick_motion(delta: float) -> void:
	if selection_ring and selection_ring.visible and is_selected_unit:
		ring_pulse_time += delta
		var pulse_s := 1.14 if is_hovered_unit else (1.02 + 0.045 * sin(ring_pulse_time * 3.8))
		selection_ring.scale = Vector3(pulse_s, 1.0, pulse_s)

	if jump_duration > 0.0:
		jump_time += delta
		var t := minf(jump_time / jump_duration, 1.0)
		global_position = jump_from.lerp(jump_to, t)
		global_position.y += 0.5 * 14.0 * jump_duration * jump_duration * t * (1.0 - t)
		if t >= 1.0:
			global_position = jump_to
			jump_duration = 0.0
			_refresh_selection_ring()
			AudioManager.play_sfx("SFX_Footstep")
			_set_gait(_idle_key(), 1.0)
			if path_queue.is_empty():
				arrived.emit()
		return
	if is_downed and death_hold > 0.0:
		death_hold -= delta
	elif is_downed:
		current_speed = 0.0
		speed_blend = move_toward(speed_blend, 0.0, delta * 8.0)
		if model_root:
			model_root.rotation.z = lerpf(model_root.rotation.z, 0.0, minf(1.0, delta * 10.0))
		_play_canonical("downed")
		return

	if one_shot_timer > 0.0:
		one_shot_timer -= delta
		if one_shot_timer <= 0.0:
			_play_canonical(_idle_key())
		return

	var target_bank := 0.0
	if not path_queue.is_empty():
		var target: Vector3 = path_queue[0].point
		if path_queue[0].jump:
			path_queue.remove_at(0)
			start_jump(target)
			return
		# Walk on the flat; height comes from the ground underfoot (below), not from a straight line
		# between waypoints, which floated over drops and sank into steps on long string-pulled legs.
		var to_target := target - global_position
		to_target.y = 0.0
		var dist := to_target.length()
		# Round corners: hand off to the next waypoint a little early unless it is the last or a jump.
		var corner_cut := 0.08
		if path_queue.size() > 1 and not path_queue[1].jump:
			corner_cut = 0.32
		if dist < corner_cut:
			if path_queue.size() == 1:
				global_position = target
			path_queue.remove_at(0)
			if path_queue.is_empty():
				current_speed = 0.0
				speed_blend = 0.0
				_play_canonical(_idle_key())
				arrived.emit()
			return

		var rem_dist := _remaining_path_distance()
		var use_run := path_use_run
		var desired_speed := 4.55 if use_run else 3.20
		# Ease into the final tile instead of stopping dead.
		desired_speed = minf(desired_speed, 1.1 + rem_dist * 2.2)

		var dir := to_target / dist
		# Starting off in a very different direction: pivot on the spot first, stepping the feet.
		var face_yaw := atan2(-dir.x, -dir.z)
		if current_speed < 0.4 and absf(angle_difference(rotation.y, face_yaw)) > TURN_IN_PLACE_ANGLE:
			rotation.y = rotate_toward(rotation.y, face_yaw, delta * 9.0)
			if anim_tree != null and anim_tree.active:
				_set_gait("walk", 0.6)
			return
		current_speed = move_toward(current_speed, desired_speed, delta * 14.0)
		var step_dist := minf(dist, current_speed * delta)
		var prev_pos := global_position
		global_position += dir * step_dist
		_follow_ground(delta, target.y, dist - step_dist, dir)
		max_frame_jump = maxf(max_frame_jump, Vector2(prev_pos.x - global_position.x, prev_pos.z - global_position.z).length())
		var actual_v := step_dist / maxf(delta, 0.0001)
		peak_speed = maxf(peak_speed, actual_v)

		var target_yaw := atan2(-dir.x, -dir.z)
		var yaw_diff := angle_difference(rotation.y, target_yaw)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 11.0))
		target_bank = clampf(-yaw_diff * 0.08, -0.045, 0.045)

		speed_blend = clampf(actual_v / 4.8, 0.0, 1.0)
		var target_gait := "run" if use_run else "walk"
		# Match the stride to ground speed, including while easing in and out, so feet don't slide.
		var stride_cadence := clampf(actual_v / 4.2, 0.55, 1.25) if use_run else clampf(actual_v / 2.65, 0.5, 1.30)
		if anim_tree != null and anim_tree.active:
			_set_gait(target_gait, stride_cadence)
			current_clip = "anim_tree:" + target_gait
		else:
			_play_canonical(target_gait)

		footstep_accum += delta * clampf(actual_v / 3.2, 0.85, 1.4)
		if footstep_accum >= 0.40:
			footstep_accum = 0.0
			AudioManager.play_sfx("SFX_Footstep")
	else:
		current_speed = move_toward(current_speed, 0.0, delta * 16.0)
		speed_blend = move_toward(speed_blend, 0.0, delta * 10.0)
		if has_facing and not is_in_combat and not is_downed and (face_tween == null or not face_tween.is_running()):
			rotation.y = rotate_toward(rotation.y, facing_yaw, delta * 2.2)
		var idle_gait := _idle_key()
		if anim_tree != null and anim_tree.active:
			_set_gait(idle_gait, 1.0)
			if was_downed:
				was_downed = false
				anim_tree.set("parameters/AliveTransition/transition_request", "alive")
		elif current_clip in ["walk", "run", ""]:
			_play_canonical(idle_gait)

		if not is_in_combat and speed_blend < 0.05 and rest_idle == "idle":
			idle_fidget_timer -= delta
			if idle_fidget_timer <= 0.0:
				idle_fidget_timer = randf_range(6.0, 11.0)
				if randf() < 0.55 and clip_map.has("idle_glance"):
					play_one_shot("idle_glance")
				elif clip_map.has("idle_shift"):
					play_one_shot("idle_shift")

	if model_root:
		model_root.rotation.z = lerpf(model_root.rotation.z, target_bank, minf(1.0, delta * 10.0))
