class_name CharacterCatalog
extends RefCounted
## Picks a 3D model for an NPC or creature from what the DM wrote about it (name, description,
## race, template), instead of guessing from one word of the name. Humanoid NPCs avoid models the
## party is already using, and respect gender cues in the description.

const OVERRIDES := "res://assets/overrides/%s.glb"
const CREATURES := "res://assets/creatures/%s.glb"

## key: [path pattern, kind, gender ("m", "f" or ""), tags]
const MODELS := {
	"brannoc_ironvow": [OVERRIDES, "humanoid", "m", ["guard", "knight", "soldier", "captain", "mercenary", "warrior", "fighter", "sellsword", "watchman", "sentinel", "veteran", "armor", "armored", "armoured", "chainmail", "plate", "dwarf", "dwarven", "blacksmith", "smith", "bandit", "brigand", "raider", "gladiator", "bodyguard", "sergeant", "militia", "bountyhunter"]],
	"oswin_thale": [OVERRIDES, "humanoid", "m", ["paladin", "lord", "noble", "nobleman", "commander", "templar", "cleric", "magistrate", "mayor", "elder", "warden", "steward", "baron", "duke", "king", "governor", "general", "crusader", "old knight", "grizzled"]],
	"kaelan_bramblethorne": [OVERRIDES, "humanoid", "m", ["hunter", "ranger", "scout", "tracker", "explorer", "trapper", "woodsman", "archer", "poacher", "adventurer", "survivor", "guide", "outrider", "forester", "huntsman"]],
	"sable_wren": [OVERRIDES, "humanoid", "m", ["thief", "rogue", "assassin", "spy", "smuggler", "cutpurse", "hooded", "cloaked", "shadow", "informant", "burglar", "pickpocket", "fence", "killer", "cutthroat", "highwayman", "scavenger", "grave robber", "looter", "treasurehunter", "delver", "lock breaker", "tomb raider"]],
	"lyra_featherquill": [OVERRIDES, "humanoid", "f", ["bard", "minstrel", "merchant", "innkeeper", "barmaid", "tavern", "villager", "traveler", "traveller", "peasant", "girl", "courier", "messenger", "halfling", "gnome", "farmer", "trader", "peddler", "urchin", "captive", "prisoner", "performer", "singer", "barkeep"]],
	"ilyra_vey": [OVERRIDES, "humanoid", "f", ["mage", "wizard", "sorceress", "sorcerer", "scholar", "sage", "scribe", "elf", "elven", "priestess", "oracle", "seer", "librarian", "archivist", "enchantress", "druid", "alchemist", "astronomer", "lady", "high elf"]],
	"malakor_the_bound": [OVERRIDES, "humanoid", "m", ["warlock", "tiefling", "horned", "fiendish", "chained", "pact", "infernal", "occultist", "exile", "cursed"]],
	"master_jian": [OVERRIDES, "humanoid", "m", ["monk", "hermit", "pilgrim", "martial", "ascetic", "acolyte", "disciple", "abbot", "healer", "herbalist", "sensei", "wanderer", "beggar", "robed"]],
	"vampire_spawn": [OVERRIDES, "humanoid", "m", ["vampire", "vampiric", "aristocrat", "count", "pale", "bloodsucker", "nosferatu", "fangs", "dhampir"]],
	"mire_hag": [OVERRIDES, "humanoid", "f", ["hag", "witch", "crone", "swamp", "bog", "mire", "old woman", "wise woman", "hedge"]],
	"sepulcher_lich": [OVERRIDES, "humanoid", "", ["lich", "necromancer", "cultist", "cult", "dark priest", "robed figure", "deathpriest", "acolyte of", "mummy"]],
	"skeleton_warrior": [OVERRIDES, "monster", "", ["skeleton", "skeletal", "bone", "bones", "ghoul", "zombie", "undead", "revenant", "corpse", "draugr", "risen"]],
	"goblin_raider": [OVERRIDES, "monster", "", ["goblin", "kobold", "imp", "gremlin", "hobgoblin", "bugbear"]],
	"cavern_troll": [OVERRIDES, "monster", "", ["troll", "ogre", "giant", "brute", "orc", "orcish", "cyclops"]],
	"abyssal_demon": [OVERRIDES, "monster", "", ["demon", "fiend", "devil", "abyssal", "balor", "hellspawn"]],
	"owlbear": [OVERRIDES, "monster", "", ["owlbear"]],
	"ancient_dragon": [OVERRIDES, "monster", "", ["dragon", "wyrm", "drake", "wyvern"]],
	"beholder": [OVERRIDES, "monster", "", ["beholder", "eye tyrant", "floating eye"]],
	"mind_flayer": [OVERRIDES, "monster", "", ["mind flayer", "mind_flayer", "illithid", "ulitharid"]],
	"dire_wolf": [CREATURES, "monster", "", ["wolf", "wolves", "warg", "hound", "jackal", "worg"]],
	"arachnid": [CREATURES, "monster", "", ["spider", "arachnid", "broodmother", "ettercap"]],
	"construct_golem": [CREATURES, "monster", "", ["golem", "construct", "automaton", "statue", "clockwork", "animated armor", "stone guardian"]],
	"ancient_treant": [CREATURES, "monster", "", ["treant", "tree", "blight", "dryad", "shambling mound"]],
	"gelatinous_cube": [CREATURES, "monster", "", ["gelatinous", "cube", "slime", "ooze", "jelly", "pudding"]],
	"mimic_ooze": [CREATURES, "monster", "", ["mimic"]],
	"gnoll_warrior": [CREATURES, "monster", "", ["gnoll", "hyena", "beastman"]],
	"gryphon": [CREATURES, "monster", "", ["gryphon", "griffin", "griffon", "hippogriff"]],
	"hydra_serpent": [CREATURES, "monster", "", ["hydra", "serpent", "snake", "naga", "viper", "yuan-ti"]],
	"basilisk_lizard": [CREATURES, "monster", "", ["basilisk", "lizard", "salamander", "crocodile", "lizardfolk"]],
	"kraken_horror": [CREATURES, "monster", "", ["kraken", "tentacle", "tentacled", "aberration", "horror"]],
	"winged_harpy": [CREATURES, "monster", "", ["harpy", "siren"]],
	"displacer_beast": [CREATURES, "monster", "", ["displacer", "panther", "great cat"]],
	"dread_bear": [CREATURES, "monster", "", ["bear"]],
	"quadruped_beast": [CREATURES, "monster", "", ["beast", "boar", "stag", "elk", "rat", "rats"]],
	"aquatic_leviathan": [CREATURES, "monster", "", ["leviathan", "shark", "eel", "sea monster"]],
	"lich_wraith": [CREATURES, "monster", "", ["wraith", "ghost", "specter", "spectre", "spirit", "banshee", "phantom", "shade", "apparition", "wight"]],
	"intellect_devourer": [CREATURES, "monster", "", ["intellect devourer", "brain"]],
}

const FEMALE := ["woman", "she", "her", "hers", "lady", "girl", "matron", "queen", "priestess", "sorceress", "mother", "daughter", "sister", "widow", "maiden", "wife", "heroine", "duchess", "baroness", "huntress", "seamstress", "abbess", "empress", "princess", "crone", "witch", "hag"]
const MALE := ["man", "he", "his", "him", "lord", "king", "brother", "father", "son", "husband", "sir", "monk", "duke", "baron", "prince", "emperor", "old man", "bearded", "beard"]


## Returns the model path for `ent`, or "" to let the caller fall back.
static func pick_model_path(ent: Dictionary, state: Dictionary, self_id: String) -> String:
	var text := " %s %s %s %s %s " % [str(ent.get("name", "")), str(ent.get("description", "")), str(ent.get("race", "")),
		str(ent.get("template", "")).replace("_", " "), str(ent.get("role", ""))]
	text = _normalize(text)
	var gender := _gender_of(text)
	var hostile := str(ent.get("faction", "")) == "enemy" or str(ent.get("disposition", "")) == "hostile"
	var taken := _party_models(state, self_id)
	var best := ""
	var best_score := 0.0
	var h := absi(self_id.hash())
	var i := 0
	for key: String in MODELS:
		i += 1
		var spec: Array = MODELS[key]
		var kind: String = spec[1]
		var hits := 0
		var name_text := _normalize(" %s %s " % [str(ent.get("name", "")), str(ent.get("template", "")).replace("_", " ")])
		var name_hits := 0
		for tag: String in spec[3]:
			if text.contains(" %s " % tag) or text.contains(" %ss " % tag):
				hits += 1
				if name_text.contains(" %s " % tag) or name_text.contains(" %ss " % tag):
					name_hits += 1
		if hits == 0:
			continue
		# Words in the name or template count double: "Skeletal Archer" is a skeleton first.
		var score := hits * 3.0 + name_hits * 3.0 + (4.0 if kind == "monster" and name_hits > 0 else 0.0)
		var g: String = spec[2]
		if kind == "humanoid" and not gender.is_empty() and not g.is_empty():
			score += 3.0 if g == gender else -7.0
		if taken.has(key) and kind == "humanoid":
			continue  # never dress an NPC as one of the party
		score += float((h + i * 7) % 10) * 0.01  # stable tie-break per NPC
		if score > best_score:
			best_score = score
			best = key
	if best.is_empty() or best_score < 2.5:
		# Nothing fits: pick a humanoid that fits gender and isn't used by the party.
		if hostile:
			return ""
		var pool: Array[String] = []
		for key: String in MODELS:
			var spec: Array = MODELS[key]
			if spec[1] == "humanoid" and not taken.has(key) and key not in ["vampire_spawn", "mire_hag", "sepulcher_lich", "malakor_the_bound"]:
				if gender.is_empty() or spec[2] == gender:
					pool.append(key)
		if pool.is_empty():
			return ""
		best = pool[h % pool.size()]
	var path := (MODELS[best][0] as String) % best
	return path if ResourceLoader.exists(path) else ""


static func _normalize(t: String) -> String:
	var out := t.to_lower()
	for ch in [",", ".", ";", ":", "!", "?", "\"", "'", "(", ")", "-", "—", "/"]:
		out = out.replace(ch, " ")
	while out.contains("  "):
		out = out.replace("  ", " ")
	# A treasure hunter is a looter, not a woodland hunter.
	out = out.replace("treasure hunter", "treasurehunter").replace("bounty hunter", "bountyhunter")
	return " " + out.strip_edges() + " "


static func _gender_of(text: String) -> String:
	var f := 0
	var m := 0
	for w: String in FEMALE:
		if text.contains(" %s " % w):
			f += 1
	for w: String in MALE:
		if text.contains(" %s " % w):
			m += 1
	if f > m:
		return "f"
	if m > f:
		return "m"
	return ""


## Models already worn by party members (heroes use their class model).
static func _party_models(state: Dictionary, self_id: String) -> Dictionary:
	var out := {}
	var ents: Dictionary = state.get("entities", {})
	for pid_v: Variant in state.get("partyIds", []):
		var pid := str(pid_v)
		if pid == self_id or not ents.has(pid):
			continue
		var pe: Dictionary = ents[pid]
		var arch := str(pe.get("archetype", "")).to_lower()
		if HeroStudioModal.CLASS_MODELS.has(arch):
			out[HeroStudioModal.CLASS_MODELS[arch]] = true
		var nm := str(pe.get("name", "")).to_lower()
		for key: String in MODELS:
			if nm.contains(key.split("_")[0]):
				out[key] = true
	return out
