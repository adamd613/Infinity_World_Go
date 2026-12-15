extends Control
class_name ModalsPanel

var card: PanelContainer
var title_lbl: Label
var tab_bar: HBoxContainer
var content_box: VBoxContainer
var current_mode: String = ""
var current_journal_tab: String = "quests"


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.04, 0.55)
	add_child(dim)

	card = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -360
	card.offset_top = -270
	card.offset_right = 360
	card.offset_bottom = 270
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.10, 0.96)
	sb.border_color = Color(0.80, 0.65, 0.32, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	var header := HBoxContainer.new()
	root_v.add_child(header)

	title_lbl = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.54))
	title_lbl.add_theme_font_size_override("font_size", 20)
	header.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.pressed.connect(func() -> void: visible = false)
	header.add_child(close_btn)

	tab_bar = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 8)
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
	current_mode = mode
	visible = true
	AudioManager.play_sfx("SFX_UiClick")
	if mode == "level_up":
		GameBridge.send_action("get_level_up_options", {}, false)
	refresh()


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


func _active_hero() -> Dictionary:
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	return ents.get(GameBridge.active_entity_id, {})


func _add_section_label(txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", Color(0.92, 0.78, 0.42))
	l.add_theme_font_size_override("font_size", 15)
	content_box.add_child(l)


func _render_sheet() -> void:
	var h := _active_hero()
	title_lbl.text = "CHARACTER SHEET — %s" % str(h.get("name", "Hero")).to_upper()
	var arch := str(h.get("archetype", "vanguard")).capitalize()
	var race := str(h.get("raceName", h.get("race", "Human"))).capitalize()
	var info := Label.new()
	info.text = "Level %d %s %s  ·  HP %d/%d  ·  AC %d  ·  Speed %d  ·  XP %d" % [
		int(h.get("level", 1)), race, arch,
		int(h.get("hp", 10)), int(h.get("maxHp", 10)),
		int(h.get("defense", 12)), int(h.get("speed", 6)), int(h.get("xp", 0))
	]
	content_box.add_child(info)

	_add_section_label("Attributes")
	var attrs: Dictionary = h.get("attributes", {})
	var grid := HFlowContainer.new()
	for k in ["might", "agility", "resilience", "intellect", "awareness", "presence"]:
		var val := int(attrs.get(k, 10))
		var mod := floori((val - 10) / 2.0)
		var pill := Button.new()
		pill.text = "%s: %d (%s%d)" % [k.to_upper().substr(0, 3), val, "+" if mod >= 0 else "", mod]
		pill.disabled = true
		grid.add_child(pill)
	content_box.add_child(grid)

	_add_section_label("Equipment Paperdoll (5 Slots)")
	var eq: Dictionary = h.get("equipment", {})
	for slot_info in [
		["mainHand", "Main Hand"],
		["offHand", "Off Hand"],
		["armor", "Armor"],
		["head", "Headgear"],
		["accessory", "Accessory"],
	]:
		var slot_key: String = slot_info[0]
		var slot_label: String = slot_info[1]
		var row := HBoxContainer.new()
		var item_obj: Variant = eq.get(slot_key, null)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if typeof(item_obj) == TYPE_DICTIONARY and not item_obj.is_empty():
			lbl.text = "%s: %s" % [slot_label, str(item_obj.get("name", "Equipped Item"))]
			row.add_child(lbl)
			var ubtn := Button.new()
			ubtn.text = "Unequip"
			ubtn.pressed.connect(func() -> void:
				GameBridge.send_action("unequip", {"slot": slot_key}, false)
			)
			row.add_child(ubtn)
		else:
			lbl.text = "%s: — Empty —" % slot_label
			lbl.modulate = Color(0.60, 0.64, 0.72)
			row.add_child(lbl)
		content_box.add_child(row)

	_add_section_label("Roll Skill Check")
	var skills_flow := HFlowContainer.new()
	for sk: String in ["Athletics", "Stealth", "Arcana", "Perception", "Persuasion", "Investigation", "Insight", "Intimidation"]:
		var b := Button.new()
		b.text = "Roll %s" % sk
		var sk_name: String = sk
		b.pressed.connect(func() -> void:
			GameBridge.send_action("skill_check", {"skill": sk_name}, false)
		)
		skills_flow.add_child(b)
	content_box.add_child(skills_flow)


func _render_inventory() -> void:
	var h := _active_hero()
	var inv: Variant = GameBridge.game_state.get("inventory", h.get("inventory", []))
	var gold := int(GameBridge.game_state.get("gold", 50))
	title_lbl.text = "PARTY INVENTORY  ·  %d GOLD" % gold
	if typeof(inv) != TYPE_ARRAY or inv.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No items in inventory yet. Search chests, altars, and defeated foes."
		content_box.add_child(empty_l)
		return
	for it in inv:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var iname := str(it.get("name", "Item"))
		var qty := int(it.get("qty", 1))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (x%d) — %s" % [iname, qty, str(it.get("description", ""))]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var eq_btn := Button.new()
		eq_btn.text = "Equip"
		eq_btn.pressed.connect(func() -> void: GameBridge.send_action("equip", {"itemName": iname}, false))
		row.add_child(eq_btn)

		var use_btn := Button.new()
		use_btn.text = "Use"
		use_btn.pressed.connect(func() -> void: GameBridge.send_action("use_item", {"itemName": iname}, false))
		row.add_child(use_btn)
		content_box.add_child(row)


func _render_journal() -> void:
	title_lbl.text = "ADVENTURE JOURNAL"
	tab_bar.visible = true
	for t in [["quests", "Quests"], ["npcs", "NPCs"], ["lore", "Lore"], ["zones", "Zones"]]:
		var btn := Button.new()
		btn.text = t[1]
		var tk: String = t[0]
		if current_journal_tab == tk:
			btn.modulate = Color(1.0, 0.88, 0.48)
		btn.pressed.connect(func() -> void:
			current_journal_tab = tk
			refresh()
		)
		tab_bar.add_child(btn)

	if current_journal_tab == "quests":
		var qs: Variant = GameBridge.game_state.get("quests", [])
		if typeof(qs) != TYPE_ARRAY or qs.is_empty():
			_add_section_label("No active quests recorded yet.")
		else:
			for q in qs:
				if typeof(q) == TYPE_DICTIONARY:
					var l := Label.new()
					l.text = "• [%s] %s\n  %s" % [str(q.get("status", "active")).to_upper(), str(q.get("title", "Quest")), str(q.get("summary", ""))]
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					content_box.add_child(l)
	elif current_journal_tab == "npcs":
		var ents: Dictionary = GameBridge.game_state.get("entities", {})
		for eid in ents.keys():
			var e: Dictionary = ents[eid]
			if str(e.get("faction", "")) == "npc" or bool(e.get("isNpc", false)):
				var l := Label.new()
				l.text = "• %s (%s) — %s" % [str(e.get("name", "NPC")), str(e.get("disposition", "neutral")), str(e.get("description", e.get("role", "Stranger")))]
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				content_box.add_child(l)
	elif current_journal_tab == "lore":
		var lore_arr: Variant = GameBridge.game_state.get("lore", GameBridge.game_state.get("worldLore", []))
		if typeof(lore_arr) != TYPE_ARRAY or lore_arr.is_empty():
			_add_section_label("Discover ancient inscriptions and parley with locals to unlock realm lore.")
		else:
			for entry in lore_arr:
				var l := Label.new()
				l.text = "• %s" % str(entry)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				content_box.add_child(l)
	elif current_journal_tab == "zones":
		_render_map_rows()


func _render_camp_roster() -> void:
	title_lbl.text = "CAMP & PARTY ROSTER"
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	for eid in ents.keys():
		var e: Dictionary = ents[eid]
		if str(e.get("faction", "")) != "party":
			continue
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s — Lv %d %s (HP %d/%d)" % [str(e.get("name", "")), int(e.get("level", 1)), str(e.get("archetype", "")).capitalize(), int(e.get("hp", 0)), int(e.get("maxHp", 1))]
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Send to Camp"
		var cid := str(eid)
		btn.pressed.connect(func() -> void: GameBridge.send_action("send_to_camp", {"memberId": cid}, false))
		row.add_child(btn)
		content_box.add_child(row)

	_add_section_label("Bench Companions in Camp")
	var bench: Variant = GameBridge.game_state.get("campRoster", [])
	if typeof(bench) != TYPE_ARRAY or bench.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No companions currently resting at camp."
		content_box.add_child(empty_l)
	else:
		for m in bench:
			if typeof(m) != TYPE_DICTIONARY:
				continue
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s — Lv %d %s" % [str(m.get("name", "")), int(m.get("level", 1)), str(m.get("archetype", "")).capitalize()]
			row.add_child(lbl)
			var btn := Button.new()
			btn.text = "Bring to Party"
			var cid := str(m.get("id", ""))
			btn.pressed.connect(func() -> void: GameBridge.send_action("bring_to_party", {"memberId": cid}, false))
			row.add_child(btn)
			content_box.add_child(row)


func _render_level_up() -> void:
	title_lbl.text = "★ LEVEL UP HERO"
	var opts := GameBridge.last_level_up_options
	if opts.is_empty():
		_add_section_label("Loading advancement options from rules engine...")
		return
	var next_lv := int(opts.get("nextLevel", 2))
	var hp_gain := int(opts.get("hpGain", 6))
	_add_section_label("Advancing to Level %d (+%d Max HP)" % [next_lv, hp_gain])

	var btn := Button.new()
	btn.text = "Confirm Level %d Advancement (+2 Might)" % next_lv
	btn.pressed.connect(func() -> void:
		GameBridge.send_action("level_up", {"heroId": GameBridge.active_entity_id, "asiChoices": ["might", "might"]}, false)
		visible = false
	)
	content_box.add_child(btn)


func _render_map() -> void:
	title_lbl.text = "WORLD ATLAS & EXPLORED ZONES"
	_render_map_rows()


func _render_map_rows() -> void:
	var zones: Variant = GameBridge.game_state.get("exploredZones", GameBridge.game_state.get("zones", {}))
	var cur_id := str(GameBridge.game_state.get("scene", {}).get("id", ""))
	if typeof(zones) == TYPE_DICTIONARY and not zones.is_empty():
		for zid in zones.keys():
			var z: Dictionary = zones[zid]
			var marker := "★ [CURRENT] " if zid == cur_id else "• "
			var l := Label.new()
			l.text = "%s%s (%s) — %s" % [marker, str(z.get("name", zid)), str(z.get("theme", "")).capitalize(), str(z.get("summary", ""))]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			content_box.add_child(l)
	else:
		var s: Dictionary = GameBridge.game_state.get("scene", {})
		var l := Label.new()
		l.text = "★ [CURRENT] %s (%s)" % [str(s.get("name", "Realm")), str(s.get("theme", "crypt")).capitalize()]
		content_box.add_child(l)


func _render_saves() -> void:
	title_lbl.text = "SAVED ADVENTURES"
	for slot_info in GameBridge.list_save_slots():
		var idx: int = int(slot_info.get("slot", 1))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bool(slot_info.get("empty", true)):
			lbl.text = "Slot %d — Empty" % idx
		else:
			lbl.text = "Slot %d — %s (%s) · %s" % [idx, str(slot_info.get("zone", "")), str(slot_info.get("leader", "")), str(slot_info.get("savedAt", ""))]
		row.add_child(lbl)

		var save_btn := Button.new()
		save_btn.text = "Save"
		save_btn.disabled = GameBridge.game_state.is_empty()
		save_btn.pressed.connect(func() -> void:
			GameBridge.save_to_slot(idx)
			refresh()
		)
		row.add_child(save_btn)

		var load_btn := Button.new()
		load_btn.text = "Load"
		load_btn.disabled = bool(slot_info.get("empty", true))
		load_btn.pressed.connect(func() -> void:
			GameBridge.load_from_slot(idx)
			visible = false
		)
		row.add_child(load_btn)
		content_box.add_child(row)
