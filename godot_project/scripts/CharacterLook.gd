class_name CharacterLook
extends RefCounted
## How a character is put together: a body (one of the rigged hero meshes, cut away from its
## weapons by tools/split_body_gear.py), a race (height, build, head, skin palette, features such
## as elf ears or tusks), colours for skin, hair and outfit, and gear held in the hands.
## Players choose all of it in the Hero Studio; NPCs get a stable mix from their id, race and
## what the DM wrote about them, so two guards no longer look identical.

const BODY_PATH := "res://assets/bodies/%s.glb"
const PROPS_PATH := "res://assets/gear/props_%s.glb"
const META_PATH := "res://assets/bodies/bodies.json"

## Bodies offered in the Hero Studio, in order, with the label the player sees.
const BODY_ORDER := [
	"brannoc_ironvow", "oswin_thale", "kaelan_bramblethorne", "sable_wren", "master_jian",
	"malakor_the_bound", "vampire_spawn", "ilyra_vey", "lyra_featherquill", "mire_hag",
]
const BODY_NAMES := {
	"brannoc_ironvow": "Plate & cape", "oswin_thale": "Mail & tabard", "kaelan_bramblethorne": "Woodsman's leathers",
	"sable_wren": "Hooded leathers", "master_jian": "Monk's wrap", "malakor_the_bound": "Long coat",
	"vampire_spawn": "High collar", "ilyra_vey": "Scholar's robes", "lyra_featherquill": "Traveller's jerkin",
	"mire_hag": "Tattered shawl",
}

## height in metres, width (x/z scale), head scale, skin palette, hair palette, features
const RACES := {
	"human": {"height": 1.78, "width": 1.0, "head": 1.0, "features": [],
		"skin": ["#f2cfb3", "#e3b08b", "#c98e66", "#a86d48", "#7d4b2e", "#563320"],
		"hair": ["#17120f", "#3b2a1e", "#6b4a2b", "#a87a42", "#dcc07a", "#8f3a1c", "#b9b4ab"]},
	"elf": {"height": 1.84, "width": 0.92, "head": 0.97, "features": ["race_ears_elf"],
		"skin": ["#f5dcc8", "#e9c3a3", "#cfa07c", "#8f6a8f", "#5f5470", "#3f3a4f"],
		"hair": ["#f2efe4", "#e0c88a", "#a6743d", "#2a1f1a", "#c9cfd8", "#6e3a2a", "#3b4a6b"]},
	"dwarf": {"height": 1.36, "width": 1.28, "head": 1.12, "features": ["race_beard_dwarf"],
		"skin": ["#f0c9a8", "#dba67d", "#c08460", "#9a6342", "#6e4329"],
		"hair": ["#1a1411", "#5a3a22", "#8c3b1e", "#b5652d", "#d8b27a", "#9e9a93"]},
	"halfling": {"height": 1.05, "width": 1.0, "head": 1.16, "features": [],
		"skin": ["#f4d2b6", "#e6b691", "#cd9670", "#a8724e", "#7f5234"],
		"hair": ["#3b2a1e", "#6b4a2b", "#a87a42", "#d9b46e", "#8f3a1c"]},
	"gnome": {"height": 1.0, "width": 0.96, "head": 1.2, "features": [],
		"skin": ["#f6dcc6", "#e8bd99", "#c99a74", "#a37455", "#7a5a46"],
		"hair": ["#f0ece2", "#e07a2e", "#c23b6b", "#3d7ac2", "#6b4a2b", "#2f2a26"]},
	"tiefling": {"height": 1.8, "width": 1.0, "head": 1.0, "features": ["hg_horns"],
		"skin": ["#b33a3a", "#8e2b4a", "#6d2f6e", "#c56b5b", "#4a2f5e", "#d99a86", "#3c3b6e"],
		"hair": ["#140f12", "#3a1f3f", "#5a1820", "#2b2b3d", "#c9c3cf", "#6e2a5a"]},
	"dragonborn": {"height": 1.98, "width": 1.12, "head": 1.06, "features": ["race_snout_dragonborn"],
		"skin": ["#8a2f22", "#2f5d3a", "#2e4f7a", "#b08a2e", "#c9c3b5", "#3a3a3a", "#6d3b8c", "#b8702e"],
		"hair": ["#2a221d", "#4a3b30", "#6a5a48"]},
	"orc": {"height": 1.94, "width": 1.16, "head": 1.03, "features": ["race_tusks_orc"],
		"skin": ["#6f8a4e", "#56703c", "#8a9a72", "#4f5f45", "#7b6e5a", "#5f6d6a"],
		"hair": ["#141210", "#2b241e", "#4a3a2c", "#6b6560"]},
}
const RACE_ALIASES := {
	"half-elf": "elf", "half elf": "elf", "drow": "elf", "high elf": "elf", "wood elf": "elf",
	"half-orc": "orc", "half orc": "orc", "goliath": "orc", "hobgoblin": "orc",
	"duergar": "dwarf", "kobold": "dragonborn", "aasimar": "human", "genasi": "human",
}

const CLOTH_PALETTE := ["#3a3340", "#5b2a2a", "#2c3e57", "#2f4a33", "#6b5a3a", "#4b4b52", "#6a3d6e", "#8a6a3a", "#1f2a2e", "#7a2e1f"]
const EYE_PALETTE := ["#5a3a22", "#3d6b8f", "#4f7a3a", "#8a6a2a", "#7a7f88", "#c23b3b", "#d6a32e"]
const FACIAL_HAIR := ["none", "stubble", "short_beard", "full_beard", "braided_beard", "goatee"]

static var _meta: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists(META_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_meta = parsed
	return _meta


static func has_body(id: String) -> bool:
	return meta().has(id) and ResourceLoader.exists(BODY_PATH % id)


static func race_key(race: String) -> String:
	var r := race.strip_edges().to_lower()
	if RACES.has(r):
		return r
	if RACE_ALIASES.has(r):
		return RACE_ALIASES[r]
	for k: String in RACES:
		if r.contains(k):
			return k
	return "human"


static func race_profile(race: String) -> Dictionary:
	return RACES[race_key(race)]


## Everything the renderer needs, filled in from `ent.appearance` where the player or the server
## chose it, and from a stable per-character roll where nothing was chosen.
static func resolve(ent: Dictionary, default_body: String) -> Dictionary:
	var app: Dictionary = ent.get("appearance", {}) if typeof(ent.get("appearance")) == TYPE_DICTIONARY else {}
	var race := race_key(str(app.get("race", ent.get("race", "human"))))
	var prof: Dictionary = RACES[race]
	var seed := absi(str(ent.get("id", ent.get("name", ""))).hash())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var body := str(app.get("body", ""))
	if not has_body(body):
		body = default_body
	var skins: Array = prof.skin
	var hairs: Array = prof.hair
	var look := {
		"race": race,
		"body": body,
		"height": float(app.get("height", 0.0)),
		"build": float(app.get("build", 0.0)),
		"head": float(app.get("headSize", 1.0)),
		"skin": str(app.get("skinTone", app.get("skin", "") if app.has("race") or ent.has("recruitedAt") or ent.get("isCompanion", false) else "")),
		"hair": str(app.get("hairColor", app.get("hair", "") if app.has("race") or ent.has("recruitedAt") or ent.get("isCompanion", false) else "")),
		"cloth": str(app.get("cloth", "")),
		"facialHair": str(app.get("facialHair", "")),
		"features": app.get("features", prof.features),
	}
	var custom := app.has("skinTone")
	if look.skin.is_empty():
		look.skin = skins[rng.randi() % skins.size()]
	if look.hair.is_empty():
		look.hair = hairs[rng.randi() % hairs.size()]
	if look.height <= 0.0:
		# Everyone of a race is not the same height: +/- 4%.
		look.height = float(prof.height) * (1.0 + (rng.randf() - 0.5) * 0.08)
	if look.build == 0.0:
		var bt := str(app.get("bodyType", ""))
		look.build = float({"slender": -0.6, "average": 0.0, "muscular": 0.45, "bulky": 0.9, "robed": 0.0}.get(bt, (rng.randf() - 0.5) * 0.8))
	if look.facialHair.is_empty():
		look.facialHair = "none"
	if not custom and str(look.cloth).is_empty():
		look.cloth = ""
	if str(look.cloth) == "#ffffff":
		look.cloth = ""
	if typeof(look.features) != TYPE_ARRAY:
		look.features = prof.features
	return look


## An NPC's look: a body that fits what the DM wrote, and a race from the entity or the text.
static func for_npc(ent: Dictionary, body: String) -> Dictionary:
	var e := ent.duplicate()
	var text := (" %s %s %s " % [str(ent.get("name", "")), str(ent.get("description", "")), str(ent.get("race", ""))]).to_lower()
	if str(e.get("race", "")).is_empty():
		e["race"] = "human"
		for k: String in RACES:
			if text.contains(" " + k):
				e["race"] = k
		for k: String in RACE_ALIASES:
			if text.contains(" " + k):
				e["race"] = RACE_ALIASES[k]
	var look := resolve(e, body)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(str(ent.get("id", "")).hash()) + 17
	# Outfits vary too: half of the people you meet wear a dyed version of their body's clothes.
	if str(look.cloth).is_empty() and rng.randf() < 0.55:
		look.cloth = CLOTH_PALETTE[rng.randi() % CLOTH_PALETTE.size()]
	# The kit beards are blocky pieces stuck on over the modelled face, so strangers only get one
	# when their description calls for it ("a grey-bearded ferryman"), not at random.
	var has_beard := RegEx.create_from_string("\\b(?:beard(?:ed)?|goatee)\\b").search(text) != null
	var clean_shaven := RegEx.create_from_string("\\b(?:no|without)(?: a)? (?:beard|goatee)\\b").search(text) != null
	if look.facialHair == "none" and has_beard and not clean_shaven and not (text.contains(" she ") or text.contains(" her ") or text.contains(" woman")):
		look.facialHair = "goatee" if text.contains("goatee") else ("full_beard" if text.contains("full beard") or text.contains("long beard") else "short_beard")
	look.head = 1.0 + (rng.randf() - 0.5) * 0.06
	return look


# ─────────────────────────────────────────────── materials

static var _shader: Shader


## Recolours skin, hair and outfit on the body's own texture, using the region mask the split
## tool baked into the vertex colours (R skin, G hair).
static func skin_material(src: BaseMaterial3D, look: Dictionary, body_meta: Dictionary, armor: Dictionary) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://scripts/character_skin.gdshader") as Shader
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.set_shader_parameter("albedo_mul", src.albedo_color)
	if src.normal_enabled and src.normal_texture:
		m.set_shader_parameter("normal_tex", src.normal_texture)
		m.set_shader_parameter("use_normal", true)
	m.set_shader_parameter("base_roughness", src.roughness)
	m.set_shader_parameter("base_metallic", src.metallic)
	var skin := Color.from_string(str(look.get("skin", "")), Color(0, 0, 0, 0))
	m.set_shader_parameter("skin_tone", skin)
	m.set_shader_parameter("skin_amount", 1.0 if skin.a > 0.0 else 0.0)
	m.set_shader_parameter("skin_ref", float(body_meta.get("skinLum", 0.35)))
	var hair := Color.from_string(str(look.get("hair", "")), Color(0, 0, 0, 0))
	m.set_shader_parameter("hair_tone", hair)
	m.set_shader_parameter("hair_amount", 1.0 if hair.a > 0.0 else 0.0)
	m.set_shader_parameter("hair_ref", maxf(0.06, float(body_meta.get("hairLum", 0.2))))
	var cloth := Color.from_string(str(look.get("cloth", "")), Color(0, 0, 0, 0))
	m.set_shader_parameter("cloth_tone", cloth)
	m.set_shader_parameter("cloth_amount", 0.6 if cloth.a > 0.0 else 0.0)
	apply_armor(m, armor)
	return m


## What the equipped armour does to the outfit: plate and mail read as steel, leather as hide,
## robes as cloth. The outfit's shape is the body's; its material follows the armour.
static func armor_kind(item: Dictionary) -> String:
	var n := (str(item.get("name", "")) + " " + str(item.get("description", ""))).to_lower()
	if n.strip_edges().is_empty():
		return ""
	for k: String in ["plate", "full plate", "half plate", "breastplate", "splint", "banded", "cuirass"]:
		if n.contains(k):
			return "plate"
	for k: String in ["chain", "mail", "scale", "ring", "hauberk", "brigandine"]:
		if n.contains(k):
			return "mail"
	for k: String in ["leather", "hide", "studded", "padded", "jerkin", "fur", "gambeson"]:
		if n.contains(k):
			return "leather"
	for k: String in ["robe", "vestment", "cloak", "garb", "clothes", "tunic", "dress", "gown"]:
		if n.contains(k):
			return "cloth"
	return ""


static func apply_armor(m: ShaderMaterial, armor: Dictionary) -> void:
	var kind := armor_kind(armor)
	var metal := {"plate": 0.75, "mail": 0.5}.get(kind, 0.0) as float
	var rough := {"plate": 0.32, "mail": 0.45, "leather": 0.7, "cloth": 0.92}.get(kind, -1.0) as float
	var tint: Color = {"plate": Color(0.62, 0.64, 0.68), "mail": Color(0.5, 0.52, 0.55), "leather": Color(0.42, 0.3, 0.2)}.get(kind, Color(0, 0, 0, 0))
	m.set_shader_parameter("armor_metal", metal)
	m.set_shader_parameter("armor_rough", rough)
	m.set_shader_parameter("armor_tone", tint)
	m.set_shader_parameter("armor_amount", 0.35 if tint.a > 0.0 else 0.0)
	var rarity := str(armor.get("rarity", "common"))
	m.set_shader_parameter("rim_color", UIStyle.rarity_color(rarity) if rarity in ["rare", "epic", "very_rare", "legendary"] else Color(0, 0, 0, 0))


# ─────────────────────────────────────────────── held gear

## Signature pieces cut from the hero meshes: [body id, hand]. Anything else comes from the kit.
const PROP_PIECES := {
	"sword": ["brannoc_ironvow", "hand_R"],
	"shield": ["brannoc_ironvow", "hand_L"],
	"rapier": ["lyra_featherquill", "hand_R"],
	"dagger": ["sable_wren", "hand_R"],
	"blade": ["sable_wren", "hand_L"],
	"staff": ["ilyra_vey", "hand_R"],
	"spear": ["oswin_thale", "hand_R"],
	"bow": ["kaelan_bramblethorne", "hand_R"],
	"tome": ["malakor_the_bound", "hand_L"],
	"lantern_staff": ["mire_hag", "hand_R"],
}
const KIT_PIECES := {
	"greatsword": "weapon_greatsword", "hammer": "weapon_hammer", "wand": "weapon_wand", "orb": "weapon_orb",
	"lute": "weapon_lute", "cutlass": "weapon_cutlass", "chalice": "weapon_chalice", "kit_shield": "weapon_shield",
}
## Item words -> piece. First match wins, so the specific words come first.
const WEAPON_WORDS := [
	["greatsword|claymore|zweihander|two-handed sword|greataxe|great axe|executioner", "greatsword"],
	["rapier|foil|estoc|smallsword", "rapier"],
	["scimitar|shortsword|short sword|sickle|kukri|machete", "blade"],
	["dagger|knife|dirk|stiletto|shiv|kris", "dagger"],
	["cutlass|sabre|saber", "cutlass"],
	["sword|longsword|blade|brand|falchion|katana", "sword"],
	["spear|pike|lance|halberd|glaive|trident|javelin|polearm|partisan", "spear"],
	["lantern|crook", "lantern_staff"],
	["staff|quarterstaff|stave|rod", "staff"],
	["longbow|shortbow|bow", "bow"],
	["crossbow", "bow"],
	["warhammer|hammer|maul|mace|club|flail|morningstar|axe|hatchet|cudgel|warpick|pick", "hammer"],
	["wand|scepter|sceptre", "wand"],
	["orb|crystal|sphere", "orb"],
	["tome|book|grimoire|codex|spellbook|scroll", "tome"],
	["lute|lyre|harp|flute|fiddle|drum|instrument", "lute"],
	["chalice|holy symbol|amulet|censer", "chalice"],
]


static func weapon_piece(item: Dictionary) -> String:
	var n := (str(item.get("name", "")) + " " + str(item.get("weaponStyle", ""))).to_lower()
	if n.strip_edges().is_empty():
		return ""
	for rule: Array in WEAPON_WORDS:
		if RegEx.create_from_string("\\b(%s)" % rule[0]).search(n) != null:
			return rule[1]
	return ""


static func offhand_piece(item: Dictionary) -> String:
	var n := str(item.get("name", "")).to_lower()
	if n.is_empty():
		return ""
	if RegEx.create_from_string("\\b(shield|buckler|aegis|pavise|targe)").search(n) != null:
		return "shield"
	return weapon_piece(item)


## Weapons a class or role carries when the entity lists no equipment.
static func default_weapons(ent: Dictionary) -> Array:
	var arch := str(ent.get("archetype", "")).to_lower()
	var by_class := {
		"vanguard": ["sword", "shield"], "shadowblade": ["dagger", "blade"], "arcanist": ["staff", ""],
		"warden": ["spear", ""], "ranger": ["bow", ""], "bard": ["rapier", ""], "warlock": ["wand", "tome"],
		"monk": ["", ""],
	}
	if by_class.has(arch):
		return by_class[arch]
	var text := (" %s %s %s " % [str(ent.get("name", "")), str(ent.get("description", "")), str(ent.get("template", "")).replace("_", " ")]).to_lower()
	var roles := [
		["spear|hoplite|pikeman|legion|halberd", ["spear", ""]],
		["guard|soldier|knight|watch|sentinel|captain|warrior|fighter|gladiator|sellsword|mercenary", ["sword", "shield"]],
		["thief|rogue|assassin|cutpurse|bandit|spy|smuggler|cutthroat", ["dagger", ""]],
		["archer|hunter|ranger|scout|poacher|tracker", ["bow", ""]],
		["mage|wizard|sorcer|scholar|sage|necromancer|cultist|druid|priest|cleric|witch|hag", ["staff", ""]],
		["bard|minstrel|singer|performer", ["lute", ""]],
		["smith|miner|brute|thug|bruiser|barbarian", ["hammer", ""]],
	]
	for rule: Array in roles:
		if RegEx.create_from_string("(%s)" % rule[0]).search(text) != null:
			return rule[1]
	return ["", ""]


static var _prop_meshes: Dictionary = {}
static var _kit_meshes: Dictionary = {}


## [Mesh, Transform3D in hand-bone space at unit height] for a piece, or [] if there is none.
static func piece(key: String) -> Array:
	if PROP_PIECES.has(key):
		var spec: Array = PROP_PIECES[key]
		var node_name := "%s__%s" % [spec[0], spec[1]]
		if not _prop_meshes.has(node_name):
			_prop_meshes[node_name] = null
			var path := PROPS_PATH % spec[0]
			if ResourceLoader.exists(path):
				var inst := (load(path) as PackedScene).instantiate()
				for n in inst.find_children("*", "MeshInstance3D", true, false):
					_prop_meshes["%s__%s" % [spec[0], str(n.name).get_slice("__", 1)]] = (n as MeshInstance3D).mesh
				inst.free()
		var mesh: Mesh = _prop_meshes.get(node_name)
		return [mesh, Transform3D.IDENTITY] if mesh else []
	if KIT_PIECES.has(key):
		var kit_name: String = KIT_PIECES[key]
		if _kit_meshes.is_empty():
			var packed := load("res://assets/weapons/weapons_kit.glb") as PackedScene
			if packed:
				var inst := packed.instantiate()
				for n in inst.find_children("*", "MeshInstance3D", true, false):
					_kit_meshes[str(n.name)] = (n as MeshInstance3D).mesh
				inst.free()
		var mesh: Mesh = _kit_meshes.get(kit_name)
		if mesh == null:
			return []
		return [mesh, _kit_grip(key)]
	return []


## Kit weapons are modelled at real size (metres, for a 1.8 m person) with the grip at the origin
## and the blade along -Y. Line them up with the grip of the matching signature piece.
static func _kit_grip(key: String) -> Transform3D:
	var ref_node := "brannoc_ironvow__hand_R"
	if key in ["hammer", "wand", "orb", "chalice"]:
		ref_node = "brannoc_ironvow__hand_R"
	elif key == "greatsword":
		ref_node = "brannoc_ironvow__hand_R"
	elif key in ["lute"]:
		ref_node = "ilyra_vey__hand_R"
	elif key == "kit_shield":
		ref_node = "brannoc_ironvow__hand_L"
	var grip: Dictionary = meta().get(ref_node.get_slice("__", 0), {}).get("grips", {}).get(ref_node, {})
	var axis := Vector3(0, 0, -1)
	var origin := Vector3.ZERO
	if not grip.is_empty():
		var a: Array = grip.axis
		var g: Array = grip.grip
		axis = Vector3(a[0], a[1], a[2]).normalized()
		origin = Vector3(g[0], g[1], g[2])
	# Kit -Y goes along the axis; pick a stable side vector.
	var y := -axis
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD).normalized()
	var z := x.cross(y).normalized()
	var basis := Basis(x, y, z).scaled(Vector3.ONE / 1.8)
	if key == "orb" or key == "chalice":
		origin += axis * 0.03
	return Transform3D(basis, origin)
