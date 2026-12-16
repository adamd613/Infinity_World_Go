extends Node3D
## Lookbook: one row of characters built from the split bodies with different races, colours
## and gear, rendered to a PNG. Run: Godot --path godot_project res://tests/lookbook.tscn -- --out=/path.png

const CASES := [
	{"id": "a1", "name": "Human vanguard", "isPlayer": true, "archetype": "vanguard", "race": "human", "appearance": {"body": "brannoc_ironvow"}, "equipment": {"mainHand": {"name": "Longsword"}, "offHand": {"name": "Kite Shield"}, "armor": {"name": "Plate Armor"}}},
	{"id": "a2", "name": "Elf arcanist", "isPlayer": true, "archetype": "arcanist", "race": "elf", "appearance": {"body": "ilyra_vey", "skinTone": "#8f6a8f", "hairColor": "#f2efe4"}, "equipment": {"mainHand": {"name": "Quarterstaff"}}},
	{"id": "a3", "name": "Dwarf", "isPlayer": true, "archetype": "warden", "race": "dwarf", "appearance": {"body": "oswin_thale", "hairColor": "#8c3b1e"}, "equipment": {"mainHand": {"name": "Warhammer"}, "armor": {"name": "Chain Mail"}}},
	{"id": "a4", "name": "Tiefling", "isPlayer": true, "archetype": "warlock", "race": "tiefling", "appearance": {"body": "malakor_the_bound", "skinTone": "#6d2f6e"}, "equipment": {"mainHand": {"name": "Wand"}, "offHand": {"name": "Grimoire"}}},
	{"id": "a5", "name": "Orc", "isPlayer": true, "archetype": "ranger", "race": "orc", "appearance": {"body": "kaelan_bramblethorne"}, "equipment": {"mainHand": {"name": "Longbow"}, "armor": {"name": "Leather Armor"}}},
	{"id": "a6", "name": "Halfling", "isPlayer": true, "archetype": "bard", "race": "halfling", "appearance": {"body": "lyra_featherquill", "hairColor": "#dcc07a"}, "equipment": {"mainHand": {"name": "Rapier"}}},
	{"id": "a7", "name": "Dragonborn", "isPlayer": true, "archetype": "vanguard", "race": "dragonborn", "appearance": {"body": "brannoc_ironvow", "skinTone": "#2e4f7a", "cloth": "#5b2a2a"}, "equipment": {"mainHand": {"name": "Greatsword"}}},
	{"id": "n1", "name": "Town guard", "race": "human", "description": "A bored town guard leaning on his spear.", "faction": "neutral"},
	{"id": "n2", "name": "Cutpurse", "race": "", "description": "A wiry gnome thief.", "faction": "neutral"},
	{"id": "n3", "name": "Hedge witch", "description": "An old woman, a hedge witch.", "faction": "neutral"},
	{"id": "c1", "name": "Gurdis Bronzebeard", "race": "dwarf", "archetype": "vanguard", "faction": "party", "party": true, "appearance": {"skin": "#c08460", "hair": "#8c3b1e", "cloth": "#5b2a2a", "accent": "#d3ac62", "bodyType": "bulky", "headgear": "helm", "race": "dwarf"}, "equipment": {"head": {"name": "Iron Helm"}}},
	{"id": "c2", "name": "Mishann Cinderjaw", "race": "dragonborn", "archetype": "warden", "faction": "party", "party": true, "appearance": {"skin": "#8a2f22", "hair": "#2a221d", "bodyType": "muscular", "race": "dragonborn"}, "equipment": {"head": {"name": "Leather Hood"}}},
]

var out_path := ""
var only: Array = []
var close := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		elif a == "--close":
			close = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.11, 0.12, 0.15)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.6)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 160, 0)
	sun.light_energy = 1.6
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 20, 0)
	fill.light_energy = 0.6
	add_child(fill)
	var cam := Camera3D.new()
	add_child(cam)
	var spacing := 1.6
	var party: Array = []
	for c: Dictionary in CASES:
		if c.get("party", false):
			party.append(c.id)
	GameBridge.game_state = {"partyIds": party, "entities": {}}
	var cases: Array = []
	for c: Dictionary in CASES:
		if only.is_empty() or only.has(c.id):
			cases.append(c)
	var n := cases.size()
	cam.position = Vector3((n - 1) * spacing * 0.5, 1.2, -11.0)
	cam.fov = 42
	cam.look_at(Vector3((n - 1) * spacing * 0.5, 1.0, 0.0))
	if close:
		cam.position = Vector3((n - 1) * spacing * 0.5, 1.6, -1.2 - n * 0.9)
		cam.look_at(Vector3((n - 1) * spacing * 0.5, 1.45, 0.0))
	cam.make_current()
	for i in n:
		var ent: Dictionary = cases[i].duplicate(true)
		ent["x"] = 0
		ent["z"] = 0
		ent["hp"] = 10
		ent["maxHp"] = 10
		var u := UnitController.new()
		add_child(u)
		u.setup(ent, 2.0)
		u.global_position = Vector3(i * spacing, 0.0, 0.0)
		u.rotation.y = 0.0
		if ent.has("equipment"):
			u.set_gear_visuals(ent.equipment)
		u.set_overhead_enabled(false)
		u.set_selected(false)
		u.selection_ring.visible = false
		print("[Lookbook] %s body=%s look=%s held=%d" % [ent.name, u.body_id, str(u.look), u.held_items.size()])
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if not out_path.is_empty():
		img.save_png(out_path)
		print("[Lookbook] saved ", out_path)
	get_tree().quit()
