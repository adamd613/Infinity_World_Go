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
var current_settings_tab: String = "ai"
var current_bag_filter: String = "all"
var bag_search_query: String = ""
var selected_asi_attr: String = "might"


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

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(34, 30)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		visible = false
	)
	header.add_child(close_btn)

	tab_bar = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_bar)

	toast_lbl = Label.new()
	toast_lbl.visible = false
	toast_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.65))
	toast_lbl.add_theme_font_size_override("font_size", 12)
	root_v.add_child(toast_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 10)
	scroll.add_child(content_box)

	GameBridge.level_up_options_received.connect(func(_opts: Dictionary) -> void:
		if visible and current_mode == "level_up":
			_render_level_up()
	)
	GameBridge.state_updated.connect(func(_st: Dictionary, _wp: Dictionary) -> void:
		if visible:
			refresh()
	)


func open_mode(mode: String) -> void:
	if mode == "api_key":
		current_mode = "settings"
		current_settings_tab = "ai"
	else:
		current_mode = mode
	toast_lbl.visible = false
	visible = true
	AudioManager.play_sfx("SFX_UiClick")
	if current_mode == "level_up":
		GameBridge.send_action("get_level_up_options", {}, false)
	refresh()


func show_toast(msg: String, is_err: bool = false) -> void:
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", Color(0.96, 0.45, 0.45) if is_err else Color(0.45, 0.92, 0.65))
	toast_lbl.visible = not msg.is_empty()


func refresh() -> void:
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
		"map":
			_render_map()
		"saves":
			_render_saves()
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

	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 6)
	hdr_row.add_child(btn_col)
	if GameBridge.active_entity_id in GameBridge.level_up_ready_ids:
		var lu_btn := Button.new()
		lu_btn.text = "▲ Level Up!"
		UIStyle.style_button_gold(lu_btn)
		lu_btn.pressed.connect(func() -> void: open_mode("level_up"))
		btn_col.add_child(lu_btn)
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
		var mod := floori((int(attrs.get(ak, 10)) - 10) / 2.0)
		var b := Button.new()
		b.text = "%s (%s%d)" % [sk_name, "+" if mod >= 0 else "", mod]
		b.pressed.connect(func() -> void: GameBridge.send_action("skill_check", {"skill": sk_name}, false))
		skills_flow.add_child(b)
	content_box.add_child(skills_flow)


func _render_sheet_abilities(h: Dictionary) -> void:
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
	_add_section_label("Equipped Paperdoll (5 Slots)")
	var eq: Dictionary = h.get("equipment", {})
	var paper_grid := GridContainer.new()
	paper_grid.columns = 2
	paper_grid.add_theme_constant_override("h_separation", 10)
	paper_grid.add_theme_constant_override("v_separation", 8)
	content_box.add_child(paper_grid)

	for slot_info in [
		["mainHand", "Main Hand"],
		["offHand", "Off Hand"],
		["armor", "Armor"],
		["head", "Headgear"],
		["accessory", "Accessory"],
	]:
		var slot_key: String = slot_info[0]
		var slot_label: String = slot_info[1]
		var item_obj: Variant = eq.get(slot_key, null)
		var rarity := str(item_obj.get("rarity", "common")) if typeof(item_obj) == TYPE_DICTIONARY else "common"
		var b_col := UIStyle.rarity_color(rarity) if typeof(item_obj) == TYPE_DICTIONARY and not item_obj.is_empty() else UIStyle.GOLD_DIM
		var slot_card := _make_card_box(b_col, UIStyle.OBSIDIAN_DEEP)
		slot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		slot_card.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if typeof(item_obj) == TYPE_DICTIONARY and not item_obj.is_empty():
			lbl.text = "%s\n%s" % [slot_label.to_upper(), str(item_obj.get("name", "Equipped Item"))]
			row.add_child(lbl)
			var ubtn := Button.new()
			ubtn.text = "Unequip"
			ubtn.pressed.connect(func() -> void: GameBridge.send_action("unequip", {"slot": slot_key}, false))
			row.add_child(ubtn)
		else:
			lbl.text = "%s\n— Empty Slot —" % slot_label.to_upper()
			lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
			row.add_child(lbl)
		paper_grid.add_child(slot_card)

	_add_section_label("Party Pack Quick-Equip")
	_render_inventory_rows()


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
		var qty := int(it.get("qty", 1))
		var rarity := str(it.get("rarity", "common"))
		var item_card := _make_card_box(UIStyle.rarity_color(rarity))
		var row := HBoxContainer.new()
		item_card.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (x%d) — %s" % [iname, qty, desc]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var eq_btn := Button.new()
		eq_btn.text = "Equip"
		eq_btn.pressed.connect(func() -> void: GameBridge.send_action("equip", {"itemName": iname}, false))
		row.add_child(eq_btn)

		var use_btn := Button.new()
		use_btn.text = "Use"
		UIStyle.style_button_emerald(use_btn)
		use_btn.pressed.connect(func() -> void: GameBridge.send_action("use_item", {"itemName": iname}, false))
		row.add_child(use_btn)
		content_box.add_child(item_card)
	if shown == 0:
		var none_l := Label.new()
		none_l.text = "No matching items."
		none_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		content_box.add_child(none_l)


func _render_journal() -> void:
	title_lbl.text = "ADVENTURE JOURNAL"
	tab_bar.visible = true
	for t in [["quests", "Quests"], ["npcs", "NPCs"], ["lore", "Lore"], ["zones", "Zones"]]:
		var tk: String = t[0]
		_add_tab_button(tk, t[1], current_journal_tab == tk, func() -> void:
			current_journal_tab = tk
			refresh()
		)

	if current_journal_tab == "quests":
		var qs: Variant = GameBridge.game_state.get("quests", [])
		if typeof(qs) != TYPE_ARRAY or qs.is_empty():
			_add_section_label("No active quests recorded yet.")
		else:
			for q in qs:
				if typeof(q) == TYPE_DICTIONARY:
					var qcard := _make_card_box(UIStyle.GOLD_BORDER)
					var l := Label.new()
					l.text = "[%s]  %s\n%s" % [str(q.get("status", "active")).to_upper(), str(q.get("title", "Quest")), str(q.get("summary", ""))]
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					qcard.add_child(l)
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
		var lore_arr: Variant = GameBridge.game_state.get("lore", GameBridge.game_state.get("worldLore", []))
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
	elif current_journal_tab == "zones":
		_render_map_rows()


func _render_camp_roster() -> void:
	title_lbl.text = "CAMP & PARTY ROSTER"
	_add_section_label("Active Adventuring Party")
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	for eid in ents.keys():
		var e: Dictionary = ents[eid]
		if str(e.get("faction", "")) != "party":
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
		var appr := int(e.get("approval", 55))
		info_v.add_child(UIStyle.make_hp_bar(appr, 100, Color(0.28, 0.72, 0.92), 8, ""))
		row.add_child(info_v)

		var btn := Button.new()
		btn.text = "Send to Camp"
		var cid := str(eid)
		btn.pressed.connect(func() -> void: GameBridge.send_action("send_to_camp", {"memberId": cid}, false))
		row.add_child(btn)
		content_box.add_child(pcard)

	_add_section_label("Bench Companions in Camp")
	var bench: Variant = GameBridge.game_state.get("campRoster", [])
	if typeof(bench) != TYPE_ARRAY or bench.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No companions currently resting at camp."
		empty_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		content_box.add_child(empty_l)
	else:
		for m in bench:
			if typeof(m) != TYPE_DICTIONARY:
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
			UIStyle.style_button_gold(btn)
			var cid := str(m.get("id", ""))
			btn.pressed.connect(func() -> void: GameBridge.send_action("bring_to_party", {"memberId": cid}, false))
			row.add_child(btn)
			content_box.add_child(bcard)


func _render_level_up() -> void:
	title_lbl.text = "★ HERO ADVANCEMENT"
	var opts := GameBridge.last_level_up_options
	if opts.is_empty():
		_add_section_label("Summoning advancement options from rules engine...")
		return
	var next_lv := int(opts.get("nextLevel", 2))
	var hp_gain := int(opts.get("hpGain", 6))
	_add_section_label("Advancing to Level %d (+%d Max HP)" % [next_lv, hp_gain])

	var asi_row := HFlowContainer.new()
	asi_row.add_theme_constant_override("h_separation", 8)
	for ak: String in ["might", "agility", "resilience", "intellect", "awareness", "presence"]:
		var ab := Button.new()
		ab.text = "+2 %s" % ak.capitalize()
		if selected_asi_attr == ak:
			UIStyle.style_button_gold(ab)
		var ak_copy := ak
		ab.pressed.connect(func() -> void:
			selected_asi_attr = ak_copy
			refresh()
		)
		asi_row.add_child(ab)
	content_box.add_child(asi_row)

	var btn := Button.new()
	btn.text = "✦ Confirm Level %d (+2 %s)" % [next_lv, selected_asi_attr.capitalize()]
	UIStyle.style_button_primary_crimson(btn)
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(func() -> void:
		GameBridge.send_action("level_up", {"heroId": GameBridge.active_entity_id, "asiChoices": [selected_asi_attr, selected_asi_attr]}, false)
		visible = false
	)
	content_box.add_child(btn)


func _render_map() -> void:
	title_lbl.text = "WORLD ATLAS & EXPLORED REALMS"
	_render_map_rows()


func _render_map_rows() -> void:
	var zones: Variant = GameBridge.game_state.get("exploredZones", GameBridge.game_state.get("zones", {}))
	var cur_id := str(GameBridge.game_state.get("scene", {}).get("id", ""))
	if typeof(zones) == TYPE_DICTIONARY and not zones.is_empty():
		for zid in zones.keys():
			var z: Dictionary = zones[zid]
			var is_cur := (str(zid) == cur_id)
			var zcard := _make_card_box(UIStyle.GOLD_LIGHT if is_cur else UIStyle.GOLD_DIM)
			var l := Label.new()
			var prefix := "★ [CURRENT REALM] " if is_cur else "◆ "
			l.text = "%s%s  (%s)\n%s" % [prefix, str(z.get("name", zid)), str(z.get("theme", "")).capitalize(), str(z.get("summary", ""))]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			zcard.add_child(l)
			content_box.add_child(zcard)
	else:
		var s: Dictionary = GameBridge.game_state.get("scene", {})
		var zcard := _make_card_box(UIStyle.GOLD_LIGHT)
		var l := Label.new()
		l.text = "★ [CURRENT REALM] %s (%s)" % [str(s.get("name", "Realm")), str(s.get("theme", "crypt")).capitalize()]
		zcard.add_child(l)
		content_box.add_child(zcard)


func _render_saves() -> void:
	title_lbl.text = "SAVED ADVENTURES"
	for slot_info in GameBridge.list_save_slots():
		var idx: int = int(slot_info.get("slot", 1))
		var is_empty := bool(slot_info.get("empty", true))
		var scard := _make_card_box(UIStyle.GOLD_DIM if is_empty else UIStyle.GOLD_BORDER)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		scard.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_empty:
			lbl.text = "Slot %d — Empty Chronicle" % idx
			lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		else:
			lbl.text = "Slot %d — %s (%s)\nSaved %s" % [idx, str(slot_info.get("zone", "")), str(slot_info.get("leader", "")), str(slot_info.get("savedAt", ""))]
		row.add_child(lbl)

		var save_btn := Button.new()
		save_btn.text = "Save Here"
		save_btn.disabled = GameBridge.game_state.is_empty()
		save_btn.pressed.connect(func() -> void:
			GameBridge.save_to_slot(idx)
			show_toast("Saved chronicle to Slot %d." % idx)
			refresh()
		)
		row.add_child(save_btn)

		var load_btn := Button.new()
		load_btn.text = "Load"
		load_btn.disabled = is_empty
		if not is_empty:
			UIStyle.style_button_gold(load_btn)
		load_btn.pressed.connect(func() -> void:
			GameBridge.load_from_slot(idx)
			visible = false
		)
		row.add_child(load_btn)
		content_box.add_child(scard)


func _render_settings() -> void:
	title_lbl.text = "SETTINGS & FREE GEMINI API KEY"
	tab_bar.visible = true
	for t in [["ai", "AI & API Key"], ["audio", "Audio & Voice"], ["graphics", "Graphics & World"]]:
		var tk: String = t[0]
		_add_tab_button(tk, t[1], current_settings_tab == tk, func() -> void:
			current_settings_tab = tk
			refresh()
		)

	match current_settings_tab:
		"ai":
			var status_c := _make_card_box(Color(0.24, 0.80, 0.48, 0.70) if GameBridge.server_online else Color(0.90, 0.32, 0.32, 0.70))
			var st_lbl := Label.new()
			st_lbl.text = "● Backend Server (:8787) Connected — Gemini AI DM Ready" if GameBridge.server_online else "● Backend Server Offline — Run npm run dev:server in Infinity_World_Go"
			status_c.add_child(st_lbl)
			content_box.add_child(status_c)

			var guide_c := _make_card_box(UIStyle.GOLD_BORDER)
			var gv := VBoxContainer.new()
			gv.add_theme_constant_override("separation", 8)
			guide_c.add_child(gv)

			var gtitle := Label.new()
			gtitle.text = "HOW TO GET A FREE GOOGLE GEMINI API KEY ($0)"
			UIStyle.apply_cinzel_heading(gtitle, 14, UIStyle.GOLD_LIGHT)
			gv.add_child(gtitle)

			var steps := Label.new()
			steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			steps.text = "1. Click 'Open Google AI Studio' below and sign in with any Google account.\n2. Click 'Create API Key' (no credit card required on the free tier).\n3. Paste your AIza... key below and click 'Save & Test Key'."
			gv.add_child(steps)

			var aistudio_btn := Button.new()
			aistudio_btn.text = "↗ Open Google AI Studio (Free API Key)"
			UIStyle.style_button_arcane(aistudio_btn)
			aistudio_btn.pressed.connect(func() -> void: OS.shell_open("https://aistudio.google.com/apikey"))
			gv.add_child(aistudio_btn)

			var krow := HBoxContainer.new()
			krow.add_theme_constant_override("separation", 8)
			var key_le := LineEdit.new()
			key_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			key_le.placeholder_text = "Paste your free Gemini API key (AIza...)"
			key_le.secret = true
			key_le.text = GameBridge.gemini_api_key
			krow.add_child(key_le)

			var save_k := Button.new()
			save_k.text = "✦ Save & Test Key"
			UIStyle.style_button_primary_crimson(save_k)
			save_k.pressed.connect(func() -> void:
				show_toast("Testing connection with AI DM server...")
				GameBridge.save_gemini_api_key(key_le.text, func(ok: bool, _d: Dictionary) -> void:
					show_toast("Gemini API key saved and verified!" if ok else "Could not reach backend (:8787).", not ok)
				)
			)
			krow.add_child(save_k)
			gv.add_child(krow)
			content_box.add_child(guide_c)

		"audio":
			var ac := _make_card_box(UIStyle.GOLD_BORDER)
			var av := VBoxContainer.new()
			av.add_theme_constant_override("separation", 10)
			ac.add_child(av)

			var toggle_row := HBoxContainer.new()
			toggle_row.add_theme_constant_override("separation", 10)
			var mus_btn := Button.new()
			mus_btn.text = "Music: ON" if AudioManager.music_enabled else "Music: OFF"
			mus_btn.pressed.connect(func() -> void:
				AudioManager.set_music_enabled(not AudioManager.music_enabled)
				GameBridge.save_config()
				refresh()
			)
			toggle_row.add_child(mus_btn)

			var vox_btn := Button.new()
			vox_btn.text = "Neural Voice: ON" if AudioManager.voice_enabled else "Neural Voice: OFF"
			vox_btn.pressed.connect(func() -> void:
				AudioManager.set_voice_enabled(not AudioManager.voice_enabled)
				GameBridge.save_config()
				refresh()
			)
			toggle_row.add_child(vox_btn)

			var test_v := Button.new()
			test_v.text = "♪ Test Narrator Voice"
			UIStyle.style_button_gold(test_v)
			test_v.pressed.connect(func() -> void:
				GameBridge.request_tts("A chill draft whispers across the crypt stones. Adventure awaits.")
			)
			toggle_row.add_child(test_v)
			av.add_child(toggle_row)

			for sspec in [
				["Music Volume", AudioManager.music_volume, "music"],
				["SFX Volume", AudioManager.sfx_volume, "sfx"],
				["Narrator Voice Volume", AudioManager.voice_volume, "voice"],
			]:
				var srow := HBoxContainer.new()
				var sl := Label.new()
				sl.text = sspec[0]
				sl.custom_minimum_size = Vector2(180, 0)
				srow.add_child(sl)
				var slider := HSlider.new()
				slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				slider.min_value = 0.0
				slider.max_value = 1.0
				slider.step = 0.05
				slider.value = float(sspec[1])
				var which: String = sspec[2]
				slider.value_changed.connect(func(nv: float) -> void:
					AudioManager.set_volumes(
						nv if which == "music" else AudioManager.music_volume,
						nv if which == "sfx" else AudioManager.sfx_volume,
						nv if which == "voice" else AudioManager.voice_volume
					)
					GameBridge.save_config()
				)
				srow.add_child(slider)
				av.add_child(srow)

			var persona_row := HBoxContainer.new()
			var pl := Label.new()
			pl.text = "Narrator Persona"
			pl.custom_minimum_size = Vector2(180, 0)
			persona_row.add_child(pl)
			var opt := OptionButton.new()
			var voices := ["onyx", "fable", "echo", "nova", "alloy", "shimmer"]
			for i in range(voices.size()):
				opt.add_item(voices[i].capitalize())
				if voices[i] == GameBridge.selected_tts_voice:
					opt.select(i)
			opt.item_selected.connect(func(idx: int) -> void:
				GameBridge.selected_tts_voice = voices[idx]
				GameBridge.save_config()
			)
			persona_row.add_child(opt)
			av.add_child(persona_row)
			content_box.add_child(ac)

		"graphics":
			var gc := _make_card_box(UIStyle.GOLD_BORDER)
			var gv := VBoxContainer.new()
			gv.add_theme_constant_override("separation", 8)
			gc.add_child(gv)

			for gspec in [
				["Atmospheric Glow & Bloom", GameBridge.graphics_bloom, "bloom"],
				["Volumetric Crypt Fog", GameBridge.graphics_fog, "fog"],
				["Real-Time Directional Shadows", GameBridge.graphics_shadows, "shadows"],
			]:
				var cb := CheckButton.new()
				cb.text = gspec[0]
				cb.button_pressed = bool(gspec[1])
				var gk: String = gspec[2]
				cb.toggled.connect(func(on: bool) -> void:
					if gk == "bloom":
						GameBridge.graphics_bloom = on
					elif gk == "fog":
						GameBridge.graphics_fog = on
					elif gk == "shadows":
						GameBridge.graphics_shadows = on
					GameBridge.save_config()
					graphics_changed.emit(GameBridge.graphics_bloom, GameBridge.graphics_fog, GameBridge.graphics_shadows)
				)
				gv.add_child(cb)
			content_box.add_child(gc)


func _render_codex() -> void:
	title_lbl.text = "ADVENTURER'S RULES CODEX"
	for entry in [
		["TACTICAL COMBAT ECONOMY", "Each turn in combat grants 1 Action (Attack, Cast, Dash, Disengage, Dodge), 1 Bonus Action (Second Wind, Bardic Inspiration, Shove), and Movement (usually 30 ft / 6 tiles). Hover any tile for A* path & hit-chance previews."],
		["SKILL CHECKS & ADVANTAGE", "Use the Skills & Saves tab on the ActionBar — or describe any creative action to the AI Dungeon Master — to trigger real d20 + Modifier rolls against dynamic Difficulty Classes. Heroic Inspiration lets you reroll any failed d20."],
		["ELEMENTAL SURFACES", "Fire scorches on entry, Oil ignites violently, Water conducts Lightning spells, and Blessed ground restores vitality. Watch tactical path warnings before stepping through hazards."],
		["CAMERA & QUICK HOTKEYS", "WASD / Arrow Keys: Pan camera  |  Q / E or Right-Drag: Orbit  |  Wheel: Zoom  |  Right-Click Unit/Prop: Quick Context Menu  |  [C] Sheet  [I] Bag  [J] Journal  [M] World Map."],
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
