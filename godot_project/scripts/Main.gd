extends Node3D

@onready var scene_builder: SceneBuilder = $SceneBuilder
@onready var tactical_cam: TacticalCamera = $TacticalCamera
@onready var hero_studio: HeroStudioModal = $CanvasLayer/HeroStudioOverlay
@onready var modals_overlay: ModalsPanel = $CanvasLayer/ModalsOverlay
@onready var d20_overlay: D20Modal = $CanvasLayer/D20Overlay
@onready var quick_context_menu: PopupMenu = $CanvasLayer/QuickContextMenu

# Landing UI
@onready var landing_panel: Control = $CanvasLayer/LandingOverlay
@onready var server_badge: Label = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ServerBadge
@onready var quick_crypt_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/QuickCryptBtn
@onready var forge_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeBtn
@onready var hero_vault_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/BottomRow/HeroVaultBtn
@onready var saves_landing_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/BottomRow/SavesLandingBtn
@onready var voice_test_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/BottomRow/TestVoiceBtn
@onready var gemini_key_input: LineEdit = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/KeyRow/GeminiKeyInput
@onready var save_key_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/KeyRow/SaveKeyBtn

# In-Game HUD
@onready var game_hud: Control = $CanvasLayer/GameHud
@onready var location_lbl: Label = $CanvasLayer/GameHud/TopBar/Margin/HBox/LocationLbl
@onready var sheet_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/SheetBtn
@onready var bag_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/BagBtn
@onready var quests_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/QuestsBtn
@onready var map_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/MapBtn
@onready var roster_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/RosterBtn
@onready var saves_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/SavesBtn
@onready var camp_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/CampBtn
@onready var turns_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/TurnsBtn
@onready var music_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/MusicBtn
@onready var voice_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/VoiceBtn
@onready var menu_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/MenuBtn

@onready var initiative_bar: PanelContainer = $CanvasLayer/GameHud/InitiativeBar
@onready var init_hbox: HBoxContainer = $CanvasLayer/GameHud/InitiativeBar/Margin/HBox
@onready var party_list: VBoxContainer = $CanvasLayer/GameHud/LeftRoster/Margin/Scroll/PartyVBox
@onready var hover_hud_panel: PanelContainer = $CanvasLayer/GameHud/HoverHudPanel
@onready var hover_hud_lbl: RichTextLabel = $CanvasLayer/GameHud/HoverHudPanel/Margin/HoverLbl

@onready var all_tab_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/FilterRow/AllTab
@onready var story_tab_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/FilterRow/StoryTab
@onready var combat_tab_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/FilterRow/CombatTab
@onready var log_text: RichTextLabel = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/LogText
@onready var quick_chips_row: HFlowContainer = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/QuickChipsRow
@onready var dm_input: LineEdit = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/PromptRow/DmInput
@onready var send_dm_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/DmColumn/PromptRow/SendDmBtn

@onready var hero_portrait: TextureRect = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/HeroSummaryRow/HeroPortrait
@onready var hero_name_lbl: Label = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/HeroSummaryRow/HeroNameLbl
@onready var level_up_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/HeroSummaryRow/LevelUpBtn
@onready var action_badge: Label = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/ResourceRow/ActionBadge
@onready var bonus_badge: Label = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/ResourceRow/BonusBadge
@onready var move_badge: Label = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/ResourceRow/MoveBadge
@onready var action_rest_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/ActionRow/ActionRest
@onready var abilities_flow: HFlowContainer = $CanvasLayer/GameHud/BottomDock/Margin/SplitHBox/HeroColumn/AbilitiesFlow

var is_autotest: bool = false
var log_filter: String = "all"
var log_entries: Array[Dictionary] = []
var context_target_eid: String = ""
var context_target_it: String = ""
var flee_dialog: ConfirmationDialog


func _ready() -> void:
	is_autotest = "--iw-autotest" in OS.get_cmdline_user_args()

	gemini_key_input.text = GameBridge.gemini_api_key
	game_hud.visible = false
	hover_hud_panel.visible = false

	# Flee confirmation dialog
	flee_dialog = ConfirmationDialog.new()
	flee_dialog.title = "Attempt Combat Escape?"
	flee_dialog.ok_button_text = "Flee Combat"
	flee_dialog.confirmed.connect(func() -> void: GameBridge.send_action("flee", {}, true))
	$CanvasLayer.add_child(flee_dialog)

	# Quick Context Menu
	quick_context_menu.id_pressed.connect(_on_context_menu_selected)

	# Live 3D crypt diorama behind landing screen
	var diorama_focus := scene_builder.build_landing_diorama()
	tactical_cam.snap_world_point(diorama_focus)
	tactical_cam.distance = 8.8
	tactical_cam.orbit_demo_mode = true

	# Landing buttons
	quick_crypt_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.quick_start_crypt()
	)
	forge_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		hero_studio.open_studio()
	)
	hero_vault_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		hero_studio.open_studio()
	)
	saves_landing_btn.pressed.connect(func() -> void:
		modals_overlay.open_mode("saves")
	)
	save_key_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.save_gemini_api_key(gemini_key_input.text)
	)
	voice_test_btn.pressed.connect(func() -> void:
		GameBridge.request_tts("A chill draft whispers across the crypt stones. Adventure awaits.")
	)

	# Top bar modals & controls
	sheet_btn.pressed.connect(func() -> void: modals_overlay.open_mode("sheet"))
	bag_btn.pressed.connect(func() -> void: modals_overlay.open_mode("bag"))
	quests_btn.pressed.connect(func() -> void: modals_overlay.open_mode("journal"))
	map_btn.pressed.connect(func() -> void: modals_overlay.open_mode("map"))
	roster_btn.pressed.connect(func() -> void: modals_overlay.open_mode("camp_roster"))
	saves_btn.pressed.connect(func() -> void: modals_overlay.open_mode("saves"))
	level_up_btn.pressed.connect(func() -> void: modals_overlay.open_mode("level_up"))

	camp_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
		GameBridge.send_action("leave_camp" if is_camp else "enter_camp")
	)
	turns_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))
		GameBridge.send_action("end_turn" if in_combat else "toggle_turn_based", {}, false)
	)
	action_rest_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
		GameBridge.send_action("long_rest" if is_camp else "short_rest")
	)
	music_btn.pressed.connect(func() -> void:
		AudioManager.set_music_enabled(not AudioManager.music_enabled)
		music_btn.text = "Music: ON" if AudioManager.music_enabled else "Music: OFF"
		GameBridge.save_config()
	)
	voice_btn.pressed.connect(func() -> void:
		AudioManager.set_voice_enabled(not AudioManager.voice_enabled)
		voice_btn.text = "Voice: ON" if AudioManager.voice_enabled else "Voice: OFF"
		GameBridge.save_config()
	)
	menu_btn.pressed.connect(func() -> void:
		game_hud.visible = false
		hover_hud_panel.visible = false
		landing_panel.visible = true
		tactical_cam.render_path_breadcrumbs([], false)
		var focus_p := scene_builder.build_landing_diorama()
		tactical_cam.snap_world_point(focus_p)
		tactical_cam.distance = 8.8
		tactical_cam.orbit_demo_mode = true
		AudioManager.play_music_for_context("main")
	)

	all_tab_btn.pressed.connect(func() -> void: _set_log_filter("all"))
	story_tab_btn.pressed.connect(func() -> void: _set_log_filter("story"))
	combat_tab_btn.pressed.connect(func() -> void: _set_log_filter("combat"))

	send_dm_btn.pressed.connect(_submit_dm_prompt)
	dm_input.text_submitted.connect(func(_t: String) -> void: _submit_dm_prompt())

	for btn_info in [
		["ActionAttack", "attack"],
		["ActionSpell", "cast"],
		["ActionInspect", "inspect"],
		["ActionInteract", "interact"],
		["ActionParley", "parley"],
	]:
		var btn := game_hud.find_child(btn_info[0], true, false) as Button
		if btn:
			var mode_str: String = btn_info[1]
			btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("SFX_UiClick")
				GameBridge.pending_action = mode_str
				_append_log("system", "[color=#d4af37][Mode][/color] Click a target for [b]%s[/b]." % mode_str.capitalize())
			)

	# Scene & Camera links
	scene_builder.scene_rebuilt.connect(func(focus_pos: Vector3) -> void:
		tactical_cam.orbit_demo_mode = false
		tactical_cam.distance = 14.5
		tactical_cam.snap_world_point(focus_pos)
		tactical_cam.render_path_breadcrumbs([], false)
	)
	tactical_cam.ground_clicked.connect(_on_ground_clicked)
	tactical_cam.entity_clicked.connect(_on_entity_clicked)
	tactical_cam.interactable_clicked.connect(_on_interactable_clicked)
	tactical_cam.exit_clicked.connect(func(ex_id: String) -> void:
		GameBridge.send_action("travel_exit", {"exitId": ex_id}, true)
	)
	tactical_cam.cell_hovered.connect(_on_cell_hovered)
	tactical_cam.context_menu_requested.connect(_on_context_menu_requested)

	# Bridge signals
	GameBridge.health_checked.connect(_on_health_checked)
	GameBridge.state_updated.connect(_on_state_updated)
	GameBridge.vfx_events_received.connect(func(ft: Array, aa: Array) -> void:
		scene_builder.trigger_action_vfx(ft, aa)
	)
	GameBridge.narration_received.connect(func(txt: String) -> void:
		_append_log("story", "[color=#e5c878][Dungeon Master][/color] %s" % txt)
		_refresh_quick_chips(txt)
	)
	GameBridge.combat_line_received.connect(func(txt: String) -> void:
		_append_log("combat", "[color=#f87171][Combat][/color] %s" % txt)
	)
	GameBridge.system_message_received.connect(func(txt: String) -> void:
		_append_log("system", "[color=#94a3b8][System][/color] %s" % txt)
	)
	GameBridge.dice_roll_received.connect(func(r: Dictionary) -> void:
		d20_overlay.show_roll(r)
	)
	GameBridge.flee_assessed.connect(func(info: Dictionary) -> void:
		var dc := int(info.get("dc", 12))
		var msg := str(info.get("summary", "Attempt to disengage and flee the current encounter? (DC %d)" % dc))
		flee_dialog.dialog_text = msg
		flee_dialog.popup_centered()
	)

	AudioManager.play_music_for_context("main")
	if is_autotest:
		_run_autotest_sequence()


func _unhandled_input(event: InputEvent) -> void:
	if not game_hud.visible:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_C:
				modals_overlay.open_mode("sheet")
			KEY_I:
				modals_overlay.open_mode("bag")
			KEY_J:
				modals_overlay.open_mode("journal")
			KEY_M:
				modals_overlay.open_mode("map")
			KEY_ESCAPE:
				if d20_overlay.visible:
					d20_overlay.visible = false
				elif hero_studio.visible:
					hero_studio.close_studio()
				elif modals_overlay.visible:
					modals_overlay.visible = false


func _on_health_checked(ok: bool, _info: Dictionary) -> void:
	if ok:
		server_badge.text = "• Live Gemini AI DM + Free Neural Voice Ready (:8787)"
		server_badge.modulate = Color(0.45, 0.90, 0.62)
	else:
		server_badge.text = "• Backend Server Offline — Run npm run dev:server (:8787)"
		server_badge.modulate = Color(0.95, 0.45, 0.45)


func _on_state_updated(state: Dictionary, walked_paths: Dictionary) -> void:
	landing_panel.visible = false
	hero_studio.visible = false
	tactical_cam.orbit_demo_mode = false
	game_hud.visible = true

	scene_builder.apply_game_state(state, walked_paths, GameBridge.active_entity_id)

	var scene: Dictionary = state.get("scene", {})
	var is_camp := bool(scene.get("isCamp", false))
	var gold := int(state.get("gold", 50))
	var insp := int(state.get("heroicInspiration", 0))
	var loc_name := str(scene.get("name", "Unknown Realm")).to_upper()
	var theme := str(scene.get("theme", "crypt")).to_upper()
	location_lbl.text = "%s · %s (%dx%d)   |   %d GP · ★ %d Insp" % [
		loc_name, theme, int(scene.get("width", 18)), int(scene.get("depth", 18)), gold, insp
	]
	camp_btn.text = "Leave Camp" if is_camp else "Camp"
	action_rest_btn.text = "Long Rest" if is_camp else "Short Rest"

	var in_combat := bool(state.get("combat", {}).get("active", false))
	turns_btn.text = "End Turn" if in_combat else "Turns"
	_rebuild_initiative_bar(state, in_combat)
	_rebuild_roster(state, is_camp)
	_rebuild_hero_dock(state)

	# Sync latest DM log if chip bar is currently empty
	if quick_chips_row.get_child_count() == 0:
		var logs: Variant = state.get("logs", [])
		if typeof(logs) == TYPE_ARRAY and not logs.is_empty():
			for i in range(logs.size() - 1, -1, -1):
				var item: Variant = logs[i]
				if typeof(item) == TYPE_DICTIONARY and str(item.get("kind", "")) == "dm":
					_refresh_quick_chips(str(item.get("text", "")))
					break


func _rebuild_initiative_bar(state: Dictionary, in_combat: bool) -> void:
	initiative_bar.visible = in_combat
	for c in init_hbox.get_children():
		c.queue_free()
	if not in_combat:
		return
	var combat: Dictionary = state.get("combat", {})
	var order: Variant = combat.get("order", [])
	var turn_idx := int(combat.get("turnIndex", 0))
	var entities: Dictionary = state.get("entities", {})
	if typeof(order) == TYPE_ARRAY:
		for i in range(order.size()):
			var eid := str(order[i])
			var ent: Dictionary = entities.get(eid, {})
			var pill := Button.new()
			pill.text = str(ent.get("name", eid)).split(" ")[0]
			pill.disabled = true
			if i == turn_idx:
				pill.modulate = Color(1.0, 0.88, 0.40)
			elif str(ent.get("faction", "")) == "enemy":
				pill.modulate = Color(0.95, 0.45, 0.45)
			init_hbox.add_child(pill)

	var flee_btn := Button.new()
	flee_btn.text = "Flee"
	flee_btn.modulate = Color(0.96, 0.62, 0.42)
	flee_btn.pressed.connect(func() -> void: GameBridge.send_action("assess_flee", {}, false))
	init_hbox.add_child(flee_btn)


func _rebuild_roster(state: Dictionary, is_camp: bool) -> void:
	for c in party_list.get_children():
		c.queue_free()

	var entities: Dictionary = state.get("entities", {})
	for eid_v: Variant in entities.keys():
		var eid := str(eid_v)
		var ent: Dictionary = entities[eid]
		var faction := str(ent.get("faction", ""))
		if is_camp and faction != "party":
			continue

		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 44)
		var hp := int(ent.get("hp", 0))
		var mhp := int(ent.get("maxHp", 10))
		var prefix := "★ " if eid == GameBridge.active_entity_id else ""
		btn.text = "%s%s\nLv %d %s · HP %d/%d" % [
			prefix, str(ent.get("name", "Unit")), int(ent.get("level", 1)),
			faction.capitalize(), hp, mhp
		]

		var portrait_key := _guess_portrait_key(ent)
		var p_path := "res://assets/portraits/T_Portrait_%s.png" % portrait_key
		if ResourceLoader.exists(p_path):
			var tex := load(p_path) as Texture2D
			if tex:
				btn.icon = tex
				btn.expand_icon = true

		btn.pressed.connect(func() -> void: _on_entity_clicked(eid))
		party_list.add_child(btn)


func _rebuild_hero_dock(state: Dictionary) -> void:
	var entities: Dictionary = state.get("entities", {})
	var ent: Dictionary = entities.get(GameBridge.active_entity_id, {})
	if ent.is_empty():
		return

	var p_key := _guess_portrait_key(ent)
	var p_path := "res://assets/portraits/T_Portrait_%s.png" % p_key
	if ResourceLoader.exists(p_path):
		hero_portrait.texture = load(p_path) as Texture2D

	hero_name_lbl.text = "%s  ·  Lv %d %s  ·  HP %d/%d  ·  AC %d" % [
		str(ent.get("name", "Hero")).to_upper(),
		int(ent.get("level", 1)),
		str(ent.get("archetype", "vanguard")).capitalize(),
		int(ent.get("hp", 10)),
		int(ent.get("maxHp", 10)),
		int(ent.get("defense", 12))
	]
	level_up_btn.visible = GameBridge.active_entity_id in GameBridge.level_up_ready_ids

	var combat: Dictionary = state.get("combat", {})
	var in_combat := bool(combat.get("active", false))
	var res_map: Dictionary = combat.get("combatantResources", {})
	var cur_res: Dictionary = res_map.get(GameBridge.active_entity_id, combat)
	var action_used := in_combat and bool(cur_res.get("actionUsed", false))
	var bonus_used := in_combat and bool(cur_res.get("bonusUsed", false))
	var move_cells := int(cur_res.get("movementLeft", ent.get("speed", 6)))

	action_badge.text = "○ ACTION USED" if action_used else "● ACTION READY"
	action_badge.modulate = Color(0.55, 0.58, 0.64) if action_used else Color(0.45, 0.90, 0.62)
	bonus_badge.text = "△ BONUS USED" if bonus_used else "▲ BONUS READY"
	bonus_badge.modulate = Color(0.55, 0.58, 0.64) if bonus_used else Color(0.96, 0.72, 0.34)
	if in_combat:
		move_badge.text = "→ %d FT" % (move_cells * 5)
	else:
		move_badge.text = "→ FREE MOVE (%d FT)" % (int(ent.get("speed", 6)) * 5)

	for c in abilities_flow.get_children():
		c.queue_free()
	var abils: Variant = ent.get("abilities", [])
	if typeof(abils) == TYPE_ARRAY:
		for ab_id_v in abils:
			var ab_id := str(ab_id_v)
			if ab_id == "basic_attack":
				continue
			var btn := Button.new()
			btn.text = ab_id.replace("_", " ").capitalize()
			btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("SFX_UiClick")
				if ab_id in ["second_wind", "dash", "dodge", "bardic_inspiration"]:
					GameBridge.send_action("ability", {"abilityId": ab_id, "targetId": GameBridge.active_entity_id}, true)
				else:
					GameBridge.pending_action = "ability"
					GameBridge.pending_ability_id = ab_id
					_append_log("system", "[color=#d4af37][Ability][/color] Click a target for [b]%s[/b]." % btn.text)
			)
			abilities_flow.add_child(btn)


func _on_cell_hovered(cx: int, cz: int) -> void:
	if not game_hud.visible or GameBridge.game_state.is_empty():
		return
	var scene: Dictionary = GameBridge.game_state.get("scene", {})
	var w := int(scene.get("width", 18))
	var d := int(scene.get("depth", 18))
	if cx < 0 or cz < 0 or cx >= w or cz >= d:
		hover_hud_panel.visible = false
		tactical_cam.render_path_breadcrumbs([], false)
		return
	GameBridge.query_tactical(cx, cz, func(data: Dictionary) -> void:
		if not game_hud.visible:
			return
		var path_arr: Variant = data.get("path", [])
		var surf_warn := str(data.get("surfaceWarning", ""))
		if typeof(path_arr) == TYPE_ARRAY:
			tactical_cam.render_path_breadcrumbs(path_arr, not surf_warn.is_empty())
		var lines: Array[String] = []
		var prev: Variant = data.get("hoverPreview", null)
		if typeof(prev) == TYPE_DICTIONARY and not prev.is_empty():
			var hpct := int(prev.get("hitChancePct", 0))
			var dmg := str(prev.get("estimatedDamage", ""))
			lines.append("[b][color=#f3d678]%s[/color][/b]" % str(prev.get("targetName", "Target")))
			lines.append("%s · [color=#4ade80]%d%% HIT[/color] (%s DMG)" % [str(prev.get("abilityName", "Attack")), hpct, dmg])
			if bool(prev.get("blocked", false)):
				lines.append("[color=#f87171]%s[/color]" % str(prev.get("blockedReason", "Out of range")))
		else:
			var dist_ft := int(data.get("distFt", 0))
			lines.append("[color=#94a3b8]Tile (%d, %d) · %d ft[/color]" % [cx, cz, dist_ft])
		if not surf_warn.is_empty():
			lines.append("[color=#fb923c]⚠ %s[/color]" % surf_warn)
		hover_hud_lbl.text = "\n".join(lines)
		hover_hud_panel.visible = not lines.is_empty()
	)


func _on_context_menu_requested(screen_pos: Vector2, eid: String, it_id: String) -> void:
	context_target_eid = eid
	context_target_it = it_id
	quick_context_menu.clear()
	if not eid.is_empty():
		var ents: Dictionary = GameBridge.game_state.get("entities", {})
		var e: Dictionary = ents.get(eid, {})
		var ename := str(e.get("name", "Unit"))
		quick_context_menu.add_item("Attack %s" % ename, 1)
		quick_context_menu.add_item("Parley with %s" % ename, 2)
		quick_context_menu.add_item("Inspect %s" % ename, 3)
	elif not it_id.is_empty():
		quick_context_menu.add_item("Interact / Examine", 4)
		quick_context_menu.add_item("Inspect Closely (AI DM)", 5)
	if quick_context_menu.item_count > 0:
		quick_context_menu.position = Vector2i(screen_pos)
		quick_context_menu.popup()


func _on_context_menu_selected(id: int) -> void:
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	var ename := str(ents.get(context_target_eid, {}).get("name", context_target_eid))
	match id:
		1:
			GameBridge.send_action("attack", {"targetId": context_target_eid}, true)
		2:
			GameBridge.send_dm_chat("Parley with %s." % ename, "action")
		3:
			GameBridge.send_dm_chat("Inspect %s closely for weaknesses or clues." % ename, "action")
		4:
			GameBridge.send_action("interact", {"interactableId": context_target_it}, true)
		5:
			GameBridge.send_dm_chat("Inspect the object %s closely." % context_target_it, "action")


func _refresh_quick_chips(text: String) -> void:
	for c in quick_chips_row.get_children():
		c.queue_free()
	var rx := RegEx.new()
	rx.compile("\\[([A-Za-z ]+)\\]\\*?\\*?\\s*([^\\n]+)")
	var matches := rx.search_all(text)
	var added := 0
	for m in matches:
		if added >= 3:
			break
		var tag := m.get_string(1).strip_edges()
		var desc := m.get_string(2).strip_edges().trim_prefix("*").trim_suffix("*")
		if tag.is_empty() or desc.is_empty():
			continue
		var chip := Button.new()
		var short_desc := desc.substr(0, 22) + ("..." if desc.length() > 22 else "")
		chip.text = "%s: %s" % [tag, short_desc]
		chip.pressed.connect(func() -> void:
			AudioManager.play_sfx("SFX_UiClick")
			GameBridge.send_dm_chat("[%s] %s" % [tag, desc], "action")
		)
		quick_chips_row.add_child(chip)
		added += 1

	if added == 0:
		for fallback_act: String in ["Search the area carefully", "Ready weapons & scout ahead"]:
			var b := Button.new()
			b.text = fallback_act
			var act_str := fallback_act
			b.pressed.connect(func() -> void: GameBridge.send_dm_chat(act_str, "action"))
			quick_chips_row.add_child(b)


func _guess_portrait_key(ent: Dictionary) -> String:
	var s := (str(ent.get("name", "")) + " " + str(ent.get("template", "")) + " " + str(ent.get("archetype", ""))).to_lower()
	for k in [
		"brannoc_ironvow", "sable_wren", "ilyra_vey", "oswin_thale",
		"kaelan_bramblethorne", "lyra_featherquill", "malakor_the_bound",
		"master_jian", "sepulcher_lich", "mind_flayer", "skeleton_warrior",
		"vampire_spawn", "mire_hag", "goblin_raider", "abyssal_demon",
		"ancient_dragon", "beholder", "cavern_troll", "owlbear",
	]:
		if k.split("_")[0] in s:
			return k
	var arch := str(ent.get("archetype", "")).to_lower()
	var arch_map := {
		"vanguard": "brannoc_ironvow", "shadowblade": "sable_wren",
		"arcanist": "ilyra_vey", "warden": "oswin_thale",
		"ranger": "kaelan_bramblethorne", "bard": "lyra_featherquill",
		"warlock": "malakor_the_bound", "monk": "master_jian",
	}
	if arch_map.has(arch):
		return arch_map[arch]
	return "skeleton_warrior" if str(ent.get("faction", "")) == "enemy" else "brannoc_ironvow"


func _on_ground_clicked(cx: int, cz: int) -> void:
	if GameBridge.game_state.is_empty():
		return
	GameBridge.send_action("move", {"targetX": cx, "targetZ": cz}, false)


func _on_entity_clicked(eid: String) -> void:
	var entities: Dictionary = GameBridge.game_state.get("entities", {})
	if not entities.has(eid):
		return
	var ent: Dictionary = entities[eid]
	if str(ent.get("faction", "")) == "party":
		GameBridge.active_entity_id = eid
		if scene_builder.units_by_id.has(eid):
			var u: UnitController = scene_builder.units_by_id[eid]
			if is_instance_valid(u):
				tactical_cam.focus_world_point(u.global_position)
		_on_state_updated(GameBridge.game_state, {})
		return

	if GameBridge.pending_action == "parley":
		GameBridge.pending_action = "move"
		GameBridge.send_dm_chat("Parley with %s." % str(ent.get("name", eid)), "action")
	elif GameBridge.pending_action == "inspect":
		GameBridge.pending_action = "move"
		GameBridge.send_dm_chat("Inspect %s closely." % str(ent.get("name", eid)), "action")
	elif GameBridge.pending_action == "ability" and not GameBridge.pending_ability_id.is_empty():
		var ab := GameBridge.pending_ability_id
		GameBridge.pending_ability_id = ""
		GameBridge.pending_action = "move"
		GameBridge.send_action("ability", {"abilityId": ab, "targetId": eid}, true)
	elif GameBridge.pending_action == "cast":
		GameBridge.pending_action = "move"
		GameBridge.send_action("ability", {"abilityId": "arcane_bolt", "targetId": eid}, true)
	else:
		GameBridge.pending_action = "move"
		GameBridge.send_action("attack", {"targetId": eid}, true)


func _on_interactable_clicked(it_id: String) -> void:
	GameBridge.send_action("interact", {"interactableId": it_id}, true)


func _submit_dm_prompt() -> void:
	var txt := dm_input.text.strip_edges()
	if txt.is_empty():
		return
	dm_input.text = ""
	GameBridge.send_dm_chat(txt, "action")


func _set_log_filter(f: String) -> void:
	log_filter = f
	log_text.clear()
	for entry in log_entries:
		if log_filter == "all" or entry["cat"] == log_filter:
			log_text.append_text(entry["text"] + "\n")


func _append_log(cat: String, bbcode_line: String) -> void:
	var rx_h := RegEx.new()
	rx_h.compile("(?m)^#{1,4}\\s+(.+)$")
	var formatted := rx_h.sub(bbcode_line, "[color=#f3d678][b]$1[/b][/color]", true)
	var rx_b := RegEx.new()
	rx_b.compile("\\*\\*([^*]+)\\*\\*")
	formatted = rx_b.sub(formatted, "[b]$1[/b]", true)
	formatted = formatted.replace("* ", "• ").replace("*", "")
	log_entries.append({"cat": cat, "text": formatted})
	if log_filter == "all" or cat == log_filter:
		log_text.append_text(formatted + "\n")


# ─── Automated Visual & Functional Self-Test (7 Shots) ──────────────────────
func _capture_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var repo_shot_dir := "/Users/adamdamore/Desktop/Vibes/Infinity_World_Go/autotest_screenshots"
	DirAccess.make_dir_recursive_absolute(repo_shot_dir)
	var out_path := repo_shot_dir + "/" + filename
	img.save_png(out_path)
	print("[IWAutoTest] SHOT %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _run_autotest_sequence() -> void:
	print("[IWAutoTest] START")
	await get_tree().create_timer(1.5).timeout
	await _capture_shot("autotest_01_landing.png")

	GameBridge.quick_start_crypt()
	await get_tree().create_timer(1.8).timeout

	var upright_count := 0
	var total_units := scene_builder.units_by_id.size()
	for uid_v: Variant in scene_builder.units_by_id.keys():
		var uid := str(uid_v)
		var u: UnitController = scene_builder.units_by_id[uid]
		var info := u.get_visual_bounds_summary()
		if info.get("upright", false):
			upright_count += 1
		print("[IWAutoTest] UNIT %s H=%.2fm Upright=%s" % [info.get("name", ""), info.get("height", 0.0), str(info.get("upright", false))])
	print("[IWAutoTest] AUDIT Units=%d Upright=%d" % [total_units, upright_count])
	await _capture_shot("autotest_02_playing.png")

	var entities: Dictionary = GameBridge.game_state.get("entities", {})
	if entities.has(GameBridge.active_entity_id):
		var hero: Dictionary = entities[GameBridge.active_entity_id]
		var hx := int(hero.get("x", 8))
		var hz := int(hero.get("z", 12))
		GameBridge.send_action("move", {"targetX": hx, "targetZ": maxi(2, hz - 3)}, false)
		await get_tree().create_timer(0.65).timeout
		await _capture_shot("autotest_03_midwalk.png")
		if scene_builder.units_by_id.has(GameBridge.active_entity_id):
			var u: UnitController = scene_builder.units_by_id[GameBridge.active_entity_id]
			var loc := u.get_visual_bounds_summary()
			print("[IWAutoTest] LOCOMOTION PeakSpeed=%.2f MaxJump=%.2f" % [loc.get("peak_speed", 0.0), loc.get("max_jump", 0.0)])

	await get_tree().create_timer(0.8).timeout
	GameBridge.send_action("enter_camp", {}, false)
	await get_tree().create_timer(1.3).timeout
	var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
	var camp_units := scene_builder.units_by_id.size()
	print("[IWAutoTest] CAMP_AUDIT IsCamp=%s VisibleUnits=%d CHOICE_CHIPS=%d" % [str(is_camp), camp_units, quick_chips_row.get_child_count()])
	await _capture_shot("autotest_04_camp.png")

	GameBridge.send_action("leave_camp", {}, false)
	await get_tree().create_timer(1.0).timeout
	modals_overlay.open_mode("sheet")
	await get_tree().create_timer(0.4).timeout
	await _capture_shot("autotest_05_sheet_modal.png")

	modals_overlay.visible = false
	d20_overlay.show_roll({"roller": "Brannoc Ironvow", "skill": "Perception", "die": 17, "modifier": 3, "total": 20, "dc": 14, "success": true}, true)
	await get_tree().create_timer(0.45).timeout
	await _capture_shot("autotest_06_d20_roll.png")

	d20_overlay.visible = false
	hero_studio.open_studio()
	hero_studio.select_class_by_name("Shadowblade")
	await get_tree().create_timer(0.55).timeout
	await _capture_shot("autotest_07_hero_studio.png")

	print("[IWAutoTest] COMPLETE")
	get_tree().quit(0)
