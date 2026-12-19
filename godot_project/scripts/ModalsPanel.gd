extends Control
class_name ModalsPanel

signal graphics_changed(bloom: bool, fog: bool, shadows: bool)

var card: PanelContainer
var title_lbl: Label
var tab_bar: HBoxContainer
var content_box: VBoxContainer
var toast_lbl: Label
var current_mode: String = ""
var current_sheet_tab: String = "stats"
var current_journal_tab: String = "quests"
var journal_search := ""
var current_settings_tab: String = "ai"
var current_bag_filter: String = "all"
var bag_search_query: String = ""


var close_btn: Button

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.035, 0.72)
	add_child(dim)

	card = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -430
	card.offset_top = -290
	card.offset_right = 430
	card.offset_bottom = 290
	UIStyle.style_ornate_panel(card, true, 10)
	add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	card.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	var header := HBoxContainer.new()
	root_v.add_child(header)

	title_lbl = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.apply_cinzel_heading(title_lbl, 21, UIStyle.GOLD_LIGHT)
	header.add_child(title_lbl)

	close_btn = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(34, 30)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		close()
	)
	header.add_child(close_btn)

	tab_bar = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_bar)

	toast_lbl = Label.new()
	toast_lbl.visible = false
	toast_lbl.add_theme_color_override("font_color", UIStyle.SUCCESS)
	toast_lbl.add_theme_font_size_override("font_size", 12)
	root_v.add_child(toast_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 10)
	scroll.add_child(content_box)

	GameBridge.state_updated.connect(func(_st: Dictionary, _wp: Dictionary) -> void:
		if visible:
			refresh()
	)


func close() -> void:
	if GameBridge.game_state.get("defeated", false):
		return
	UIStyle.fade_out(self)


func open_mode(mode: String) -> void:
	current_mode = "saves" if GameBridge.game_state.get("defeated", false) else mode
	toast_lbl.visible = false
	UIStyle.fade_in(self, card)
	AudioManager.play_sfx("SFX_UiClick")
	if current_mode == "level_up":
		GameBridge.last_level_up_options = {}
		GameBridge.send_action("get_level_up_options", {}, false)
	refresh()


func show_toast(msg: String, is_err: bool = false) -> void:
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", UIStyle.DANGER if is_err else UIStyle.SUCCESS)
	toast_lbl.visible = not msg.is_empty()


func refresh() -> void:
	close_btn.visible = not GameBridge.game_state.get("defeated", false)
	(content_box.get_parent() as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if current_mode == "saves" else ScrollContainer.SCROLL_MODE_AUTO
	for c in tab_bar.get_children():
		c.queue_free()
	for c in content_box.get_children():
		c.queue_free()

	tab_bar.visible = false
	match current_mode:
		"sheet":
			_render_sheet()
		"bag":
			_render_inventory()
		"journal":
			_render_journal()
		"camp_roster":
			_render_camp_roster()
		"level_up":
			_render_level_up()
		"trade":
			_render_trade()
		"map":
			_render_map()
		"saves":
			_render_saves()
		"api_key":
			_render_api_guide()
		"settings":
			_render_settings()
		"codex":
			_render_codex()


func _active_hero() -> Dictionary:
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	return ents.get(GameBridge.active_entity_id, {})


func _guess_portrait(ent: Dictionary) -> Texture2D:
	var combined := (str(ent.get("name", "")) + " " + str(ent.get("archetype", ""))).to_lower()
	var key := "brannoc_ironvow"
	if "sable" in combined or "shadowblade" in combined:
		key = "sable_wren"
	elif "ilyra" in combined or "arcanist" in combined:
		key = "ilyra_vey"
	elif "oswin" in combined or "warden" in combined:
		key = "oswin_thale"
	elif "kaelan" in combined or "ranger" in combined:
		key = "kaelan_bramblethorne"
	elif "lyra" in combined or "valka" in combined or "bard" in combined:
		key = "lyra_featherquill"
	elif "malakor" in combined or "warlock" in combined:
		key = "malakor_the_bound"
	elif "jian" in combined or "monk" in combined:
		key = "master_jian"
	var p := "res://assets/portraits/T_Portrait_%s.png" % key
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


func _add_section_label(txt: String) -> void:
	var l := Label.new()
	l.text = txt.to_upper()
	UIStyle.apply_cinzel_heading(l, 14, UIStyle.GOLD_PRIMARY)
	content_box.add_child(l)


func _make_card_box(border_col: Color = UIStyle.GOLD_DIM, bg_col: Color = UIStyle.OBSIDIAN_ELEVATED) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UIStyle.make_panel_box(bg_col, border_col, 7, 1, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p


func _add_tab_button(key: String, label_txt: String, is_active: bool, on_pick: Callable) -> void:
	var btn := Button.new()
	btn.text = label_txt
	if is_active:
		UIStyle.style_button_gold(btn)
	btn.pressed.connect(on_pick)
	tab_bar.add_child(btn)


func _render_sheet() -> void:
	var h := _active_hero()
	title_lbl.text = "CHARACTER SHEET — %s" % str(h.get("name", "Hero")).to_upper()

	# Hero Summary Banner
	var hdr_card := _make_card_box(UIStyle.GOLD_BORDER)
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	hdr_card.add_child(hdr_row)

	var portrait := UIStyle.make_circular_portrait(_guess_portrait(h), 72, UIStyle.GOLD_LIGHT, true)
	hdr_row.add_child(portrait)

	var mid_v := VBoxContainer.new()
	mid_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_v.add_theme_constant_override("separation", 4)
	hdr_row.add_child(mid_v)

	var arch := str(h.get("archetype", "vanguard")).capitalize()
	var race := str(h.get("raceName", h.get("race", "Human"))).capitalize()
	var name_l := Label.new()
	name_l.text = "%s  ·  Level %d %s %s" % [str(h.get("name", "Hero")), int(h.get("level", 1)), race, arch]
	UIStyle.apply_cinzel_heading(name_l, 17, UIStyle.GOLD_LIGHT)
	mid_v.add_child(name_l)

	var hp := int(h.get("hp", 10))
	var mhp := maxi(1, int(h.get("maxHp", 10)))
	mid_v.add_child(UIStyle.make_hp_bar(hp, mhp, Color(0.75, 0.16, 0.18), 16, "HP %d / %d" % [hp, mhp]))

	var stat_meta := Label.new()
	stat_meta.text = "AC %d   ·   Speed %d ft   ·   XP %d" % [int(h.get("defense", 12)), int(h.get("speed", 6)) * 5, int(h.get("xp", 0))]
	stat_meta.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	mid_v.add_child(stat_meta)

	var eq_parts: Array[String] = []
	var eq_map: Variant = h.get("equipment", {})
	if typeof(eq_map) == TYPE_DICTIONARY:
		for slot_k: String in ["mainHand", "offHand", "armor", "accessory"]:
			var item_v: Variant = (eq_map as Dictionary).get(slot_k, null)
			if typeof(item_v) == TYPE_DICTIONARY and not (item_v as Dictionary).is_empty():
				eq_parts.append(str((item_v as Dictionary).get("name", "")))
	if not eq_parts.is_empty():
		var eq_summary := Label.new()
		eq_summary.text = "Equipped: " + " · ".join(eq_parts)
		eq_summary.add_theme_font_size_override("font_size", 11)
		eq_summary.add_theme_color_override("font_color", UIStyle.GOLD_PRIMARY)
		mid_v.add_child(eq_summary)

	var cond_names: Array[String] = []
	for key_n: String in ["statusEffects", "conditions"]:
		var raw_c: Variant = h.get(key_n, [])
		if typeof(raw_c) == TYPE_ARRAY:
			for ci: Variant in raw_c:
				var cn := str(ci.get("name", ci.get("id", "")) if typeof(ci) == TYPE_DICTIONARY else ci).strip_edges()
				if not cn.is_empty() and not (cn in cond_names):
					cond_names.append(cn)
	if not cond_names.is_empty():
		var cond_row := HBoxContainer.new()
		cond_row.add_theme_constant_override("separation", 6)
		for cn_s: String in cond_names:
			var pill := Label.new()
			pill.text = "◆ " + cn_s.to_upper()
			pill.add_theme_font_size_override("font_size", 10)
			pill.add_theme_color_override("font_color", Color(0.98, 0.78, 0.36))
			cond_row.add_child(pill)
		mid_v.add_child(cond_row)

	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 6)
	hdr_row.add_child(btn_col)
	if GameBridge.active_entity_id in GameBridge.level_up_ready_ids:
		var lu_btn := Button.new()
		lu_btn.text = "▲ Level Up!"
		UIStyle.style_button_gold(lu_btn)
		lu_btn.pressed.connect(func() -> void: open_mode("level_up"))
		btn_col.add_child(lu_btn)
	var is_camp_now := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
	var rest_btn := Button.new()
	var rinfo := GameBridge.rest_label(GameBridge.game_state)
	rest_btn.text = str(rinfo.text)
	rest_btn.tooltip_text = str(rinfo.tip)
	rest_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.send_action("long_rest" if is_camp_now else "short_rest")
		show_toast("Requested %s." % rest_btn.text)
	)
	btn_col.add_child(rest_btn)
	var vault_btn := Button.new()
	vault_btn.text = "Save to Vault"
	vault_btn.pressed.connect(func() -> void:
		GameBridge.save_hero_to_vault({
			"name": str(h.get("name", "Hero")),
			"archetype": str(h.get("archetype", "vanguard")).to_lower(),
			"race": str(h.get("race", "human")).to_lower(),
			"attributes": h.get("attributes", {}),
		})
		show_toast("Saved %s to Hero Vault." % str(h.get("name", "Hero")))
	)
	btn_col.add_child(vault_btn)
	content_box.add_child(hdr_card)

	# Sheet Subtabs
	tab_bar.visible = true
	for t in [["stats", "Stats & Skills"], ["abilities", "Abilities"], ["equipment", "Equipment"], ["bio", "Origin & Bio"]]:
		var tk: String = t[0]
		_add_tab_button(tk, t[1], current_sheet_tab == tk, func() -> void:
			current_sheet_tab = tk
			refresh()
		)

	match current_sheet_tab:
		"stats":
			_render_sheet_stats(h)
		"abilities":
			_render_sheet_abilities(h)
		"equipment":
			_render_sheet_equipment(h)
		"bio":
			_render_sheet_bio(h)


func _render_sheet_stats(h: Dictionary) -> void:
	_add_section_label("Core Attributes (Click to Roll Check)")
	var attrs: Dictionary = h.get("attributes", {})
	var attr_grid := GridContainer.new()
	attr_grid.columns = 3
	attr_grid.add_theme_constant_override("h_separation", 10)
	attr_grid.add_theme_constant_override("v_separation", 10)
	content_box.add_child(attr_grid)

	for spec in [
		["might", "Might", "✦"],
		["agility", "Agility", "»"],
		["resilience", "Resilience", "◆"],
		["intellect", "Intellect", "❖"],
		["awareness", "Awareness", "◎"],
		["presence", "Presence", "★"],
	]:
		var ak: String = spec[0]
		var alabel: String = spec[1]
		var glyph: String = spec[2]
		var val := int(attrs.get(ak, 10))
		var mod := floori((val - 10) / 2.0)

		var box := _make_card_box(UIStyle.GOLD_DIM, UIStyle.OBSIDIAN_DEEP)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		box.add_child(bv)

		var top_l := Label.new()
		top_l.text = "%s  %s" % [glyph, alabel.to_upper()]
		top_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIStyle.apply_cinzel_heading(top_l, 12, UIStyle.GOLD_PRIMARY)
		bv.add_child(top_l)

		var mod_l := Label.new()
		mod_l.text = "%s%d" % ["+" if mod >= 0 else "", mod]
		mod_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIStyle.apply_cinzel_heading(mod_l, 24, Color(0.98, 0.96, 0.90))
		bv.add_child(mod_l)

		var sc_l := Label.new()
		sc_l.text = "Score %d" % val
		sc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sc_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		sc_l.add_theme_font_size_override("font_size", 11)
		bv.add_child(sc_l)

		var roll_b := Button.new()
		roll_b.text = "Roll %s" % alabel
		var sk_target: String = alabel
		roll_b.pressed.connect(func() -> void: GameBridge.send_action("skill_check", {"skill": sk_target}, false))
		bv.add_child(roll_b)
		attr_grid.add_child(box)

	_add_section_label("Skill Checks")
	var skills_flow := HFlowContainer.new()
	skills_flow.add_theme_constant_override("h_separation", 8)
	skills_flow.add_theme_constant_override("v_separation", 6)
	var skill_defs := [
		["Athletics", "might"], ["Acrobatics", "agility"], ["Stealth", "agility"], ["Sleight of Hand", "agility"],
		["Arcana", "intellect"], ["Investigation", "intellect"], ["Perception", "awareness"], ["Insight", "awareness"],
		["Survival", "awareness"], ["Persuasion", "presence"], ["Deception", "presence"], ["Intimidation", "presence"],
	]
	for sk_spec in skill_defs:
		var sk_name: String = sk_spec[0]
		var ak: String = sk_spec[1]
		var mod := GameBridge.check_bonus(h, ak)
		var b := Button.new()
		b.text = "%s (%s%d)" % [sk_name, "+" if mod >= 0 else "", mod]
		b.pressed.connect(func() -> void: GameBridge.send_action("skill_check", {"skill": sk_name}, false))
		skills_flow.add_child(b)
	content_box.add_child(skills_flow)


## Passive class features, subclass gifts, feats and traits, each with what it does.
func _render_sheet_features(h: Dictionary) -> void:
	var names: Array[String] = []
	for p_v: Variant in h.get("passives", []):
		names.append(str(p_v))
	for f_v: Variant in h.get("feats", []):
		var fid := str(f_v)
		var fname := str(GameBridge.passive_notes.get(fid, fid)).get_slice(":", 0)
		if not names.has(fname):
			names.append(fname)
	if names.is_empty():
		return
	_add_section_label("Features, Feats & Traits")
	for n in names:
		var card_b := _make_card_box(UIStyle.GOLD_DIM)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		card_b.add_child(col)
		var lbl := Label.new()
		lbl.text = n
		UIStyle.apply_cinzel_heading(lbl, 14, UIStyle.GOLD_LIGHT)
		col.add_child(lbl)
		var note := str(GameBridge.passive_notes.get(n, ""))
		if not note.is_empty():
			var d := Label.new()
			d.text = note
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
			col.add_child(d)
		content_box.add_child(card_b)


## Reactions this hero has, as [id, label]. Mirrors the server's reaction rules.
func _hero_reactions(h: Dictionary) -> Array:
	var abils: Array = h.get("abilities", [])
	var arch := str(h.get("archetype", ""))
	var out: Array = [["opportunity_attack", "Opportunity Attacks"]]
	if abils.has("shield_reaction") or arch == "arcanist" or arch == "warlock":
		out.append(["shield_reaction", "Shield"])
	if abils.has("counterspell"):
		out.append(["counterspell", "Counterspell"])
	if abils.has("cutting_words"):
		out.append(["cutting_words", "Cutting Words"])
	if abils.has("hellish_rebuke") or arch == "warlock" or str(h.get("race", "")) == "tiefling":
		out.append(["hellish_rebuke", "Hellish Rebuke"])
	if abils.has("uncanny_dodge") or arch == "shadowblade":
		out.append(["uncanny_dodge", "Uncanny Dodge"])
	if arch == "monk" and int(h.get("level", 1)) >= 3:
		out.append(["deflect_missiles", "Deflect Missiles"])
	return out


## BG3-style reaction switches: click to stop a reaction firing on its own.
func _render_sheet_reactions(h: Dictionary) -> void:
	var off: Array = h.get("reactionsOff", [])
	_add_section_label("Reactions (click to switch)")
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	content_box.add_child(flow)
	var hero_id := str(h.get("id", ""))
	for r_v: Variant in _hero_reactions(h):
		var r: Array = r_v
		var rid := str(r[0])
		var is_on := not off.has(rid)
		var btn := Button.new()
		btn.text = "%s  %s" % ["●" if is_on else "○", str(r[1])]
		btn.tooltip_text = "%s fires automatically. Click to turn it %s." % [str(r[1]), "off" if is_on else "on"] if is_on else "%s is off. Click to turn it back on." % str(r[1])
		btn.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if is_on else UIStyle.TEXT_MUTED)
		btn.pressed.connect(func() -> void:
			GameBridge.send_action("toggle_reaction", {"actorId": hero_id, "abilityId": rid}, false)
		)
		flow.add_child(btn)


func _render_sheet_abilities(h: Dictionary) -> void:
	_render_sheet_features(h)
	_render_sheet_reactions(h)
	_add_section_label("Known Abilities & Combat Arts")
	var abils: Variant = h.get("abilities", [])
	if typeof(abils) != TYPE_ARRAY or abils.is_empty():
		var l := Label.new()
		l.text = "Standard martial & exploration actions available."
		content_box.add_child(l)
		return
	for ab_v in abils:
		var ab_id := str(ab_v)
		var card_b := _make_card_box(UIStyle.GOLD_DIM)
		var row := HBoxContainer.new()
		card_b.add_child(row)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = ab_id.replace("_", " ").capitalize()
		UIStyle.apply_cinzel_heading(lbl, 14, UIStyle.GOLD_LIGHT)
		row.add_child(lbl)
		var tag := Label.new()
		tag.text = "Signature Art" if ab_id != "basic_attack" else "Core Action"
		tag.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		row.add_child(tag)
		content_box.add_child(card_b)


func _render_sheet_equipment(h: Dictionary) -> void:
	_render_paperdoll(h)
	_render_inventory_rows()


const GEAR_SLOTS := [["mainHand", "Main Hand", "sword"], ["offHand", "Off Hand", "shield"], ["armor", "Armor", "armor"], ["head", "Head", "helm"], ["accessory", "Accessory", "ring"]]
const ATTR_SHORT := {"defense": "AC", "speed": "Speed", "maxHp": "Max HP", "might": "MIG", "agility": "AGI", "resilience": "RES", "intellect": "INT", "awareness": "AWA", "presence": "PRE", "enchant": "Weapon"}


## The active hero's worn gear as five slots. Drag an item from the pack onto a slot to equip it;
## drag a worn item back onto the pack to take it off.
func _render_paperdoll(h: Dictionary) -> void:
	_add_section_label("%s · Equipment  (drag items to equip)" % str(h.get("name", "Hero")))
	var eq: Dictionary = h.get("equipment", {}) if typeof(h.get("equipment")) == TYPE_DICTIONARY else {}
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content_box.add_child(row)
	var hid := str(h.get("id", GameBridge.active_entity_id))
	for slot_info: Array in GEAR_SLOTS:
		var slot_key: String = slot_info[0]
		var item: Dictionary = eq.get(slot_key, {}) if typeof(eq.get(slot_key)) == TYPE_DICTIONARY else {}
		var tile := _make_item_tile(item, str(slot_info[2]), str(slot_info[1]))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.tooltip_text = ("%s\n%s" % [str(slot_info[1]).to_upper(), _item_tooltip(item, {})]) if not item.is_empty() else "%s\nEmpty. Drag an item here." % str(slot_info[1])
		tile.set_drag_forwarding(
			func(_at: Vector2) -> Variant:
				if item.is_empty():
					return null
				set_drag_preview(_make_item_tile(item, str(slot_info[2]), ""))
				return {"type": "worn", "slot": slot_key, "actorId": hid},
			func(_at: Vector2, data: Variant) -> bool:
				return typeof(data) == TYPE_DICTIONARY and data.get("type") == "pack",
			func(_at: Vector2, data: Variant) -> void:
				_equip_from_pack(hid, data, slot_key)
		)
		if not item.is_empty():
			tile.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).double_click:
					GameBridge.send_action("unequip", {"slot": slot_key, "actorId": hid}, false)
			)
		row.add_child(tile)


func _equip_from_pack(hid: String, data: Dictionary, slot_key: String) -> void:
	var item: Dictionary = data.get("item", {})
	var target := str(item.get("slot", ""))
	var payload := {"itemName": str(item.get("name", "")), "actorId": hid}
	# Weapons may go in either hand; anything else goes to its own slot whichever one it was dropped on.
	if str(item.get("kind", "")) == "weapon" and slot_key in ["mainHand", "offHand"]:
		payload["slot"] = slot_key
	elif not target.is_empty() and target != slot_key:
		toast_lbl.text = "That goes in the %s slot. Equipped it there." % target.capitalize()
		toast_lbl.visible = true
	GameBridge.send_action("equip", payload, false)


## A square item tile: glyph by kind, border and wash in its rarity color, quantity badge.
## An item as a square tile: line icon, name, quantity. `empty_motif` is the faded icon of an empty slot.
func _make_item_tile(item: Dictionary, empty_motif: String, caption: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(78, 78)
	b.clip_text = true
	var rarity := str(item.get("rarity", "common"))
	var col := UIStyle.rarity_color(rarity) if not item.is_empty() else Color(0.4, 0.42, 0.48)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.10, 0.92).lerp(col, 0.14 if not item.is_empty() else 0.0)
	sb.border_color = Color(col.r, col.g, col.b, 0.9 if not item.is_empty() else 0.35)
	sb.set_border_width_all(2 if rarity in ["rare", "epic", "legendary"] else 1)
	sb.set_corner_radius_all(6)
	if rarity in ["epic", "legendary"]:
		sb.shadow_color = Color(col.r, col.g, col.b, 0.35)
		sb.shadow_size = 6
	var hov := sb.duplicate() as StyleBoxFlat
	hov.border_color = UIStyle.GOLD_LIGHT
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var g := TextureRect.new()
	g.texture = IconSet.item_texture(item) if not item.is_empty() else IconSet.texture(empty_motif, "neutral")
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.custom_minimum_size = Vector2(0, 30)
	g.modulate.a = 1.0 if not item.is_empty() else 0.3
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)
	var cap := Label.new()
	cap.text = str(item.get("name", caption)) if not item.is_empty() else caption
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.custom_minimum_size.x = 70
	cap.add_theme_font_size_override("font_size", 10)
	cap.add_theme_color_override("font_color", col.lightened(0.25) if not item.is_empty() else UIStyle.TEXT_MUTED)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cap)
	var qty := int(item.get("quantity", 1))
	if qty > 1:
		var q := Label.new()
		q.text = "×%d" % qty
		q.add_theme_font_size_override("font_size", 11)
		q.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
		q.position = Vector2(6, 3)
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(q)
	return b


## Name, rarity and kind, stat bonuses, and how it compares with what the hero wears in that slot.
func _item_tooltip(item: Dictionary, worn: Dictionary) -> String:
	if item.is_empty():
		return ""
	var lines: Array[String] = [str(item.get("name", "Item")).to_upper(), "%s %s%s" % [str(item.get("rarity", "common")).capitalize(), str(item.get("kind", "item")),
		(" · %s" % str(item.get("slot", "")).capitalize()) if item.has("slot") else ""]]
	var bon: Dictionary = item.get("bonuses", {}) if typeof(item.get("bonuses")) == TYPE_DICTIONARY else {}
	var parts: Array[String] = []
	for k: String in bon.keys():
		parts.append("%s %+d" % [ATTR_SHORT.get(k, k.capitalize()), int(bon[k])])
	if not parts.is_empty():
		lines.append(", ".join(parts))
	if not worn.is_empty() and worn.get("name") != item.get("name"):
		var wb: Dictionary = worn.get("bonuses", {}) if typeof(worn.get("bonuses")) == TYPE_DICTIONARY else {}
		var diff: Array[String] = []
		var keys := {}
		for k: String in bon.keys():
			keys[k] = true
		for k: String in wb.keys():
			keys[k] = true
		for k: String in keys.keys():
			var d := int(bon.get(k, 0)) - int(wb.get(k, 0))
			if d != 0:
				diff.append("%s %+d" % [ATTR_SHORT.get(k, k.capitalize()), d])
		lines.append("vs. %s: %s" % [worn.get("name", ""), ", ".join(diff) if not diff.is_empty() else "no stat change"])
	var desc := str(item.get("description", "")).strip_edges()
	if not desc.is_empty():
		lines.append("")
		lines.append(desc)
	return "\n".join(lines)


func _render_sheet_bio(h: Dictionary) -> void:
	var c := _make_card_box(UIStyle.GOLD_DIM)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	c.add_child(v)
	var orig := str(h.get("origin", "wanderer")).replace("_", " ").capitalize()
	var l1 := Label.new()
	l1.text = "Background Origin: %s" % orig
	UIStyle.apply_cinzel_heading(l1, 14, UIStyle.GOLD_LIGHT)
	v.add_child(l1)
	var bio_l := Label.new()
	bio_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bio_txt := str(h.get("bio", "")).strip_edges()
	bio_l.text = bio_txt if not bio_txt.is_empty() else "Forged for tactical survival amidst cursed tombs and limitless AI realms."
	v.add_child(bio_l)
	content_box.add_child(c)


func _render_inventory() -> void:
	var gold := int(GameBridge.game_state.get("gold", 50))
	title_lbl.text = "PARTY PACK & TREASURE  ·  %d GP" % gold
	_render_paperdoll(_active_hero())
	_add_section_label("Party pack")
	_render_inventory_rows()


func _render_inventory_rows() -> void:
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	for fspec in [["all", "All"], ["weapon", "Weapons"], ["armor", "Armor"], ["potion", "Consumables"]]:
		var fk: String = fspec[0]
		var fb := Button.new()
		fb.text = fspec[1]
		if current_bag_filter == fk:
			UIStyle.style_button_gold(fb)
		fb.pressed.connect(func() -> void:
			current_bag_filter = fk
			refresh()
		)
		filter_row.add_child(fb)

	var search_le := LineEdit.new()
	search_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_le.placeholder_text = "Search items..."
	search_le.text = bag_search_query
	search_le.text_changed.connect(func(nt: String) -> void:
		bag_search_query = nt
		refresh()
	)
	filter_row.add_child(search_le)
	content_box.add_child(filter_row)

	var h := _active_hero()
	var inv: Variant = GameBridge.game_state.get("inventory", h.get("inventory", []))
	if typeof(inv) != TYPE_ARRAY or inv.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No items in inventory yet. Search chests, altars, and defeated foes."
		empty_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		content_box.add_child(empty_l)
		return

	var hero := _active_hero()
	var hid := str(hero.get("id", GameBridge.active_entity_id))
	var worn_eq: Dictionary = hero.get("equipment", {}) if typeof(hero.get("equipment")) == TYPE_DICTIONARY else {}
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	# The pack itself takes worn items back (drag from a slot to unequip).
	grid.custom_minimum_size.y = 90
	grid.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool:
			return typeof(data) == TYPE_DICTIONARY and data.get("type") == "worn",
		func(_at: Vector2, data: Variant) -> void:
			GameBridge.send_action("unequip", {"slot": str(data.get("slot")), "actorId": str(data.get("actorId"))}, false)
	)
	content_box.add_child(grid)
	var shown := 0
	for it in inv:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var iname := str(it.get("name", "Item"))
		var kind := str(it.get("kind", "")).to_lower()
		var desc := str(it.get("description", ""))
		if current_bag_filter != "all" and current_bag_filter != kind and not (current_bag_filter in kind):
			continue
		if not bag_search_query.strip_edges().is_empty():
			var q := bag_search_query.to_lower()
			if not (q in iname.to_lower()) and not (q in desc.to_lower()):
				continue
		shown += 1
		var item: Dictionary = it
		var tile := _make_item_tile(item, "bag", "")
		var worn: Dictionary = worn_eq.get(str(item.get("slot", "")), {}) if typeof(worn_eq.get(str(item.get("slot", "")))) == TYPE_DICTIONARY else {}
		var usable := kind in ["potion", "scroll", "misc"]
		var equipable := item.has("slot")
		tile.tooltip_text = _item_tooltip(item, worn) + ("\n\nDouble-click to %s." % ("equip" if equipable else "use") if equipable or usable else "")
		tile.set_drag_forwarding(
			func(_at: Vector2) -> Variant:
				set_drag_preview(_make_item_tile(item, "bag", ""))
				return {"type": "pack", "item": item},
			func(_at: Vector2, data: Variant) -> bool:
				return typeof(data) == TYPE_DICTIONARY and data.get("type") == "worn",
			func(_at: Vector2, data: Variant) -> void:
				GameBridge.send_action("unequip", {"slot": str(data.get("slot")), "actorId": str(data.get("actorId"))}, false)
		)
		tile.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).double_click:
				if equipable:
					GameBridge.send_action("equip", {"itemName": iname, "actorId": hid}, false)
				elif usable:
					GameBridge.send_action("use_item", {"itemName": iname, "actorId": hid}, false)
		)
		grid.add_child(tile)
	if shown == 0:
		var none_l := Label.new()
		none_l.text = "No matching items."
		none_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		content_box.add_child(none_l)


func _render_journal() -> void:
	title_lbl.text = "ADVENTURE JOURNAL"
	tab_bar.visible = true
	for t in [["chronicle", "Chronicle"], ["quests", "Quests"], ["npcs", "NPCs"], ["lore", "Lore"], ["bestiary", "Bestiary"], ["zones", "Zones"]]:
		var tk: String = t[0]
		_add_tab_button(tk, t[1], current_journal_tab == tk, func() -> void:
			current_journal_tab = tk
			refresh()
		)

	if current_journal_tab == "chronicle":
		_render_chronicle()
	elif current_journal_tab == "quests":
		var qs: Variant = GameBridge.game_state.get("quests", [])
		# Search quests, objectives and clues, as in the original journal.
		var search := LineEdit.new()
		search.placeholder_text = "Search quests, objectives, clues…"
		search.text = journal_search
		search.clear_button_enabled = true
		search.text_submitted.connect(func(t: String) -> void:
			journal_search = t.strip_edges()
			refresh()
		)
		search.text_changed.connect(func(t: String) -> void:
			if t.is_empty() and not journal_search.is_empty():
				journal_search = ""
				refresh()
		)
		content_box.add_child(search)
		if typeof(qs) != TYPE_ARRAY or qs.is_empty():
			_add_section_label("No active quests recorded yet.")
		else:
			var needle := journal_search.to_lower()
			for q in qs:
				if typeof(q) == TYPE_DICTIONARY and (needle.is_empty() or needle in JSON.stringify(q).to_lower()):
					var personal := str(q.get("category", "")) == "companion"
					var qcard := _make_card_box(Color(0.72, 0.52, 0.95, 0.7) if personal else UIStyle.GOLD_BORDER)
					var l := Label.new()
					l.text = "[%s]  %s%s\n%s" % [str(q.get("status", "active")).to_upper(), str(q.get("title", "Quest")), "  · Companion" if personal else "", str(q.get("note", q.get("description", "")))]
					for objective in q.get("objectives", []):
						l.text += "\n%s %s" % ["✓" if objective.get("completed", false) else "○", objective.get("text", "")]
					if q.has("result"):
						l.text += "\n" + str(q.result)
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					var details := VBoxContainer.new()
					details.add_child(l)
					_add_quest_details(details, q)
					qcard.add_child(details)
					content_box.add_child(qcard)
	elif current_journal_tab == "npcs":
		var ents: Dictionary = GameBridge.game_state.get("entities", {})
		for eid in ents.keys():
			var e: Dictionary = ents[eid]
			if str(e.get("faction", "")) == "npc" or bool(e.get("isNpc", false)):
				var ncard := _make_card_box(Color(0.28, 0.78, 0.62, 0.65))
				var l := Label.new()
				l.text = "%s (%s) — %s" % [str(e.get("name", "NPC")), str(e.get("disposition", "neutral")), str(e.get("description", e.get("role", "Stranger")))]
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ncard.add_child(l)
				content_box.add_child(ncard)
	elif current_journal_tab == "lore":
		var lore_arr := []
		for faction in GameBridge.game_state.get("factions", {}).values():
			lore_arr.append("%s · %s (%+d)" % [faction.name, faction.tier, int(faction.reputation)])
		for contact in GameBridge.game_state.get("recurringNpcs", {}).values():
			lore_arr.append("%s · %s\n%s" % [contact.name, contact.attitude if contact.alive else "Deceased", contact.summary])
		for key in ["premise", "summary"]:
			var memory := str(GameBridge.game_state.get(key, "")).strip_edges()
			if not memory.is_empty():
				lore_arr.append(memory)
		if typeof(lore_arr) != TYPE_ARRAY or lore_arr.is_empty():
			_add_section_label("Discover ancient inscriptions and parley with locals to unlock realm lore.")
		else:
			for entry in lore_arr:
				var lcard := _make_card_box(UIStyle.GOLD_DIM)
				var l := Label.new()
				l.text = "• %s" % str(entry)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lcard.add_child(l)
				content_box.add_child(lcard)
	elif current_journal_tab == "bestiary":
		var beasts: Dictionary = GameBridge.game_state.get("bestiary", {}) if typeof(GameBridge.game_state.get("bestiary")) == TYPE_DICTIONARY else {}
		if beasts.is_empty():
			_add_section_label("Foes you defeat are recorded here, with what you learned about them.")
		else:
			var keys := beasts.keys()
			keys.sort_custom(func(a, b) -> bool: return str(beasts[a].get("name", "")) < str(beasts[b].get("name", "")))
			for k in keys:
				var b: Dictionary = beasts[k]
				var bcard := _make_card_box(Color(0.85, 0.36, 0.30, 0.65))
				var bv := VBoxContainer.new()
				bv.add_theme_constant_override("separation", 4)
				bcard.add_child(bv)
				var head := Label.new()
				head.text = "%s   ×%d defeated" % [str(b.get("name", "?")), int(b.get("defeated", 0))]
				head.add_theme_color_override("font_color", UIStyle.GOLD_PRIMARY)
				bv.add_child(head)
				var body := Label.new()
				var lines: Array = []
				if str(b.get("description", "")) != "":
					lines.append(str(b.get("description")))
				lines.append(str(b.get("notes", "")))
				if str(b.get("firstScene", "")) != "":
					lines.append("First met: %s" % str(b.get("firstScene")))
				body.text = "\n".join(lines)
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.add_theme_color_override("font_color", Color(0.82, 0.80, 0.76))
				bv.add_child(body)
				content_box.add_child(bcard)
	elif current_journal_tab == "zones":
		_render_map_rows()


## The campaign's story spine, spoiler-safe: title and act, the looming threat, chapters already
## resolved, the world consequences of the party's choices, and faction standings.
func _render_chronicle() -> void:
	var state := GameBridge.game_state
	var arc: Dictionary = state.get("campaignArc", {}) if typeof(state.get("campaignArc")) == TYPE_DICTIONARY else {}
	var card := _make_card_box(UIStyle.GOLD_PRIMARY)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	content_box.add_child(card)
	var head := RichTextLabel.new()
	head.bbcode_enabled = true
	head.fit_content = true
	var act := int(arc.get("act", 1))
	head.text = "[b][color=#f2d38a]📖 %s[/color][/b]   [color=#94a3b8]ACT %s[/color]" % [str(arc.get("title", "Living Campaign Chronicle")), ["I", "II", "III"][clampi(act, 1, 3) - 1]]
	v.add_child(head)
	if not str(arc.get("overarchingThreat", "")).is_empty():
		var threat := Label.new()
		threat.text = str(arc.overarchingThreat)
		threat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		threat.add_theme_color_override("font_color", Color(0.82, 0.80, 0.76))
		v.add_child(threat)
	var resolved: Array = []
	for b in arc.get("beats", []):
		if typeof(b) == TYPE_DICTIONARY and str(b.get("status", "")) == "resolved":
			resolved.append(b)
	if not resolved.is_empty():
		_add_section_label("Resolved chapter milestones")
		for b: Dictionary in resolved:
			var l := Label.new()
			l.text = "✓ %s%s" % [str(b.get("title", "")), (" — " + str(b.resolvedNote)) if not str(b.get("resolvedNote", "")).is_empty() else ""]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_color_override("font_color", Color("86efac"))
			content_box.add_child(l)
	_add_section_label("World consequences")
	var wcs: Array = arc.get("worldConsequences", [])
	if wcs.is_empty():
		var none := Label.new()
		none.text = "Major choices, bargains and realm-altering events will be recorded here as your adventure unfolds."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.add_theme_color_override("font_color", Color(0.6, 0.62, 0.68))
		content_box.add_child(none)
	else:
		for i in range(wcs.size() - 1, -1, -1):
			var wc: Dictionary = wcs[i]
			var l := Label.new()
			l.text = "• %s%s" % [str(wc.get("summary", "")), ("  (" + str(wc.sceneName) + ")") if not str(wc.get("sceneName", "")).is_empty() else ""]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			content_box.add_child(l)
	var factions: Dictionary = state.get("factions", {}) if typeof(state.get("factions")) == TYPE_DICTIONARY else {}
	if not factions.is_empty():
		_add_section_label("Faction standing")
		for f: Dictionary in factions.values():
			var row := VBoxContainer.new()
			var name_l := RichTextLabel.new()
			name_l.bbcode_enabled = true
			name_l.fit_content = true
			var tier := str(f.get("tier", "Neutral"))
			var col: String = {"Allied": "#34d399", "Friendly": "#38bdf8", "Hostile": "#ef4444", "Unfriendly": "#f97316"}.get(tier, "#cbd5e1")
			name_l.text = "[b]%s[/b]   [color=%s]%s (%+d)[/color]" % [str(f.get("name", "")), col, tier, int(f.get("reputation", 0))]
			row.add_child(name_l)
			var bar := ProgressBar.new()
			bar.min_value = -100
			bar.max_value = 100
			bar.value = float(f.get("reputation", 0))
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 8)
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(col)
			bar.add_theme_stylebox_override("fill", fill)
			row.add_child(bar)
			for n in f.get("notes", []):
				var nl := Label.new()
				nl.text = "  · " + str(n)
				nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				nl.add_theme_color_override("font_color", Color(0.7, 0.72, 0.76))
				row.add_child(nl)
			content_box.add_child(row)


func _render_camp_roster() -> void:
	title_lbl.text = "CAMP & PARTY ROSTER"
	var state := GameBridge.game_state
	var in_camp := bool(state.get("scene", {}).get("isCamp", false))
	var members: Array = state.get("partyIds", [])
	var grouped := members.any(func(id): return state.get("partyGroups", {}).get(id, "group1") != "solo")
	var group := Button.new()
	group.text = "Unlink all for solo movement" if grouped else "Link all for group movement"
	group.pressed.connect(func() -> void: GameBridge.send_action("set_party_group", {"group":"toggle_all"}, false))
	content_box.add_child(group)
	_add_section_label("Active Adventuring Party")
	if not GameBridge.game_state.get("scene", {}).get("isCamp", false):
		_add_section_label("Visit camp to change the party.")
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	for eid in GameBridge.game_state.get("partyIds", []):
		var e: Dictionary = ents.get(eid, {})
		if e.is_empty():
			continue
		var pcard := _make_card_box(UIStyle.GOLD_BORDER)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		pcard.add_child(row)
		row.add_child(UIStyle.make_circular_portrait(_guess_portrait(e), 42, UIStyle.GOLD_PRIMARY, false))

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.text = "%s — Lv %d %s" % [str(e.get("name", "")), int(e.get("level", 1)), str(e.get("archetype", "")).capitalize()]
		info_v.add_child(lbl)
		var hp := int(e.get("hp", 0))
		var mhp := maxi(1, int(e.get("maxHp", 1)))
		info_v.add_child(UIStyle.make_hp_bar(hp, mhp, Color(0.75, 0.16, 0.18), 11, "HP %d/%d" % [hp, mhp]))
		var rapport: Dictionary = GameBridge.game_state.get("companionApproval", {}).get(eid, {})
		if not rapport.is_empty():
			var attitude := Label.new()
			attitude.text = "%s (%+d)" % [rapport.get("tier", "Neutral"), int(rapport.get("score", 0))]
			attitude.tooltip_text = str(rapport.get("recentReason", ""))
			info_v.add_child(attitude)
		row.add_child(info_v)

		var btn := Button.new()
		if not e.get("isPlayer", false):
			var talk := Button.new()
			talk.text = "Talk"
			var companion := str(e.name)
			talk.pressed.connect(func() -> void:
				visible = false
				GameBridge.send_dm_chat("I ask %s privately how they feel about our recent choices and what they want to do next." % companion)
			)
			row.add_child(talk)
		btn.text = "Send to Camp"
		btn.disabled = bool(e.get("isPlayer", false)) or eid == GameBridge.game_state.get("leaderId") or not GameBridge.game_state.scene.get("isCamp", false)
		var cid := str(eid)
		btn.pressed.connect(func() -> void: GameBridge.send_action("send_to_camp", {"memberId": cid}, false))
		row.add_child(btn)
		if not btn.disabled:
			_add_departure_button(row, cid, str(e.name))
		content_box.add_child(pcard)

	_add_section_label("Bench Companions in Camp")
	var bench: Variant = GameBridge.game_state.get("campPartyIds", [])
	if typeof(bench) != TYPE_ARRAY or bench.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No companions currently resting at camp."
		empty_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		content_box.add_child(empty_l)
	else:
		for bench_id in bench:
			var m: Dictionary = ents.get(bench_id, {})
			if m.is_empty():
				continue
			var bcard := _make_card_box(UIStyle.GOLD_DIM)
			var row := HBoxContainer.new()
			bcard.add_child(row)
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s — Lv %d %s" % [str(m.get("name", "")), int(m.get("level", 1)), str(m.get("archetype", "")).capitalize()]
			row.add_child(lbl)
			var btn := Button.new()
			btn.text = "Bring to Party"
			btn.disabled = not in_camp or members.size() >= 4
			UIStyle.style_button_gold(btn)
			var cid := str(m.get("id", ""))
			btn.pressed.connect(func() -> void: GameBridge.send_action("bring_to_party", {"memberId": cid}, false))
			row.add_child(btn)
			if in_camp:
				var swap := MenuButton.new()
				swap.text = "Swap with…"
				var choices := swap.get_popup()
				for id in members:
					if id == state.get("leaderId") or ents.get(id, {}).get("isPlayer", false):
						continue
					choices.add_item(str(ents[id].name))
					choices.set_item_metadata(choices.item_count - 1, id)
				swap.disabled = choices.item_count == 0
				choices.index_pressed.connect(func(index: int) -> void:
					GameBridge.send_action("swap_camp_companion", {"memberId":choices.get_item_metadata(index), "campId":cid}, false)
				)
				row.add_child(swap)
				_add_departure_button(row, cid, str(m.name))
			content_box.add_child(bcard)


func _render_level_up() -> void:
	title_lbl.text = "★ HERO ADVANCEMENT"
	var opts := GameBridge.last_level_up_options
	if opts.is_empty():
		_add_section_label("Summoning advancement options from rules engine...")
		return
	var hero: Dictionary = GameBridge.game_state.get("entities", {}).get(str(opts.get("heroId", "")), {})
	var hero_attrs: Dictionary = hero.get("attributes", {}) if typeof(hero.get("attributes")) == TYPE_DICTIONARY else {}
	var cur_lv := int(opts.get("currentLevel", 1))
	var next_lv := int(opts.get("nextLevel", 2))
	_add_section_label("%s · Level %d → %d" % [opts.get("heroName", "Hero"), cur_lv, next_lv])

	# What every choice gets: HP, proficiency, the class unlock.
	var gains := _make_card_box(UIStyle.GOLD_PRIMARY)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 4)
	gains.add_child(gv)
	content_box.add_child(gains)
	var hp_now := int(opts.get("currentMaxHp", hero.get("maxHp", 10)))
	var hp_next := int(opts.get("baseNextMaxHp", hp_now))
	var prof_now := 2 + floori((maxi(1, cur_lv) - 1) / 4.0)
	var prof_next := 2 + floori((maxi(1, next_lv) - 1) / 4.0)
	var gain_lines: Array[String] = ["[color=#f2d38a]Max HP[/color]  %d → [b]%d[/b]  [color=#86efac](+%d)[/color]" % [hp_now, hp_next, maxi(0, hp_next - hp_now)]]
	if prof_next > prof_now:
		gain_lines.append("[color=#f2d38a]Proficiency bonus[/color]  +%d → [b]+%d[/b]  (attacks, saves and skills)" % [prof_now, prof_next])
	if not str(opts.get("classUnlockTitle", "")).is_empty():
		gain_lines.append("[color=#f2d38a]%s[/color]  %s" % [opts.get("classUnlockTitle", ""), opts.get("classUnlockDesc", "")])
	var gain_rt := RichTextLabel.new()
	gain_rt.bbcode_enabled = true
	gain_rt.fit_content = true
	gain_rt.text = "\n".join(gain_lines)
	gv.add_child(gain_rt)

	# Subclass: one card per path, picked by clicking, with what it unlocks now.
	var subclasses: Array = opts.get("subclasses", [])
	var chosen_sc := {"i": -1}
	if bool(opts.get("needsSubclass", false)) and not subclasses.is_empty():
		_add_section_label("Choose your path")
		var sc_row := HFlowContainer.new()
		sc_row.add_theme_constant_override("h_separation", 8)
		sc_row.add_theme_constant_override("v_separation", 8)
		content_box.add_child(sc_row)
		var sc_cards: Array[Button] = []
		for i in range(subclasses.size()):
			var sc: Dictionary = subclasses[i]
			var b := Button.new()
			b.toggle_mode = true
			b.custom_minimum_size = Vector2(320, 190)
			UIStyle.style_ability_tile(b, false, false)
			var bm := MarginContainer.new()
			bm.set_anchors_preset(Control.PRESET_FULL_RECT)
			bm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for side in ["left", "right", "top", "bottom"]:
				bm.add_theme_constant_override("margin_" + side, 10)
			b.add_child(bm)
			var bt := RichTextLabel.new()
			bt.bbcode_enabled = true
			bt.fit_content = true
			bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bt.add_theme_font_size_override("normal_font_size", 13)
			bt.text = "[b][color=#f2d38a]%s[/color][/b]\n[i]%s[/i]\n\n[color=#f2d38a]%s[/color]  %s%s" % [sc.get("name", ""), sc.get("tagline", ""), sc.get("passiveName", ""), sc.get("passiveDesc", ""),
				("\n[color=#f2d38a]%s[/color]  %s" % [sc.get("nextUnlockTitle", ""), sc.get("nextUnlockDesc", "")]) if not str(sc.get("nextUnlockTitle", "")).is_empty() else ""]
			bm.add_child(bt)
			sc_row.add_child(b)
			sc_cards.append(b)
			var idx := i
			b.pressed.connect(func() -> void:
				chosen_sc.i = idx
				for j in range(sc_cards.size()):
					sc_cards[j].button_pressed = j == idx
					UIStyle.style_ability_tile(sc_cards[j], j == idx, false)
			)
		sc_cards[0].pressed.emit()

	# Growth, as in the original: two clickable modes, then either +/− steppers for two attribute
	# points (live score and modifier) or a grid of feat cards. No dropdowns.
	var feats: Array = opts.get("feats", [])
	var attrs := ["might", "agility", "resilience", "intellect", "awareness", "presence"]
	var attr_desc := {"might": "Melee hits, carrying, Athletics", "agility": "Ranged hits, AC, initiative, Stealth",
		"resilience": "Hit points and toughness saves", "intellect": "Arcane power, Investigation, lore",
		"awareness": "Perception, Insight, nature magic", "presence": "Persuasion, Intimidation, pacts"}
	var g := {"mode": "attr", "feat": -1, "boosts": {}}
	_add_section_label("Attributes & Feats")
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	content_box.add_child(mode_row)
	var attr_mode := Button.new()
	attr_mode.text = "📈  Attribute Improvement (+2 points)"
	var feat_mode := Button.new()
	feat_mode.text = "✦  Choose a Feat"
	for mb in [attr_mode, feat_mode]:
		mb.custom_minimum_size = Vector2(0, 40)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_row.add_child(mb)
	feat_mode.visible = not feats.is_empty()
	var points_lbl := Label.new()
	points_lbl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	content_box.add_child(points_lbl)
	var attr_grid := GridContainer.new()
	attr_grid.columns = 2
	attr_grid.add_theme_constant_override("h_separation", 10)
	attr_grid.add_theme_constant_override("v_separation", 10)
	content_box.add_child(attr_grid)
	var feat_grid := GridContainer.new()
	feat_grid.columns = 2
	feat_grid.add_theme_constant_override("h_separation", 10)
	feat_grid.add_theme_constant_override("v_separation", 10)
	content_box.add_child(feat_grid)
	var attr_rows: Array = []
	var feat_cards: Array[Button] = []
	var refresh := func() -> void:
		var spent := 0
		for k: String in g.boosts.keys():
			spent += int(g.boosts[k])
		var is_attr: bool = g.mode == "attr"
		for mb: Button in [attr_mode, feat_mode]:
			if (mb == attr_mode) == is_attr:
				UIStyle.style_button_gold(mb)
			else:
				UIStyle.style_ability_tile(mb, false, false)
		points_lbl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
		attr_grid.visible = is_attr
		feat_grid.visible = not is_attr
		points_lbl.text = ("Points remaining: %d of 2" % (2 - spent)) if is_attr else "Pick one feat."
		for row: Dictionary in attr_rows:
			var key: String = row.key
			var before := int(hero_attrs.get(key, 10))
			var add := int(g.boosts.get(key, 0))
			var after := before + add
			var m_b := floori((before - 10) / 2.0)
			var m_a := floori((after - 10) / 2.0)
			(row.value as RichTextLabel).text = ("[b]%d[/b] (%+d)" % [after, m_a]) if add == 0 else ("%d → [b][color=#86efac]%d[/color][/b] (%+d%s)" % [before, after, m_a, " ▲" if m_a > m_b else ""])
			(row.minus as Button).disabled = add <= 0
			(row.plus as Button).disabled = spent >= 2
			UIStyle.style_ability_tile(row.card, add > 0, false)
		for fi in feat_cards.size():
			UIStyle.style_ability_tile(feat_cards[fi], fi == int(g.feat), false)
			feat_cards[fi].button_pressed = fi == int(g.feat)
	for key: String in attrs:
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(300, 64)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var info := RichTextLabel.new()
		info.bbcode_enabled = true
		info.fit_content = true
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.text = "[b][color=#f2d38a]%s[/color][/b]\n[font_size=11][color=#94a3b8]%s[/color][/font_size]" % [key.to_upper(), attr_desc.get(key, "")]
		row.add_child(info)
		var value := RichTextLabel.new()
		value.bbcode_enabled = true
		value.fit_content = true
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.custom_minimum_size = Vector2(118, 0)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(value)
		var minus := Button.new()
		minus.text = "−"
		var plus := Button.new()
		plus.text = "+"
		for sb in [minus, plus]:
			sb.custom_minimum_size = Vector2(32, 32)
			sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UIStyle.style_button_gold(sb)
			row.add_child(sb)
		var k := key
		minus.pressed.connect(func() -> void:
			if int(g.boosts.get(k, 0)) > 0:
				g.boosts[k] = int(g.boosts[k]) - 1
				refresh.call()
		)
		plus.pressed.connect(func() -> void:
			var spent := 0
			for kk: String in g.boosts.keys():
				spent += int(g.boosts[kk])
			if spent < 2:
				g.boosts[k] = int(g.boosts.get(k, 0)) + 1
				refresh.call()
		)
		attr_grid.add_child(card)
		attr_rows.append({"key": key, "value": value, "minus": minus, "plus": plus, "card": card})
	for fi in feats.size():
		var f: Dictionary = feats[fi]
		var fb := Button.new()
		fb.toggle_mode = true
		fb.focus_mode = Control.FOCUS_NONE
		fb.custom_minimum_size = Vector2(300, 96)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fm := MarginContainer.new()
		fm.set_anchors_preset(Control.PRESET_FULL_RECT)
		fm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side in ["left", "right", "top", "bottom"]:
			fm.add_theme_constant_override("margin_" + side, 10)
		fb.add_child(fm)
		var ft := RichTextLabel.new()
		ft.bbcode_enabled = true
		ft.fit_content = true
		ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ft.add_theme_font_size_override("normal_font_size", 12)
		ft.text = "[b][color=#f2d38a]%s[/color][/b]\n%s" % [f.get("name", ""), str(f.get("effectSummary", f.get("description", "")))]
		fm.add_child(ft)
		feat_grid.add_child(fb)
		feat_cards.append(fb)
		var idx := fi
		fb.pressed.connect(func() -> void:
			g.feat = idx
			refresh.call()
		)
	attr_mode.pressed.connect(func() -> void:
		g.mode = "attr"
		refresh.call()
	)
	feat_mode.pressed.connect(func() -> void:
		g.mode = "feat"
		if int(g.feat) < 0 and not feats.is_empty():
			g.feat = 0
		refresh.call()
	)
	refresh.call()

	var btn := Button.new()
	btn.text = "Confirm Level %d" % next_lv
	UIStyle.style_button_primary_crimson(btn)
	btn.pressed.connect(func() -> void:
		if GameBridge.is_busy:
			return
		var choices := {}
		if int(chosen_sc.i) >= 0:
			choices["chosenSubclassId"] = subclasses[int(chosen_sc.i)].id
		if g.mode == "feat" and int(g.feat) >= 0:
			choices["chosenFeatId"] = feats[int(g.feat)].id
		else:
			var spent := 0
			for k: String in g.boosts.keys():
				spent += int(g.boosts[k])
			if spent < 2:
				points_lbl.text = "Spend both attribute points first (%d left)." % (2 - spent)
				points_lbl.add_theme_color_override("font_color", Color("f87171"))
				return
			choices["attributeBoosts"] = g.boosts.duplicate()
		GameBridge.send_action("level_up", {"actorId": opts.heroId, "choices": choices}, false)
		visible = false
	)
	content_box.add_child(btn)


func _render_map() -> void:
	title_lbl.text = "WORLD ATLAS & EXPLORED REALMS"
	if not GameBridge.game_state.get("combat", {}).get("active", false) and not GameBridge.game_state.get("scene", {}).get("isCamp", false):
		var row := HBoxContainer.new()
		content_box.add_child(row)
		var request := LineEdit.new()
		request.placeholder_text = "Describe an uncharted place to seek out…"
		request.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(request)
		var depart := Button.new()
		depart.text = "Ask the DM to travel"
		UIStyle.style_button_gold(depart)
		depart.pressed.connect(func() -> void:
			if not request.text.strip_edges().is_empty() and not GameBridge.is_busy:
				visible = false
				GameBridge.send_dm_chat("I journey to an uncharted realm: " + request.text.strip_edges())
		)
		row.add_child(depart)
	_render_atlas()
	_render_map_rows()


## Removes engine tags such as [[roll_check: ...]] that sometimes ride along in stored descriptions.
func _strip_dm_tags(text: String) -> String:
	var re := RegEx.create_from_string("\\[\\[[^\\]]*(\\]\\]|$)")
	return re.sub(text, "", true).strip_edges()


## The drawn atlas: visited areas joined in travel order, plus World Bible places not yet found.
func _render_atlas() -> void:
	var state := GameBridge.game_state
	var current: Dictionary = state.get("scene", {})
	var archive: Dictionary = state.get("scenes", {})
	var summaries: Dictionary = state.get("zoneSummaries", {})
	var can_travel := not bool(state.get("combat", {}).get("active", false)) and not bool(current.get("isCamp", false))
	var list: Array = []
	var seen: Dictionary = {}
	var names_lower: Array[String] = []
	var trail: Array = []
	for place in state.get("visited", []):
		trail.append(archive.get(str(place).strip_edges().to_lower(), {}))
	trail.append(current)
	for zone_v: Variant in trail:
		var zone: Dictionary = zone_v
		var zid := str(zone.get("id", ""))
		if zid.is_empty() or zone.get("isCamp", false):
			continue
		if seen.has(zid):
			# Revisited: keep a single pin, at its latest place on the road.
			list.erase(seen[zid])
		var here: bool = zid == str(current.get("id", ""))
		var entry := {
			"name": str(zone.get("name", zid)), "id": zid, "kind": "here" if here else "visited",
			"detail": _strip_dm_tags(str(summaries.get(zid, {}).get("narrativeSummary", zone.get("description", "")))).left(220),
		}
		seen[zid] = entry
		list.append(entry)
		names_lower.append(str(zone.get("name", "")).to_lower())
	var bible: Dictionary = state.get("worldBible", {}) if state.get("worldBible") is Dictionary else {}
	for loc_v: Variant in bible.get("locations", []):
		if not (loc_v is Dictionary):
			continue
		var nm := str(loc_v.get("name", "")).strip_edges()
		var low := nm.to_lower()
		if nm.is_empty() or names_lower.any(func(v: String) -> bool: return v.contains(low) or (v.length() > 3 and low.contains(v))):
			continue
		list.append({"name": nm, "kind": "rumored", "detail": str(loc_v.get("hook", ""))})
	if list.is_empty():
		return
	var atlas := AtlasView.new()
	atlas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_child(atlas)
	atlas.set_places(list)
	atlas.place_pressed.connect(func(pl: Dictionary) -> void:
		if pl.get("kind") == "here" or GameBridge.is_busy:
			return
		if not can_travel:
			show_toast("Finish combat or leave camp to travel.", true)
			return
		visible = false
		if pl.get("kind") == "visited":
			GameBridge.send_action("return_to_zone", {"sceneId": str(pl.get("id", ""))})
		else:
			GameBridge.send_dm_chat("I set out for %s. %s" % [pl.get("name", ""), pl.get("detail", "")])
	)


func _render_map_rows() -> void:
	var state := GameBridge.game_state
	var current: Dictionary = state.get("scene", {})
	var archive: Dictionary = state.get("scenes", {})
	var summaries: Dictionary = state.get("zoneSummaries", {})
	var can_travel := not bool(state.get("combat", {}).get("active", false)) and not bool(current.get("isCamp", false))
	if not can_travel:
		_add_section_label("Finish combat or leave camp to travel.")
	var destinations := [current]
	for place in state.get("visited", []):
		destinations.append(archive.get(str(place).strip_edges().to_lower(), {}))
	var shown := {}
	for zone in destinations:
		var zid := str(zone.get("id", ""))
		if zid.is_empty() or shown.has(zid) or zone.get("isCamp", false):
			continue
		shown[zid] = true
		var here: bool = zid == current.get("id")
		var summary: Dictionary = summaries.get(zid, {})
		var card := _make_card_box(UIStyle.GOLD_LIGHT if here else UIStyle.GOLD_DIM)
		var col := VBoxContainer.new()
		card.add_child(col)
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "%s%s · %s\n%s" % ["★ Current · " if here else "", zone.get("name", zid), str(zone.get("theme", "")).capitalize(), _strip_dm_tags(str(summary.get("narrativeSummary", zone.get("description", ""))))]
		col.add_child(label)
		if not here and can_travel:
			var travel := Button.new()
			travel.text = "Return to " + str(zone.get("name", "realm"))
			UIStyle.style_button_gold(travel)
			travel.pressed.connect(func() -> void:
				if not GameBridge.is_busy:
					GameBridge.send_action("return_to_zone", {"sceneId": zid})
					visible = false
			)
			col.add_child(travel)
		content_box.add_child(card)


func _render_saves() -> void:
	var reload_only := bool(GameBridge.game_state.get("defeated", false))
	title_lbl.text = "GAME OVER  ·  LOAD A SAVE" if reload_only else "SAVED ADVENTURES"
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	content_box.add_child(tools)
	var import_btn := Button.new()
	import_btn.text = "⬆  Import adventure file…"
	UIStyle.style_button_gold(import_btn)
	import_btn.pressed.connect(func() -> void:
		_pick_file(FileDialog.FILE_MODE_OPEN_FILE, "", func(path: String) -> void:
			var slot := GameBridge.import_save(path)
			if slot > 0:
				show_toast("Imported into Slot %d." % slot)
				refresh()
			elif slot == 0:
				show_toast("Slots 1-5 are full. Delete one first.", true)
			else:
				show_toast("That file is not an Infinity World adventure.", true)
		)
	)
	tools.add_child(import_btn)
	tools.visible = not reload_only
	var slots := GameBridge.list_save_slots()
	if reload_only and not slots.any(func(slot): return not slot.empty):
		tools.visible = true
		import_btn.text = "Import a save…"
	for slot_info in slots:
		var idx: int = int(slot_info.get("slot", 1))
		var is_empty := bool(slot_info.get("empty", true))
		if reload_only and is_empty:
			continue
		var scard := _make_card_box(UIStyle.GOLD_DIM if is_empty else UIStyle.GOLD_BORDER)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		scard.add_child(row)
		content_box.add_child(scard)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if is_empty:
			lbl.text = "Slot %d — Empty Chronicle" % idx
			lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		else:
			lbl.text = "Slot %d — %s (%s)\nSaved %s" % [idx, str(slot_info.get("zone", "")), str(slot_info.get("leader", "")), str(slot_info.get("savedAt", ""))]
		if idx == 0:
			lbl.text = "Autosave — Empty" if is_empty else lbl.text.replace("Slot 0", "Autosave")
		elif idx == GameBridge.QUICKSAVE_SLOT:
			lbl.text = lbl.text.replace("Slot %d" % idx, "Quicksave (F5)")
		elif idx in GameBridge.AUTOSAVE_HISTORY:
			lbl.text = lbl.text.replace("Slot %d" % idx, "Earlier autosave")
			lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		elif idx >= GameBridge.OTHER_CAMPAIGN_BASE:
			var camp := str(slot_info.get("campaign", ""))
			lbl.text = lbl.text.replace("Slot %d" % idx, "Other campaign" + (": " + camp if not camp.is_empty() else ""))
		row.add_child(lbl)

		var save_btn := Button.new()
		save_btn.text = "Save Here"
		save_btn.disabled = GameBridge.game_state.is_empty()
		save_btn.pressed.connect(func() -> void:
			if not GameBridge.save_to_slot(idx):
				show_toast("Could not write this save.", true)
				return
			show_toast("Saved chronicle to Slot %d." % idx)
			refresh()
		)
		save_btn.visible = not reload_only and idx != 0 and not (idx in GameBridge.AUTOSAVE_HISTORY) and idx < GameBridge.OTHER_CAMPAIGN_BASE
		row.add_child(save_btn)

		var load_btn := Button.new()
		load_btn.text = "Load"
		load_btn.disabled = is_empty
		if not is_empty:
			UIStyle.style_button_gold(load_btn)
		load_btn.pressed.connect(func() -> void:
			if GameBridge.load_from_slot(idx):
				visible = false
			else:
				show_toast("Wait for the current action to finish or choose another save.", true)
		)
		row.add_child(load_btn)
		if reload_only:
			continue
		if not is_empty:
			var export_btn := Button.new()
			export_btn.text = "Export"
			export_btn.tooltip_text = "Save this adventure to a .json file you can back up or move to another computer"
			export_btn.pressed.connect(func() -> void:
				var suggested := "%s.json" % str(slot_info.get("zone", "adventure")).validate_filename()
				_pick_file(FileDialog.FILE_MODE_SAVE_FILE, suggested, func(path: String) -> void:
					var ok := GameBridge.export_slot(idx, path)
					show_toast(("Exported to %s." % path.get_file()) if ok else "Could not write that file.", not ok)
				)
			)
			row.add_child(export_btn)
			var del_btn := Button.new()
			del_btn.text = "Delete"
			del_btn.tooltip_text = "Move this save to the Trash"
			del_btn.pressed.connect(func() -> void:
				if del_btn.text == "Delete":
					del_btn.text = "Confirm?"
					UIStyle.style_button_primary_crimson(del_btn)
					return
				if GameBridge.delete_slot(idx):
					show_toast("Moved the save to the Trash.")
				else:
					show_toast("Could not delete that save.", true)
				refresh()
			)
			row.add_child(del_btn)


## A native open/save dialog for .json adventure files.
func _pick_file(mode: FileDialog.FileMode, suggested: String, done: Callable) -> void:
	var fd := FileDialog.new()
	fd.file_mode = mode
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true
	fd.filters = PackedStringArray(["*.json ; Infinity World adventure"])
	fd.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not suggested.is_empty():
		fd.current_file = suggested
	fd.file_selected.connect(func(path: String) -> void:
		done.call(path)
		fd.queue_free()
	)
	fd.canceled.connect(fd.queue_free)
	add_child(fd)
	fd.popup_centered(Vector2i(720, 480))


func _render_api_guide() -> void:
	title_lbl.text = "FREE API KEY GUIDE"
	var steps := [
		["1   Open Google AI Studio", "Sign in with Google. Check that your project has access to the Gemini free tier. Usage limits apply, and a paid project can incur charges."],
		["2   Create a Gemini API key", "Choose Create API key, select or create a project, then copy the key. Keep it private."],
		["3   Connect your Dungeon Master", "Open AI settings below. Select Google Gemini, paste your key in the Gemini field and save. Leave Remember off to keep it only for this session."],
	]
	for step in steps:
		_add_section_label(step[0])
		var card_box := _make_card_box()
		content_box.add_child(card_box)
		var body := Label.new()
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.text = step[1]
		card_box.add_child(body)
	var studio := Button.new()
	studio.text = "Open Google AI Studio ↗"
	UIStyle.style_button_gold(studio)
	studio.pressed.connect(func() -> void:
		if OS.shell_open("https://aistudio.google.com/apikey") != OK:
			show_toast("Visit aistudio.google.com/apikey in your browser.", true)
	)
	content_box.add_child(studio)
	var settings := Button.new()
	settings.text = "Open AI Settings"
	UIStyle.style_button_primary_crimson(settings)
	settings.pressed.connect(func() -> void:
		current_settings_tab = "ai"
		open_mode("settings")
	)
	content_box.add_child(settings)
	var hint := Label.new()
	hint.text = "Prefer to play without a key? Close this guide and choose Quick Start."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_box.add_child(hint)


const SETTINGS_TABS := [
	["ai", "Dungeon Master"], ["usage", "AI Limits"], ["audio", "Audio"], ["voice", "Voice"],
	["graphics", "Graphics"], ["access", "Interface"],
]
const AI_MODELS := {
	"gemini": [["", "Automatic (by turn)"], ["gemini-3-flash", "Gemini 3 Flash"], ["gemini-3-pro", "Gemini 3 Pro"], ["gemini-2.5-flash", "Gemini 2.5 Flash"]],
	"openai": [["", "Automatic (by turn)"], ["gpt-5-mini", "GPT-5 mini"], ["gpt-5", "GPT-5"], ["gpt-5-nano", "GPT-5 nano"]],
	"claude": [["", "Automatic (by turn)"], ["claude-sonnet-5-5", "Claude Sonnet 5.5"], ["claude-opus-5-5", "Claude Opus 5.5"], ["claude-haiku-5-5", "Claude Haiku 5.5"]],
}


func _gemini_choices(models: Array, selected: String) -> Array:
	var result := [["", "Automatic (by turn)"]]
	var ids := {}
	var valid := RegEx.create_from_string("^gemini-[A-Za-z0-9._:-]{1,73}$")
	for model in models:
		if model is Dictionary and model.get("id") is String:
			var id: String = model.id
			if valid.search(id) and not ids.has(id):
				ids[id] = true
				result.append([id, id])
	if not selected.is_empty() and not ids.has(selected):
		result.append([selected, selected + " (previous)"])
	return result


func _render_settings() -> void:
	title_lbl.text = "SETTINGS"
	tab_bar.visible = true
	for t: Array in SETTINGS_TABS:
		var tk: String = t[0]
		_add_tab_button(tk, t[1], current_settings_tab == tk, func() -> void:
			current_settings_tab = tk
			refresh()
		)
	match current_settings_tab:
		"ai":
			_render_settings_dm()
		"usage":
			_render_settings_usage()
		"audio":
			_render_settings_audio()
		"voice":
			_render_settings_voice()
		"graphics":
			_render_settings_graphics()
		"access":
			_render_accessibility()
		_:
			current_settings_tab = "ai"
			_render_settings_dm()


# --- Building blocks ---------------------------------------------------------------------

## A titled card; settings rows go in the returned box.
func _settings_card(title: String, blurb: String = "") -> VBoxContainer:
	var card := _make_card_box(UIStyle.GOLD_BORDER)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var h := Label.new()
	h.text = title
	UIStyle.apply_cinzel_heading(h, 14, UIStyle.GOLD_LIGHT)
	v.add_child(h)
	if not blurb.is_empty():
		var b := Label.new()
		b.text = blurb
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		v.add_child(b)
	content_box.add_child(card)
	return v


## One row: name and a muted hint on the left, the control on the right.
func _settings_row(parent: Control, label_txt: String, hint: String, ctrl: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = label_txt
	left.add_child(l)
	if not hint.is_empty():
		var hl := Label.new()
		hl.text = hint
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.add_theme_font_size_override("font_size", 11)
		hl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		left.add_child(hl)
	row.add_child(left)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctrl)
	parent.add_child(row)


func _set_toggle(parent: Control, label_txt: String, hint: String, on: bool, setter: Callable) -> CheckButton:
	var cb := CheckButton.new()
	cb.button_pressed = on
	cb.toggled.connect(setter)
	_settings_row(parent, label_txt, hint, cb)
	return cb


func _set_choice(parent: Control, label_txt: String, hint: String, choices: Array, current: Variant, setter: Callable) -> OptionButton:
	var opt := OptionButton.new()
	opt.custom_minimum_size.x = 230
	var picked := -1
	for i in choices.size():
		opt.add_item(str(choices[i][1]), i)
		var c: Variant = choices[i][0]
		if typeof(c) in [TYPE_INT, TYPE_FLOAT] and typeof(current) in [TYPE_INT, TYPE_FLOAT]:
			if is_equal_approx(float(c), float(current)):
				picked = i
		elif typeof(c) == typeof(current) and c == current:
			picked = i
	if picked < 0 and current is String and not str(current).is_empty():
		opt.add_item("Custom: " + str(current), choices.size())
		picked = choices.size()
	opt.select(maxi(picked, 0))
	opt.item_selected.connect(func(idx: int) -> void:
		if idx < choices.size():
			setter.call(choices[idx][0])
	)
	_settings_row(parent, label_txt, hint, opt)
	return opt


func _set_slider(parent: Control, label_txt: String, hint: String, lo: float, hi: float, step: float, cur: float, fmt: Callable, setter: Callable) -> HSlider:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var s := HSlider.new()
	s.custom_minimum_size = Vector2(200, 20)
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = cur
	var val := Label.new()
	val.custom_minimum_size.x = 56
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.text = fmt.call(cur)
	val.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	s.value_changed.connect(func(nv: float) -> void:
		val.text = fmt.call(nv)
		setter.call(nv)
	)
	box.add_child(s)
	box.add_child(val)
	_settings_row(parent, label_txt, hint, box)
	return s


func _pref_toggle(parent: Control, label_txt: String, hint: String, key: String) -> CheckButton:
	return _set_toggle(parent, label_txt, hint, bool(Prefs.get_v(key)), func(on: bool) -> void: Prefs.set_v(key, on))


func _pref_choice(parent: Control, label_txt: String, hint: String, key: String, choices: Array, rerender := false) -> OptionButton:
	return _set_choice(parent, label_txt, hint, choices, Prefs.get_v(key), func(v: Variant) -> void:
		Prefs.set_v(key, v)
		if rerender:
			refresh.call_deferred()
	)


func _pref_slider(parent: Control, label_txt: String, hint: String, key: String, lo: float, hi: float, step: float, fmt: Callable) -> HSlider:
	var is_int := typeof(Prefs.DEFAULTS[key]) == TYPE_INT
	return _set_slider(parent, label_txt, hint, lo, hi, step, float(Prefs.get_v(key)), fmt, func(v: float) -> void:
		Prefs.set_v(key, int(round(v)) if is_int else v)
	)


static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _reset_button(keys: Array, extra: Callable = Callable()) -> void:
	var b := Button.new()
	b.text = "Reset this page to defaults"
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.pressed.connect(func() -> void:
		Prefs.reset_section(keys)
		if extra.is_valid():
			extra.call()
		show_toast("Defaults restored")
		refresh()
	)
	content_box.add_child(b)


func _emit_graphics() -> void:
	GameBridge.save_config()
	graphics_changed.emit(GameBridge.graphics_bloom, GameBridge.graphics_fog, GameBridge.graphics_shadows)
	Prefs.graphics.queue_apply()


# --- Pages -------------------------------------------------------------------------------

func _render_settings_dm() -> void:
	var status_c := _make_card_box(Color(0.24, 0.80, 0.48, 0.70) if GameBridge.server_online else Color(0.90, 0.32, 0.32, 0.70))
	var st_lbl := Label.new()
	st_lbl.text = "● Local game server connected" if GameBridge.server_online else "● Reopen the game using the launcher to connect."
	status_c.add_child(st_lbl)
	content_box.add_child(status_c)

	var dv := _settings_card("Difficulty", "How hard the fights are, as in BG3. Applies to foes you meet from now on.")
	var diff_picker := OptionButton.new()
	var modes := ["explorer", "balanced", "tactician"]
	for m: String in ["Explorer: gentler foes", "Balanced: the standard challenge", "Tactician: tougher, deadlier foes"]:
		diff_picker.add_item(m)
	diff_picker.select(maxi(0, modes.find(str(GameBridge.game_state.get("difficulty", "balanced")))))
	diff_picker.item_selected.connect(func(i: int) -> void:
		GameBridge.send_action("set_difficulty", {"mode": modes[i]}, false)
	)
	_settings_row(dv, "Challenge", "Explorer, Balanced or Tactician.", diff_picker)
	var karmic := CheckButton.new()
	karmic.button_pressed = GameBridge.game_state.get("karmicDice", true) != false
	karmic.toggled.connect(func(on: bool) -> void:
		GameBridge.send_action("set_karmic_dice", {"on": on}, false)
	)
	_settings_row(dv, "Karmic Dice", "As in BG3: after two misses in a row, a hero's next missed attack is rerolled once.", karmic)

	var gv := _settings_card("Dungeon Master", "Select your narrator and enter their API key. API usage is billed separately from chat subscriptions. Leave Remember off to keep keys in memory for this session. Turning it off and saving removes stored keys.")
	var provider_picker := OptionButton.new()
	var names := ["Google Gemini", "OpenAI (ChatGPT)", "Anthropic Claude"]
	for provider_name in names:
		provider_picker.add_item(provider_name)
	provider_picker.select(GameBridge.PROVIDERS.find(GameBridge.dm_provider))
	_settings_row(gv, "Narrator", "Which AI runs the Dungeon Master.", provider_picker)
	var fields: Array[LineEdit] = []
	var saved_keys := [GameBridge.gemini_api_key, GameBridge.openai_api_key, GameBridge.claude_api_key]
	for i in range(names.size()):
		var field := LineEdit.new()
		field.placeholder_text = "Paste API key"
		field.custom_minimum_size.x = 320
		field.secret = true
		field.text = saved_keys[i]
		_settings_row(gv, names[i] + " key", "", field)
		fields.append(field)
	var remember := CheckBox.new()
	remember.text = "Remember keys on this device (local plain text)"
	remember.button_pressed = GameBridge.remember_keys
	gv.add_child(remember)
	var save_k := Button.new()
	save_k.text = "Save Dungeon Master settings"
	UIStyle.style_button_primary_crimson(save_k)
	save_k.pressed.connect(func() -> void:
		var saved := GameBridge.save_provider_keys(GameBridge.PROVIDERS[provider_picker.selected], fields[0].text, fields[1].text, fields[2].text, remember.button_pressed)
		if saved:
			show_toast(("Saved locally · " if remember.button_pressed else "Session only · ") + str(names[provider_picker.selected]))
		else:
			show_toast("Could not update the local settings file. Previous saved keys may remain.", true)
	)
	gv.add_child(save_k)

	var mv := _settings_card("Models and replies", "Automatic picks a faster model for quick turns and a stronger one for big moments.")
	var choices: Array = AI_MODELS.gemini.duplicate(true)
	var selected := str(Prefs.get_v("gemini_model"))
	if not selected.is_empty() and not choices.any(func(pair): return pair[0] == selected):
		choices.append([selected, selected])
	var gemini := _pref_choice(mv, "Gemini model", "", "gemini_model", choices)
	gemini.fit_to_longest_item = false
	gemini.clip_text = true
	var lookup := Button.new()
	lookup.text = "↻"
	lookup.tooltip_text = "List available models using the saved or session Gemini key"
	lookup.accessibility_name = "Refresh Gemini models"
	gemini.get_parent().add_child(lookup)
	lookup.pressed.connect(func() -> void:
		if fields[0].text.strip_edges() != GameBridge.gemini_api_key:
			show_toast("Apply your Gemini key with Save Dungeon Master settings first.", true)
			return
		lookup.disabled = true
		GameBridge.request_gemini_models(func(ok: bool, code: int, data: Dictionary) -> void:
			if not is_instance_valid(lookup) or not lookup.is_visible_in_tree():
				return
			lookup.disabled = false
			if not ok or not data.get("models") is Array or data.models.is_empty():
				show_toast("No models found. Check the Gemini key." if code else "Cannot reach the game server.", true)
				return
			var models := _gemini_choices(data.models, str(Prefs.get_v("gemini_model")))
			choices.assign(models)
			gemini.clear()
			for i in choices.size():
				gemini.add_item(choices[i][1], i)
				if choices[i][0] == Prefs.get_v("gemini_model"):
					gemini.select(i)
			show_toast("Gemini models refreshed.")
		)
	)
	_pref_choice(mv, "OpenAI model", "", "openai_model", AI_MODELS.openai)
	_pref_choice(mv, "Claude model", "", "claude_model", AI_MODELS.claude)
	_pref_choice(mv, "Reply length limit", "Caps how long each DM reply may be.", "ai_max_tokens",
		[[0, "Automatic"], [800, "Short (800 tokens)"], [1500, "Medium (1,500)"], [2500, "Long (2,500)"], [4000, "Very long (4,000)"]])
	_pref_slider(mv, "Creativity (temperature)", "Lower is steadier and more literal; higher is wilder.", "ai_temperature", 0.0, 1.5, 0.05,
		func(v: float) -> String: return "%.2f" % v)
	_pref_toggle(mv, "Fail over to other providers", "If the chosen DM fails, try another provider you have a key for.", "ai_failover")
	_reset_button(["gemini_model", "openai_model", "claude_model", "ai_max_tokens", "ai_temperature", "ai_failover"])


func _render_settings_usage() -> void:
	var lv := _settings_card("Rate limits", "Keeps the AI within your plan's limits and your budget. A request over a limit is stopped before it reaches the provider, so nothing is charged and your action is kept to retry.")
	_pref_slider(lv, "Requests per minute", "0 means no limit.", "ai_max_rpm", 0, 60, 1, func(v: float) -> String: return "off" if v < 1 else "%d" % v)
	_pref_slider(lv, "Cooldown between requests", "", "ai_cooldown_sec", 0.0, 10.0, 0.5, func(v: float) -> String: return "%.1f s" % v)
	_pref_choice(lv, "Daily request cap", "Stops new DM requests for the day once reached.", "ai_daily_cap",
		[[0, "No cap"], [50, "50 a day"], [100, "100 a day"], [250, "250 a day"], [500, "500 a day"], [1000, "1,000 a day"]])
	_pref_toggle(lv, "Show AI usage in game", "A small readout under the top bar.", "show_ai_stats")

	var u: Dictionary = Prefs.usage
	var sv := _settings_card("Usage")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 28)
	sv.add_child(grid)
	for pair: Array in [["Today", str(u.today)], ["Last minute", str(Prefs.requests_last_minute())], ["All time", str(u.total)], ["Est. tokens", Prefs._short(int(u.tokens))]]:
		var col := VBoxContainer.new()
		var big := Label.new()
		big.text = pair[1]
		UIStyle.apply_cinzel_heading(big, 20, UIStyle.GOLD_LIGHT)
		col.add_child(big)
		var cap := Label.new()
		cap.text = pair[0]
		cap.add_theme_font_size_override("font_size", 11)
		cap.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		col.add_child(cap)
		grid.add_child(col)
	var log_lbl := Label.new()
	log_lbl.add_theme_font_size_override("font_size", 12)
	var lines: Array[String] = []
	var log: Array = u.log
	for i in range(log.size() - 1, -1, -1):
		var e: Dictionary = log[i]
		lines.append("%s   %s   %s   %.1f s   ~%d tokens" % [str(e.get("t", "")).right(8), str(e.get("p", "")).capitalize(),
			"ok" if e.get("ok", false) else "failed", float(e.get("ms", 0)) / 1000.0, int(e.get("tok", 0))])
	log_lbl.text = "Recent requests\n" + ("\n".join(lines) if not lines.is_empty() else "None yet.")
	log_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	sv.add_child(log_lbl)
	var reset_u := Button.new()
	reset_u.text = "Reset usage counts"
	reset_u.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_u.pressed.connect(func() -> void:
		Prefs.reset_usage()
		refresh()
	)
	sv.add_child(reset_u)
	_reset_button(["ai_max_rpm", "ai_cooldown_sec", "ai_daily_cap", "show_ai_stats"])


func _render_settings_audio() -> void:
	var mv := _settings_card("Mix")
	_pref_toggle(mv, "Sound", "Mutes everything when off.", "master_enabled")
	_pref_slider(mv, "Master volume", "", "master_volume", 0.0, 1.0, 0.05, _pct)
	_pref_toggle(mv, "Sound effects", "", "sfx_enabled")
	_set_slider(mv, "Effects volume", "", 0.0, 1.0, 0.05, AudioManager.sfx_volume, _pct, func(v: float) -> void:
		AudioManager.set_volumes(AudioManager.music_volume, v, AudioManager.voice_volume)
		GameBridge.save_config()
	)

	var muv := _settings_card("Music")
	var now_playing := Label.new()
	now_playing.text = AudioManager.track_label()
	now_playing.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	muv.add_child(now_playing)
	_set_toggle(muv, "Music", "", AudioManager.music_enabled, func(on: bool) -> void:
		AudioManager.set_music_enabled(on)
		GameBridge._sync_music()
		now_playing.text = AudioManager.track_label()
		GameBridge.save_config()
	)
	_set_slider(muv, "Music volume", "", 0.0, 1.0, 0.05, AudioManager.music_volume, _pct, func(v: float) -> void:
		AudioManager.set_volumes(v, AudioManager.sfx_volume, AudioManager.voice_volume)
		GameBridge.save_config()
	)
	var score := _pref_choice(muv, "Soundtrack", "", "music_preset", AudioManager.score_choices())
	score.get_popup().max_size.y = 420
	var combat_music := _set_toggle(muv, "Battle music", "When following the scene.", Prefs.get_v("music_dynamic_combat"), func(on: bool) -> void:
		Prefs.set_v("music_dynamic_combat",on)
		now_playing.text = AudioManager.track_label()
	)
	combat_music.disabled = score.selected != 0
	score.item_selected.connect(func(index: int) -> void:
		now_playing.text = AudioManager.track_label()
		combat_music.disabled = index != 0
	)

	var av := _settings_card("Ambience", "Wind, dripping water, birdsong and campfires under the music, made to suit each place.")
	_pref_toggle(av, "Ambience", "", "ambience_enabled")
	_pref_slider(av, "Ambience volume", "", "ambience_volume", 0.0, 1.0, 0.05, _pct)
	_pref_choice(av, "Intensity", "How present the soundscape is.", "ambience_intensity",
		[["subtle", "Subtle"], ["balanced", "Balanced"], ["immersive", "Immersive"]])
	_pref_toggle(av, "Detail sounds", "Occasional drips, creaks, birds and crackles.", "ambience_details")
	_pref_toggle(av, "Lower music while the narrator speaks", "", "narrator_ducking")
	_reset_button(["master_enabled", "master_volume", "sfx_enabled", "ambience_enabled", "ambience_volume", "ambience_intensity",
		"ambience_details", "music_preset", "music_dynamic_combat", "narrator_ducking"])


func _render_settings_voice() -> void:
	var vv := _settings_card("Narrator voice")
	_set_toggle(vv, "Voice", "Read DM text aloud.", AudioManager.voice_enabled, func(on: bool) -> void:
		AudioManager.set_voice_enabled(on)
		GameBridge.save_config()
	)
	_pref_toggle(vv, "Read new DM text automatically", "Off: use the speaker button on a Chronicle line.", "auto_read_dm")
	_pref_choice(vv, "Voice engine", "Neural voices sound natural and come from the game server. System uses your computer's built-in voices and works offline.", "tts_engine",
		[["neural", "Neural (game server)"], ["system", "System voices"]], true)
	var personas: Array = []
	for pid: String in Prefs.PERSONAS:
		personas.append([pid, Prefs.PERSONAS[pid].name])
	_pref_choice(vv, "Narrator persona", "Sets the voice's pitch and pace.", "voice_persona", personas, true)
	if str(Prefs.get_v("tts_engine")) == "neural":
		var voices := ["onyx", "fable", "echo", "nova", "alloy", "shimmer"]
		var vc: Array = []
		for v: String in voices:
			vc.append([v, v.capitalize()])
		_set_choice(vv, "Neural voice", "", vc, GameBridge.selected_tts_voice, func(v: Variant) -> void:
			GameBridge.selected_tts_voice = str(v)
			GameBridge.save_config()
		)
	else:
		var langs: Array = [["en", "English"], ["es", "Spanish"], ["fr", "French"], ["de", "German"], ["it", "Italian"], ["pt", "Portuguese"], ["ja", "Japanese"]]
		_pref_choice(vv, "Language", "", "voice_language", langs, true)
		var sys: Array = [["", "Match the persona"]]
		var ids := DisplayServer.tts_get_voices_for_language(str(Prefs.get_v("voice_language")))
		for info: Dictionary in DisplayServer.tts_get_voices():
			if str(info.get("id", "")) in ids:
				sys.append([str(info.id), str(info.get("name", info.id))])
		_pref_choice(vv, "System voice", "%d voices installed for this language." % ids.size(), "system_voice", sys)
	_set_slider(vv, "Narrator volume", "", 0.0, 1.0, 0.05, AudioManager.voice_volume, _pct, func(v: float) -> void:
		AudioManager.set_volumes(AudioManager.music_volume, AudioManager.sfx_volume, v)
		GameBridge.save_config()
	)
	_pref_slider(vv, "Pitch", "", "voice_pitch", 0.5, 1.5, 0.01, func(v: float) -> String: return "%.2f" % v)
	_pref_slider(vv, "Pace", "", "voice_rate", 0.6, 1.6, 0.01, func(v: float) -> String: return "%.2fx" % v)
	var test_v := Button.new()
	test_v.text = "♪ Test narrator voice"
	UIStyle.style_button_gold(test_v)
	test_v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	test_v.pressed.connect(func() -> void:
		GameBridge.request_tts("A chill draft whispers across the crypt stones. Adventure awaits.")
	)
	vv.add_child(test_v)
	_reset_button(["auto_read_dm", "tts_engine", "voice_persona", "system_voice", "voice_pitch", "voice_rate", "voice_language"])


func _render_settings_graphics() -> void:
	var pv := _settings_card("Quality preset", "Graphics card: %s" % RenderingServer.get_video_adapter_name())
	var tiers: Array = [["ultra", "Ultra"], ["high", "High"], ["balanced", "Balanced"], ["performance", "Performance"]]
	if str(Prefs.get_v("gfx_tier")) == "custom":
		tiers.append(["custom", "Custom"])
	_set_choice(pv, "Preset", "Sets every option below at once.", tiers, Prefs.get_v("gfx_tier"), func(v: Variant) -> void:
		if str(v) != "custom":
			Prefs.apply_tier(str(v))
			refresh.call_deferred()
	)
	var detect := Button.new()
	detect.text = "Detect best preset"
	detect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	detect.pressed.connect(func() -> void:
		var t := Prefs.detect_tier()
		Prefs.apply_tier(t)
		show_toast("Preset set to " + t.capitalize())
		refresh()
	)
	pv.add_child(detect)
	_pref_toggle(pv, "Choose a preset on first launch", "Picks a preset from your graphics card the first time the game runs.", "gfx_auto_detect")
	_pref_toggle(pv, "Lower quality when the game lags", "Steps the preset down if the frame rate stays low.", "gfx_auto_adapt")

	var rv := _settings_card("Rendering")
	_pref_choice(rv, "Render resolution", "Below 100% renders fewer pixels and upscales with FSR.", "render_scale",
		[[1.0, "100%"], [0.85, "85%"], [0.75, "75%"], [0.7, "70%"], [0.6, "60%"], [0.5, "50%"]])
	_pref_choice(rv, "Anti-aliasing", "Smooths jagged edges.", "antialias",
		[["none", "Off"], ["fxaa", "FXAA (fastest)"], ["smaa", "SMAA"], ["msaa", "MSAA 4x"], ["taa", "TAA (smoothest)"]])
	_pref_choice(rv, "Texture detail", "", "texture_detail", [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]])
	_pref_choice(rv, "Texture filtering", "Sharper floors at shallow angles.", "anisotropy",
		[[0, "Trilinear"], [2, "Anisotropic 2x"], [4, "Anisotropic 4x"], [8, "Anisotropic 8x"], [16, "Anisotropic 16x"]])
	_pref_slider(rv, "Particle density", "Embers, sparks and spell effects.", "particle_density", 0.2, 1.0, 0.1, _pct)

	var lv := _settings_card("Light and shadow")
	_set_choice(lv, "Shadow quality", "", [["off", "Off"], ["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]],
		Prefs.get_v("shadow_quality") if GameBridge.graphics_shadows else "off", func(v: Variant) -> void:
			GameBridge.graphics_shadows = str(v) != "off"
			Prefs.set_v("shadow_quality", str(v))
			_emit_graphics()
	)
	_pref_choice(lv, "Torches that cast shadows", "The nearest torches cast shadows; more costs frame rate.", "shadow_lights",
		[[0, "None"], [1, "1"], [2, "2"], [4, "4"], [8, "8"]])
	_set_toggle(lv, "Volumetric fog", "", GameBridge.graphics_fog, func(on: bool) -> void:
		GameBridge.graphics_fog = on
		_emit_graphics()
	)

	var fx := _settings_card("Post-processing")
	_pref_toggle(fx, "Post-processing", "Master switch for the effects below.", "post_processing")
	_set_toggle(fx, "Bloom and glow", "", GameBridge.graphics_bloom, func(on: bool) -> void:
		GameBridge.graphics_bloom = on
		_emit_graphics()
	)
	_pref_choice(fx, "Ambient occlusion", "Soft contact shadows in corners.", "ssao", [["off", "Off"], ["half", "Half resolution"], ["full", "Full resolution"]])
	_pref_toggle(fx, "Depth of field", "Softens the far distance.", "dof")
	_pref_toggle(fx, "Color grading", "Richer contrast and color.", "color_grading")
	_reset_button(["gfx_auto_detect", "gfx_auto_adapt"] + Prefs.TIER_KEYS, func() -> void:
		GameBridge.graphics_bloom = true
		GameBridge.graphics_fog = true
		GameBridge.graphics_shadows = true
		_emit_graphics()
	)


func _render_accessibility() -> void:
	var gv := _settings_card("Battlefield")
	_pref_toggle(gv, "Tile grid", "Outlines every walkable tile.", "show_grid")
	_pref_toggle(gv, "Combat lines on screen", "With the Chronicle closed, attack and damage lines show as subtitles.", "show_combat_log")
	_set_toggle(gv, "Fast enemy turns", "Enemies move and act at double speed.", GameBridge.fast_enemy_turns, func(on: bool) -> void:
		GameBridge.fast_enemy_turns = on
		GameBridge.save_config()
		GameBridge.accessibility_changed.emit()
	)

	var av := _settings_card("Accessibility")
	for spec: Array in [
		["Interface size", "ui_scale", [[0.9, "Small"], [1.0, "Normal"], [1.15, "Large"], [1.3, "Extra large"]]],
		["Subtitle and dialogue text", "subtitle_scale", [[1.0, "Normal"], [1.2, "Large"], [1.4, "Extra large"]]],
	]:
		var prop: String = spec[1]
		_set_choice(av, spec[0], "", spec[2], float(GameBridge.get(prop)), func(v: Variant) -> void:
			GameBridge.set(prop, float(v))
			GameBridge.save_config()
			GameBridge.accessibility_changed.emit()
		)
	_set_choice(av, "Text speed", "Spoken subtitles follow the voice unless set to Instant.",
		[[35, "Slow"], [70, "Normal"], [140, "Fast"], [0, "Instant"]],
		0 if GameBridge.instant_text else GameBridge.text_speed, func(v: Variant) -> void:
			GameBridge.instant_text = int(v) == 0
			if not GameBridge.instant_text:
				GameBridge.text_speed = float(v)
			GameBridge.save_config()
	)
	for spec: Array in [
		["Reduce camera shake and slow motion", "", "reduce_motion"],
		["Colorblind-safe colors", "Blue allies and orange enemies.", "colorblind_factions"],
	]:
		var prop: String = spec[2]
		_set_toggle(av, spec[0], spec[1], bool(GameBridge.get(prop)), func(on: bool) -> void:
			GameBridge.set(prop, on)
			GameBridge.save_config()
			GameBridge.accessibility_changed.emit()
		)
	_reset_button(["show_grid", "show_combat_log"])


func _render_codex() -> void:
	title_lbl.text = "ADVENTURER'S RULES CODEX"
	for entry in [
		["TACTICAL COMBAT ECONOMY", "Each turn in combat grants 1 Action (Attack, Cast, Dash, Disengage, Dodge), 1 Bonus Action (Second Wind, Bardic Inspiration, Shove), and Movement (usually 30 ft / 6 tiles). Hover any tile for A* path & hit-chance previews."],
		["SKILL CHECKS & ADVANTAGE", "Use the Skills & Saves tab on the ActionBar — or describe any creative action to the AI Dungeon Master — to trigger real d20 + Modifier rolls against dynamic Difficulty Classes. Heroic Inspiration lets you reroll any failed d20."],
		["ELEMENTAL SURFACES", "Fire scorches on entry, Oil ignites violently, Water conducts Lightning spells, and Blessed ground restores vitality. Watch tactical path warnings before stepping through hazards."],
		["CAMERA & QUICK HOTKEYS", "WASD / Arrow Keys: Pan camera  |  Q / E or Right-Drag: Orbit  |  Wheel: Zoom  |  Right-Click Unit/Prop: Quick Context Menu  |  [C] Sheet  [I] Bag  [J] Journal  [M] World Map  |  Hold [Alt/Option]: Highlight everything you can use or travel through  |  [F5] Quicksave  [F8] Quickload."],
	]:
		var c := _make_card_box(UIStyle.GOLD_BORDER)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		c.add_child(v)
		var hl := Label.new()
		hl.text = entry[0]
		UIStyle.apply_cinzel_heading(hl, 14, UIStyle.GOLD_LIGHT)
		v.add_child(hl)
		var bl := Label.new()
		bl.text = entry[1]
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(bl)
		content_box.add_child(c)


## Opens the trade window with a merchant; their wares arrive with the reply.
func open_trade(npc_id: String) -> void:
	GameBridge.last_shop = {"npcId": npc_id}
	GameBridge.send_action("get_shop", {"npcId": npc_id}, false)
	open_mode("trade")


## Their wares on the left (click to buy), your pack on the right (click to sell), gold on top.
func _render_trade() -> void:
	var shop := GameBridge.last_shop
	var npc_id := str(shop.get("npcId", ""))
	var gold := int(GameBridge.game_state.get("gold", 0))
	title_lbl.text = "TRADE · %s  ·  %d GP" % [str(shop.get("npcName", "Merchant")).to_upper(), gold]
	if not shop.has("stock"):
		_add_section_label("Laying out wares...")
		return
	var haggle := str(shop.get("haggle", ""))
	if not haggle.is_empty():
		var hl := Label.new()
		hl.text = haggle
		hl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
		content_box.add_child(hl)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	content_box.add_child(cols)
	var sides := [
		["Their wares · click to buy", shop.get("stock", []), "buy"],
		["Your pack · click to sell", GameBridge.game_state.get("inventory", []), "sell"],
	]
	var sell_prices: Dictionary = shop.get("sellPrices", {}) if typeof(shop.get("sellPrices")) == TYPE_DICTIONARY else {}
	var hero := _active_hero()
	var worn_eq: Dictionary = hero.get("equipment", {}) if typeof(hero.get("equipment")) == TYPE_DICTIONARY else {}
	for side: Array in sides:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(v)
		var head := Label.new()
		head.text = str(side[0]).to_upper()
		UIStyle.apply_cinzel_heading(head, 13, UIStyle.GOLD_PRIMARY)
		v.add_child(head)
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		v.add_child(grid)
		var mode: String = side[2]
		var items: Variant = side[1]
		if typeof(items) != TYPE_ARRAY or (items as Array).is_empty():
			var none := Label.new()
			none.text = "Nothing to %s." % mode
			none.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
			v.add_child(none)
			continue
		for it_v: Variant in items:
			if typeof(it_v) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = it_v
			var price := int(item.get("price", 0)) if mode == "buy" else int(sell_prices.get(str(item.get("name", "")), 0))
			if mode == "sell" and price <= 0:
				continue
			var tile := _make_item_tile(item, "bag", "")
			var badge := Label.new()
			badge.text = "%d gp" % price
			badge.add_theme_font_size_override("font_size", 11)
			var afford := mode == "sell" or gold >= price
			badge.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if afford else Color(0.95, 0.42, 0.38))
			badge.position = Vector2(40, 3)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(badge)
			var worn: Dictionary = worn_eq.get(str(item.get("slot", "")), {}) if typeof(worn_eq.get(str(item.get("slot", "")))) == TYPE_DICTIONARY else {}
			tile.tooltip_text = "%s\n\n%s for %d gp." % [_item_tooltip(item, worn), "Buy" if mode == "buy" else "Sell", price]
			if mode == "buy" and not afford:
				tile.modulate = Color(1, 1, 1, 0.55)
			var nm := str(item.get("name", ""))
			tile.pressed.connect(func() -> void:
				if GameBridge.is_busy:
					return
				GameBridge.send_action(mode, {"npcId": npc_id, "itemName": nm}, false)
			)
			grid.add_child(tile)



func _add_quest_details(details: VBoxContainer, quest: Dictionary) -> void:
	var place := str(quest.get("location", "")).strip_edges()
	var rewards: Dictionary = quest.get("rewards", {}) if quest.get("rewards") is Dictionary else {}
	var summary := PackedStringArray()
	if not place.is_empty():
		summary.append(place)
	if rewards.get("xp", 0) > 0:
		summary.append("%d XP" % rewards.xp)
	if rewards.get("inspiration", false):
		summary.append("Inspiration")
	for item in rewards.get("items", []):
		summary.append(str(item))
	if not summary.is_empty():
		var info := Label.new()
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.text = "  ·  ".join(summary)
		info.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
		details.add_child(info)
	var actions := HBoxContainer.new()
	details.add_child(actions)
	var milestones := PackedStringArray()
	for entry in quest.get("history", []):
		if entry is Dictionary and not str(entry.get("text", "")).strip_edges().is_empty():
			milestones.append("• " + str(entry.text))
	if not milestones.is_empty():
		var history := Label.new()
		history.visible = false
		history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		history.text = "\n".join(milestones)
		details.add_child(history)
		var toggle := Button.new()
		toggle.text = "History (%d)" % milestones.size()
		toggle.toggle_mode = true
		toggle.toggled.connect(func(on: bool) -> void: history.visible = on)
		actions.add_child(toggle)
	if quest.get("status", "active") == "active":
		var ask := Button.new()
		ask.text = "Ask the DM"
		ask.tooltip_text = "Send the DM a question about the next lead for this quest."
		ask.pressed.connect(func() -> void:
			if GameBridge.is_busy or not GameBridge.pending_check.is_empty():
				show_toast("Finish the current action or check first.", true)
				return
			close()
			GameBridge.send_dm_chat("What has the party learned about “%s”, and what lead could we follow next? Please avoid spoilers and keep us here." % quest.get("title", "this quest"), "chat")
		)
		actions.add_child(ask)


func _add_departure_button(row: HBoxContainer, id: String, companion: String) -> void:
	var depart := Button.new()
	depart.text = "Part ways"
	depart.pressed.connect(func() -> void:
		var confirm := ConfirmationDialog.new()
		confirm.title = "Part ways with %s?" % companion
		confirm.dialog_text = "This removes %s from your company, including the camp roster. Their equipped gear will leave with them." % companion
		confirm.ok_button_text = "Part ways"
		confirm.confirmed.connect(func() -> void:
			if GameBridge.game_state.get("scene", {}).get("isCamp", false):
				GameBridge.send_action("dismiss_companion", {"memberId":id}, false)
		)
		confirm.visibility_changed.connect(func() -> void:
			if not confirm.visible:
				confirm.queue_free()
		)
		add_child(confirm)
		confirm.popup_centered(Vector2i(520, 150))
	)
	row.add_child(depart)
