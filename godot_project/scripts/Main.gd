extends Node3D

@onready var scene_builder: SceneBuilder = $SceneBuilder
@onready var tactical_cam: TacticalCamera = $TacticalCamera

# Landing UI
@onready var landing_panel: Control = $CanvasLayer/LandingOverlay
@onready var server_badge: Label = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ServerBadge
@onready var quick_crypt_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/QuickCryptBtn
@onready var forge_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeBtn
@onready var voice_test_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/BottomRow/TestVoiceBtn
@onready var gemini_key_input: LineEdit = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/KeyRow/GeminiKeyInput
@onready var save_key_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/KeyRow/SaveKeyBtn
@onready var forge_drawer: VBoxContainer = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeDrawer
@onready var hero_name_edit: LineEdit = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeDrawer/HeroNameEdit
@onready var class_opt: OptionButton = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeDrawer/ClassRow/ClassOpt
@onready var race_opt: OptionButton = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeDrawer/ClassRow/RaceOpt
@onready var premise_edit: TextEdit = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeDrawer/PremiseEdit
@onready var begin_forge_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeDrawer/BeginForgeBtn

# In-Game HUD
@onready var game_hud: Control = $CanvasLayer/GameHud
@onready var location_lbl: Label = $CanvasLayer/GameHud/TopBar/Margin/HBox/LocationLbl
@onready var camp_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/CampBtn
@onready var rest_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/RestBtn
@onready var music_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/MusicBtn
@onready var voice_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/VoiceBtn
@onready var menu_btn: Button = $CanvasLayer/GameHud/TopBar/Margin/HBox/MenuBtn
@onready var party_list: VBoxContainer = $CanvasLayer/GameHud/LeftRoster/Margin/Scroll/PartyVBox
@onready var log_text: RichTextLabel = $CanvasLayer/GameHud/BottomDock/Margin/VBox/LogText
@onready var dm_input: LineEdit = $CanvasLayer/GameHud/BottomDock/Margin/VBox/PromptRow/DmInput
@onready var send_dm_btn: Button = $CanvasLayer/GameHud/BottomDock/Margin/VBox/PromptRow/SendDmBtn

# Dice Banner
@onready var dice_panel: PanelContainer = $CanvasLayer/DiceBanner
@onready var dice_title_lbl: Label = $CanvasLayer/DiceBanner/Margin/VBox/DiceTitle
@onready var dice_num_lbl: Label = $CanvasLayer/DiceBanner/Margin/VBox/DiceNumber
@onready var dice_detail_lbl: Label = $CanvasLayer/DiceBanner/Margin/VBox/DiceDetail
@onready var dice_close_btn: Button = $CanvasLayer/DiceBanner/Margin/VBox/DiceCloseBtn

var is_autotest: bool = false
var _last_roll_is_success: bool = true
var _dice_anim_elapsed: float = 0.0
var _dice_anim_active: bool = false
var _dice_final_num: int = 17
var _dice_next_flip: float = 0.0


func _ready() -> void:
	is_autotest = "--iw-autotest" in OS.get_cmdline_user_args()

	_populate_forge_options()
	gemini_key_input.text = GameBridge.gemini_api_key
	forge_drawer.visible = false
	game_hud.visible = false
	dice_panel.visible = false

	# Connect UI signals
	quick_crypt_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.quick_start_crypt()
	)
	forge_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		forge_drawer.visible = not forge_drawer.visible
	)
	begin_forge_btn.pressed.connect(_on_begin_forge_pressed)
	save_key_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.save_gemini_api_key(gemini_key_input.text)
	)
	voice_test_btn.pressed.connect(func() -> void:
		GameBridge.request_tts("A chill draft whispers across the crypt stones. Adventure awaits.")
	)

	camp_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
		GameBridge.send_action("leave_camp" if is_camp else "enter_camp")
	)
	rest_btn.pressed.connect(func() -> void:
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
		landing_panel.visible = true
		AudioManager.play_music_for_context("main")
	)

	send_dm_btn.pressed.connect(_submit_dm_prompt)
	dm_input.text_submitted.connect(func(_t: String) -> void: _submit_dm_prompt())
	dice_close_btn.pressed.connect(func() -> void: dice_panel.visible = false)

	# Action bar quick buttons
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
				_append_log("[color=#d4af37][Mode][/color] Click a target for [b]%s[/b]." % mode_str.capitalize())
			)

	# Camera clicks
	tactical_cam.ground_clicked.connect(_on_ground_clicked)
	tactical_cam.entity_clicked.connect(_on_entity_clicked)
	tactical_cam.interactable_clicked.connect(_on_interactable_clicked)

	# Bridge signals
	GameBridge.health_checked.connect(_on_health_checked)
	GameBridge.state_updated.connect(_on_state_updated)
	GameBridge.narration_received.connect(func(txt: String) -> void:
		_append_log("[color=#e5c878][Dungeon Master][/color] %s" % txt)
	)
	GameBridge.system_message_received.connect(func(txt: String) -> void:
		_append_log("[color=#94a3b8][System][/color] %s" % txt)
	)
	GameBridge.dice_roll_received.connect(_show_dice_roll)

	AudioManager.play_music_for_context("main")
	if is_autotest:
		_run_autotest_sequence()


func _populate_forge_options() -> void:
	for cls in ["Vanguard", "Shadowblade", "Arcanist", "Warden", "Ranger", "Bard", "Warlock", "Monk"]:
		class_opt.add_item(cls)
	for rc in ["Human", "Elf", "Dwarf", "Halfling", "Tiefling", "Dragonborn", "Orc", "Gnome"]:
		race_opt.add_item(rc)
	hero_name_edit.text = "Brannoc Ironvow"
	premise_edit.text = "You stand before the breached seal of an ancient catacomb. Cold air carries ancient dust and restless shadows."


func _on_begin_forge_pressed() -> void:
	AudioManager.play_sfx("SFX_UiClick")
	GameBridge.start_custom_campaign({
		"name": hero_name_edit.text,
		"archetype": class_opt.get_item_text(class_opt.selected),
		"race": race_opt.get_item_text(race_opt.selected),
		"premise": premise_edit.text,
		"theme": "crypt",
	})


func _on_health_checked(ok: bool, _info: Dictionary) -> void:
	if ok:
		server_badge.text = "• Live Gemini AI DM + Free Neural Voice Ready (:8787)"
		server_badge.modulate = Color(0.45, 0.90, 0.62)
	else:
		server_badge.text = "• Backend Server Offline — Run npm run dev:server (:8787)"
		server_badge.modulate = Color(0.95, 0.45, 0.45)


func _on_state_updated(state: Dictionary, walked_paths: Dictionary) -> void:
	landing_panel.visible = false
	game_hud.visible = true

	scene_builder.apply_game_state(state, walked_paths, GameBridge.active_entity_id)

	var scene: Dictionary = state.get("scene", {})
	var is_camp := bool(scene.get("isCamp", false))
	var loc_name := str(scene.get("name", "Unknown Realm")).to_upper()
	var theme := str(scene.get("theme", "crypt")).to_upper()
	location_lbl.text = "%s  ·  %s (%dx%d)" % [loc_name, theme, int(scene.get("width", 18)), int(scene.get("depth", 18))]
	camp_btn.text = "Leave Camp" if is_camp else "Camp"
	rest_btn.text = "Long Rest" if is_camp else "Short Rest"

	# Focus camera on active hero if newly loaded scene
	if scene_builder.units_by_id.has(GameBridge.active_entity_id):
		var u: UnitController = scene_builder.units_by_id[GameBridge.active_entity_id]
		if is_instance_valid(u) and walked_paths.is_empty():
			tactical_cam.focus_world_point(u.global_position)

	_rebuild_roster(state, is_camp)


func _rebuild_roster(state: Dictionary, is_camp: bool) -> void:
	for c in party_list.get_children():
		c.queue_free()

	var entities: Dictionary = state.get("entities", {})
	for eid in entities.keys():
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
		btn.text = "%s%s\n%s · HP %d/%d" % [prefix, str(ent.get("name", "Unit")), faction.capitalize(), hp, mhp]

		# Portrait icon lookup
		var portrait_key := _guess_portrait_key(ent)
		var p_path := "res://assets/portraits/T_Portrait_%s.png" % portrait_key
		if ResourceLoader.exists(p_path):
			var tex := load(p_path) as Texture2D
			if tex:
				btn.icon = tex
				btn.expand_icon = true

		var captured_id := str(eid)
		btn.pressed.connect(func() -> void:
			_on_entity_clicked(captured_id)
		)
		party_list.add_child(btn)


func _guess_portrait_key(ent: Dictionary) -> String:
	var s := (str(ent.get("name", "")) + " " + str(ent.get("template", ""))).to_lower()
	for k in [
		"brannoc_ironvow", "sable_wren", "ilyra_vey", "oswin_thale",
		"kaelan_bramblethorne", "lyra_featherquill", "malakor_the_bound",
		"master_jian", "sepulcher_lich", "mind_flayer", "skeleton_warrior",
		"vampire_spawn", "mire_hag", "goblin_raider", "abyssal_demon",
		"ancient_dragon", "beholder", "cavern_troll", "owlbear",
	]:
		if k.split("_")[0] in s:
			return k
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


func _append_log(bbcode_line: String) -> void:
	var rx := RegEx.new()
	rx.compile("\\*\\*([^*]+)\\*\\*")
	var formatted := rx.sub(bbcode_line, "[b]$1[/b]", true)
	formatted = formatted.replace("* ", "• ").replace("*", "")
	log_text.append_text(formatted + "\n")


func _show_dice_roll(roll: Dictionary) -> void:
	var who := str(roll.get("roller", "Hero")).to_upper()
	var skill := str(roll.get("skill", roll.get("kind", "Check"))).to_upper()
	var die := int(roll.get("die", roll.get("raw", 14)))
	var total := int(roll.get("total", die))
	var dc := int(roll.get("dc", 12))
	_last_roll_is_success = bool(roll.get("success", total >= dc))

	dice_title_lbl.text = "%s · %s" % [who, skill]
	dice_detail_lbl.text = "Die: %d  ->  Total %d (DC %d) · %s" % [die, total, dc, "SUCCESS" if _last_roll_is_success else "FAILED"]
	_dice_final_num = die
	_dice_anim_elapsed = 0.0
	_dice_next_flip = 0.0
	_dice_anim_active = true
	dice_panel.visible = true
	AudioManager.play_sfx("SFX_DiceRoll")


func _process(delta: float) -> void:
	if _dice_anim_active:
		_dice_anim_elapsed += delta
		dice_num_lbl.pivot_offset = dice_num_lbl.size * 0.5
		if _dice_anim_elapsed < 1.1:
			if _dice_anim_elapsed >= _dice_next_flip:
				_dice_next_flip = _dice_anim_elapsed + lerpf(0.05, 0.14, _dice_anim_elapsed / 1.1)
				dice_num_lbl.text = str(randi_range(1, 20))
			dice_num_lbl.rotation = (1.0 - pow(1.0 - _dice_anim_elapsed / 1.1, 3.0)) * TAU * 1.5
		else:
			_dice_anim_active = false
			dice_num_lbl.text = str(_dice_final_num)
			dice_num_lbl.rotation = 0.0
			dice_num_lbl.modulate = Color(0.45, 0.95, 0.65) if _last_roll_is_success else Color(0.96, 0.42, 0.42)
			AudioManager.play_sfx("SFX_DiceSuccess" if _last_roll_is_success else "SFX_DiceFail")


# ─── Automated Visual & Functional Self-Test ───────────────────────────────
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
	await get_tree().create_timer(2.0).timeout
	await _capture_shot("autotest_01_landing.png")

	GameBridge.quick_start_crypt()
	await get_tree().create_timer(2.2).timeout

	var upright_count := 0
	var total_units := scene_builder.units_by_id.size()
	for uid in scene_builder.units_by_id.keys():
		var u: UnitController = scene_builder.units_by_id[uid]
		var info := u.get_visual_bounds_summary()
		if info.get("upright", false):
			upright_count += 1
		print("[IWAutoTest] UNIT %s H=%.2fm Upright=%s" % [info.get("name", ""), info.get("height", 0.0), str(info.get("upright", false))])
	print("[IWAutoTest] AUDIT Units=%d Upright=%d" % [total_units, upright_count])
	await _capture_shot("autotest_02_playing.png")

	# Move active hero 3 tiles and capture mid-stride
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

	# Camp test
	await get_tree().create_timer(1.0).timeout
	GameBridge.send_action("enter_camp", {}, false)
	await get_tree().create_timer(1.5).timeout
	var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
	var camp_units := scene_builder.units_by_id.size()
	print("[IWAutoTest] CAMP_AUDIT IsCamp=%s VisibleUnits=%d" % [str(is_camp), camp_units])
	await _capture_shot("autotest_04_camp.png")

	GameBridge.send_action("leave_camp", {}, false)
	await get_tree().create_timer(1.2).timeout
	print("[IWAutoTest] COMPLETE")
	get_tree().quit(0)
