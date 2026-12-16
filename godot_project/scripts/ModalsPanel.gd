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
		close()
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

	GameBridge.state_updated.connect(func(_st: Dictionary, _wp: Dictionary) -> void:
		if visible:
			refresh()
	)


func close() -> void:
	UIStyle.fade_out(self)


func open_mode(mode: String) -> void:
	current_mode = mode
	toast_lbl.visible = false
	UIStyle.fade_in(self, card)
	AudioManager.play_sfx("SFX_UiClick")
	if current_mode == "level_up":
		GameBridge.last_level_up_options = {}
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
	rest_btn.text = "Long Rest" if is_camp_now else "Short Rest"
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
	_render_paperdoll(h)
	_render_inventory_rows()


const GEAR_SLOTS := [["mainHand", "Main Hand", "⚔"], ["offHand", "Off Hand", "🛡"], ["armor", "Armor", "🥋"], ["head", "Head", "⛑"], ["accessory", "Accessory", "💍"]]
const ATTR_SHORT := {"defense": "AC", "speed": "Speed", "maxHp": "Max HP", "might": "MIG", "agility": "AGI", "resilience": "RES", "intellect": "INT", "awareness": "AWA", "presence": "PRE"}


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
func _make_item_tile(item: Dictionary, empty_glyph: String, caption: String) -> Button:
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
	var g := Label.new()
	g.text = _item_glyph(item) if not item.is_empty() else empty_glyph
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.add_theme_font_size_override("font_size", 26)
	g.modulate.a = 1.0 if not item.is_empty() else 0.35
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


func _item_glyph(item: Dictionary) -> String:
	var n := str(item.get("name", "")).to_lower()
	match str(item.get("slot", "")):
		"offHand":
			return "🛡"
		"head":
			return "⛑"
		"armor":
			return "🥋"
		"accessory":
			return "💍" if ("ring" in n or "amulet" in n) else "🧣"
	match str(item.get("kind", "")):
		"weapon":
			return "🏹" if "bow" in n else ("🪄" if ("wand" in n or "staff" in n) else ("🗡" if "dagger" in n else "⚔"))
		"armor":
			return "🥋"
		"potion":
			return "🧪"
		"scroll":
			return "📜"
		"key":
			return "🗝"
		"treasure":
			return "💎"
	return "✦"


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
		var tile := _make_item_tile(item, "✦", "")
		var worn: Dictionary = worn_eq.get(str(item.get("slot", "")), {}) if typeof(worn_eq.get(str(item.get("slot", "")))) == TYPE_DICTIONARY else {}
		var usable := kind in ["potion", "scroll", "misc"]
		var equipable := item.has("slot")
		tile.tooltip_text = _item_tooltip(item, worn) + ("\n\nDouble-click to %s." % ("equip" if equipable else "use") if equipable or usable else "")
		tile.set_drag_forwarding(
			func(_at: Vector2) -> Variant:
				set_drag_preview(_make_item_tile(item, "✦", ""))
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
					l.text = "[%s]  %s\n%s" % [str(q.get("status", "active")).to_upper(), str(q.get("title", "Quest")), str(q.get("note", q.get("description", "")))]
					for objective in q.get("objectives", []):
						l.text += "\n%s %s" % ["✓" if objective.get("completed", false) else "○", objective.get("text", "")]
					if q.has("result"):
						l.text += "\n" + str(q.result)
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
	elif current_journal_tab == "zones":
		_render_map_rows()


func _render_camp_roster() -> void:
	title_lbl.text = "CAMP & PARTY ROSTER"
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
			btn.disabled = not GameBridge.game_state.scene.get("isCamp", false)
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

	# Growth: two attribute points (with a live before → after preview) or a feat.
	_add_section_label("Choose two attribute points or a feat")
	var feats: Array = opts.get("feats", [])
	var growth := OptionButton.new()
	growth.add_item("Attribute improvement")
	for feat in feats:
		growth.add_item(str(feat.name))
	content_box.add_child(growth)
	var points := HBoxContainer.new()
	content_box.add_child(points)
	var attrs := ["might", "agility", "resilience", "intellect", "awareness", "presence"]
	var preview := RichTextLabel.new()
	preview.bbcode_enabled = true
	preview.fit_content = true
	content_box.add_child(preview)
	var refresh_preview := func() -> void:
		if growth.selected > 0:
			var f: Dictionary = feats[growth.selected - 1]
			preview.text = "[color=#f2d38a]%s[/color]  %s" % [f.get("name", ""), str(f.get("effectSummary", f.get("description", "")))]
			return
		var boosts := {}
		for pick in points.get_children():
			var key := str(attrs[(pick as OptionButton).selected])
			boosts[key] = int(boosts.get(key, 0)) + 1
		var lines: Array[String] = []
		for key: String in boosts.keys():
			var before := int(hero_attrs.get(key, 10))
			var after := before + int(boosts[key])
			var m_before := floori((before - 10) / 2.0)
			var m_after := floori((after - 10) / 2.0)
			var mod_txt := ("  modifier %+d → [b][color=#86efac]%+d[/color][/b]" % [m_before, m_after]) if m_after != m_before else "  modifier stays %+d" % m_before
			lines.append("[color=#f2d38a]%s[/color]  %d → [b]%d[/b]%s" % [key.capitalize(), before, after, mod_txt])
		preview.text = "\n".join(lines)
	for i in range(2):
		var pick := OptionButton.new()
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for attr in attrs:
			pick.add_item("+1 " + str(attr).capitalize())
		pick.item_selected.connect(func(_i: int) -> void: refresh_preview.call())
		points.add_child(pick)
	growth.item_selected.connect(func(index: int) -> void:
		points.visible = index == 0
		refresh_preview.call()
	)
	refresh_preview.call()

	var btn := Button.new()
	btn.text = "Confirm Level %d" % next_lv
	UIStyle.style_button_primary_crimson(btn)
	btn.pressed.connect(func() -> void:
		if GameBridge.is_busy:
			return
		var choices := {}
		if int(chosen_sc.i) >= 0:
			choices["chosenSubclassId"] = subclasses[int(chosen_sc.i)].id
		if growth.selected > 0:
			choices["chosenFeatId"] = feats[growth.selected - 1].id
		else:
			var boosts := {}
			for pick in points.get_children():
				var key := str(attrs[(pick as OptionButton).selected])
				boosts[key] = int(boosts.get(key, 0)) + 1
			choices["attributeBoosts"] = boosts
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
		if idx == 0:
			lbl.text = "Autosave — Empty" if is_empty else lbl.text.replace("Slot 0", "Autosave")
		elif idx in GameBridge.AUTOSAVE_HISTORY:
			lbl.text = lbl.text.replace("Slot %d" % idx, "Earlier autosave")
			lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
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
		save_btn.visible = idx != 0 and not (idx in GameBridge.AUTOSAVE_HISTORY)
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
		content_box.add_child(scard)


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


func _render_settings() -> void:
	title_lbl.text = "SETTINGS"
	tab_bar.visible = true
	for t in [["ai", "AI & API Key"], ["audio", "Audio & Voice"], ["graphics", "Graphics & World"], ["access", "Accessibility"]]:
		var tk: String = t[0]
		_add_tab_button(tk, t[1], current_settings_tab == tk, func() -> void:
			current_settings_tab = tk
			refresh()
		)

	match current_settings_tab:
		"ai":
			var status_c := _make_card_box(Color(0.24, 0.80, 0.48, 0.70) if GameBridge.server_online else Color(0.90, 0.32, 0.32, 0.70))
			var st_lbl := Label.new()
			st_lbl.text = "● Local game server connected" if GameBridge.server_online else "● Reopen the game using the launcher to connect."
			status_c.add_child(st_lbl)
			content_box.add_child(status_c)

			var guide_c := _make_card_box(UIStyle.GOLD_BORDER)
			var gv := VBoxContainer.new()
			gv.add_theme_constant_override("separation", 8)
			guide_c.add_child(gv)

			var gtitle := Label.new()
			gtitle.text = "Dungeon Master"
			UIStyle.apply_cinzel_heading(gtitle, 14, UIStyle.GOLD_LIGHT)
			gv.add_child(gtitle)
			var steps := Label.new()
			steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			steps.text = "Select your narrator and enter their API key. API usage is billed separately from chat subscriptions. Leave Remember off to keep keys in memory for this session. Turning it off and saving removes stored keys."
			gv.add_child(steps)
			var provider_picker := OptionButton.new()
			var names := ["Google Gemini", "OpenAI (ChatGPT)", "Anthropic Claude"]
			for provider_name in names:
				provider_picker.add_item(provider_name)
			provider_picker.select(GameBridge.PROVIDERS.find(GameBridge.dm_provider))
			gv.add_child(provider_picker)
			var fields: Array[LineEdit] = []
			var saved_keys := [GameBridge.gemini_api_key, GameBridge.openai_api_key, GameBridge.claude_api_key]
			for i in range(names.size()):
				var row := HBoxContainer.new()
				gv.add_child(row)
				var caption := Label.new()
				caption.custom_minimum_size.x = 175
				caption.text = names[i]
				row.add_child(caption)
				var field := LineEdit.new()
				field.placeholder_text = "Paste API key"
				field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				field.secret = true
				field.text = saved_keys[i]
				row.add_child(field)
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
		"access":
			_render_accessibility()


func _render_accessibility() -> void:
	var ac := _make_card_box(UIStyle.GOLD_BORDER)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 10)
	ac.add_child(av)
	for spec: Array in [
		["Interface size", "ui_scale", [["Small", 0.9], ["Normal", 1.0], ["Large", 1.15], ["Extra large", 1.3]]],
		["Subtitle and dialogue text", "subtitle_scale", [["Normal", 1.0], ["Large", 1.2], ["Extra large", 1.4]]],
	]:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = spec[0]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var opt := OptionButton.new()
		var prop: String = spec[1]
		var choices: Array = spec[2]
		var cur: float = GameBridge.get(prop)
		for i in range(choices.size()):
			opt.add_item(str(choices[i][0]), i)
			if absf(float(choices[i][1]) - cur) < 0.01:
				opt.select(i)
		opt.item_selected.connect(func(idx: int) -> void:
			GameBridge.set(prop, float(choices[idx][1]))
			GameBridge.save_config()
			GameBridge.accessibility_changed.emit()
		)
		row.add_child(opt)
		av.add_child(row)
	for spec: Array in [
		["Show dialogue text instantly", "instant_text"],
		["Reduce camera shake and slow motion", "reduce_motion"],
		["Fast enemy turns (2x speed)", "fast_enemy_turns"],
		["Colorblind-safe colors (blue allies, orange enemies)", "colorblind_factions"],
	]:
		var cb := CheckButton.new()
		cb.text = spec[0]
		var prop: String = spec[1]
		cb.button_pressed = bool(GameBridge.get(prop))
		cb.toggled.connect(func(on: bool) -> void:
			GameBridge.set(prop, on)
			GameBridge.save_config()
			GameBridge.accessibility_changed.emit()
		)
		av.add_child(cb)
	content_box.add_child(ac)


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
			var tile := _make_item_tile(item, "✦", "")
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

