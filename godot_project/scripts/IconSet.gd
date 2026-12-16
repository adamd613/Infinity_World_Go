class_name IconSet
extends RefCounted
## One line-art icon set for the interface (24x24 SVG paths, 1.8 px strokes), so buttons and
## items don't depend on the system's emoji font. Abilities, skills and items map onto a few
## dozen motifs; the colour says what kind of thing it is.

const ART := {
	"sword": "M14.5 4H20v5.5L10 19.5 4.5 14zM7 12l5 5M3 21l3-3",
	"dagger": "M18 3l3 3-9 9-3-3zM7 13l4 4M5 19l2-2M3 21l2-2",
	"axe": "M4 20 15 9M12 4q9-1 8 8-6-1-8-8z",
	"hammer": "M4 20l9-9M10 5l5-3 7 7-3 5-4-4z",
	"bow": "M5 3q16 2 16 18M5 3l16 18M3 12h10M10 9l3 3-3 3",
	"staff": "M5 21 17 9M15 3l1.5 3.5L20 8l-3.5 1.5L15 13l-1.5-3.5L10 8l3.5-1.5z",
	"shield": "M12 2 4 5v6c0 6 4 9 8 11 4-2 8-5 8-11V5zM12 7v10M8 11h8",
	"helm": "M4 14a8 8 0 0 1 16 0v6h-5v-5H9v5H4zM12 6v8",
	"armor": "M8 3 4 6v7l3 1v7h10v-7l3-1V6l-4-3-4 3zM12 6v15",
	"ring": "M12 9a6 6 0 1 0 0 12 6 6 0 1 0 0-12M9 4h6l-3 5z",
	"cloak": "M12 3C7 3 5 8 5 12v9h14v-9c0-4-2-9-7-9zM9 13q3 3 6 0",
	"fire": "M12 22c-4 0-7-3-7-7 0-5 4-6 5-11 3 2 4 5 3 8 1-1 2-2 2-4 2 2 4 4 4 7 0 4-3 7-7 7zM12 22c-2 0-3-1.5-3-3.5S11 15 12 13c1 2 3 3.5 3 5.5S14 22 12 22z",
	"frost": "M12 2v20M3.3 7l17.4 10M3.3 17 20.7 7M9 4l3 3 3-3M9 20l3-3 3 3",
	"lightning": "M13 2 4 14h7l-1 8 9-12h-7z",
	"burst": "M12 2l2 6 6-3-3 6 6 2-6 2 3 6-6-3-2 6-2-6-6 3 3-6-6-2 6-2-3-6 6 3z",
	"comet": "M3 3l8 8M7 3l6 6M3 7l6 6M16 11a5 5 0 1 0 0 10 5 5 0 1 0 0-10",
	"quake": "M2 20h20M4 16l4-6 3 4 4-8 3 6 2-2",
	"tornado": "M3 4h18M5 8h14M7 12h10M9 16h6M11 20h2",
	"wind": "M3 8h11a3 3 0 1 0-3-3M3 12h16a3 3 0 1 1-3 3M3 16h8",
	"heal": "M12 21 4 13C0 9 4 2 9 5l3 3 3-3c5-3 9 4 5 8zM12 10v6M9 13h6",
	"cross": "M9 3h6v6h6v6h-6v6H9v-6H3V9h6z",
	"sun": "M12 7a5 5 0 1 0 0 10 5 5 0 1 0 0-10M12 1v3M12 20v3M1 12h3M20 12h3M4.2 4.2l2.1 2.1M17.7 17.7l2.1 2.1M4.2 19.8l2.1-2.1M17.7 6.3l2.1-2.1",
	"sparkle": "M12 2l2.5 7.5L22 12l-7.5 2.5L12 22l-2.5-7.5L2 12l7.5-2.5zM19 3v4M17 5h4",
	"skull": "M12 2C7 2 4 5.5 4 10c0 3 1.5 5 3 6v4h10v-4c1.5-1 3-3 3-6 0-4.5-3-8-8-8zM8 11h2M14 11h2M10 20v-3M14 20v-3",
	"eye": "M2 12Q12 1 22 12 12 23 2 12zM9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0",
	"target": "M12 2a10 10 0 1 0 0 20 10 10 0 1 0 0-20M12 7a5 5 0 1 0 0 10 5 5 0 1 0 0-10M12 11v2",
	"potion": "M9 2h6M10 2v6L4 19a2 2 0 0 0 2 3h12a2 2 0 0 0 2-3L14 8V2M7 15h10",
	"drop": "M12 2q7 9 7 13a7 7 0 0 1-14 0q0-4 7-13z",
	"hourglass": "M4 3h16M4 21h16M6 3v4l10 10v4M18 3v4L8 17v4M8 18h8",
	"clock": "M12 2a10 10 0 1 0 0 20 10 10 0 1 0 0-20M12 6v6l4 2",
	"vortex": "M12 3a9 9 0 1 1-9 9 6 6 0 1 1 6 6 3 3 0 1 1-3-3",
	"lock": "M7 11V7a5 5 0 0 1 10 0v4M5 11h14v10H5zM12 15v2",
	"mirror": "M12 2a6 7 0 1 0 0 14 6 7 0 1 0 0-14M12 16v6M8 22h8",
	"people": "M9 11a3 3 0 1 0 0-6 3 3 0 1 0 0 6M3 21v-2a5 5 0 0 1 10 0v2M16 11a3 3 0 1 0 0-6M21 21v-2a5 5 0 0 0-4-5",
	"wings": "M2 8q6-2 10 4 4-6 10-4-4 7-10 10Q6 15 2 8z",
	"hand": "M8 13V5a1.5 1.5 0 0 1 3 0v6V3.5a1.5 1.5 0 0 1 3 0V11V5a1.5 1.5 0 0 1 3 0v9c0 4-3 8-7 8-3 0-5-2-6-4l-2-4a1.5 1.5 0 0 1 2.6-1.5L8 15",
	"fist": "M6 10V7a2 2 0 0 1 4 0v3V6a2 2 0 0 1 4 0v4V7a2 2 0 0 1 4 0v7c0 4-3 7-7 7-3 0-5-2-5-5v-4a2 2 0 0 1 4 0",
	"leap": "M2 19h5m10 0h5M4 15Q11-6 20 13M14 11l6 3 1-7",
	"feet": "M7 4c2 0 3 2 3 5s-1 5-3 5-3-2-3-5 1-5 3-5zM5 17h4v2a2 2 0 0 1-4 0zM17 8c2 0 3 2 3 5s-1 5-3 5-3-2-3-5 1-5 3-5zM15 21h4",
	"book": "M4 4h7a2 2 0 0 1 2 2v15a2 2 0 0 0-2-2H4zM20 4h-5a2 2 0 0 0-2 2M20 4v15h-5a2 2 0 0 0-2 2",
	"scroll": "M5 4h11a3 3 0 0 1 0 6H8M5 4a2 2 0 0 0 0 4h3v12h11V10M11 14h5M11 17h5",
	"leaf": "M5 21c0-9 5-16 16-17-1 11-8 16-17 16M5 21l9-9",
	"candle": "M10 22h4M9 22V10h6v12M12 10V7M12 7q-2-2 0-5 2 3 0 5",
	"compass": "M12 2a10 10 0 1 0 0 20 10 10 0 1 0 0-20M16 8l-2 6-6 2 2-6z",
	"chat": "M3 4h18v13h-8l-6 4v-4H3zM7 9h10M7 13h6",
	"mask": "M3 5q9 3 18 0v6c0 6-4 10-9 10s-9-4-9-10zM7 11h3M14 11h3M9 16q3 2 6 0",
	"music": "M9 18V5l12-2v13M9 18a3 3 0 1 1-6 0 3 3 0 1 1 6 0M21 16a3 3 0 1 1-6 0 3 3 0 1 1 6 0",
	"key": "M4 9a4 4 0 1 0 8 0 4 4 0 1 0-8 0M11 12l10 10M16 17l2-2M19 20l2-2",
	"gem": "M6 3h12l4 6-10 12L2 9zM2 9h20M9 3l3 6 3-6M12 9v12",
	"coin": "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18M12 7v10M15 9h-4a2 2 0 0 0 0 4h2a2 2 0 0 1 0 4H9",
	"food": "M4 11h16a8 8 0 0 1-16 0zM8 7q0-3 2-4M12 7q0-3 2-4M3 11h18",
	"bag": "M4 8h16l1 13H3zM8 8V6a4 4 0 0 1 8 0v2M4 12h16M11 12v3h2v-3",
	"tent": "M2 21 12 3l10 18zM12 3v18M8 21l4-7 4 7",
	"moon": "M20 14A8 8 0 1 1 10 4a6 6 0 0 0 10 10z",
	"flag": "M5 22V3M5 4h13l-3 4 3 4H5",
	"star": "M12 2l3 7 7 .6-5.3 4.7L18.3 22 12 18.3 5.7 22l1.6-7.7L2 9.6 9 9z",
	"magnify": "M2 10a8 8 0 1 0 16 0 8 8 0 1 0-16 0M16 16l6 6",
	"warning": "M12 3 2 21h20zM12 10v5M12 18v.5",
	"close": "M5 5l14 14M19 5 5 19",
	"check": "M4 13l5 5L20 6",
}

## Colour families, by what the motif does.
const TINT := {
	"physical": "#ffab83", "fire": "#ff9a5c", "frost": "#9fe3ff", "storm": "#ffe36e", "heal": "#87edb1",
	"holy": "#ffdf91", "shadow": "#c7a6ff", "poison": "#a6e36e", "guard": "#83d9fe", "utility": "#ffdf91",
	"arcane": "#b7a6ff", "neutral": "#e8e9f0",
}

## Ability name keywords → [motif, colour family]; first match wins.
const ABILITY_RULES := [
	["fireball|meteor|comet|ember bolt|throw", "comet", "fire"],
	["fire|flame|scorch|burn|ember|inferno|searing|deathless fury|hellish|rebuke|breath|dragon", "fire", "fire"],
	["frost|ice|freez|cold|winter|snow", "frost", "frost"],
	["lightning|thunder|shock|storm|chain|bolt|smite", "lightning", "storm"],
	["earthshaker|quake|tremor|stomp", "quake", "physical"],
	["explosion|nova|burst|blast", "burst", "arcane"],
	["whirlwind|cyclone|tornado|blade waltz", "tornado", "physical"],
	["heal|mend|cure|second wind|restor|draught|regenerat", "heal", "heal"],
	["radiant|light|sun|dawn|holy|divine|retribution", "sun", "holy"],
	["bless|benediction|sanctif|sanctuary|prayer|word", "sparkle", "holy"],
	["ward|shield|bulwark|guard|aegis|parry|block|dodge", "shield", "guard"],
	["shadow|vanish|smoke|veil|hide|stealth|step|invisib", "cloak", "shadow"],
	["clone|mirage|mirror|illusion|decoy", "mirror", "shadow"],
	["time|temporal|haste|chrono|dilation|stasis", "hourglass", "arcane"],
	["collapse|void|vortex", "vortex", "arcane"],
	["lock|bind|hold|root|pin", "lock", "arcane"],
	["poison|venom|toxic|envenom|acid|dip", "potion", "poison"],
	["blood|rage|frenzy", "drop", "fire"],
	["mark|hunt|aim|snipe|death mark|focus", "target", "physical"],
	["execute|death|doom|reap|curse|hex", "skull", "shadow"],
	["bow|arrow|volley|shot|shortbow|longbow", "bow", "physical"],
	["dagger|knife|knives|stab|backstab|twin", "dagger", "physical"],
	["axe|cleave|reckless", "axe", "physical"],
	["mace|hammer|crush|slam", "hammer", "physical"],
	["wild|beast|hawk|eagle|companion|call", "wings", "heal"],
	["arcane|magic|missile|spell|mana", "sparkle", "arcane"],
	["shove|push|grapple|help|punch|strike|blow|flurry|stun", "fist", "physical"],
	["jump|leap|vault", "leap", "utility"],
	["dash|sprint|run|disengage|retreat|flee", "wind", "guard"],
	["sword|blade|slash|riposte|attack|cleav|javelin|spear", "sword", "physical"],
]

const SKILL_ART := {
	"Athletics": "fist", "Acrobatics": "leap", "Stealth": "feet", "Sleight of Hand": "hand",
	"Arcana": "sparkle", "History": "book", "Investigation": "magnify", "Nature": "leaf",
	"Religion": "candle", "Perception": "eye", "Insight": "compass", "Medicine": "cross",
	"Survival": "tent", "Persuasion": "chat", "Deception": "mask", "Intimidation": "skull", "Performance": "music",
}
const SKILL_TINT := {"might": "physical", "agility": "guard", "intellect": "arcane", "awareness": "heal", "presence": "holy"}

static var _cache: Dictionary = {}


static func texture(motif: String, family: String = "neutral", scale: float = 2.0) -> Texture2D:
	if not ART.has(motif):
		return null
	var color: String = TINT.get(family, family if family.begins_with("#") else TINT["neutral"])
	var key := "%s|%s|%s" % [motif, color, scale]
	if _cache.has(key):
		return _cache[key]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>' % [color, ART[motif]]
	var image := Image.new()
	if image.load_svg_from_string(svg, scale) != OK:
		return null
	_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## [motif, colour family] for an ability by its name. Falls back to a sparkle.
static func ability_motif(ability_name: String) -> Array:
	var low := ability_name.to_lower()
	for rule: Array in ABILITY_RULES:
		var re := RegEx.create_from_string("(" + str(rule[0]) + ")")
		if re.search(low):
			return [rule[1], rule[2]]
	return ["sparkle", "arcane"]


static func ability_texture(ability_name: String) -> Texture2D:
	var m := ability_motif(ability_name)
	return texture(m[0], m[1])


static func skill_texture(skill: String, attribute: String) -> Texture2D:
	return texture(SKILL_ART.get(skill, "sparkle"), SKILL_TINT.get(attribute, "neutral"))


## [motif, colour] for an inventory item, from its slot, kind and name.
static func item_motif(item: Dictionary) -> Array:
	var n := str(item.get("name", "")).to_lower()
	var tint: String = UIStyle.rarity_color(str(item.get("rarity", "common"))).to_html(false)
	tint = "#" + tint
	match str(item.get("slot", "")):
		"offHand":
			return ["shield", tint]
		"head":
			return ["helm", tint]
		"armor":
			return ["armor", tint]
		"accessory":
			return ["ring" if ("ring" in n or "amulet" in n) else "cloak", tint]
	if RegEx.create_from_string("coin|gold|silver|copper").search(n):
		return ["coin", "utility"]
	match str(item.get("kind", "")):
		"weapon":
			if "bow" in n:
				return ["bow", tint]
			if "wand" in n or "staff" in n:
				return ["staff", tint]
			if "dagger" in n or "knife" in n:
				return ["dagger", tint]
			if "axe" in n:
				return ["axe", tint]
			if "hammer" in n or "mace" in n:
				return ["hammer", tint]
			return ["sword", tint]
		"armor":
			return ["armor", tint]
		"potion":
			return ["potion", "heal" if ("heal" in n or "draught" in n) else "poison" if "poison" in n else "fire" if "fire" in n else "frost"]
		"scroll":
			return ["scroll", "utility"]
		"key":
			return ["key", "utility"]
		"treasure":
			return ["gem", "arcane"]
		"food":
			return ["food", "utility"]
	if RegEx.create_from_string("ration|bread|jug|water|meat|ale").search(n):
		return ["food", "utility"]
	return ["bag", "neutral"]


static func item_texture(item: Dictionary, scale: float = 2.0) -> Texture2D:
	var m := item_motif(item)
	return texture(m[0], m[1], scale)
