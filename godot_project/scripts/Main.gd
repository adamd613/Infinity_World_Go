extends Node3D

@onready var scene_builder: SceneBuilder = $SceneBuilder
@onready var tactical_cam: TacticalCamera = $TacticalCamera
@onready var hero_studio: HeroStudioModal = $CanvasLayer/HeroStudioOverlay
@onready var modals_overlay: ModalsPanel = $CanvasLayer/ModalsOverlay
@onready var d20_overlay: D20Modal = $CanvasLayer/D20Overlay
@onready var quick_context_menu: PopupMenu = $CanvasLayer/QuickContextMenu

# Landing UI
@onready var landing_panel: Control = $CanvasLayer/LandingOverlay
@onready var center_card: PanelContainer = $CanvasLayer/LandingOverlay/CenterCard
@onready var landing_title_lbl: Label = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/Title
@onready var server_badge: Label = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ServerBadge
@onready var continue_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ContinueBtn
@onready var forge_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/ForgeBtn
@onready var quick_crypt_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/QuickCryptBtn
@onready var saves_landing_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/NavRow1/SavesLandingBtn
@onready var codex_landing_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/NavRow1/CodexLandingBtn
@onready var api_key_landing_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/NavRow2/ApiKeyLandingBtn
@onready var settings_landing_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/NavRow2/SettingsLandingBtn
@onready var voice_test_btn: Button = $CanvasLayer/LandingOverlay/CenterCard/Margin/VBox/NavRow2/TestVoiceBtn

# In-Game HUD
@onready var game_hud: Control = $CanvasLayer/GameHud
@onready var location_pill_panel: PanelContainer = $CanvasLayer/GameHud/LocationPill
@onready var location_lbl: Label = $CanvasLayer/GameHud/LocationPill/Margin/LocationLbl
@onready var nav_pill_panel: PanelContainer = $CanvasLayer/GameHud/NavPill
@onready var sheet_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/SheetBtn
@onready var bag_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/BagBtn
@onready var quests_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/QuestsBtn
@onready var map_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/MapBtn
@onready var roster_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/RosterBtn
@onready var camp_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/CampBtn
@onready var saves_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/SavesBtn
@onready var turns_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/TurnsBtn
@onready var settings_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/SettingsBtn
@onready var menu_btn: Button = $CanvasLayer/GameHud/NavPill/Margin/HBox/MenuBtn

@onready var initiative_bar: PanelContainer = $CanvasLayer/GameHud/InitiativeBar
@onready var init_hbox: HBoxContainer = $CanvasLayer/GameHud/InitiativeBar/Margin/HBox

@onready var left_roster: PanelContainer = $CanvasLayer/GameHud/LeftRoster
@onready var roster_title_lbl: Label = $CanvasLayer/GameHud/LeftRoster/Margin/RosterVBox/HeaderRow/RosterTitle
@onready var roster_collapse_btn: Button = $CanvasLayer/GameHud/LeftRoster/Margin/RosterVBox/HeaderRow/RosterCollapseBtn
@onready var roster_scroll: ScrollContainer = $CanvasLayer/GameHud/LeftRoster/Margin/RosterVBox/Scroll
@onready var party_list: VBoxContainer = $CanvasLayer/GameHud/LeftRoster/Margin/RosterVBox/Scroll/PartyVBox
@onready var roster_footer: HBoxContainer = $CanvasLayer/GameHud/LeftRoster/Margin/RosterVBox/FooterRow
@onready var roster_rest_btn: Button = $CanvasLayer/GameHud/LeftRoster/Margin/RosterVBox/FooterRow/RosterRestBtn

@onready var dm_panel: PanelContainer = $CanvasLayer/GameHud/DmPanel
@onready var dm_hdr_lbl: Label = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/FilterRow/DmHdr
@onready var all_tab_btn: Button = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/FilterRow/AllTab
@onready var story_tab_btn: Button = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/FilterRow/StoryTab
@onready var combat_tab_btn: Button = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/FilterRow/CombatTab
@onready var voice_icon_btn: Button = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/FilterRow/VoiceIconBtn
@onready var dm_collapse_btn: Button = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/FilterRow/DmCollapseBtn
@onready var log_scroll: ScrollContainer = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/LogScroll
@onready var log_cards_vbox: VBoxContainer = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/LogScroll/LogCardsVBox
@onready var quick_chips_row: VBoxContainer = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/QuickChipsRow
@onready var prompt_row: HBoxContainer = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/PromptRow
@onready var dm_input: LineEdit = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/PromptRow/DmInput
@onready var send_dm_btn: Button = $CanvasLayer/GameHud/DmPanel/Margin/DmVBox/PromptRow/SendDmBtn

@onready var bottom_action_bar: PanelContainer = $CanvasLayer/GameHud/BottomActionBar
@onready var portrait_holder: CenterContainer = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/PortraitCol/PortraitHolder
@onready var hero_name_lbl: Label = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/PortraitCol/HeroNameLbl
@onready var hero_meta_lbl: Label = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/PortraitCol/HeroMetaLbl
@onready var level_up_btn: Button = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/PortraitCol/LevelUpBtn
@onready var tab_combat_btn: Button = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/TabCombatBtn
@onready var tab_spells_btn: Button = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/TabSpellsBtn
@onready var tab_common_btn: Button = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/TabCommonBtn
@onready var tab_skills_btn: Button = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/TabSkillsBtn
@onready var action_badge: Label = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/ActionBadge
@onready var bonus_badge: Label = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/BonusBadge
@onready var move_badge: Label = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TopStrip/MoveBadge
@onready var tiles_flow: HFlowContainer = $CanvasLayer/GameHud/BottomActionBar/Margin/MainHBox/DrawerCol/TilesScroll/TilesFlow

@onready var hover_hud_panel: PanelContainer = $CanvasLayer/GameHud/HoverHudPanel
@onready var hover_hud_lbl: RichTextLabel = $CanvasLayer/GameHud/HoverHudPanel/Margin/HoverLbl

var is_autotest: bool = false
var log_filter: String = "story"
var log_entries: Array[Dictionary] = []
var action_bar_tab: String = "combat"
var roster_collapsed: bool = false
var dm_collapsed: bool = false
var latest_save_slot: int = -1
var last_party_xp: int = -1
var last_turn_owner_id: String = ""
var was_combat_active: bool = false
var hovered_entity_id: String = ""
var hovered_interactable_id: String = ""
var hovered_cell: Vector2i = Vector2i(-1, -1)
var last_hover_world: Vector3 = Vector3.INF
var hover_query_timer: Timer
var targeting_banner: PanelContainer
var targeting_lbl: Label
var dm_weaving_card: PanelContainer
var xp_banner: PanelContainer
var xp_banner_lbl: Label
## Companion approval as last seen, to show "X approves" the moment it changes (BG3 style).
var approval_seen: Dictionary = {}
var approval_revision: int = -1
var approval_stack: VBoxContainer
## Shown when the DM could not answer, with a button to send the same action again.
var retry_panel: PanelContainer
var retry_lbl: Label
var retry_action: Dictionary = {}
## Autotest only: ignore the real mouse while a scripted hover is being checked.
var autotest_hover_lock: Vector2i = Vector2i(-1, -1)
## "The DM is thinking" pill with Cancel, shown while a DM reply is on its way.
var thinking_pill: PanelContainer
var thinking_lbl: Label
var thinking_since: int = 0
var roll_chip: PanelContainer
var roll_chip_lbl: RichTextLabel
var roll_chip_tween: Tween
var context_target_eid: String = ""
var context_target_it: String = ""
var flee_dialog: ConfirmationDialog
var dialogue_stage: DialogueStage
## Top-bar icons (24x24 line art).
const NAV_ART := {
	"sheet": "M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4.5 21c0-4 3.4-6.5 7.5-6.5s7.5 2.5 7.5 6.5",
	"bag": "M5.5 8.5h13l1 12h-15l1-12zM9 8.5V7a3 3 0 0 1 6 0v1.5M9.5 12.5h5",
	"journal": "M5 4.5A1.5 1.5 0 0 1 6.5 3H19v15H6.5A1.5 1.5 0 0 0 5 19.5v-15zM5 19.5A1.5 1.5 0 0 0 6.5 21H19M8.5 7h7M8.5 10.5h5",
	"map": "M3 6.5l6-3 6 3 6-3v14l-6 3-6-3-6 3v-14zM9 3.5v14M15 6.5v14",
	"roster": "M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM2.5 20c0-3.5 2.9-5.5 6.5-5.5s6.5 2 6.5 5.5M16 4.5a3 3 0 0 1 0 6M18 14.5c2 .6 3.5 2.4 3.5 5.5",
	"camp": "M2.5 20.5L12 4l9.5 16.5h-19zM9 20.5l3-6 3 6",
	"saves": "M5 3.5h11l3 3v14H5v-17zM8 3.5V8h7V3.5M8 20.5V14h8v6.5",
	"turns": "M6.5 3h11M6.5 21h11M7.5 3v2.5a4.5 4.5 0 0 0 9 0V3M7.5 21v-2.5a4.5 4.5 0 0 1 9 0V21",
	"settings": "M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1",
	"menu": "M4.5 6.5h15M4.5 12h15M4.5 17.5h15",
}
var conv_speaker_id: String = ""
var chronicle_unread: bool = false
var leave_dialog: LeavePrompt
var init_slots: Dictionary = {}
var init_round_lbl: Label
var init_end_btn: Button
var init_flee_btn: Button
var roster_cards: Dictionary = {}
var roster_sep: Label
var dock_portrait_key := ""
var portrait_studio: PortraitStudio
var _portrait_refresh_queued := false
var dock_tiles_sig := ""
var enemy_cam_seq := 0
var hidden_world_labels: Array = []


# A changed scrollbar can re-wrap children and signal another minimum size during
# the same layout pass. Let containers settle before measuring their parents.
var _roster_dirty := true
var _dock_dirty := true
var _hints_dirty := true
var _log_dirty := false


func _ready() -> void:
	is_autotest = "--iw-autotest" in OS.get_cmdline_user_args()
	GameBridge.suppress_dm_followup = is_autotest
	if is_autotest:
		AudioManager.voice_enabled = false
	_apply_dark_fantasy_theme()
	dm_panel.offset_left = -394.0
	_update_bottom_bar_margins()
	party_list.minimum_size_changed.connect(func() -> void: _roster_dirty = true)
	tiles_flow.minimum_size_changed.connect(func() -> void: _dock_dirty = true)
	bottom_action_bar.resized.connect(func() -> void: _hints_dirty = true)
	log_cards_vbox.resized.connect(func() -> void: _log_dirty = true)
	hero_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_landing_atmosphere()
	_build_xp_banner()
	_build_approval_stack()
	_iconify_nav()
	_build_retry_panel()
	_build_thinking_pill()
	GameBridge.dm_cancelled.connect(func() -> void:
		if dialogue_stage and dialogue_stage.is_streaming():
			dialogue_stage.hide_now()
	)
	GameBridge.dm_failed.connect(_on_dm_failed)
	GameBridge.accessibility_changed.connect(_apply_accessibility)
	_apply_accessibility.call_deferred()
	_build_roll_chip()
	_build_targeting_banner()
	_build_dm_weaving_card()
	_build_dialogue_stage()

	hover_query_timer = Timer.new()
	hover_query_timer.one_shot = true
	hover_query_timer.wait_time = 0.065
	hover_query_timer.timeout.connect(_fire_debounced_tactical_query)
	add_child(hover_query_timer)

	game_hud.visible = false
	hover_hud_panel.visible = false
	voice_icon_btn.text = "♪ ON" if AudioManager.voice_enabled else "♪ OFF"

	flee_dialog = ConfirmationDialog.new()
	flee_dialog.title = "Attempt Combat Escape?"
	flee_dialog.ok_button_text = "Flee Combat"
	flee_dialog.confirmed.connect(func() -> void: GameBridge.send_action("flee", {}, true))
	UIStyle.style_dialog(flee_dialog, true)
	$CanvasLayer.add_child(flee_dialog)

	quick_context_menu.id_pressed.connect(_on_context_menu_selected)

	# Live 3D crypt diorama behind landing screen
	var diorama_focus := scene_builder.build_landing_diorama()
	tactical_cam.snap_world_point(diorama_focus)
	tactical_cam.zoom_goal = -1.0; tactical_cam.distance = 9.6
	tactical_cam.orbit_demo_mode = true

	_refresh_continue_button()

	# Landing actions
	continue_btn.pressed.connect(func() -> void:
		if latest_save_slot >= 0:
			AudioManager.play_sfx("SFX_UiClick")
			GameBridge.load_from_slot(latest_save_slot)
	)
	forge_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		hero_studio.open_studio()
	)
	quick_crypt_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.quick_start()
	)
	saves_landing_btn.pressed.connect(func() -> void: modals_overlay.open_mode("saves"))
	codex_landing_btn.pressed.connect(func() -> void: modals_overlay.open_mode("codex"))
	api_key_landing_btn.pressed.connect(func() -> void: modals_overlay.open_mode("api_key"))
	settings_landing_btn.pressed.connect(func() -> void: modals_overlay.open_mode("settings"))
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
	settings_btn.pressed.connect(func() -> void: modals_overlay.open_mode("settings"))
	level_up_btn.pressed.connect(func() -> void: modals_overlay.open_mode("level_up"))

	camp_btn.pressed.connect(_toggle_camp)
	roster_rest_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
		GameBridge.send_action("long_rest" if is_camp else "short_rest")
	)
	turns_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("SFX_UiClick")
		GameBridge.send_action("toggle_turn_based", {}, false)
	)
	menu_btn.pressed.connect(func() -> void:
		GameBridge.narration.stop()
		game_hud.visible = false
		hover_hud_panel.visible = false
		landing_panel.visible = true
		_refresh_continue_button()
		tactical_cam.render_path_breadcrumbs([], false)
		var focus_p := scene_builder.build_landing_diorama()
		tactical_cam.snap_world_point(focus_p)
		tactical_cam.zoom_goal = -1.0; tactical_cam.distance = 9.6
		tactical_cam.orbit_demo_mode = true
		AudioManager.play_music_for_context("main")
	)

	# Collapse toggles
	roster_collapse_btn.pressed.connect(_toggle_roster_collapse)
	dm_collapse_btn.pressed.connect(_toggle_dm_collapse)
	voice_icon_btn.pressed.connect(func() -> void:
		AudioManager.set_voice_enabled(not AudioManager.voice_enabled)
		voice_icon_btn.text = "♪ ON" if AudioManager.voice_enabled else "♪ OFF"
		GameBridge.save_config()
	)

	# ActionBar tabs
	tab_combat_btn.pressed.connect(func() -> void: _set_action_bar_tab("combat"))
	tab_spells_btn.pressed.connect(func() -> void: _set_action_bar_tab("spells"))
	tab_common_btn.pressed.connect(func() -> void: _set_action_bar_tab("common"))
	tab_skills_btn.pressed.connect(func() -> void: _set_action_bar_tab("skills"))
	_refresh_action_tab_styles()

	_style_log_filters()
	# DM Chronicle tabs & input
	all_tab_btn.pressed.connect(func() -> void: _set_log_filter("all"))
	story_tab_btn.pressed.connect(func() -> void: _set_log_filter("story"))
	combat_tab_btn.pressed.connect(func() -> void: _set_log_filter("combat"))
	send_dm_btn.pressed.connect(_submit_dm_prompt)
	dm_input.text_submitted.connect(func(_t: String) -> void: _submit_dm_prompt())

	# Scene & Camera links
	portrait_studio = PortraitStudio.new()
	portrait_studio.name = "PortraitStudio"
	portrait_studio.scene_builder = scene_builder
	add_child(portrait_studio)
	portrait_studio.portrait_ready.connect(func(_eid: String) -> void:
		if not _portrait_refresh_queued:
			_portrait_refresh_queued = true
			_refresh_portraits.call_deferred())
	scene_builder.scene_rebuilt.connect(func(focus_pos: Vector3) -> void:
		tactical_cam.orbit_demo_mode = false
		tactical_cam.zoom_goal = -1.0; tactical_cam.distance = 14.5
		tactical_cam.snap_world_point(focus_pos)
		tactical_cam.render_path_breadcrumbs([], false)
	)
	scene_builder.camera_shake_requested.connect(func(amt: float) -> void:
		tactical_cam.add_trauma(amt * (0.25 if GameBridge.reduce_motion else 1.0))
	)
	scene_builder.focus_requested.connect(func(wp: Vector3) -> void:
		tactical_cam.focus_world_point(wp)
	)
	scene_builder.apply_graphics_settings(GameBridge.graphics_bloom, GameBridge.graphics_fog, GameBridge.graphics_shadows)
	modals_overlay.graphics_changed.connect(func(b: bool, f: bool, s: bool) -> void:
		scene_builder.apply_graphics_settings(b, f, s)
	)

	tactical_cam.ground_clicked.connect(_on_ground_clicked)
	tactical_cam.entity_clicked.connect(_on_entity_clicked)
	tactical_cam.interactable_clicked.connect(_on_interactable_clicked)
	tactical_cam.exit_clicked.connect(_on_exit_clicked)
	tactical_cam.cell_hovered.connect(_on_cell_hovered)
	tactical_cam.entity_hovered.connect(_on_entity_hovered)
	tactical_cam.context_menu_requested.connect(_on_context_menu_requested)
	tactical_cam.right_click_pressed.connect(func() -> void:
		if GameBridge.pending_action != "move":
			tactical_cam.suppress_next_context_menu = true
			_cancel_targeting()
	)

	# Bridge signals
	GameBridge.health_checked.connect(_on_health_checked)
	GameBridge.campaign_changed.connect(func() -> void:
		log_entries.clear()
		log_filter = "story"
		_style_log_filters()
		for container in [log_cards_vbox, quick_chips_row]:
			for child in container.get_children():
				container.remove_child(child)
				child.queue_free()
		last_party_xp = -1
		was_combat_active = false
		last_turn_owner_id = ""
		scene_builder.current_scene_id = ""
		d20_overlay.visible = false
		_end_conversation()
		dialogue_stage.hide_now()
	)
	GameBridge.state_updated.connect(_on_state_updated)
	GameBridge.combat_alert_received.connect(func(msg: String) -> void:
		_show_xp_banner("✦ %s" % msg.to_upper())
	)
	GameBridge.busy_changed.connect(func(b: bool) -> void:
		# Engine actions (a move, an attack) finish in a blink: greying the menu for them made it flash on every click.
		var dm_busy := b and GameBridge.dm_reply_pending
		menu_btn.disabled = dm_busy
		level_up_btn.disabled = dm_busy
		forge_btn.disabled = dm_busy
		continue_btn.disabled = dm_busy
		if dm_weaving_card:
			# Only for a real DM reply: moving, attacking and other engine actions resolve on their own.
			dm_weaving_card.visible = b and GameBridge.dm_reply_pending and game_hud.visible and not GameBridge.game_state.is_empty()
		thinking_since = Time.get_ticks_msec() if b else 0
		if not b and thinking_pill:
			thinking_pill.visible = false
	)
	GameBridge.vfx_events_received.connect(func(ft: Array, aa: Array) -> void:
		var revision := GameBridge.campaign_revision
		var has_enemy := aa.any(func(act: Dictionary) -> bool:
			var unit: UnitController = scene_builder.units_by_id.get(act.entityId)
			return is_instance_valid(unit) and unit.faction == "enemy" and act.actionType not in ["hit", "death"]
		)
		if has_enemy and is_instance_valid(init_end_btn):
			init_end_btn.disabled = true
			init_end_btn.text = "Enemy turn"
		await scene_builder.trigger_action_vfx(ft, aa)
		if not has_enemy or revision != GameBridge.campaign_revision:
			return
		if is_instance_valid(init_end_btn):
			init_end_btn.disabled = false
			init_end_btn.text = "End Turn [Space]"
		if tactical_cam.follow_enabled and not tactical_cam.follow_paused_by_pan:
			var hero: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
			if is_instance_valid(hero):
				tactical_cam.set_follow_target(hero, true)
	)
	scene_builder.enemy_acting.connect(func(unit: UnitController) -> void:
		if tactical_cam.follow_enabled and not tactical_cam.follow_paused_by_pan:
			tactical_cam.set_follow_target(unit, true)
	)
	GameBridge.narration_received.connect(func(txt: String) -> void:
		_append_log("story", txt)
		_refresh_quick_chips(txt)
		_present_dm(txt, GameBridge.last_presentation)
	)
	GameBridge.combat_line_received.connect(func(txt: String) -> void:
		_append_log("combat", txt)
		# With the Chronicle closed, every line still reaches the screen as a subtitle.
		if dm_collapsed and game_hud.visible and dialogue_stage and bool(Prefs.get_v("show_combat_log")):
			_place_dialogue_stage()
			dialogue_stage.show_line(txt)
	)
	GameBridge.narration_stream.connect(func(txt: String, tag: Dictionary) -> void:
		if game_hud.visible and dialogue_stage:
			_place_dialogue_stage()
			dialogue_stage.stream_text(str(_split_choices(txt).body), tag, bool(GameBridge.game_state.get("combat", {}).get("active", false)))
		# Start the voice on the first sentence while the rest is still arriving.
		if bool(Prefs.get_v("auto_read_dm")) and AudioManager.voice_enabled:
			var plain := txt.replace("*", "").strip_edges()
			var cut := GameBridge.narration.first_sentence_end(plain)
			if cut > 0:
				GameBridge.narration.prefetch(plain.substr(0, cut))
	)
	GameBridge.system_message_received.connect(func(txt: String) -> void:
		_append_log("system", txt)
		if dialogue_stage._waiting or dialogue_stage.is_streaming():
			_present_dm(txt, {"mode": "narration"})
		elif dm_collapsed and game_hud.visible:
			_place_dialogue_stage()
			dialogue_stage.show_line(txt, UIStyle.GOLD_LIGHT)
		if log_filter != "all" and game_hud.visible:
			_show_xp_banner(txt.left(70))
	)
	GameBridge.dice_roll_received.connect(func(r: Dictionary) -> void:
		# Skill checks and death saves get the full d20 moment; attacks and saves get a quick chip.
		if str(r.get("kind", "check")) in ["check", "death_save"]:
			d20_overlay.show_roll(r)
		else:
			_show_roll_chip(r)
	)
	GameBridge.flee_assessed.connect(func(info: Dictionary) -> void:
		var dc := int(info.get("dc", 12))
		flee_dialog.dialog_text = str(info.get("summary", "Attempt to disengage and flee? (DC %d)" % dc))
		flee_dialog.popup_centered()
	)

	# The Chronicle starts closed; the arrow or J opens it as a transcript.
	if not dm_collapsed:
		_toggle_dm_collapse()

	# Wait for the first frame before starting the MP3 decoder on launch.
	RenderingServer.frame_post_draw.connect(func() -> void:
		if landing_panel.visible:
			AudioManager.play_music_for_context("main")
	, CONNECT_ONE_SHOT)
	if is_autotest:
		_run_autotest_sequence()


func _apply_dark_fantasy_theme() -> void:
	var t := UIStyle.build_global_theme()
	for root_ctrl: Control in [landing_panel, game_hud, modals_overlay, hero_studio, d20_overlay]:
		if root_ctrl:
			root_ctrl.theme = t

	UIStyle.style_ornate_panel(center_card, true, 12)
	UIStyle.apply_cinzel_heading(landing_title_lbl, 36, UIStyle.GOLD_LIGHT)
	UIStyle.style_button_primary_crimson(forge_btn)
	UIStyle.style_button_gold(quick_crypt_btn)
	UIStyle.style_button_gold(continue_btn)

	UIStyle.apply_frosted_glass(location_pill_panel, 0.62, 16, 0.34)
	UIStyle.apply_frosted_glass(nav_pill_panel, 0.62, 16, 0.34)
	UIStyle.style_pill_panel(initiative_bar)
	UIStyle.apply_frosted_glass(left_roster, 0.54, 12, 0.30)
	UIStyle.apply_frosted_glass(dm_panel, 0.62, 12, 0.30)
	UIStyle.apply_frosted_glass(bottom_action_bar, 0.66, 12, 0.32)
	UIStyle.apply_frosted_glass(hover_hud_panel, 0.72, 10, 0.34)

	UIStyle.apply_cinzel_heading(location_lbl, 13, UIStyle.GOLD_LIGHT)
	UIStyle.apply_cinzel_heading(roster_title_lbl, 12, UIStyle.GOLD_PRIMARY)
	UIStyle.apply_cinzel_heading(dm_hdr_lbl, 12, UIStyle.GOLD_PRIMARY)
	UIStyle.apply_cinzel_heading(hero_name_lbl, 11, UIStyle.GOLD_LIGHT)
	UIStyle.style_button_primary_crimson(send_dm_btn)
	UIStyle.style_button_gold(level_up_btn)


func _build_landing_atmosphere() -> void:
	var vig := UIStyle.create_vignette_overlay()
	landing_panel.add_child(vig)
	landing_panel.move_child(vig, 0)

	var embers := EmberBackdrop.new()
	landing_panel.add_child(embers)
	landing_panel.move_child(embers, 1)


func _build_xp_banner() -> void:
	xp_banner = PanelContainer.new()
	xp_banner.visible = false
	xp_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	xp_banner.offset_left = -210
	xp_banner.offset_right = 210
	xp_banner.offset_top = 66
	xp_banner.offset_bottom = 104
	UIStyle.style_pill_panel(xp_banner)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	xp_banner.add_child(m)
	xp_banner_lbl = Label.new()
	xp_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	xp_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.apply_cinzel_heading(xp_banner_lbl, 14, UIStyle.GOLD_LIGHT)
	m.add_child(xp_banner_lbl)
	game_hud.add_child(xp_banner)


func _build_roll_chip() -> void:
	roll_chip = PanelContainer.new()
	roll_chip.visible = false
	roll_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_chip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	roll_chip.offset_left = -230
	roll_chip.offset_right = 230
	roll_chip.offset_top = 140
	roll_chip.offset_bottom = 176
	UIStyle.style_pill_panel(roll_chip)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 5)
	m.add_theme_constant_override("margin_bottom", 5)
	roll_chip.add_child(m)
	roll_chip_lbl = RichTextLabel.new()
	roll_chip_lbl.bbcode_enabled = true
	roll_chip_lbl.fit_content = true
	roll_chip_lbl.scroll_active = false
	roll_chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	roll_chip_lbl.add_theme_font_size_override("normal_font_size", 13)
	m.add_child(roll_chip_lbl)
	game_hud.add_child(roll_chip)


func _show_roll_chip(r: Dictionary) -> void:
	var dice: Array = r.get("dice", []) if typeof(r.get("dice")) == TYPE_ARRAY else []
	var modifier := int(r.get("modifier", 0))
	var total := int(r.get("total", 0))
	var natural := total - modifier
	var success := bool(r.get("success", total >= int(r.get("dc", 10))))
	var crit := natural == 20 or bool(r.get("critical", false))
	var verdict := "[color=#f6d36b]CRITICAL[/color]" if crit else ("[color=#6ee7a8]HIT[/color]" if success else "[color=#f87171]MISS[/color]")
	if str(r.get("kind", "")) == "save":
		verdict = "[color=#6ee7a8]SAVED[/color]" if success else "[color=#f87171]FAILED[/color]"
	var dice_txt := str(natural)
	if dice.size() > 1:
		dice_txt = "%d [color=#8b95a8](%s)[/color]" % [natural, ", ".join(dice.map(func(d: Variant) -> String: return str(int(d))))]
	roll_chip_lbl.text = "[b]%s[/b] · %s   d20 %s %s%d = [b]%d[/b] vs %d   %s" % [
		str(r.get("actorName", "")), str(r.get("label", "")), dice_txt, "+" if modifier >= 0 else "", modifier, total, int(r.get("dc", 10)), verdict]
	AudioManager.play_sfx("SFX_DiceSuccess" if success else "SFX_DiceFail")
	if roll_chip_tween and roll_chip_tween.is_valid():
		roll_chip_tween.kill()
	roll_chip.modulate.a = 0.0
	roll_chip.visible = true
	roll_chip_tween = create_tween()
	roll_chip_tween.tween_property(roll_chip, "modulate:a", 1.0, 0.15)
	roll_chip_tween.tween_interval(2.4)
	roll_chip_tween.tween_property(roll_chip, "modulate:a", 0.0, 0.4)
	roll_chip_tween.tween_callback(func() -> void: roll_chip.visible = false)


func _build_targeting_banner() -> void:
	targeting_banner = PanelContainer.new()
	targeting_banner.visible = false
	targeting_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	targeting_banner.offset_left = 300
	targeting_banner.offset_right = -400
	targeting_banner.offset_top = -188
	targeting_banner.offset_bottom = -152
	UIStyle.apply_frosted_glass(targeting_banner, 0.84, 14, 0.72)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 4)
	targeting_banner.add_child(m)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	m.add_child(h)

	targeting_lbl = Label.new()
	targeting_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.apply_cinzel_heading(targeting_lbl, 12, UIStyle.GOLD_LIGHT)
	h.add_child(targeting_lbl)

	var cancel_b := Button.new()
	cancel_b.text = "Cancel [ESC]"
	UIStyle.style_button_primary_crimson(cancel_b)
	cancel_b.pressed.connect(_cancel_targeting)
	h.add_child(cancel_b)
	game_hud.add_child(targeting_banner)


func _build_dm_weaving_card() -> void:
	dm_weaving_card = PanelContainer.new()
	dm_weaving_card.visible = false
	var sb := UIStyle.make_panel_box(Color(0.08, 0.11, 0.17, 0.85), Color(UIStyle.GOLD_PRIMARY, 0.55), 8, 1, 4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	dm_weaving_card.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = "✦ Dungeon Master is weaving your fate..."
	lbl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT)
	lbl.add_theme_font_size_override("font_size", 11)
	dm_weaving_card.add_child(lbl)
	var dm_vbox := dm_panel.get_node("Margin/DmVBox") as VBoxContainer
	if dm_vbox:
		dm_vbox.add_child(dm_weaving_card)
		dm_vbox.move_child(dm_weaving_card, dm_vbox.get_child_count() - 2)


func _build_approval_stack() -> void:
	approval_stack = VBoxContainer.new()
	approval_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	approval_stack.set_anchors_preset(Control.PRESET_CENTER_TOP)
	approval_stack.offset_left = -200
	approval_stack.offset_right = 200
	approval_stack.offset_top = 112
	approval_stack.add_theme_constant_override("separation", 6)
	game_hud.add_child(approval_stack)


## Compares companion approval with what was last seen and shows a short reaction for each change.
## A loaded or new campaign only primes the record, so loading a save shows nothing.
func _check_approval_changes(state: Dictionary) -> void:
	var appr: Dictionary = state.get("companionApproval", {})
	var fresh := approval_revision != GameBridge.campaign_revision
	approval_revision = GameBridge.campaign_revision
	var ents: Dictionary = state.get("entities", {})
	for eid_v: Variant in appr.keys():
		var eid := str(eid_v)
		var rec: Dictionary = appr[eid_v]
		var score := int(rec.get("score", 0))
		if not fresh and approval_seen.has(eid) and int(approval_seen[eid].get("score", 0)) != score:
			var delta := score - int(approval_seen[eid].get("score", 0))
			var name_s := str(ents.get(eid, {}).get("name", "Your companion"))
			var tier := str(rec.get("tier", ""))
			var tier_changed := tier != str(approval_seen[eid].get("tier", tier))
			_show_approval_reaction(name_s, delta, tier if tier_changed else "", str(rec.get("recentReason", "")))
		approval_seen[eid] = {"score": score, "tier": str(rec.get("tier", ""))}
	if fresh:
		for k_v: Variant in approval_seen.keys():
			if not appr.has(k_v):
				approval_seen.erase(k_v)


func _show_approval_reaction(who: String, delta: int, new_tier: String, reason: String) -> void:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_pill_panel(pill)
	var m := MarginContainer.new()
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 14)
	for side: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 4)
	pill.add_child(m)
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var approves := delta > 0
	var strength := "greatly " if absi(delta) >= 10 else ""
	lbl.text = "%s %s%s" % [who, strength, "approves" if approves else "disapproves"]
	if not new_tier.is_empty():
		lbl.text += "  ·  now %s" % new_tier
	UIStyle.apply_cinzel_heading(lbl, 13, UIStyle.GOLD_LIGHT if approves else UIStyle.DANGER)
	lbl.tooltip_text = reason
	m.add_child(lbl)
	approval_stack.add_child(pill)
	pill.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(pill, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.2)
	tw.tween_property(pill, "modulate:a", 0.0, 0.5)
	tw.tween_callback(pill.queue_free)


func _show_xp_banner(msg: String) -> void:
	xp_banner_lbl.text = msg
	xp_banner.modulate.a = 0.0
	xp_banner.visible = true
	var tw := create_tween()
	tw.tween_property(xp_banner, "modulate:a", 1.0, 0.22)
	tw.tween_interval(2.6)
	tw.tween_property(xp_banner, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void: xp_banner.visible = false)


func _refresh_continue_button() -> void:
	latest_save_slot = -1
	var slots := GameBridge.list_save_slots()
	slots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("savedAt", "")) > str(b.get("savedAt", "")))
	for s_v: Variant in slots:
		if typeof(s_v) == TYPE_DICTIONARY and not bool(s_v.get("empty", true)):
			latest_save_slot = int(s_v.get("slot", 1))
			continue_btn.text = "▶ CONTINUE: %s (%s)" % [str(s_v.get("leader", "Hero")), str(s_v.get("zone", "Realm"))]
			continue_btn.visible = true
			return
	continue_btn.visible = false


func _toggle_camp() -> void:
	AudioManager.play_sfx("SFX_UiClick")
	var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
	GameBridge.send_action("leave_camp" if is_camp else "enter_camp")


func _toggle_roster_collapse() -> void:
	roster_collapsed = not roster_collapsed
	roster_collapse_btn.text = "▶" if roster_collapsed else "◀"
	roster_title_lbl.visible = not roster_collapsed
	roster_footer.visible = not roster_collapsed
	left_roster.offset_right = 80.0 if roster_collapsed else 248.0
	_update_bottom_bar_margins()
	_rebuild_roster(GameBridge.game_state, bool(GameBridge.game_state.get("scene", {}).get("isCamp", false)))


func _toggle_dm_collapse() -> void:
	dm_collapsed = not dm_collapsed
	chronicle_unread = false
	_refresh_chronicle_arrow()
	all_tab_btn.visible = not dm_collapsed
	story_tab_btn.visible = not dm_collapsed
	combat_tab_btn.visible = not dm_collapsed
	voice_icon_btn.visible = not dm_collapsed
	log_scroll.visible = not dm_collapsed
	quick_chips_row.visible = not dm_collapsed and not GameBridge.game_state.get("combat", {}).get("active", false) and log_filter != "combat"
	prompt_row.visible = not dm_collapsed
	if dm_collapsed:
		dm_panel.offset_left = -168.0
		dm_panel.anchor_bottom = 0.0
		dm_panel.offset_bottom = 104.0
	else:
		dm_panel.offset_left = -394.0
		dm_panel.anchor_bottom = 1.0
		dm_panel.offset_bottom = -12.0
	_update_bottom_bar_margins()


func _update_bottom_bar_margins() -> void:
	var left_edge := 14.0
	var right_edge := -14.0 if dm_collapsed else -406.0
	bottom_action_bar.offset_left = left_edge
	bottom_action_bar.offset_right = right_edge
	hover_hud_panel.offset_left = 262
	hover_hud_panel.offset_right = 530


func _place_hints() -> void:
	var edge := bottom_action_bar.offset_top - 8.0
	hover_hud_panel.offset_top = edge - 44.0
	hover_hud_panel.offset_bottom = edge
	if targeting_banner:
		targeting_banner.offset_left = 540
		targeting_banner.offset_right = -406
		targeting_banner.offset_top = edge - 36.0
		targeting_banner.offset_bottom = edge


func _fit_dock() -> void:
	var tiles := tiles_flow.get_parent() as ScrollContainer
	tiles.custom_minimum_size.y = clampf(tiles_flow.get_combined_minimum_size().y + 2, 100, 190)
	bottom_action_bar.offset_top = -12.0 - maxf(138, bottom_action_bar.get_combined_minimum_size().y)
	_place_hints()


func _set_action_bar_tab(t: String) -> void:
	action_bar_tab = t
	AudioManager.play_sfx("SFX_UiClick")
	_refresh_action_tab_styles()
	_rebuild_hero_dock(GameBridge.game_state)


func _refresh_action_tab_styles() -> void:
	for pair in [[tab_combat_btn, "combat"], [tab_spells_btn, "spells"], [tab_common_btn, "common"], [tab_skills_btn, "skills"]]:
		var btn: Button = pair[0]
		var active := action_bar_tab == str(pair[1])
		btn.text = str(pair[1]).to_upper()
		btn.tooltip_text = "Hotkey: F%d" % (["combat", "spells", "common", "skills"].find(str(pair[1])) + 1)
		btn.custom_minimum_size = Vector2(116, 32)
		btn.add_theme_font_size_override("font_size", 13)
		for mode in ["normal", "hover", "pressed", "focus"]:
			var lit: bool = active or mode == "hover"
			var sb := UIStyle.make_panel_box(Color("efd184") if active else Color("24344e" if lit else "111928"), Color("ffdc86") if lit else Color("627388"), 2, 0, 0)
			sb.border_width_bottom = 3
			btn.add_theme_stylebox_override(mode, sb)
			btn.add_theme_color_override("font_color" if mode == "normal" else "font_" + mode + "_color", Color("241a12") if active else Color("efdfbf"))


# Handle before a focused HUD button consumes Space as ui_accept.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.keycode == KEY_SPACE and event.pressed):
		return
	if not game_hud.visible or modals_overlay.visible or hero_studio.visible or d20_overlay.visible:
		return
	if not GameBridge.game_state.get("combat", {}).get("active", false):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or (dialogue_stage.is_showing() and dialogue_stage.mode != "ambient"):
		return
	get_viewport().set_input_as_handled()
	if not event.echo and not event.ctrl_pressed and not event.meta_pressed and not GameBridge.is_busy:
		_run_action_hotkey("end_turn")


func _unhandled_input(event: InputEvent) -> void:
	if not game_hud.visible:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if d20_overlay.visible:
			if kc == KEY_ESCAPE:
				d20_overlay.accept_result()
			return
		if kc == KEY_ESCAPE and GameBridge.dm_reply_pending and thinking_pill.visible:
			GameBridge.cancel_dm_reply()
			get_viewport().set_input_as_handled()
			return
		if dialogue_stage.is_showing() and dialogue_stage.mode != "ambient":
			if kc == KEY_ESCAPE:
				if dialogue_stage.is_conversation():
					if leave_dialog.visible:
						leave_dialog.hide()
					else:
						_ask_leave_conversation()
				else:
					dialogue_stage.hide_now()
				get_viewport().set_input_as_handled()
				return
			if kc >= KEY_1 and kc <= KEY_9 and dialogue_stage.choose_index(int(kc - KEY_1)):
				get_viewport().set_input_as_handled()
				return
		if kc == KEY_ENTER or kc == KEY_KP_ENTER:
			if not GameBridge.game_state.get("combat", {}).get("active", false):
				dialogue_stage.open_input()
				get_viewport().set_input_as_handled()
			return
		match kc:
			KEY_F5:
				# Quicksave (BG3): any time except while the DM is still answering.
				if GameBridge.is_busy:
					_show_xp_banner("Wait for the Dungeon Master to finish before saving")
				elif GameBridge.save_to_slot(GameBridge.QUICKSAVE_SLOT):
					_show_xp_banner("Quicksaved")
				else:
					_show_xp_banner("Quicksave failed")
			KEY_F8:
				if GameBridge.load_from_slot(GameBridge.QUICKSAVE_SLOT):
					_show_xp_banner("Quickloaded")
				else:
					_show_xp_banner("No quicksave yet: press F5 to make one")
			KEY_C:
				modals_overlay.open_mode("sheet")
			KEY_I:
				modals_overlay.open_mode("bag")
			KEY_J:
				_toggle_dm_collapse()
			KEY_M:
				modals_overlay.open_mode("map")
			KEY_F:
				tactical_cam.follow_enabled = not tactical_cam.follow_enabled
				if tactical_cam.follow_enabled:
					tactical_cam.follow_paused_by_pan = false
				_show_xp_banner("Camera Follow: %s" % ("ON" if tactical_cam.follow_enabled else "OFF"))
			KEY_SPACE:
				if scene_builder.units_by_id.has(GameBridge.active_entity_id) and is_instance_valid(scene_builder.units_by_id[GameBridge.active_entity_id]):
					tactical_cam.set_follow_target(scene_builder.units_by_id[GameBridge.active_entity_id] as Node3D, true)
			KEY_TAB:
				_cycle_active_party_member()
			KEY_ESCAPE:
				if GameBridge.pending_action != "move":
					_cancel_targeting()
				elif hero_studio.visible:
					hero_studio.close_studio()
				elif modals_overlay.visible:
					modals_overlay.close()
			_:
				if ACTION_HOTKEYS.has(kc) and not (event as InputEventKey).ctrl_pressed and not (event as InputEventKey).meta_pressed:
					_run_action_hotkey(str(ACTION_HOTKEYS[kc]))
					get_viewport().set_input_as_handled()
					return
				if ACTION_TAB_KEYS.has(kc):
					_set_action_bar_tab(str(ACTION_TAB_KEYS[kc]))
					return
				if (kc >= KEY_1 and kc <= KEY_9) or kc == KEY_0:
					var idx := 9 if kc == KEY_0 else int(kc - KEY_1)
					if idx >= 0 and idx < tiles_flow.get_child_count():
						var child := tiles_flow.get_child(idx)
						if child is Button and not (child as Button).disabled:
							(child as Button).pressed.emit()


func _cycle_active_party_member() -> void:
	var entities: Dictionary = GameBridge.game_state.get("entities", {})
	var pids: Array[String] = []
	for eid_v: Variant in entities.keys():
		var eid := str(eid_v)
		var ent: Dictionary = entities[eid]
		if eid in GameBridge.game_state.get("partyIds", []) and int(ent.get("hp", 0)) > 0:
			pids.append(eid)
	if pids.size() <= 1:
		return
	var cur := pids.find(GameBridge.active_entity_id)
	var next_id := pids[(cur + 1) % pids.size()]
	GameBridge.active_entity_id = next_id
	if scene_builder.units_by_id.has(next_id) and is_instance_valid(scene_builder.units_by_id[next_id]):
		tactical_cam.set_follow_target(scene_builder.units_by_id[next_id] as Node3D, true)
	AudioManager.play_sfx("SFX_UiClick")
	_on_state_updated(GameBridge.game_state, {})


func _on_health_checked(ok: bool, info: Dictionary) -> void:
	if ok:
		server_badge.text = "● %s DM configured" % GameBridge.dm_provider.capitalize() if info.get("providers", {}).get(GameBridge.dm_provider, false) or not GameBridge.selected_key().is_empty() else "● Quick Start ready · Set up AI in Settings"
		server_badge.modulate = UIStyle.SUCCESS
	else:
		server_badge.text = "● Backend Server Offline — Run npm run dev:server (:8791)"
		server_badge.modulate = UIStyle.DANGER


func _on_state_updated(state: Dictionary, walked_paths: Dictionary) -> void:
	if not is_instance_valid(scene_builder) or not is_inside_tree():
		return  # a late reply arriving while the game quits
	if not pending_exit_id.is_empty():
		pending_exit_armed = true
	landing_panel.visible = false
	hero_studio.visible = false
	tactical_cam.orbit_demo_mode = false
	game_hud.visible = true

	scene_builder.apply_game_state(state, walked_paths, GameBridge.active_entity_id)
	_check_approval_changes(state)
	if retry_panel and retry_panel.visible and not GameBridge.is_busy:
		retry_panel.visible = false

	var scene: Dictionary = state.get("scene", {})
	var is_camp := bool(scene.get("isCamp", false))
	var gold := int(state.get("gold", 50))
	var insp := int(state.get("inspiration", 0))
	var loc_name := str(scene.get("name", "Unknown Realm")).to_upper()
	var theme := str(scene.get("theme", "crypt")).to_upper()
	var hour := int(state.get("hour", 9))
	location_lbl.text = "%s · %s   |   DAY %d · %s   |   %d GP · ★ %d Insp" % [loc_name, theme, int(state.get("day", 1)), GameBridge.time_of_day(hour).to_upper(), gold, insp]
	location_pill_panel.call_deferred("reset_size")
	camp_btn.tooltip_text = "Leave camp" if is_camp else "Go to camp"
	camp_btn.accessibility_name = camp_btn.tooltip_text
	var rest_info := GameBridge.rest_label(state)
	roster_rest_btn.text = str(rest_info.text)
	roster_rest_btn.tooltip_text = str(rest_info.tip)
	roster_rest_btn.disabled = not is_camp and int(state.get("shortRestsLeft", 2)) <= 0

	if bool(state.get("defeated", false)):
		dialogue_stage.hide_now()
		game_hud.visible = false
		modals_overlay.open_mode("saves")
		return

	var in_combat := bool(state.get("combat", {}).get("active", false))
	turns_btn.visible = not in_combat
	_rebuild_initiative_bar(state, in_combat)
	_rebuild_roster(state, is_camp)
	_rebuild_hero_dock(state)

	# Soft camera follow, turn banners & combat move ring
	if scene_builder.units_by_id.has(GameBridge.active_entity_id) and is_instance_valid(scene_builder.units_by_id[GameBridge.active_entity_id]):
		var active_u: UnitController = scene_builder.units_by_id[GameBridge.active_entity_id]
		if not (in_combat and _follow_enemy_turn(state, walked_paths)):
			tactical_cam.set_follow_target(active_u, false)
		if in_combat:
			var combat_d: Dictionary = state.get("combat", {})
			var res_m: Dictionary = combat_d.get("combatantResources", {}).get(GameBridge.active_entity_id, combat_d)
			var mv := float(int(res_m.get("movementLeft", 6))) * scene_builder.tile_size
			tactical_cam.set_combat_move_ring(true, active_u.global_position, mv)
		else:
			tactical_cam.set_combat_move_ring(false, Vector3.ZERO, 0.0)
	else:
		tactical_cam.set_combat_move_ring(false, Vector3.ZERO, 0.0)

	if in_combat and not was_combat_active:
		_show_xp_banner("✦ COMBAT BEGINS!")
		# Combat takes over: close any conversation or lingering narration; the Chronicle keeps the text.
		if dialogue_stage and dialogue_stage.is_showing() and dialogue_stage.mode != "ambient":
			if dialogue_stage.is_conversation():
				_end_conversation()
			dialogue_stage.hide_now()
	elif not in_combat and was_combat_active:
		_show_xp_banner("Encounter ended")
	was_combat_active = in_combat

	if in_combat:
		var combat_d2: Dictionary = state.get("combat", {})
		var order_v: Variant = combat_d2.get("order", [])
		var t_idx := int(combat_d2.get("turnIndex", 0))
		if typeof(order_v) == TYPE_ARRAY and t_idx >= 0 and t_idx < (order_v as Array).size():
			var turn_eid := str((order_v as Array)[t_idx])
			if turn_eid != last_turn_owner_id:
				last_turn_owner_id = turn_eid
				var t_ent: Dictionary = state.get("entities", {}).get(turn_eid, {})
				if str(t_ent.get("faction", "")) == "party":
					_show_xp_banner("✦ YOUR TURN — %s" % str(t_ent.get("name", "HERO")).to_upper())
				if scene_builder.units_by_id.has(turn_eid) and is_instance_valid(scene_builder.units_by_id[turn_eid]):
					tactical_cam.focus_world_point((scene_builder.units_by_id[turn_eid] as UnitController).global_position)
	else:
		last_turn_owner_id = ""

	_sync_targeting_ui()

	# Sync initial Chronicle entries cleanly so it is never blank
	var fresh_log := log_entries.is_empty()
	if log_entries.is_empty():
		var logs: Variant = state.get("log", state.get("logs", []))
		if typeof(logs) == TYPE_ARRAY and not logs.is_empty():
			var start_idx := maxi(0, logs.size() - 12)
			for i in range(start_idx, logs.size()):
				var item: Variant = logs[i]
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var k := str(item.get("kind", "system")).to_lower()
				var txt := str(item.get("text", "")).strip_edges()
				if txt.is_empty():
					continue
				var cat := "story" if k == "dm" else ("combat" if k == "combat" or item.get("isCombat", false) else ("player" if k == "player" else "system"))
				_append_log(cat, txt)
		else:
			var sc_desc := str(scene.get("description", scene.get("premise", ""))).strip_edges()
			if not sc_desc.is_empty():
				_append_log("story", "**%s**\n%s\n\n*Click ground tiles to explore, click enemies to engage, or describe any creative action below.*" % [str(scene.get("name", "Realm")), sc_desc])
			else:
				_append_log("story", "**%s**\nA hushed tension hangs over the chamber. Choose your next move." % str(scene.get("name", "Realm")))
	# A new or loaded campaign opens on its latest DM passage, as narration with its choices.
	if fresh_log and not is_autotest:
		for i in range(log_entries.size() - 1, -1, -1):
			if str(log_entries[i].get("cat", "")) == "story":
				_present_dm(str(log_entries[i].get("raw", "")), {"mode": "narration"})
				break

	# XP notification check
	var hero_ent: Dictionary = state.get("entities", {}).get(GameBridge.active_entity_id, {})
	if not hero_ent.is_empty():
		var cur_xp := int(hero_ent.get("xp", 0))
		if last_party_xp >= 0 and cur_xp > last_party_xp:
			_show_xp_banner("★ +%d XP GAINED!" % (cur_xp - last_party_xp))
		last_party_xp = cur_xp

	quick_chips_row.visible = not dm_collapsed and not in_combat and log_filter != "combat"
	if quick_chips_row.get_child_count() == 0:
		var found_dm := false
		var logs: Variant = state.get("log", state.get("logs", []))
		if typeof(logs) == TYPE_ARRAY and not logs.is_empty():
			for i in range(logs.size() - 1, -1, -1):
				var item: Variant = logs[i]
				if typeof(item) == TYPE_DICTIONARY and str(item.get("kind", "")) == "dm":
					_refresh_quick_chips("" if item.get("choicesLocked", false) else str(item.get("text", "")))
					found_dm = true
					break
		if not found_dm:
			_refresh_quick_chips("")


func _rebuild_initiative_bar(state: Dictionary, in_combat: bool) -> void:
	if in_combat and not initiative_bar.visible:
		initiative_bar.visible = true
		initiative_bar.modulate.a = 0.0
		create_tween().tween_property(initiative_bar, "modulate:a", 1.0, 0.25)
	elif not in_combat:
		initiative_bar.visible = false
	if not in_combat:
		for eid: String in init_slots.keys():
			(init_slots[eid] as Control).queue_free()
		init_slots.clear()
		return
	if init_round_lbl == null:
		init_round_lbl = Label.new()
		UIStyle.apply_cinzel_heading(init_round_lbl, 12, UIStyle.GOLD_LIGHT)
		init_hbox.add_child(init_round_lbl)
		init_end_btn = Button.new()
		init_end_btn.text = "End Turn [Space]"
		UIStyle.style_button_primary_crimson(init_end_btn)
		init_end_btn.pressed.connect(func() -> void: GameBridge.send_action("end_turn", {}, false))
		init_hbox.add_child(init_end_btn)
		init_flee_btn = Button.new()
		init_flee_btn.text = "Flee"
		init_flee_btn.pressed.connect(func() -> void: GameBridge.send_action("assess_flee", {}, false))
		init_hbox.add_child(init_flee_btn)
	var combat: Dictionary = state.get("combat", {})
	init_round_lbl.text = "RND %d" % int(combat.get("round", 1))

	var order: Array = combat.get("order", []) if typeof(combat.get("order")) == TYPE_ARRAY else []
	var turn_idx := int(combat.get("turnIndex", 0))
	var entities: Dictionary = state.get("entities", {})
	var keep := {}
	for i in range(order.size()):
		var eid := str(order[i])
		keep[eid] = true
		var ent: Dictionary = entities.get(eid, {})
		var is_cur := (i == turn_idx)
		var is_enemy := str(ent.get("faction", "")) == "enemy"
		var sig := "%s|%s|%s|%s" % [is_cur, is_enemy, str(ent.get("portrait", ent.get("name", ""))), _portrait_version(eid)]
		var slot: VBoxContainer = init_slots.get(eid)
		if slot == null:
			slot = VBoxContainer.new()
			slot.add_theme_constant_override("separation", 1)
			var hp_l := Label.new()
			hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hp_l.add_theme_font_size_override("font_size", 9)
			slot.add_child(hp_l)
			slot.set_meta("hp", hp_l)
			init_hbox.add_child(slot)
			init_slots[eid] = slot
			slot.modulate.a = 0.0
			create_tween().tween_property(slot, "modulate:a", 1.0, 0.25)
		if str(slot.get_meta("sig", "")) != sig:
			slot.set_meta("sig", sig)
			if slot.has_meta("port"):
				(slot.get_meta("port") as Control).queue_free()
			var ring_col := UIStyle.GOLD_LIGHT if is_cur else UIStyle.faction_color("enemy" if is_enemy else "ally")
			var port := UIStyle.make_circular_portrait(_load_portrait_tex(ent), 46 if is_cur else 40, ring_col, is_cur)
			slot.add_child(port)
			slot.move_child(port, 0)
			slot.set_meta("port", port)
			if is_cur:
				# Pop the portrait whose turn it now is.
				port.pivot_offset = Vector2(23, 23)
				port.scale = Vector2(0.8, 0.8)
				create_tween().tween_property(port, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var hp_lbl: Label = slot.get_meta("hp")
		var fallen := int(ent.get("hp", 0)) <= 0
		hp_lbl.text = "✝" if fallen else "%d" % int(ent.get("hp", 0))
		# A unit that falls fades back in the order instead of vanishing mid-round.
		var want_a := 0.35 if fallen else 1.0
		if bool(slot.get_meta("fallen", false)) != fallen:
			slot.set_meta("fallen", fallen)
			create_tween().tween_property(slot, "modulate", Color(0.75, 0.7, 0.7, want_a) if fallen else Color.WHITE, 0.4)
		hp_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.52) if is_cur else Color(0.86, 0.88, 0.94))
		init_hbox.move_child(slot, i + 1)
	for eid: String in init_slots.keys():
		if not keep.has(eid):
			var gone: Control = init_slots[eid]
			init_slots.erase(eid)
			var tw := create_tween()
			tw.tween_property(gone, "modulate:a", 0.0, 0.3)
			tw.tween_callback(gone.queue_free)
	init_hbox.move_child(init_end_btn, -1)
	init_hbox.move_child(init_flee_btn, -1)


func _rebuild_roster(state: Dictionary, is_camp: bool) -> void:
	var entities: Dictionary = state.get("entities", {})
	var party_ids: Array[String] = []
	var other_ids: Array[String] = []
	for eid_v: Variant in entities.keys():
		var eid := str(eid_v)
		var ent: Dictionary = entities[eid]
		var f := str(ent.get("faction", ""))
		if f == "party":
			if eid in state.get("partyIds", []):
				party_ids.append(eid)
		elif not is_camp and int(ent.get("hp", 1)) > 0:
			# The fallen leave the threats list; their bodies stay in the world.
			other_ids.append(eid)

	if roster_sep == null:
		roster_sep = Label.new()
		roster_sep.text = "NEARBY THREATS & NPCS"
		UIStyle.apply_cinzel_heading(roster_sep, 11, UIStyle.TEXT_MUTED)
		party_list.add_child(roster_sep)
	roster_sep.visible = not other_ids.is_empty() and not roster_collapsed

	var keep := {}
	var idx := 0
	for eid: String in party_ids + other_ids:
		if eid == other_ids.front() if not other_ids.is_empty() else false:
			party_list.move_child(roster_sep, idx)
			idx += 1
		keep[eid] = true
		var card := _sync_roster_card(eid, entities[eid], eid in party_ids)
		party_list.move_child(card, idx)
		idx += 1
	for eid: String in roster_cards.keys():
		if not keep.has(eid):
			var gone: Control = roster_cards[eid]
			roster_cards.erase(eid)
			gone.queue_free()
	_roster_dirty = true


## Returns the roster card for `eid`, updating its HP bar in place. The card is only rebuilt
## when something that changes its layout differs (name, active hero, faction, collapse, group).
func _sync_roster_card(eid: String, ent: Dictionary, is_party: bool) -> Control:
	var pgroups: Dictionary = GameBridge.game_state.get("partyGroups", {})
	var sig := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [ent.get("name", ""), eid == GameBridge.active_entity_id, ent.get("faction", ""),
		ent.get("disposition", ""), roster_collapsed, pgroups.get(eid, "group1"), ent.get("defense", 12), is_party, _portrait_version(eid),
		int(ent.get("hp", 0)) > 0]
	var card: Control = roster_cards.get(eid)
	var hp := int(ent.get("hp", 0))
	var mhp := maxi(1, int(ent.get("maxHp", 10)))
	if card != null and str(card.get_meta("sig", "")) == sig:
		if card.has_meta("hp_bar"):
			UIStyle.set_hp_bar(card.get_meta("hp_bar"), hp, mhp, "%d/%d" % [hp, mhp])
		return card
	var fresh := card == null
	if card != null:
		card.queue_free()
	card = _add_roster_card(eid, ent, is_party)
	card.set_meta("sig", sig)
	roster_cards[eid] = card
	if fresh:
		card.modulate.a = 0.0
		create_tween().tween_property(card, "modulate:a", 1.0, 0.22)
	return card


func _fit_roster() -> void:
	roster_scroll.custom_minimum_size.y = clampf(party_list.get_combined_minimum_size().y + 2, 56, 420)
	left_roster.offset_bottom = left_roster.offset_top + left_roster.get_combined_minimum_size().y


func _add_roster_card(eid: String, ent: Dictionary, is_party: bool) -> Control:
	var is_active := (eid == GameBridge.active_entity_id)
	var is_enemy := str(ent.get("faction", "")) == "enemy" or str(ent.get("disposition", "")) == "hostile"
	var ring_col := UIStyle.GOLD_LIGHT if is_active else UIStyle.faction_color("enemy" if is_enemy else "ally")
	var tex := _load_portrait_tex(ent)

	var card_p := PanelContainer.new()
	var bg := Color(0.11, 0.14, 0.21, 0.96) if is_active else UIStyle.OBSIDIAN_ELEVATED
	var bcol := UIStyle.GOLD_LIGHT if is_active else (Color(0.85, 0.24, 0.24, 0.45) if is_enemy else UIStyle.GOLD_DIM)
	var sb := UIStyle.make_panel_box(bg, bcol, 6, 2 if is_active else 1, 6 if is_active else 2)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	card_p.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	card_p.add_child(hbox)
	hbox.add_child(UIStyle.make_circular_portrait(tex, 42, ring_col, is_active))

	if not roster_collapsed:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		var top_r := HBoxContainer.new()
		var nl := Label.new()
		nl.text = str(ent.get("name", "Unit"))
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.tooltip_text = nl.text
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if is_party else (Color(0.96, 0.54, 0.54) if is_enemy else UIStyle.TEXT_PARCHMENT))
		top_r.add_child(nl)
		if is_party:
			var pgroups: Dictionary = GameBridge.game_state.get("partyGroups", {})
			var is_solo := str(pgroups.get(eid, "group1")) == "solo"
			var grp_btn := Button.new()
			grp_btn.text = "◇" if is_solo else "◆"
			grp_btn.custom_minimum_size = Vector2(22, 18)
			grp_btn.tooltip_text = "Solo (unlinked) — Click to link to party" if is_solo else "Linked (follows leader) — Click to unlink Solo"
			grp_btn.add_theme_font_size_override("font_size", 10)
			var eid_copy := eid
			var next_grp := "group1" if is_solo else "solo"
			grp_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("SFX_UiClick")
				GameBridge.send_action("set_party_group", {"memberId": eid_copy, "group": next_grp}, false)
			)
			top_r.add_child(grp_btn)
		var ac_l := Label.new()
		ac_l.text = "AC %d" % int(ent.get("defense", 12))
		ac_l.add_theme_font_size_override("font_size", 10)
		ac_l.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		top_r.add_child(ac_l)
		v.add_child(top_r)

		var hp := int(ent.get("hp", 0))
		var mhp := maxi(1, int(ent.get("maxHp", 10)))
		var hp_col := UIStyle.faction_color("ally" if is_party else ("enemy" if is_enemy else "neutral"))
		var hp_bar := UIStyle.make_hp_bar(hp, mhp, hp_col, 15, "%d/%d" % [hp, mhp])
		card_p.set_meta("hp_bar", hp_bar)
		v.add_child(hp_bar)
		if is_party and hp <= 0:
			# As in the original roster: a conscious ally can help a downed one up from here.
			var rescuer := _nearest_conscious_ally(eid)
			if not rescuer.is_empty():
				var help_btn := Button.new()
				help_btn.text = "✚ %s helps them up" % str(GameBridge.game_state.entities[rescuer].get("name", "Ally")).get_slice(" ", 0)
				help_btn.tooltip_text = "Use the Help action to revive them to 1 HP (the helper must be next to them)"
				help_btn.add_theme_font_size_override("font_size", 11)
				UIStyle.style_button_emerald(help_btn)
				var downed := eid
				help_btn.pressed.connect(func() -> void:
					GameBridge.send_action("ability", {"abilityId": "help_ally", "actorId": rescuer, "targetId": downed}, false)
				)
				v.add_child(help_btn)
		hbox.add_child(v)

	# Clickable overlay button inside panel
	card_p.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_on_entity_clicked(eid)
	)
	card_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	party_list.add_child(card_p)
	return card_p


## The conscious party member standing closest to `eid`, or "" if none.
func _nearest_conscious_ally(eid: String) -> String:
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	var target: Dictionary = ents.get(eid, {})
	var best := ""
	var best_d := 9999
	for pid: String in GameBridge.game_state.get("partyIds", []):
		var p: Dictionary = ents.get(pid, {})
		if pid == eid or p.is_empty() or int(p.get("hp", 0)) <= 0:
			continue
		var d := maxi(absi(int(p.get("x", 0)) - int(target.get("x", 0))), absi(int(p.get("z", 0)) - int(target.get("z", 0))))
		if d < best_d:
			best_d = d
			best = pid
	return best


func _rebuild_hero_dock(state: Dictionary) -> void:
	var entities: Dictionary = state.get("entities", {})
	var ent: Dictionary = entities.get(GameBridge.active_entity_id, {})
	if ent.is_empty():
		return

	var port_key := "%s|%s|%s" % [GameBridge.active_entity_id, str(ent.get("portrait", ent.get("name", ""))), _portrait_version(GameBridge.active_entity_id)]
	if port_key != dock_portrait_key:
		dock_portrait_key = port_key
		for c in portrait_holder.get_children():
			c.queue_free()
		var port := UIStyle.make_circular_portrait(_load_portrait_tex(ent), 52, UIStyle.GOLD_LIGHT, true)
		port.modulate.a = 0.0
		portrait_holder.add_child(port)
		create_tween().tween_property(port, "modulate:a", 1.0, 0.2)

	hero_name_lbl.text = str(ent.get("name", "Hero")).to_upper()
	hero_meta_lbl.text = "Lv%d · HP %d/%d · AC %d" % [
		int(ent.get("level", 1)), int(ent.get("hp", 10)),
		int(ent.get("maxHp", 10)), int(ent.get("defense", 12))
	]
	# Where the hero stands in the light matters for sneaking and for being shot at.
	var lit := scene_builder.light_at(int(ent.get("x", 0)), int(ent.get("z", 0)))
	if lit == 0:
		hero_meta_lbl.text += "\nIn darkness"
	elif lit == 1:
		hero_meta_lbl.text += "\nDim light"
	level_up_btn.visible = GameBridge.active_entity_id in GameBridge.level_up_ready_ids

	var combat: Dictionary = state.get("combat", {})
	var in_combat := bool(combat.get("active", false))
	var res_map: Dictionary = combat.get("combatantResources", {})
	var cur_res: Dictionary = res_map.get(GameBridge.active_entity_id, combat)
	var action_used := in_combat and not bool(cur_res.get("actionAvailable", true)) and not bool(cur_res.get("extraActionAvailable", false))
	var extra_attack := in_combat and action_used and bool(cur_res.get("extraAttackReady", false))
	var bonus_used := in_combat and not bool(cur_res.get("bonusAvailable", true))
	var move_cells := int(cur_res.get("movementLeft", ent.get("speed", 6)))

	action_badge.text = "⚔ EXTRA ATTACK" if extra_attack else ("△ ACT SPENT" if action_used else "▲ ACT")
	action_badge.modulate = Color(0.98, 0.80, 0.35) if extra_attack else (Color(0.55, 0.58, 0.64) if action_used else Color(0.32, 0.90, 0.56))
	bonus_badge.text = "◇ BON SPENT" if bonus_used else "◆ BON"
	bonus_badge.modulate = Color(0.55, 0.58, 0.64) if bonus_used else Color(0.98, 0.72, 0.28)
	move_badge.text = "→ %d FT" % ((move_cells * 5) if in_combat else (int(ent.get("speed", 6)) * 5))

	var tiles_sig := str([GameBridge.active_entity_id, action_bar_tab, ent.get("abilities", []), action_used, extra_attack, bonus_used, in_combat,
		bool(state.get("scene", {}).get("isCamp", false)), GameBridge.pending_action, GameBridge.pending_ability_id, ent.get("attributes", {}),
		_special_arrows().size(), _spell_scrolls().size()])
	if tiles_sig == dock_tiles_sig and tiles_flow.get_child_count() > 0:
		return
	dock_tiles_sig = tiles_sig
	for c in tiles_flow.get_children():
		tiles_flow.remove_child(c)
		c.queue_free()
	call_deferred("_number_tiles")

	if action_bar_tab == "combat":
		var seen_ids := {"basic_attack": true, "attack": true}
		_add_action_tile("✦\nAttack", "Target a foe with your equipped weapon.", func() -> void:
			_set_pending_mode("attack")
		)
		var abils: Variant = ent.get("abilities", [])
		if typeof(abils) == TYPE_ARRAY:
			for ab_v in abils:
				var ab_id := str(ab_v)
				var low_id := ab_id.to_lower()
				if seen_ids.has(low_id) or _is_spell_ability(ab_id):
					continue
				# Item actions show only while the pack holds something for them.
				if (low_id == "special_arrow" and _special_arrows().is_empty()) or (low_id == "read_scroll" and _spell_scrolls().is_empty()):
					continue
				seen_ids[low_id] = true
				_add_ability_tile(ab_id, action_used and not (low_id in ["second_wind", "bardic_inspiration", "action_surge"]) and not (extra_attack and _is_plain_weapon_attack(ab_id)))
		if not seen_ids.has("dodge"):
			seen_ids["dodge"] = true
			_add_action_tile("◆\nDodge", "Take Dodge stance (+defensive evasion until next turn).", func() -> void:
				GameBridge.send_action("ability", {"abilityId": "dodge", "targetId": GameBridge.active_entity_id}, true)
			)
		if not seen_ids.has("dash"):
			seen_ids["dash"] = true
			_add_action_tile("»\nDash", "Double movement speed this turn.", func() -> void:
				GameBridge.send_action("ability", {"abilityId": "dash", "targetId": GameBridge.active_entity_id}, true)
			)

	elif action_bar_tab == "spells":
		_add_action_tile("✦\nCast Bolt", "Hurl a targeted Arcane Bolt.", func() -> void:
			_set_pending_mode("cast")
		)
		var abils: Variant = ent.get("abilities", [])
		var spell_count := 0
		if typeof(abils) == TYPE_ARRAY:
			for ab_v in abils:
				var ab_id := str(ab_v)
				if _is_spell_ability(ab_id):
					_add_ability_tile(ab_id, action_used)
					spell_count += 1
		if spell_count == 0:
			var info := Label.new()
			info.text = "No leveled spells prepared — use Arcane Bolt or AI DM free-cast!"
			info.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
			tiles_flow.add_child(info)

	elif action_bar_tab == "common":
		for spec in [
			["◎\nInspect", "inspect", "Examine a target or object closely."],
			["❖\nInteract", "interact", "Activate a chest, door, altar, or lever."],
			["◆\nParley", "parley", "Speak or negotiate with an NPC."],
		]:
			var mode_s: String = spec[1]
			_add_action_tile(spec[0], spec[2], func() -> void: _set_pending_mode(mode_s))

	elif action_bar_tab == "skills":
		var attrs: Dictionary = ent.get("attributes", {})
		for sk_spec in [
			["Athletics", "might"], ["Acrobatics", "agility"], ["Stealth", "agility"], ["Sleight of Hand", "agility"],
			["Arcana", "intellect"], ["History", "intellect"], ["Investigation", "intellect"], ["Nature", "awareness"],
			["Religion", "intellect"], ["Perception", "awareness"], ["Insight", "awareness"], ["Medicine", "awareness"],
			["Survival", "awareness"], ["Persuasion", "presence"], ["Deception", "presence"], ["Intimidation", "presence"],
			["Performance", "presence"],
		]:
			var sk_name: String = sk_spec[0]
			var ak: String = sk_spec[1]
			# The same bonus the roll uses (attribute, proficiency, Expertise, Bless, Lucky), plus Guidance.
			var mod := GameBridge.check_bonus(ent, ak)
			var guided := GameBridge.has_condition(ent, "guided")
			var tip := "Roll %s: %+d (%s %+d, proficiency and other bonuses)%s" % [sk_name, mod, ak.capitalize(), floori((int(attrs.get(ak, 10)) - 10) / 2.0), ", Guidance +1d4" if guided else ""]
			var btn := Button.new()
			_set_tile_content(btn, "%s %+d%s" % [sk_name, mod, " +d4" if guided else ""], "", IconSet.skill_texture(sk_name, ak))
			btn.custom_minimum_size.y = 50
			btn.tooltip_text = tip
			UIStyle.style_ability_tile(btn, false, false)
			btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("SFX_UiClick")
				GameBridge.send_action("skill_check", {"skill": sk_name}, false)
			)
			tiles_flow.add_child(btn)


func _is_spell_ability(ab_id: String) -> bool:
	var low := ab_id.to_lower()
	for kw in ["bolt", "fire", "heal", "smite", "blast", "hex", "curse", "blessing", "missile", "ray", "shield", "sacred", "song", "thorn"]:
		if kw in low:
			return true
	return false


func _set_pending_mode(mode_str: String) -> void:
	AudioManager.play_sfx("SFX_UiClick")
	GameBridge.pending_action = mode_str
	if mode_str != "ability":
		GameBridge.pending_ability_id = ""
	_sync_targeting_ui()
	_rebuild_hero_dock(GameBridge.game_state)


func _cancel_targeting() -> void:
	if GameBridge.pending_action == "move" and GameBridge.pending_ability_id.is_empty():
		return
	GameBridge.pending_action = "move"
	GameBridge.pending_ability_id = ""
	AudioManager.play_sfx("SFX_UiClick")
	_sync_targeting_ui()
	_rebuild_hero_dock(GameBridge.game_state)


func _sync_targeting_ui() -> void:
	_update_aoe_template()
	var mode := GameBridge.pending_action
	var is_targeting := (mode != "move")
	if targeting_banner:
		targeting_banner.visible = is_targeting
		if is_targeting:
			var ab_name := GameBridge.pending_ability_id.replace("_", " ").capitalize() if not GameBridge.pending_ability_id.is_empty() else mode.capitalize()
			targeting_lbl.text = "✦ TARGETING: %s  —  Click target or [Right-Click / ESC] to cancel" % ab_name.to_upper()

	var hcol := Color(0.95, 0.80, 0.35, 0.24)
	var range_m := 2.4
	if mode == "attack":
		hcol = Color(0.95, 0.28, 0.28, 0.34)
		range_m = 3.0
	elif mode == "cast" or mode == "ability":
		hcol = Color(0.32, 0.72, 1.0, 0.34)
		range_m = float(int(GameBridge.abilities.get(GameBridge.pending_ability_id, {}).get("range", 6)) + _range_bonus(GameBridge.pending_ability_id)) * scene_builder.tile_size
	elif mode in ["interact", "inspect", "parley"]:
		hcol = Color(0.32, 0.88, 0.62, 0.32)
		range_m = 4.0
	tactical_cam.set_hover_ring_color(hcol)

	if is_targeting and scene_builder.units_by_id.has(GameBridge.active_entity_id) and is_instance_valid(scene_builder.units_by_id[GameBridge.active_entity_id]):
		var origin := (scene_builder.units_by_id[GameBridge.active_entity_id] as UnitController).global_position
		tactical_cam.set_targeting_visuals(true, origin, range_m, Color(hcol.r, hcol.g, hcol.b, 0.90), last_hover_world)
	else:
		tactical_cam.set_targeting_visuals(false, Vector3.ZERO, 0.0, Color.WHITE)


func _set_tile_content(btn: Button, caption: String, icon: String, art_override: Texture2D = null) -> void:
	# Match the icon from the shared ability catalogue, independent of the UI font.
	btn.accessibility_name = caption
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	btn.add_child(column)
	var art: Texture2D = art_override if art_override else UIStyle.action_texture(caption)
	if art == null:
		art = IconSet.ability_texture(caption)
	if art:
		var graphic := TextureRect.new()
		graphic.texture = art
		graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		graphic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		graphic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		graphic.custom_minimum_size.y = 24
		column.add_child(graphic)
	for is_icon in [true, false]:
		if is_icon and art:
			continue
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text = icon if is_icon else caption
		label.add_theme_font_size_override("font_size", 19 if is_icon else 11)
		if not is_icon:
			label.add_theme_font_override("font", UIStyle.font_body())
			label.add_theme_color_override("font_color", UIStyle.TEXT_PARCHMENT)
			var width := label.get_theme_font("font").get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			btn.custom_minimum_size.x = maxf(94, ceilf(width) + 12)
		column.add_child(label)


## BG3-style letter hotkeys for common actions. WASD/QE stay on the camera, C/I/J/M on panels.
const ACTION_HOTKEYS := {
	KEY_R: "attack", KEY_G: "cast", KEY_X: "dash", KEY_B: "dodge", KEY_Z: "jump", KEY_V: "shove",
	KEY_H: "hide", KEY_T: "parley", KEY_L: "inspect", KEY_U: "interact", KEY_SPACE: "end_turn",
}
const HOTKEY_LETTER := {
	"attack": "R", "cast": "G", "dash": "X", "dodge": "B", "jump": "Z", "shove": "V",
	"hide": "H", "parley": "T", "inspect": "L", "interact": "U", "end_turn": "Space",
}
const ACTION_TAB_KEYS := {KEY_F1: "combat", KEY_F2: "spells", KEY_F3: "common", KEY_F4: "skills"}


func _hotkey_for_caption(caption: String) -> String:
	var key: String = {"Attack": "attack", "Cast Bolt": "cast", "Dash": "dash", "Dodge": "dodge", "End Turn": "end_turn",
		"Inspect": "inspect", "Interact": "interact", "Parley": "parley"}.get(caption, "")
	return HOTKEY_LETTER.get(key, "")


## Small key badge in a tile's corner: the hotbar number on the left, the letter hotkey on the right.
func _add_keycap(btn: Button, text: String, left: bool) -> void:
	if text.is_empty():
		return
	var cap := Label.new()
	cap.text = text
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_font_size_override("font_size", 9)
	cap.add_theme_color_override("font_color", Color(0.86, 0.74, 0.42, 0.85) if not left else Color(0.70, 0.73, 0.80, 0.75))
	if left:
		cap.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		cap.position = Vector2(4, 1)
	else:
		cap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		cap.offset_left = -16
		cap.offset_right = -4
		cap.offset_top = 1
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn.add_child(cap)


func _number_tiles() -> void:
	var n := 0
	for c in tiles_flow.get_children():
		if c is Button and not c.is_queued_for_deletion():
			if n < 10:
				_add_keycap(c as Button, str((n + 1) % 10), true)
			n += 1


## Runs a letter hotkey. Works from any action-bar tab, like BG3's shortcuts.
func _run_action_hotkey(action: String) -> void:
	var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))
	match action:
		"attack", "cast", "inspect", "interact", "parley":
			_set_pending_mode(action)
		"end_turn":
			if in_combat:
				GameBridge.send_action("end_turn", {}, false)
		_:
			var ent: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
			var abils: Array = ent.get("abilities", []) if typeof(ent.get("abilities")) == TYPE_ARRAY else []
			var owned := false
			for a in abils:
				if str(a).to_lower() == action:
					owned = true
			if owned or action in ["dash", "dodge"]:
				_trigger_ability(action)
			else:
				_show_xp_banner("%s isn't one of your abilities" % action.capitalize())


## What the hero is about to throw or shoot (BG3: pick the flask or arrow first, then aim it).
var throw_item_name: String = ""
var throw_menu: PopupMenu
var throw_menu_ability: String = "throw_item"


## Items in the pack that can be thrown, plus a stone that is always at hand. Matches the server's list.
func _throwables() -> Array:
	var out: Array = []
	var rx := RegEx.create_from_string("(?i)alchemist|fire flask|oil flask|grease|water jug|acid|healing draught|healing potion")
	for it in GameBridge.game_state.get("inventory", []):
		if typeof(it) == TYPE_DICTIONARY and int(it.get("quantity", 0)) > 0 and rx.search(str(it.get("name", ""))) != null:
			out.append({"name": str(it.get("name")), "qty": int(it.get("quantity", 0))})
	out.append({"name": "Improvised Stone", "qty": -1})
	return out


## Special arrows in the pack (Arrow of Fire, Ice, Acid, Roaring Thunder).
func _special_arrows() -> Array:
	var out: Array = []
	var rx := RegEx.create_from_string("(?i)arrow of|(fire|ice|frost|acid|thunder) arrow")
	for it in GameBridge.game_state.get("inventory", []):
		if typeof(it) == TYPE_DICTIONARY and int(it.get("quantity", 0)) > 0 and rx.search(str(it.get("name", ""))) != null:
			out.append({"name": str(it.get("name")), "qty": int(it.get("quantity", 0))})
	return out


## Spell scrolls anyone can read, with the spell each one casts (matches the server's SPELL_SCROLLS).
const SCROLL_SPELLS := {"scroll of fireball": "fireball", "scroll of healing word": "healing_word", "scroll of chain lightning": "chain_lightning", "scroll of searing light": "searing_light"}


func _scroll_spell(item_name: String) -> String:
	var n := item_name.to_lower()
	for k: String in SCROLL_SPELLS:
		if n.contains(k):
			return SCROLL_SPELLS[k]
	return ""


func _spell_scrolls() -> Array:
	var out: Array = []
	for it in GameBridge.game_state.get("inventory", []):
		if typeof(it) == TYPE_DICTIONARY and int(it.get("quantity", 0)) > 0 and not _scroll_spell(str(it.get("name", ""))).is_empty():
			out.append({"name": str(it.get("name")), "qty": int(it.get("quantity", 0))})
	return out


func _menu_items() -> Array:
	if throw_menu_ability == "read_scroll":
		return _spell_scrolls()
	return _special_arrows() if throw_menu_ability == "special_arrow" else _throwables()


func _open_throw_menu(ab_id: String = "throw_item") -> void:
	throw_menu_ability = ab_id
	if ab_id == "special_arrow" and _special_arrows().is_empty():
		_show_xp_banner("No special arrows in the pack. Arms merchants sell them.")
		return
	if ab_id == "read_scroll" and _spell_scrolls().is_empty():
		_show_xp_banner("No spell scrolls in the pack. Curio merchants sell them.")
		return
	if throw_menu == null:
		throw_menu = PopupMenu.new()
		game_hud.add_child(throw_menu)
		throw_menu.id_pressed.connect(func(i: int) -> void:
			var items := _menu_items()
			if i < 0 or i >= items.size():
				return
			throw_item_name = str(items[i].get("name"))
			GameBridge.pending_action = "ability"
			GameBridge.pending_ability_id = throw_menu_ability
			_sync_targeting_ui()
			_rebuild_hero_dock(GameBridge.game_state)
			var verb := "Shoot" if throw_menu_ability == "special_arrow" else "Read" if throw_menu_ability == "read_scroll" else "Throw"
			_show_xp_banner("%s %s: pick a target" % [verb, throw_item_name])
		)
	throw_menu.clear()
	var items := _menu_items()
	for i in range(items.size()):
		var q := int(items[i].get("qty", 0))
		throw_menu.add_item("%s%s" % [items[i].get("name"), "" if q < 0 else "  ×%d" % q], i)
	throw_menu.reset_size()
	throw_menu.position = Vector2i(get_viewport().get_mouse_position()) - Vector2i(0, throw_menu.size.y + 8)
	throw_menu.popup()


func _trigger_ability(ab_id: String) -> void:
	var spec: Dictionary = GameBridge.abilities.get(ab_id, {})
	AudioManager.play_sfx("SFX_UiClick")
	if ab_id in ["throw_item", "special_arrow", "read_scroll"]:
		_open_throw_menu(ab_id)
		return
	if spec.get("target") == "self" or ab_id in ["second_wind", "dash", "dodge"]:
		GameBridge.send_action("ability", {"abilityId": ab_id, "targetId": GameBridge.active_entity_id}, true)
	else:
		GameBridge.pending_action = "ability"
		GameBridge.pending_ability_id = ab_id
		_sync_targeting_ui()
		_rebuild_hero_dock(GameBridge.game_state)


func _add_action_tile(label_txt: String, tip: String, on_press: Callable) -> Button:
	var btn := Button.new()
	var caption := label_txt.split("\n")[-1]
	var named := {"Interact": ["hand", "utility"], "Short Rest": ["tent", "heal"], "Long Rest": ["moon", "holy"]}
	var tile_art: Texture2D = IconSet.texture(named[caption][0], named[caption][1]) if named.has(caption) else null
	_set_tile_content(btn, caption, "", tile_art)
	var letter := _hotkey_for_caption(caption)
	btn.tooltip_text = tip + ("\nHotkey: %s" % letter if not letter.is_empty() else "")
	btn.custom_minimum_size.y = 50
	UIStyle.style_ability_tile(btn, false, false)
	_add_keycap(btn, letter, false)
	btn.pressed.connect(on_press)
	tiles_flow.add_child(btn)
	return btn


func _add_ability_tile(ab_id: String, spent: bool) -> void:
	var spec: Dictionary = GameBridge.abilities.get(ab_id, {})
	var pretty := str(spec.get("name", ab_id.replace("_", " ").capitalize()))
	var btn := Button.new()
	_set_tile_content(btn, pretty, str(spec.get("icon", "✦")))
	btn.tooltip_text = _ability_tooltip(ab_id, spec)
	btn.custom_minimum_size.y = 50
	UIStyle.style_ability_tile(btn, GameBridge.pending_ability_id == ab_id, spent)
	var letter := str(HOTKEY_LETTER.get(ab_id.to_lower(), ""))
	if not letter.is_empty():
		btn.tooltip_text += "\nHotkey: %s" % letter
	_add_keycap(btn, letter, false)
	btn.pressed.connect(func() -> void: _trigger_ability(ab_id))
	tiles_flow.add_child(btn)


## What clicking this object will do, BG3-style, so props explain themselves on hover.
func _interactable_hint(it: Dictionary, aiming: bool = false) -> String:
	var kind := str(it.get("type", ""))
	var st := str(it.get("state", ""))
	var spent := st in ["used", "open", "disarmed"]
	match kind:
		"hanging_chandelier":
			if spent:
				return "Wreckage"
			if aiming:
				return "Click to shoot its chain: it falls on whoever is below"
			return "Aim an attack at it to drop it on whoever stands below"
		"bear_trap", "tripwire", "arcane_mine":
			if spent:
				return "A spent trap"
			return "[color=#f87171]Trap[/color] · Click to disarm (DC %d) · Or shoot it to set it off" % int(it.get("trapDC", 12))
		"corpse":
			var base := "Already searched" if spent else "Click to search the body"
			if not bool(it.get("spokenWith", false)) and _party_can_speak_with_dead():
				base += " · Right-click to Speak with Dead"
			return base
		"chest":
			if st == "locked":
				return "Locked · Click to pick the lock · Right-click to force it"
			return "Already emptied" if spent else "Click to open"
		"lever":
			return "Click to pull"
		"door":
			return "Locked" if st == "locked" else "Click to interact"
		"sign", "bookstand":
			return "Click to read"
		"brazier":
			return "Burning · Cold puts it out" if st == "lit" else "Unlit · Any fire lights it"
		"cracked_wall":
			return "Weak wall · Smash it or blow it open"
		"pressure_plate":
			return "Stand on it, or push something onto it"
		"push_block":
			return "Click to push it a tile"
	return "Click to Interact · Right-Click for options"


func _on_entity_hovered(eid: String, it_id: String) -> void:
	hovered_entity_id = eid
	hovered_interactable_id = it_id
	scene_builder.set_hovered_entity(eid)
	scene_builder.set_hovered_interactable(it_id)
	var aiming_at_chandelier := false
	if not it_id.is_empty() and scene_builder.interactables_by_id.has(it_id) and GameBridge.pending_action == "ability":
		var a_data: Dictionary = scene_builder.interactables_by_id[it_id].get("data", {})
		aiming_at_chandelier = str(a_data.get("type", "")) == "hanging_chandelier" and str(a_data.get("state", "")) != "used"
	if not it_id.is_empty() and scene_builder.interactables_by_id.has(it_id) and (GameBridge.pending_action == "move" or aiming_at_chandelier):
		var it_entry: Dictionary = scene_builder.interactables_by_id[it_id]
		var it_data: Dictionary = it_entry.get("data", {})
		var it_name := str(it_data.get("name", "Object"))
		hover_hud_lbl.text = "[b][color=#5eead4]%s[/color][/b]\n[color=#cbd5e1]%s[/color]" % [it_name, _interactable_hint(it_data, aiming_at_chandelier)]
		hover_hud_panel.visible = true
		_place_hints()
		return
	if eid.is_empty() and it_id.is_empty() and GameBridge.pending_action == "move":
		if hover_hud_panel and not bool(GameBridge.game_state.get("combat", {}).get("active", false)):
			hover_hud_panel.visible = false
	elif hovered_cell.x >= 0:
		hover_query_timer.start()


func _on_cell_hovered(cx: int, cz: int) -> void:
	if not game_hud.visible or GameBridge.game_state.is_empty():
		return
	if autotest_hover_lock.x >= 0 and Vector2i(cx, cz) != autotest_hover_lock:
		return
	hovered_cell = Vector2i(cx, cz)
	_update_aoe_template()
	var scene: Dictionary = GameBridge.game_state.get("scene", {})
	var w := int(scene.get("width", 18))
	var d := int(scene.get("depth", 18))
	if cx < 0 or cz < 0 or cx >= w or cz >= d:
		hover_hud_panel.visible = false
		tactical_cam.render_path_breadcrumbs([], false)
		return

	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	var hero: Dictionary = ents.get(GameBridge.active_entity_id, {})
	var hx := int(hero.get("x", cx))
	var hz := int(hero.get("z", cz))
	# Mid-walk the server already has the hero at the destination: preview from where they really are.
	var vis_cell := _hero_walking_cell()
	if vis_cell.x >= 0:
		hx = vis_cell.x
		hz = vis_cell.y
	last_hover_world = Vector3((float(cx) + 0.5) * scene_builder.tile_size, 0.0, (float(cz) + 0.5) * scene_builder.tile_size)

	# 0ms Instant local A* breadcrumbs
	if GameBridge.pending_action == "move":
		var lpath := scene_builder.compute_local_path(Vector2i(hx, hz), hovered_cell)
		var lcells: Array = lpath.get("cells", [])
		var lhaz := str(lpath.get("hazard", ""))
		var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))
		var budget := _movement_budget()
		tactical_cam.render_path_breadcrumbs(lcells, not lhaz.is_empty(), budget.x if in_combat else -1, budget.y if in_combat else 0)
		if not lhaz.is_empty() or in_combat:
			var lines: Array[String] = []
			if in_combat:
				var steps := maxi(0, lcells.size() - 1)
				var ft := int(lpath.get("dist_ft", 0))
				if steps <= budget.x:
					lines.append("[color=#94a3b8]Move: %d ft[/color] [color=#64748b](%d ft left after)[/color]" % [ft, (budget.x - steps) * 5])
				elif steps <= budget.x + budget.y:
					lines.append("[color=#fb923c]Move: %d ft · needs Dash[/color]" % ft)
				else:
					lines.append("[color=#f87171]Move: %d ft · too far (%d ft left)[/color]" % [ft, budget.x * 5])
			if not lhaz.is_empty():
				lines.append("[color=#fb923c]⚠ Hazard: %s[/color]" % lhaz.capitalize())
			hover_hud_lbl.text = "\n".join(lines)
			hover_hud_panel.visible = not lines.is_empty()
			if hover_hud_panel.visible:
				_place_hints()
		elif hovered_entity_id.is_empty():
			hover_hud_panel.visible = false
	else:
		tactical_cam.render_path_breadcrumbs([], false)
		_sync_targeting_ui()

	if not hovered_entity_id.is_empty() or GameBridge.pending_action != "move":
		hover_query_timer.start()


## Movement left this turn in cells (x), and extra cells a Dash would add if the action is free (y).
func _movement_budget() -> Vector2i:
	var combat: Dictionary = GameBridge.game_state.get("combat", {})
	var ent: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	var res: Dictionary = combat.get("combatantResources", {}).get(GameBridge.active_entity_id, combat)
	var left := int(res.get("movementLeft", ent.get("speed", 6)))
	var can_dash := bool(res.get("actionAvailable", true)) or bool(res.get("extraActionAvailable", false))
	return Vector2i(left, int(ent.get("speed", 6)) if can_dash else 0)


## Enemy turns: the camera follows the enemy that moved farthest, then returns to the party.
func _follow_enemy_turn(state: Dictionary, walked_paths: Dictionary) -> bool:
	if not tactical_cam.follow_enabled or walked_paths.is_empty():
		return false
	var entities: Dictionary = state.get("entities", {})
	var best_id := ""
	var best_len := 1
	for eid_v: Variant in walked_paths.keys():
		var eid := str(eid_v)
		var path: Variant = walked_paths[eid_v]
		if eid in state.get("partyIds", []) or typeof(path) != TYPE_ARRAY:
			continue
		if str(entities.get(eid, {}).get("faction", "")) != "enemy":
			continue
		if (path as Array).size() > best_len:
			best_len = (path as Array).size()
			best_id = eid
	var u: UnitController = scene_builder.units_by_id.get(best_id)
	if u == null or not is_instance_valid(u):
		return false
	enemy_cam_seq += 1
	var my_seq := enemy_cam_seq
	tactical_cam.set_follow_target(u, true)
	_return_camera_after_enemy(u, my_seq)
	return true


func _return_camera_after_enemy(u: UnitController, my_seq: int) -> void:
	if GameBridge.fast_enemy_turns:
		Engine.time_scale = 2.0
	var waited := 0.0
	while waited < 6.0 and is_instance_valid(u) and not u.path_queue.is_empty():
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	await get_tree().create_timer(0.7).timeout
	if my_seq == enemy_cam_seq:
		Engine.time_scale = 1.0
	if my_seq != enemy_cam_seq or GameBridge.enemy_playback:
		return
	var hero: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	if hero and is_instance_valid(hero) and not tactical_cam.cinematic:
		tactical_cam.set_follow_target(hero, true)


## The cell the active hero is walking through right now, or (-1, -1) when they're standing still.
func _hero_walking_cell() -> Vector2i:
	var u: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	if not is_instance_valid(u) or not u.is_moving():
		return Vector2i(-1, -1)
	var ts := scene_builder.tile_size
	var c := Vector2i(floori(u.global_position.x / ts), floori(u.global_position.z / ts))
	if not scene_builder.is_walkable_cell(c):
		# Rounding a corner can put the body over a wall cell for a moment: use the next waypoint's cell.
		var nxt: Vector3 = u.path_queue[0].point if not u.path_queue.is_empty() else u.global_position
		c = Vector2i(floori(nxt.x / ts), floori(nxt.z / ts))
	return c


func _unit_hover_lines(eid: String) -> Array[String]:
	var out: Array[String] = []
	var ent: Dictionary = GameBridge.game_state.get("entities", {}).get(eid, {})
	if ent.is_empty():
		return out
	var fac := str(ent.get("faction", ""))
	var hostile := fac == "enemy" or str(ent.get("disposition", "")) == "hostile"
	var col := "#f87171" if hostile else ("#f3d678" if fac == "party" else "#6ee7b7")
	var lvl := int(ent.get("level", 0))
	out.append("[b][color=%s]%s[/color][/b]%s" % [col, str(ent.get("name", "?")), ("  [color=#94a3b8]Lv %d[/color]" % lvl) if lvl > 0 else ""])
	out.append("[color=#cbd5e1]HP %d/%d · AC %d[/color]" % [int(ent.get("hp", 0)), int(ent.get("maxHp", 0)), int(ent.get("defense", ent.get("ac", 10)))])
	var conds: Array[String] = []
	for c: Variant in ent.get("conditions", []):
		if typeof(c) != TYPE_DICTIONARY or str(c.get("id", "")) in ["elixir"]:
			continue
		var t := int(c.get("turns", -1))
		conds.append("%s%s" % [str(c.get("name", c.get("id", ""))), (" (%d)" % t) if t > 0 and t < 50 else ""])
	if not conds.is_empty():
		out.append("[color=#fbbf24]%s[/color]" % ", ".join(conds.slice(0, 4)))
	return out


func _fire_debounced_tactical_query() -> void:
	if not game_hud.visible or GameBridge.game_state.is_empty() or hovered_cell.x < 0:
		return
	var cx := hovered_cell.x
	var cz := hovered_cell.y
	GameBridge.query_tactical(cx, cz, func(data: Dictionary) -> void:
		if not game_hud.visible:
			return
		var lines: Array[String] = []
		var prev: Variant = data.get("hoverPreview", null)
		var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))
		var surf_warn := str(data.get("surfaceWarning", ""))
		var has_preview: bool = (typeof(prev) == TYPE_DICTIONARY and not (prev as Dictionary).is_empty())
		if has_preview:
			var hpct := int(prev.get("hitChancePct", 0))
			var dmg := str(prev.get("estimatedDamage", ""))
			lines.append("[b][color=#f3d678]%s[/color][/b]" % str(prev.get("targetName", "Target")))
			var hit_col := "#4ade80" if hpct >= 65 else ("#facc15" if hpct >= 40 else "#f87171")
			lines.append("%s · [color=%s]%d%% HIT[/color] (%s DMG)" % [str(prev.get("abilityName", "Attack")), hit_col, hpct, dmg])
			if bool(prev.get("blocked", false)):
				lines.append("[color=#f87171]%s[/color]" % str(prev.get("blockedReason", "Out of range")))
			var aff := str(prev.get("affinity", ""))
			if not aff.is_empty():
				lines.append("[color=#fbbf24]%s[/color]" % aff)
		elif in_combat:
			var dist_ft := int(data.get("distFt", 0))
			lines.append("[color=#94a3b8]Move: %d ft[/color]" % dist_ft)
		if not surf_warn.is_empty():
			lines.append("[color=#fb923c]⚠ %s[/color]" % surf_warn)
		# Hovering a creature outside of aiming shows who it is, BG3-style: HP, AC and what ails it.
		if not has_preview and not hovered_entity_id.is_empty():
			var unit_lines := _unit_hover_lines(hovered_entity_id)
			if not unit_lines.is_empty():
				lines = unit_lines + lines
				has_preview = true
		var area_line := _aoe_hits_line()
		if not area_line.is_empty():
			lines.append(area_line)
			has_preview = true
		hover_hud_lbl.text = "\n".join(lines)
		hover_hud_panel.visible = (has_preview or in_combat or not surf_warn.is_empty()) and not lines.is_empty()
		if hover_hud_panel.visible:
			_place_hints()
	)


func _on_context_menu_requested(screen_pos: Vector2, eid: String, it_id: String) -> void:
	context_target_eid = eid
	context_target_it = it_id
	quick_context_menu.clear()
	if not eid.is_empty():
		var ents: Dictionary = GameBridge.game_state.get("entities", {})
		var ename := str(ents.get(eid, {}).get("name", "Unit"))
		quick_context_menu.add_icon_item(IconSet.texture("sword", "physical", 0.75), "Attack %s" % ename, 1)
		quick_context_menu.add_icon_item(IconSet.texture("chat", "utility", 0.75), "Parley with %s" % ename, 2)
		quick_context_menu.add_icon_item(IconSet.texture("magnify", "guard", 0.75), "Inspect %s" % ename, 3)
		if _is_merchant(ents.get(eid, {})) and not bool(ents.get(eid, {}).get("caughtThief", false)):
			quick_context_menu.add_icon_item(IconSet.texture("coin", "utility", 0.75), "Trade with %s" % ename, 6)
		var pe: Dictionary = ents.get(eid, {})
		if str(pe.get("faction", "")) == "npc" and str(pe.get("disposition", "")) != "hostile" and not bool(pe.get("pickpocketed", false)) and not bool(GameBridge.game_state.get("combat", {}).get("active", false)):
			quick_context_menu.add_icon_item(IconSet.texture("hand", "utility", 0.75), "Pickpocket %s (Sleight of Hand)" % ename, 9)
	elif not it_id.is_empty():
		quick_context_menu.add_icon_item(IconSet.texture("hand", "utility", 0.75), "Interact / Examine", 4)
		for itd in GameBridge.game_state.get("scene", {}).get("interactables", []):
			if typeof(itd) == TYPE_DICTIONARY and str(itd.get("id", "")) == it_id and str(itd.get("type", "")) == "chest" and str(itd.get("state", "")) == "locked":
				quick_context_menu.add_icon_item(IconSet.texture("key", "utility", 0.75), "Pick the lock (Agility DC 13, needs lockpicks)", 7)
				quick_context_menu.add_icon_item(IconSet.texture("hammer", "physical", 0.75), "Force it open (Might DC 15, loud)", 8)
		for itd in GameBridge.game_state.get("scene", {}).get("interactables", []):
			if typeof(itd) == TYPE_DICTIONARY and str(itd.get("id", "")) == it_id and str(itd.get("type", "")) == "corpse" and not bool(itd.get("spokenWith", false)) and _party_can_speak_with_dead():
				quick_context_menu.add_icon_item(IconSet.texture("chat", "utility", 0.75), "Speak with Dead", 10)
		quick_context_menu.add_icon_item(IconSet.texture("magnify", "guard", 0.75), "Inspect Closely (AI DM)", 5)
	if quick_context_menu.item_count > 0:
		quick_context_menu.position = Vector2i(screen_pos)
		quick_context_menu.popup()


## A living Warden, Arcanist or Warlock in the party can question the dead.
func _party_can_speak_with_dead() -> bool:
	for pid: String in GameBridge.game_state.get("partyIds", []):
		var pm: Dictionary = GameBridge.game_state.get("entities", {}).get(pid, {})
		if int(pm.get("hp", 0)) > 0 and str(pm.get("archetype", "")) in ["warden", "arcanist", "warlock"]:
			return true
	return false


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
		6:
			modals_overlay.open_trade(context_target_eid)
		7:
			GameBridge.send_action("interact", {"interactableId": context_target_it, "interactMode": "lockpick"}, true)
		8:
			GameBridge.send_action("interact", {"interactableId": context_target_it, "interactMode": "force"}, true)
		9:
			GameBridge.send_action("pickpocket", {"npcId": context_target_eid, "actorId": GameBridge.active_entity_id}, true)
		10:
			GameBridge.send_action("interact", {"interactableId": context_target_it, "interactMode": "speak_with_dead"}, true)


func _split_choices(text: String) -> Dictionary:
	var story := PackedStringArray()
	var options: Array[Dictionary] = []
	var tagged := RegEx.new()
	tagged.compile(r"^(?:[-•*]|\d+[.)])?\s*\[([^\]]{1,75})\]\s*[:—-]?\s*(.+)$")
	var numbered := RegEx.new()
	numbered.compile(r"^(\d+)[.)]\s+(.+)$")
	for line in text.split("\n"):
		var clean := line.strip_edges().replace("*", "")
		var found := tagged.search(clean)
		if not found:
			found = numbered.search(clean)
		if found and _markup_choice(found.get_string(1), found.get_string(2)):
			continue
		if found and options.size() < 5:
			var tag := found.get_string(1)
			var desc := found.get_string(2).strip_edges().trim_prefix("*").trim_suffix("*")
			options.append({"tag": "Choice " + tag if tag.is_valid_int() else tag, "desc": desc})
		else:
			story.append(line)
	return {"body": "\n".join(story).strip_edges(), "options": options}


## Leftover layout markup ("[div]", "[/div ]") or a choice with no words is not a choice.
static func _markup_choice(tag: String, desc: String) -> bool:
	var t := tag.strip_edges().trim_prefix("[").trim_prefix("/").strip_edges().to_lower()
	if t.get_slice(" ", 0) in ["div", "span", "p", "br", "section", "center", "font"]:
		return true
	var letters := RegEx.new()
	letters.compile("[A-Za-z]")
	return letters.search(desc) == null


func _refresh_quick_chips(text: String) -> void:
	for c in quick_chips_row.get_children():
		quick_chips_row.remove_child(c)
		c.queue_free()
	var options: Array = _split_choices(text).options
	if options.is_empty():
		options = [{"tag":"Explore", "desc":"Search the surrounding area carefully."}, {"tag":"Prepare", "desc":"Ready weapons and advance cautiously."}]
	for opt in options:
		var tag := str(opt.tag)
		var desc := str(opt.desc)
		var message := "[%s] %s" % [tag, desc]
		var chip := Button.new()
		chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
		chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chip.add_theme_font_override("font", UIStyle.font_body())
		chip.add_theme_font_size_override("font_size", 12)
		chip.text = tag + "   ›   " + (desc.left(110) + "…" if desc.length() > 110 else desc)
		chip.tooltip_text = message
		var accent := Color("f0bc66") if "DC" in tag else Color("78bdbd")
		var frame := UIStyle.make_panel_box(Color("182434"), accent, 4, 0, 0)
		frame.border_width_left = 3
		frame.content_margin_left = 10
		frame.content_margin_right = 8
		frame.content_margin_top = 7
		frame.content_margin_bottom = 7
		chip.add_theme_stylebox_override("normal", frame)
		chip.pressed.connect(func() -> void:
			if GameBridge.is_busy or not GameBridge.pending_check.is_empty() or GameBridge.game_state.get("combat", {}).get("active", false):
				return
			AudioManager.play_sfx("SFX_UiClick")
			_send_player_message(message)
		)
		quick_chips_row.add_child(chip)


## Redraws the roster, turn order and hero dock once new portraits are ready.
func _refresh_portraits() -> void:
	_portrait_refresh_queued = false
	if not game_hud.visible:
		return
	var state := GameBridge.game_state
	_rebuild_initiative_bar(state, bool(state.get("combat", {}).get("active", false)))
	_rebuild_roster(state, bool(state.get("scene", {}).get("isCamp", false)))
	_rebuild_hero_dock(state)


func _portrait_version(eid: String) -> String:
	return portrait_studio.version_of(eid) if portrait_studio else ""


func _load_portrait_tex(ent: Dictionary) -> Texture2D:
	if portrait_studio:
		var own := portrait_studio.portrait_for(str(ent.get("id", "")), ent)
		if own != null:
			return own
	var p_key := _guess_portrait_key(ent)
	var p_path := "res://assets/portraits/T_Portrait_%s.png" % p_key
	if ResourceLoader.exists(p_path):
		return load(p_path) as Texture2D
	return null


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


## An exit the hero is walking to: once they arrive, the travel prompt opens by itself.
var pending_exit_id: String = ""
var pending_exit_armed: bool = false


func _check_pending_exit() -> void:
	if pending_exit_id.is_empty() or GameBridge.is_busy:
		return
	var unit := scene_builder.units_by_id.get(GameBridge.active_entity_id) as UnitController
	if not pending_exit_armed or (unit and (not unit.path_queue.is_empty() or unit.jump_duration > 0)):
		return
	var id := pending_exit_id
	pending_exit_id = ""
	var state := GameBridge.game_state
	if state.get("combat", {}).get("active", false):
		return
	for gate in state.get("scene", {}).get("exits", []):
		if str(gate.id) != id:
			continue
		for pid: String in state.get("partyIds", []):
			var pm: Dictionary = state.entities.get(pid, {})
			if not pm.is_empty() and int(pm.get("hp", 0)) > 0 and maxi(absi(int(pm.x) - int(gate.x)), absi(int(pm.z) - int(gate.z))) <= 1:
				_on_exit_clicked(id)
				return
		_show_xp_banner("Couldn't reach %s" % str(gate.get("label", "the exit")))


func _on_exit_clicked(exit_id: String) -> void:
	if GameBridge.is_busy or not GameBridge.pending_check.is_empty():
		return
	if _world_click_blocked():
		return
	_cancel_targeting()
	var state := GameBridge.game_state
	var hero: Dictionary = state.entities.get(GameBridge.active_entity_id, {})
	if hero.is_empty() or int(hero.hp) <= 0:
		_show_xp_banner("Choose a conscious hero")
		return
	if state.get("combat", {}).get("active", false):
		_show_xp_banner("Finish combat or flee first")
		return
	for gate in state.scene.get("exits", []):
		if str(gate.id) != exit_id:
			continue
		if gate.get("locked", false):
			_show_xp_banner(str(gate.get("lockReason", "The passage is sealed")))
			return
		var unit := scene_builder.units_by_id.get(GameBridge.active_entity_id) as UnitController
		if unit and (not unit.path_queue.is_empty() or unit.jump_duration > 0):
			_show_xp_banner("Wait for your hero to arrive")
			return
		# The party travels together: anyone standing at the exit will do.
		var distance := 999
		for pid: String in state.get("partyIds", []):
			var pm: Dictionary = state.entities.get(pid, {})
			if not pm.is_empty() and int(pm.get("hp", 0)) > 0:
				distance = mini(distance, maxi(absi(int(pm.x) - int(gate.x)), absi(int(pm.z) - int(gate.z))))
		if distance > 1:
			# Walk there, then ask about travelling once the hero arrives (no second click needed).
			_show_xp_banner("Heading to %s" % str(gate.get("label", "the exit")))
			pending_exit_id = exit_id
			pending_exit_armed = false
			GameBridge.send_action("move", {"targetX": gate.x, "targetZ": gate.z}, false)
			return
		pending_exit_id = ""
		var dialog := ConfirmationDialog.new()
		dialog.title = "Leave " + str(state.scene.name)
		dialog.dialog_text = "Take the party through %s?" % str(gate.label)
		dialog.ok_button_text = "Travel"
		dialog.cancel_button_text = "Stay"
		dialog.exclusive = true
		UIStyle.style_dialog(dialog)
		add_child(dialog)
		dialog.confirmed.connect(func() -> void:
			if GameBridge.game_state.scene.id == state.scene.id:
				GameBridge.send_action("travel_exit", {"exitId": exit_id}, true)
		)
		dialog.visibility_changed.connect(func() -> void:
			if not dialog.visible:
				dialog.queue_free()
		)
		dialog.popup_centered(Vector2i(380, 150))
		return


func _on_ground_clicked(cx: int, cz: int) -> void:
	if GameBridge.game_state.is_empty():
		return
	pending_exit_id = ""
	if _world_click_blocked():
		return
	if GameBridge.pending_action == "ability":
		var ability := GameBridge.pending_ability_id
		var spec: Dictionary = GameBridge.abilities.get(ability, {})
		# A scroll aims like the spell written on it.
		if ability == "read_scroll":
			spec = GameBridge.abilities.get(_scroll_spell(throw_item_name), spec)
		if spec.get("target") == "tile" or int(spec.get("radius", 0)) > 0:
			_cancel_targeting()
			var tp := {"abilityId": ability, "targetX": cx, "targetZ": cz}
			if ability in ["throw_item", "special_arrow", "read_scroll"] and not throw_item_name.is_empty():
				tp["itemName"] = throw_item_name
			GameBridge.send_action("ability", tp)
		elif scene_builder.aiming_single_target() and not _prop_under_cursor(cx, cz).is_empty():
			var prop := _prop_under_cursor(cx, cz)
			_cancel_targeting()
			GameBridge.send_action("ability", {"abilityId": ability, "targetX": int(prop.x), "targetZ": int(prop.z)})
		else:
			_show_xp_banner("Choose a character")
		return
	if GameBridge.pending_action != "move":
		_cancel_targeting()
		return
	var wp := Vector3((float(cx) + 0.5) * scene_builder.tile_size, scene_builder.ground_y(cx, cz), (float(cz) + 0.5) * scene_builder.tile_size)
	if scene_builder.vfx_manager:
		scene_builder.vfx_manager.spawn_click_ring(wp, UIStyle.GOLD_LIGHT)
	AudioManager.play_sfx("SFX_UiClick")
	tactical_cam.follow_paused_by_pan = false
	# A new order mid-walk (out of combat) starts from where the hero is now, not from the old destination.
	var walking := _hero_walking_cell()
	if walking.x >= 0 and not bool(GameBridge.game_state.get("combat", {}).get("active", false)):
		var ent: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
		if not ent.is_empty():
			ent["x"] = walking.x
			ent["z"] = walking.y
	GameBridge.send_action("move", {"targetX": cx, "targetZ": cz}, false)


## The breakable prop the player clicked: the one drawn nearest the cursor on screen, or else the
## one in the clicked cell. A click on a tall prop lands on the ground behind it, so check the screen.
func _prop_under_cursor(cx: int, cz: int) -> Dictionary:
	var mouse := get_viewport().get_mouse_position()
	var cam := get_viewport().get_camera_3d()
	var best: Dictionary = {}
	var best_d := 46.0
	if cam:
		for obs in GameBridge.game_state.get("scene", {}).get("obstacles", []):
			if not str(obs.get("type", "")) in GameBridge.breakable_props:
				continue
			var ox := int(obs.get("x", 0))
			var oz := int(obs.get("z", 0))
			var wp := Vector3((ox + 0.5) * scene_builder.tile_size, scene_builder.ground_y(ox, oz) + 0.7, (oz + 0.5) * scene_builder.tile_size)
			if cam.is_position_behind(wp):
				continue
			var d := cam.unproject_position(wp).distance_to(mouse)
			if d < best_d:
				best_d = d
				best = obs
	if best.is_empty():
		best = scene_builder.breakable_prop_at(cx, cz)
	return best


func _on_entity_clicked(eid: String) -> void:
	if _world_click_blocked():
		return
	var entities: Dictionary = GameBridge.game_state.get("entities", {})
	if not entities.has(eid):
		return
	var ent: Dictionary = entities[eid]
	if eid in GameBridge.game_state.get("partyIds", []) and GameBridge.pending_action in ["move", "attack"]:
		GameBridge.active_entity_id = eid
		if scene_builder.units_by_id.has(eid) and is_instance_valid(scene_builder.units_by_id[eid]):
			tactical_cam.set_follow_target(scene_builder.units_by_id[eid] as Node3D, true)
		AudioManager.play_sfx("SFX_UiClick")
		_on_state_updated(GameBridge.game_state, {})
		return

	var tw := Vector3((float(ent.get("x", 0)) + 0.5) * scene_builder.tile_size, scene_builder.ground_y(int(ent.get("x", 0)), int(ent.get("z", 0))), (float(ent.get("z", 0)) + 0.5) * scene_builder.tile_size)
	if scene_builder.vfx_manager:
		var rcol := Color(0.95, 0.30, 0.30) if str(ent.get("faction", "")) == "enemy" else Color(0.32, 0.78, 0.96)
		scene_builder.vfx_manager.spawn_click_ring(tw, rcol)

	var mode := GameBridge.pending_action
	var hero: Dictionary = entities.get(GameBridge.active_entity_id, {})
	var cheb := maxi(absi(int(hero.get("x", 0)) - int(ent.get("x", 0))), absi(int(hero.get("z", 0)) - int(ent.get("z", 0))))
	var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))

	if mode == "parley" or (mode == "move" and ent.get("faction") == "npc" and ent.get("disposition") != "hostile"):
		_cancel_targeting()
		GameBridge.send_dm_chat("Parley with %s." % str(ent.get("name", eid)), "action")
	elif mode == "inspect":
		_cancel_targeting()
		GameBridge.send_dm_chat("Inspect %s closely." % str(ent.get("name", eid)), "action")
	elif mode == "ability" and not GameBridge.pending_ability_id.is_empty():
		var ab := GameBridge.pending_ability_id
		_cancel_targeting()
		var ep := {"abilityId": ab, "targetId": eid}
		if ab in ["throw_item", "special_arrow", "read_scroll"] and not throw_item_name.is_empty():
			ep["itemName"] = throw_item_name
		GameBridge.send_action("ability", ep, true)
	elif mode == "cast":
		_cancel_targeting()
		GameBridge.send_action("ability", {"abilityId": "arcane_bolt", "targetId": eid}, true)
	elif mode != "attack":
		# A neutral click never commits movement or spends a combat resource.
		_on_context_menu_requested(get_viewport().get_mouse_position(), eid, "")
	elif not in_combat and cheb > 1:
		# Auto-approach out-of-range enemy cleanly toward nearest adjacent tile
		var tx := int(ent.get("x", 0))
		var tz := int(ent.get("z", 0))
		var lp := scene_builder.compute_local_path(Vector2i(int(hero.get("x", 0)), int(hero.get("z", 0))), Vector2i(tx, tz))
		var lcells: Array = lp.get("cells", [])
		if lcells.size() >= 2:
			var step_cell: Dictionary = lcells[maxi(0, lcells.size() - 2)]
			GameBridge.send_action("move", {"targetX": int(step_cell.get("x", tx)), "targetZ": int(step_cell.get("z", tz))}, false)
		else:
			GameBridge.send_action("attack", {"targetId": eid}, true)
	else:
		_cancel_targeting()
		GameBridge.send_action("attack", {"targetId": eid}, true)


func _on_interactable_clicked(it_id: String) -> void:
	if _world_click_blocked():
		return
	var interacts: Variant = GameBridge.game_state.get("scene", {}).get("interactables", [])
	var hero: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))
	var it_x := int(hero.get("x", 0))
	var it_z := int(hero.get("z", 0))
	if typeof(interacts) == TYPE_ARRAY:
		for it in interacts:
			if typeof(it) == TYPE_DICTIONARY and str(it.get("id", "")) == it_id:
				it_x = int(it.get("x", it_x))
				it_z = int(it.get("z", it_z))
				# Aiming an attack at a hanging chandelier shoots its chain (it crashes onto whoever is below).
				if GameBridge.pending_action == "ability" and str(it.get("type", "")) == "hanging_chandelier" and str(it.get("state", "")) != "used":
					var spec: Dictionary = GameBridge.abilities.get(GameBridge.pending_ability_id, {})
					if str(spec.get("kind", "")) in ["attack", "save"]:
						var tp := {"abilityId": GameBridge.pending_ability_id, "targetX": it_x, "targetZ": it_z}
						if GameBridge.pending_ability_id in ["throw_item", "special_arrow"] and not throw_item_name.is_empty():
							tp["itemName"] = throw_item_name
						_cancel_targeting()
						GameBridge.send_action("ability", tp)
						return
				var wp := Vector3((float(it_x) + 0.5) * scene_builder.tile_size, scene_builder.ground_y(it_x, it_z), (float(it_z) + 0.5) * scene_builder.tile_size)
				if scene_builder.vfx_manager:
					scene_builder.vfx_manager.spawn_click_ring(wp, Color(0.32, 0.88, 0.62))
				break
	_cancel_targeting()
	var cheb := maxi(absi(int(hero.get("x", 0)) - it_x), absi(int(hero.get("z", 0)) - it_z))
	if not in_combat and cheb > 2:
		var lp := scene_builder.compute_local_path(Vector2i(int(hero.get("x", 0)), int(hero.get("z", 0))), Vector2i(it_x, it_z))
		var lcells: Array = lp.get("cells", [])
		if lcells.size() >= 2:
			var step_cell: Dictionary = lcells[maxi(0, lcells.size() - 2)]
			var scene_id_before := scene_builder.current_scene_id
			GameBridge.send_action("move", {"targetX": int(step_cell.get("x", it_x)), "targetZ": int(step_cell.get("z", it_z))}, false)
			_interact_after_arrival(it_id, scene_id_before)
			return
	GameBridge.send_action("interact", {"interactableId": it_id}, true)


# Waits for the move reply, then for the hero to finish walking, before interacting.
func _interact_after_arrival(it_id: String, scene_id_before: String) -> void:
	while GameBridge.is_busy:
		await GameBridge.busy_changed
	var mover: Variant = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	if is_instance_valid(mover) and (mover as UnitController).is_moving():
		await (mover as UnitController).arrived
	if scene_builder.current_scene_id == scene_id_before and not GameBridge.is_busy:
		GameBridge.send_action("interact", {"interactableId": it_id}, true)


func _submit_dm_prompt() -> void:
	var txt := dm_input.text.strip_edges()
	if txt.is_empty() or GameBridge.is_busy or not GameBridge.pending_check.is_empty():
		return
	dm_input.text = ""
	_send_player_message(txt)


func _send_player_message(txt: String) -> void:
	if GameBridge.is_busy or not GameBridge.pending_check.is_empty():
		return
	prompt_open = false
	for chip in quick_chips_row.get_children():
		chip.disabled = true
	_append_log("player", txt)
	if dialogue_stage.is_conversation():
		dialogue_stage.show_waiting(txt)
		_frame_conversation(true)
	elif dialogue_stage.is_showing():
		dialogue_stage.hide_now()
	GameBridge.send_dm_chat(txt, "action")


# ───────────────────────────── BG3-style DM presentation

func _build_dialogue_stage() -> void:
	tactical_cam.cine_blocked = _cine_point_blocked
	dialogue_stage = DialogueStage.new()
	dialogue_stage.name = "DialogueStage"
	game_hud.add_child(dialogue_stage)
	dialogue_stage.choice_made.connect(func(msg: String) -> void: _send_player_message(msg))
	dialogue_stage.leave_requested.connect(_end_conversation)
	_place_dialogue_stage()
	leave_dialog = LeavePrompt.new("Leave the conversation?", "Walk away from this conversation?", "Leave", "Stay")
	leave_dialog.confirmed.connect(_end_conversation)
	game_hud.add_child(leave_dialog)
	# Leaving is asked only from the ✕ in the corner or Escape, never from a stray click in the world.
	dialogue_stage.close_requested.connect(_ask_leave_conversation)


func _place_dialogue_stage() -> void:
	var vp_h := get_viewport().get_visible_rect().size.y
	var bar_top := bottom_action_bar.get_global_rect().position.y
	var margin := vp_h - bar_top + 12.0 if bottom_action_bar.visible and bar_top > vp_h * 0.5 else 190.0
	dialogue_stage.bottom_margin = clampf(margin, 120.0, vp_h * 0.4)
	dialogue_stage._layout()


func _refresh_chronicle_arrow() -> void:
	dm_collapse_btn.text = ("◀ •" if chronicle_unread else "◀") if dm_collapsed else "▶"
	dm_collapse_btn.tooltip_text = "Open the Chronicle transcript (J)" if dm_collapsed else "Hide the Chronicle (J)"
	dm_collapse_btn.add_theme_color_override("font_color", UIStyle.GOLD_LIGHT if chronicle_unread else UIStyle.TEXT_PARCHMENT)


func _ask_leave_conversation() -> void:
	if dialogue_stage.is_conversation() and not leave_dialog.visible:
		leave_dialog.popup_centered(Vector2i(360, 130))


## Clicks in the world dismiss narration; in a conversation they do nothing (leave with ✕ or Escape).
func _world_click_blocked() -> bool:
	if GameBridge.enemy_playback:
		return true
	if dialogue_stage.is_conversation():
		return true
	if dialogue_stage.is_showing() and dialogue_stage.mode != "ambient":
		dialogue_stage.hide_now()
	return false


func _present_dm(text: String, pres: Dictionary) -> void:
	dm_present_count += 1
	GameBridge.narration.stop()
	var split := _split_choices(text)
	var body := str(split.body)
	var options: Array = split.options
	if body.is_empty() and options.is_empty():
		return
	prompt_open = not options.is_empty()
	var in_combat := bool(GameBridge.game_state.get("combat", {}).get("active", false))
	var mode := str(pres.get("mode", ""))
	if mode.is_empty():
		# Engine replies (skill checks, interactions) carry no tag: stay inside an open conversation.
		if dialogue_stage.is_conversation():
			mode = dialogue_stage.mode
		else:
			mode = "narration" if not options.is_empty() else "ambient"
	if in_combat:
		mode = "ambient"
	var speaker_id := str(pres.get("speakerId", conv_speaker_id if dialogue_stage.is_conversation() else ""))
	var speaker := str(pres.get("speakerName", ""))
	if speaker.is_empty() and not speaker_id.is_empty():
		speaker = str(GameBridge.game_state.get("entities", {}).get(speaker_id, {}).get("name", ""))
	_place_dialogue_stage()
	if mode in ["dialogue", "event"]:
		_begin_conversation(speaker_id)
	elif dialogue_stage.is_conversation():
		_end_conversation()
	dialogue_stage.present(body, options, mode, speaker)
	if dialogue_stage.is_conversation():
		_frame_conversation(false)


func _begin_conversation(speaker_id: String) -> void:
	conv_speaker_id = speaker_id if scene_builder.units_by_id.has(speaker_id) else ""
	if dialogue_stage.is_conversation():
		return
	_cancel_targeting()
	for n: Control in [left_roster, bottom_action_bar, dm_panel, hover_hud_panel]:
		n.visible = false
	_set_world_labels(false)
	var hero_u: Variant = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	var spk_u: Variant = scene_builder.units_by_id.get(conv_speaker_id)
	if is_instance_valid(hero_u) and is_instance_valid(spk_u):
		(hero_u as UnitController).face_point((spk_u as UnitController).global_position)
		(spk_u as UnitController).face_point((hero_u as UnitController).global_position)
		_set_conversation_gazes(hero_u as UnitController, spk_u as UnitController)


## Everyone nearby turns their head to the speaker; the speaker looks at the hero.
func _set_conversation_gazes(hero_u: UnitController, spk_u: UnitController) -> void:
	var eye := Vector3(0.0, 1.55, 0.0)
	for u: Variant in scene_builder.units_by_id.values():
		if not is_instance_valid(u):
			continue
		var unit := u as UnitController
		if unit == spk_u:
			unit.look_at_point(hero_u.global_position + eye)
		elif unit.global_position.distance_to(spk_u.global_position) < 7.0:
			unit.look_at_point(spk_u.global_position + eye)


func _clear_gazes() -> void:
	for u: Variant in scene_builder.units_by_id.values():
		if is_instance_valid(u):
			(u as UnitController).look_at_point(Vector3.INF)


## Camera occlusion test for conversation shots, from the navigation grid (walls and big props are solid).
func _cine_point_blocked(p: Vector3) -> bool:
	var ts := scene_builder.tile_size
	var cell := Vector2i(int(floor(p.x / ts)), int(floor(p.z / ts)))
	if cell.x < 0 or cell.y < 0 or cell.x >= scene_builder.scene_width or cell.y >= scene_builder.scene_depth:
		return true
	if p.y < scene_builder.ground_y(cell.x, cell.y) + 0.2:
		return true
	if scene_builder.nav_grid.region.has_point(cell) and scene_builder.nav_grid.is_point_solid(cell):
		return p.y < scene_builder.ground_y(cell.x, cell.y) + 3.0
	# Other characters block the shot too (the camera must not sit inside someone).
	for u: Variant in scene_builder.units_by_id.values():
		if is_instance_valid(u):
			var up := (u as Node3D).global_position
			if Vector2(p.x - up.x, p.z - up.z).length() < 0.55 and p.y < up.y + 2.1:
				return true
	return false


## Over-the-shoulder shot: on the speaker while they talk, on the hero while the hero answers.
func _frame_conversation(on_hero: bool) -> void:
	var hero_u: Variant = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	if not is_instance_valid(hero_u):
		return
	var hero_pos := (hero_u as Node3D).global_position
	var spk_u: Variant = scene_builder.units_by_id.get(conv_speaker_id)
	if not is_instance_valid(spk_u):
		# An event with no single speaker: a low dramatic shot from behind the hero.
		var yaw := deg_to_rad(tactical_cam.yaw_deg)
		var behind := hero_pos + Vector3(sin(yaw), 0.0, cos(yaw)) * 4.0
		tactical_cam.cine_frame(hero_pos, behind)
		return
	var spk_pos := (spk_u as Node3D).global_position
	if on_hero:
		tactical_cam.cine_frame(hero_pos, spk_pos)
	else:
		tactical_cam.cine_frame(spk_pos, hero_pos)


func _end_conversation() -> void:
	if leave_dialog and leave_dialog.visible:
		leave_dialog.hide()
	var was := dialogue_stage.is_conversation()
	conv_speaker_id = ""
	tactical_cam.cine_exit()
	_clear_gazes()
	if was:
		dialogue_stage.hide_now()
	if was:
		for n: Control in [left_roster, bottom_action_bar, dm_panel]:
			n.visible = true
		_set_world_labels(true)


## Name plates and object labels are tuned for the tactical view; hide them in close-ups.
func _set_world_labels(on: bool) -> void:
	for u: Variant in scene_builder.units_by_id.values():
		if is_instance_valid(u):
			(u as UnitController).set_overhead_enabled(on)
	if on:
		for l: Variant in hidden_world_labels:
			if is_instance_valid(l):
				(l as Node3D).visible = true
		hidden_world_labels.clear()
		return
	for l: Node in scene_builder.find_children("*", "Label3D", true, false):
		var lbl := l as Label3D
		if lbl.visible:
			lbl.visible = false
			hidden_world_labels.append(lbl)


func _style_log_filters() -> void:
	for pair in [[all_tab_btn, "all"], [story_tab_btn, "story"], [combat_tab_btn, "combat"]]:
		var btn: Button = pair[0]
		var active := log_filter == str(pair[1])
		btn.add_theme_stylebox_override("normal", UIStyle.make_button_box(Color("564120") if active else Color("141d2b"), UIStyle.GOLD_LIGHT if active else Color("37465c")))
		btn.add_theme_font_override("font", UIStyle.font_body())


func _log_matches(cat: String) -> bool:
	return log_filter == "all" or cat == log_filter or (log_filter == "story" and cat == "player")


func _set_log_filter(f: String) -> void:
	log_filter = f
	_style_log_filters()
	quick_chips_row.visible = f != "combat" and not dm_collapsed and not GameBridge.game_state.get("combat", {}).get("active", false)
	for c in log_cards_vbox.get_children():
		c.queue_free()
	for entry: Dictionary in log_entries:
		if _log_matches(str(entry.get("cat", ""))):
			_spawn_log_card(entry)


func _append_log(cat: String, raw_line: String) -> void:
	var entry := {"cat": cat, "raw": raw_line}
	if not log_entries.is_empty() and log_entries.back() == entry and cat != "player":
		return
	if dm_collapsed and cat != "player" and not chronicle_unread:
		chronicle_unread = true
		_refresh_chronicle_arrow()
	log_entries.append(entry)
	if log_entries.size() > 70:
		log_entries.remove_at(0)
	if _log_matches(cat):
		_spawn_log_card(entry)


func _spawn_log_card(entry: Dictionary) -> void:
	var cat := str(entry.get("cat", "story"))
	var raw_txt := str(entry.get("raw", ""))

	if cat == "story":
		var body: String = _split_choices(raw_txt).body
		if not body.is_empty():
			raw_txt = body
	var rx_h := RegEx.new()
	rx_h.compile("(?m)^#{1,4}\\s+(.+)$")
	var formatted := rx_h.sub(raw_txt.replace("\n\n\n", "\n\n"), "[color=#f3d678][b]$1[/b][/color]", true)
	var rx_b := RegEx.new()
	rx_b.compile("\\*\\*([^*]+)\\*\\*")
	formatted = rx_b.sub(formatted, "[b]$1[/b]", true)
	formatted = formatted.replace("* ", "• ").replace("*", "")

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if cat == "story":
		sb.bg_color = Color(0.085, 0.11, 0.165, 0.94)
		sb.border_width_left = 3
		sb.border_color = UIStyle.GOLD_PRIMARY
	elif cat == "player":
		sb.bg_color = Color(0.11, 0.19, 0.30, 0.92)
		sb.border_width_right = 3
		sb.border_color = Color(0.28, 0.62, 0.92)
	elif cat == "combat":
		sb.bg_color = Color(0.16, 0.07, 0.08, 0.92)
		sb.border_width_left = 3
		sb.border_color = Color(0.88, 0.28, 0.28)
	else:
		sb.bg_color = Color(0.06, 0.08, 0.12, 0.85)
		sb.border_width_left = 2
		sb.border_color = Color(0.45, 0.52, 0.65)
	card.add_theme_stylebox_override("panel", sb)

	var h := VBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	card.add_child(h)
	var header := HBoxContainer.new()
	h.add_child(header)
	var author := Label.new()
	author.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	author.text = {"story":"DUNGEON MASTER", "player":"YOU", "combat":"COMBAT", "system":"WORLD"}.get(cat, "WORLD")
	author.add_theme_font_size_override("font_size", 10)
	author.add_theme_color_override("font_color", sb.border_color.lightened(0.25))
	header.add_child(author)
	var rtl := RichTextLabel.new()
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.text = formatted
	rtl.add_theme_constant_override("line_separation", 3)
	rtl.add_theme_font_size_override("normal_font_size", 12)
	h.add_child(rtl)

	if cat == "story":
		var spk := Button.new()
		spk.text = "♪ Replay"
		spk.add_theme_font_size_override("font_size", 10)
		spk.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		spk.tooltip_text = "Replay Narrator Voice"
		spk.custom_minimum_size = Vector2(68, 20)
		spk.pressed.connect(func() -> void: GameBridge.request_tts(rtl.get_parsed_text()))
		header.add_child(spk)

	log_cards_vbox.add_child(card)
	_log_dirty = true


func _scroll_logs_bottom() -> void:
	if is_instance_valid(log_scroll):
		var vb := log_scroll.get_v_scroll_bar()
		if vb:
			log_scroll.scroll_vertical = int(vb.max_value)


# ─── Automated Visual & Functional Self-Test (9 Shots) ──────────────────────
func _capture_shot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var repo_shot_dir := OS.get_environment("IW_SHOTS") if OS.has_environment("IW_SHOTS") else ProjectSettings.globalize_path("res://../autotest_screenshots")
	DirAccess.make_dir_recursive_absolute(repo_shot_dir)
	var out_path := repo_shot_dir + "/" + filename
	img.save_png(out_path)
	print("[IWAutoTest] SHOT %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _stop_autotest_audio() -> void:
	if GameBridge.SAVES_DIR == "user://autotest_slots_%d" % OS.get_process_id():
		DirAccess.remove_absolute(GameBridge.SAVES_DIR.path_join("slot_-1.json"))
		DirAccess.remove_absolute(GameBridge.SAVES_DIR)
	# Prevent the ambience poll from starting a new WAV during shutdown.
	Prefs.ambience.set_process(false)
	for player in Prefs.ambience.find_children("*", "AudioStreamPlayer", false, false):
		player.stop()
	for player in AudioManager.sfx_players:
		player.stop()
	AudioManager.set_music_enabled(false)


func _run_autotest_sequence() -> void:
	print("[IWAutoTest] START")
	if "--iw-realm-test" in OS.get_cmdline_user_args():
		# Fixture data contains only generated scenes. Never load a player save.
		var fixtures := ProjectSettings.globalize_path("res://../autotest_screenshots/realms.json")
		var scenes: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixtures))
		if not scenes is Array or scenes.size() != SceneBuilder.Realms.THEMES.size():
			get_tree().quit(1)
			return
		landing_panel.hide()
		tactical_cam.orbit_demo_mode = false
		tactical_cam.follow_enabled = false
		scene_builder.unit_scene_container.hide()
		tactical_cam.distance = 29
		for sc: Dictionary in scenes:
			scene_builder._rebuild_static_world(sc)
			tactical_cam.distance = 74 if sc.theme == "space" else 29
			tactical_cam.snap_world_point(Vector3(sc.width, 0, sc.depth))
			await get_tree().create_timer(0.32).timeout
			await _capture_shot("realm_%s.png" % sc.theme)
			if sc.theme == "space":
				for cell in scene_builder.stair_cells:
					if scene_builder.stair_cells[cell].dir != Vector2i.DOWN:
						push_error("Starship stairs should climb toward the raised aft bridge")
						get_tree().quit(1)
						return
				var stamp_cell := Vector2i(sc.partySpawns[0].x,sc.partySpawns[0].z)
				for i in 42:
					scene_builder._stamp_impact(stamp_cell,SceneBuilder.IMPACT_MARKS[i%5])
				var count := scene_builder.combat_marks.get_child_count()
				scene_builder._clear_children(scene_builder.combat_marks)
				for cell in scene_builder.stair_cells:
					scene_builder._stamp_impact(cell, "acid")
				scene_builder._stamp_impact(Vector2i.ZERO, "frost")
				if count != 40 or scene_builder.combat_marks.get_child_count() != 0 or scene_builder.stair_cells.size() != 2:
					push_error("Combat mark bounds or stair protection failed")
					get_tree().quit(1)
					return
				print("[IWAutoTest] Combat marks capped at 40 and clear of stairs and void")
				tactical_cam.distance = 19
				tactical_cam.snap_world_point(Vector3(sc.width+1,0,sc.depth+6))
				await get_tree().create_timer(0.3).timeout
				await _capture_shot("ship_detail.png")
		print("[IWAutoTest] REALMS ", scenes.size())
		get_tree().quit()
		return
	if "--iw-parity-test" in OS.get_cmdline_user_args():
		var passed := await _test_parity()
		_stop_autotest_audio()
		await get_tree().create_timer(0.35).timeout
		print("[IWAutoTest] PARITY ", passed)
		get_tree().quit(0 if passed else 1)
		return
	if "--iw-live-voice-test" in OS.get_cmdline_user_args():
		var live_ok := await _test_live_voice()
		AudioManager.set_music_enabled(false)
		await get_tree().create_timer(0.35).timeout
		print("[IWAutoTest] LIVE_VOICE ", live_ok)
		get_tree().quit(0 if live_ok else 1)
		return
	if "--iw-voice-test" in OS.get_cmdline_user_args():
		var ok := await _test_narration()
		AudioManager.set_music_enabled(false)
		await get_tree().create_timer(0.35).timeout
		print("[IWAutoTest] VOICE_SYNC ", ok)
		get_tree().quit(0 if ok else 1)
		return
	await get_tree().create_timer(1.5).timeout
	await _capture_shot("autotest_01_landing.png")
	if "--iw-landing-only" in OS.get_cmdline_user_args():
		await get_tree().create_timer(6.0).timeout
		await _capture_shot("autotest_01b_landing_later.png")
		get_tree().quit()
		return

	api_key_landing_btn.pressed.emit()
	await get_tree().create_timer(0.25).timeout
	await _capture_shot("autotest_01_guide.png")
	if modals_overlay.current_mode != "api_key":
		get_tree().quit(1)
		return
	modals_overlay.visible = false
	GameBridge.quick_start(true)
	await get_tree().create_timer(1.8).timeout

	var upright_count := 0
	var total_units := scene_builder.units_by_id.size()
	for uid_v: Variant in scene_builder.units_by_id.keys():
		var uid := str(uid_v)
		var u: UnitController = scene_builder.units_by_id[uid]
		var info := u.get_visual_bounds_summary()
		if info.get("upright", false):
			upright_count += 1
		var adbg := u.get_anim_debug_state()
		print("[IWAutoTest] UNIT %s H=%.2fm Upright=%s anim_tree=%s clips=%d" % [
			info.get("name", ""), info.get("height", 0.0), str(info.get("upright", false)),
			str(adbg.get("anim_tree", false)), int(adbg.get("clip_count", 0))
		])
	print("[IWAutoTest] AUDIT Units=%d Upright=%d" % [total_units, upright_count])
	await _capture_shot("autotest_02_playing.png")
	await _shoot_exits()
	if OS.has_environment("IW_EXIT_ONLY"):
		# Visual check of a stair flight: raise a 3x3 platform beside the leader with stairs up to it.
		var st_state: Dictionary = GameBridge.game_state.duplicate(true)
		var sc: Dictionary = st_state.get("scene", {})
		var sw := int(sc.get("width", 0))
		var hl: Dictionary = st_state.entities.get(GameBridge.active_entity_id, {})
		if sw > 0 and not hl.is_empty():
			var hts: Array = sc.get("heights", []) if typeof(sc.get("heights")) == TYPE_ARRAY else []
			var sd := int(sc.get("depth", sc.get("height", 0)))
			if hts.size() != sw * sd:
				hts = []
				hts.resize(sw * sd)
				hts.fill(0)
			var bx := clampi(int(hl.x) + 2, 0, sw - 4)
			var bz := clampi(int(hl.z) - 1, 0, sd - 3)
			for zz in range(bz, bz + 3):
				for xx in range(bx + 1, bx + 4):
					hts[zz * sw + xx] = 2
			sc["heights"] = hts
			var obs: Array = sc.get("obstacles", [])
			obs.append({"type": "stairs", "x": bx, "z": bz + 1, "w": 1, "d": 1})
			var kit_props := ["alchemist_workbench", "prison_bars", "bed", "potion_rack", "cannon", "treasure_hoard", "wardrobe", "brazier_pedestal"]
			for k in range(kit_props.size()):
				obs.append({"type": kit_props[k], "x": clampi(int(hl.x) - 5 + k, 0, sw - 1), "z": clampi(int(hl.z) - 5, 0, sd - 1)})
			sc["obstacles"] = obs
			var its: Array = sc.get("interactables", [])
			its.append({"id": "fixture_chandelier", "type": "hanging_chandelier", "x": clampi(int(hl.x) + 1, 0, sw - 1), "z": clampi(int(hl.z) - 3, 0, sd - 1), "name": "Suspended Iron Chandelier", "state": "lit"})
			var fx_kinds := ["bear_trap", "tripwire", "arcane_mine", "corpse"]
			for k in range(fx_kinds.size()):
				its.append({"id": "fixture_" + fx_kinds[k], "type": fx_kinds[k], "x": clampi(int(hl.x) - 3 + k, 0, sw - 1), "z": clampi(int(hl.z) - 2, 0, sd - 1), "name": fx_kinds[k].capitalize(), "state": "active"})
			sc["interactables"] = its
			scene_builder.apply_game_state(st_state, {}, GameBridge.active_entity_id)
			await get_tree().create_timer(0.8).timeout
			tactical_cam.follow_target = null
			tactical_cam.snap_world_point(Vector3((bx + 1.5) * scene_builder.tile_size, 0, (bz + 1.5) * scene_builder.tile_size))
			await get_tree().create_timer(0.6).timeout
			await _capture_shot("autotest_02v_stairs.png")
			tactical_cam.snap_world_point(Vector3((int(hl.x) - 0.5) * scene_builder.tile_size, 0, (int(hl.z) - 2.5) * scene_builder.tile_size))
			await get_tree().create_timer(0.6).timeout
			await _capture_shot("autotest_02u_fixtures.png")
			tactical_cam.snap_world_point(Vector3((int(hl.x) - 1.0) * scene_builder.tile_size, 0, (int(hl.z) - 4.5) * scene_builder.tile_size))
			await get_tree().create_timer(0.6).timeout
			await _capture_shot("autotest_02t_kit_props.png")
			# The world clock lights open-air areas: the same forest at noon, dusk and night.
			var fst: Dictionary = st_state.duplicate(true)
			fst.scene["theme"] = "forest"
			fst.scene["isCamp"] = false
			var keep_hour: Variant = GameBridge.game_state.get("hour", 9)
			for hr in [13, 18, 23]:
				GameBridge.game_state["hour"] = hr
				scene_builder._rebuild_static_world(fst.scene)
				await get_tree().create_timer(0.5).timeout
				await _capture_shot("autotest_02q_hour_%d.png" % hr)
			GameBridge.game_state["hour"] = keep_hour
			scene_builder._rebuild_static_world(GameBridge.game_state.get("scene", {}))
			# A sleeping unit (Sleep spell): little z's drift above it.
			var sleeper: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
			if is_instance_valid(sleeper):
				sleeper._set_asleep(true)
				tactical_cam.snap_world_point(sleeper.global_position)
				await get_tree().create_timer(1.5).timeout
				await _capture_shot("autotest_02r_asleep.png")
				sleeper._set_asleep(false)
			scene_builder.apply_game_state(GameBridge.game_state, {}, GameBridge.active_entity_id)
		# Visual check of the subtitle reveal: words fill in place, rows never shift.
		var long_txt := "The wind drops all at once. Somewhere below the ridge a bell rings three times, slow and cracked, and every bird in the pines goes quiet. Old Brand sets down his ale, wipes his beard with the back of a scarred hand, and looks at each of you in turn as if he is counting heads. When he finally speaks his voice is low and careful, the way men talk near a sleeping animal. The last company that went up that path came back with one fewer man and would not say why."
		dialogue_stage.present(long_txt, [], "narration", "")
		await get_tree().create_timer(1.6).timeout
		await _capture_shot("autotest_02s_reveal_a.png")
		await get_tree().create_timer(2.2).timeout
		await _capture_shot("autotest_02s_reveal_b.png")
		dialogue_stage.hide_now()
		# Visual check of the Bestiary page with a fixture entry (not part of the real game state).
		GameBridge.game_state["bestiary"] = {"gnoll_hunter": {"name": "Gnoll Hunter", "description": "A hyena-headed raider with a longbow.", "defeated": 3, "notes": "Pack Tactics: advantage when an ally is beside you\nCalls for help when badly hurt (reinforcements arrive a round later)", "firstScene": "Ashen Hollow"}}
		modals_overlay.current_journal_tab = "bestiary"
		modals_overlay.open_mode("journal")
		await get_tree().create_timer(0.6).timeout
		await _capture_shot("autotest_02w_bestiary.png")
		get_tree().quit()
		return
	# First use of each effect in this run (nothing has been cast yet), then a second use.
	var hitch := []
	for k in ["cast", "heal", "attack", "fire"]:
		hitch.append("%s %.0f/%.0fms" % [k, await _measure_vfx_hitch(k), await _measure_vfx_hitch(k)])
	print("[IWAutoTest] VFX_HITCH first/second worst frame: %s" % ", ".join(hitch))
	# Frame time over a few seconds of the normal view, and what the renderer is drawing.
	await _measure_perf("explore")

	# Portraits: each character's own, rendered from their model. Save a contact sheet to look at.
	for _i in 40:
		if not portrait_studio._busy and portrait_studio._queue.is_empty():
			break
		await get_tree().create_timer(0.1).timeout
	var sheet := Image.create(PortraitStudio.SIZE * 6, PortraitStudio.SIZE, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.08, 0.10, 0.15))
	var made := 0
	for pid: String in portrait_studio._cache.keys():
		var ptex: Texture2D = portrait_studio._cache[pid].get("tex")
		if ptex != null and made < 6:
			var pimg := ptex.get_image()
			pimg.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(pimg, Rect2i(Vector2i.ZERO, pimg.get_size()), Vector2i(made * PortraitStudio.SIZE, 0))
			made += 1
	sheet.save_png(ProjectSettings.globalize_path("res://../autotest_screenshots/autotest_02d_portraits.png"))
	print("[IWAutoTest] PORTRAITS Made=%d Units=%d" % [portrait_studio._cache.size(), scene_builder.units_by_id.size()])

	# Left-drag pans the map; a press and release without moving is still a click.
	tactical_cam.follow_target = null
	var pan_start := tactical_cam.target_position
	var mid := get_viewport().get_visible_rect().size * 0.5
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = mid
	tactical_cam._unhandled_input(press)
	for step in 6:
		var mv := InputEventMouseMotion.new()
		mv.position = mid + Vector2(30.0 * (step + 1), 0.0)
		mv.relative = Vector2(30.0, 0.0)
		tactical_cam._unhandled_input(mv)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.position = mid + Vector2(180.0, 0.0)
	tactical_cam._unhandled_input(release)
	var panned := tactical_cam.target_position.distance_to(pan_start)
	print("[IWAutoTest] DRAG_PAN Moved=%.2f Panning=%s" % [panned, tactical_cam.lmb_panning])
	if panned < 1.0:
		push_error("Left-drag did not pan the camera")
	tactical_cam.target_position = pan_start

	# Gear on the model: put a helm, a hood and a wizard hat on the party with magic weapons.
	var gear_names := ["Iron Helm", "Shadow Hood", "Wizard Hat", "Silver Circlet", "Horned Helm"]
	var gear_rar := ["rare", "uncommon", "epic", "legendary", "common"]
	var gi := 0
	for pid: String in GameBridge.game_state.get("partyIds", []):
		if scene_builder.units_by_id.has(pid):
			var gu: UnitController = scene_builder.units_by_id[pid]
			gu.set_gear_visuals({"head": {"name": gear_names[gi % 5], "rarity": gear_rar[gi % 5]}, "mainHand": {"name": "Blade", "rarity": gear_rar[(gi + 2) % 5]}})
			gi += 1
	var g_hero: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	tactical_cam.follow_target = null
	tactical_cam.snap_world_point(Vector3((int(g_hero.get("x", 0)) + 0.5) * scene_builder.tile_size, 0, (int(g_hero.get("z", 0)) + 0.5) * scene_builder.tile_size))
	tactical_cam.zoom_by(-30.0)
	await get_tree().create_timer(1.2).timeout
	await _capture_shot("autotest_02f_gear.png")
	tactical_cam.zoom_by(30.0)
	for _i in 40:
		if not portrait_studio._busy and portrait_studio._queue.is_empty():
			break
		await get_tree().create_timer(0.1).timeout
	for pid: String in GameBridge.game_state.get("partyIds", []):
		portrait_studio.portrait_for(pid, GameBridge.game_state.entities.get(pid, {}))
	for _i in 40:
		await get_tree().create_timer(0.1).timeout
		if not portrait_studio._busy and portrait_studio._queue.is_empty():
			break
	var gsheet := Image.create(PortraitStudio.SIZE * 4, PortraitStudio.SIZE, false, Image.FORMAT_RGBA8)
	gsheet.fill(Color(0.08, 0.10, 0.15))
	var gn := 0
	for pid: String in GameBridge.game_state.get("partyIds", []):
		var gt: Texture2D = portrait_studio._cache.get(pid, {}).get("tex")
		if gt and gn < 4:
			var gimg := gt.get_image()
			gimg.convert(Image.FORMAT_RGBA8)
			gsheet.blend_rect(gimg, Rect2i(Vector2i.ZERO, gimg.get_size()), Vector2i(gn * PortraitStudio.SIZE, 0))
			gn += 1
	gsheet.save_png(ProjectSettings.globalize_path("res://../autotest_screenshots/autotest_02g_gear_portraits.png"))
	print("[IWAutoTest] GEAR Units=%d Portraits=%d" % [gi, gn])
	for pid: String in GameBridge.game_state.get("partyIds", []):
		if scene_builder.units_by_id.has(pid):
			var ru: UnitController = scene_builder.units_by_id[pid]
			ru.set_gear_visuals(GameBridge.game_state.entities.get(pid, {}).get("equipment", {}))

	# Stealth: hide the active hero (client-side only) and look at the enemies' vision cones.
	var sneak_hero: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	if not sneak_hero.is_empty():
		var saved_conds: Variant = sneak_hero.get("conditions", []).duplicate(true)
		sneak_hero["conditions"] = [{"id": "hidden", "name": "Hidden", "duration": 2}]
		scene_builder._update_vision_cones(GameBridge.game_state)
		var cam_follow := tactical_cam.follow_target
		if scene_builder.vision_container.get_child_count() > 0:
			tactical_cam.follow_target = null
			tactical_cam.snap_world_point((scene_builder.vision_container.get_child(0) as Node3D).global_position)
		await get_tree().create_timer(0.5).timeout
		await _capture_shot("autotest_02c_stealth_cones.png")
		var facing_err := 0.0
		for eid in scene_builder.units_by_id.keys():
			var fu: UnitController = scene_builder.units_by_id[eid]
			if is_instance_valid(fu) and fu.has_facing:
				facing_err = maxf(facing_err, absf(rad_to_deg(angle_difference(fu.rotation.y, fu.facing_yaw))))
		print("[IWAutoTest] STEALTH Cones=%d FacingErrDeg=%.0f" % [scene_builder.vision_container.get_child_count(), facing_err])
		var lm := str(GameBridge.game_state.get("scene", {}).get("lightMap", ""))
		var dark_cells := lm.count("0")
		var dverts := 0
		if is_instance_valid(scene_builder.darkness_decal) and scene_builder.darkness_decal.texture_albedo:
			dverts = scene_builder.darkness_decal.texture_albedo.get_width()
		print("[IWAutoTest] LIGHT Cells=%d Dark=%d Dim=%d DarknessTexW=%d HeroLight=%d" % [lm.length(), dark_cells, lm.count("1"), dverts,
			scene_builder.light_at(int(sneak_hero.get("x", 0)), int(sneak_hero.get("z", 0)))])
		tactical_cam.set_follow_target(cam_follow)
		sneak_hero["conditions"] = saved_conds
		scene_builder._update_vision_cones(GameBridge.game_state)

	# Destructible props: markers while aiming an attack, and what breaking looks like.
	var prop_hero: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	if not prop_hero.is_empty():
		var saved_action := GameBridge.pending_action
		var saved_ab := GameBridge.pending_ability_id
		GameBridge.pending_action = "ability"
		for ab_id: String in GameBridge.abilities.keys():
			if str(GameBridge.abilities[ab_id].get("kind", "")) == "attack" and int(GameBridge.abilities[ab_id].get("radius", 0)) <= 0:
				GameBridge.pending_ability_id = ab_id
				break
		await get_tree().process_frame
		var aiming := scene_builder.aiming_single_target()
		var markers := scene_builder.prop_marker_container.get_child_count() if is_instance_valid(scene_builder.prop_marker_container) else 0
		GameBridge.pending_action = saved_action
		GameBridge.pending_ability_id = saved_ab
		var hx := int(prop_hero.get("x", 0))
		var hz := int(prop_hero.get("z", 0))
		var ts := scene_builder.tile_size
		tactical_cam.snap_world_point(Vector3((hx + 0.5) * ts, 0, (hz + 0.5) * ts))
		await get_tree().create_timer(0.3).timeout
		scene_builder.vfx_manager.spawn_prop_break(Vector3((hx + 2.5) * ts, scene_builder.ground_y(hx + 2, hz), (hz + 0.5) * ts), "explosive_barrel")
		scene_builder.vfx_manager.spawn_prop_break(Vector3((hx - 1.5) * ts, scene_builder.ground_y(hx - 2, hz + 1), (hz + 1.5) * ts), "crate")
		await get_tree().create_timer(0.16).timeout
		await _capture_shot("autotest_02e_prop_break.png")
		print("[IWAutoTest] PROPS Aiming=%s Markers=%d" % [aiming, markers])
		await get_tree().create_timer(1.2).timeout

	var anim_report := _check_all_animations()
	print("[IWAutoTest] ANIMCHECK Models=%d Clips=%d Problems=%d %s" % [anim_report.models, anim_report.clips, anim_report.problems.size(), "; ".join(anim_report.problems.slice(0, 12))])
	if "--iw-hitch-only" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	if log_filter != "story" or bottom_action_bar.get_global_rect().intersects(dm_panel.get_global_rect()):
		push_error("HUD overlap or incorrect default filter")
		get_tree().quit(1)
		return
	var sample := "A lock clicks.\n• [Investigation Check • DC 12] Inspect it.\n• [Persuasion (Presence DC 12)] Ask the guide.\n• [Travel] Leave."
	if _split_choices(sample).options.size() != 3:
		push_error("A tagged Chronicle choice was lost")
		get_tree().quit(1)
		return
	if not await _test_movement_and_portal():
		push_error("Jump, path queue or travel prompt failed")
		get_tree().quit(1)
		return

	var entities: Dictionary = GameBridge.game_state.get("entities", {})
	if entities.has(GameBridge.active_entity_id):
		var hero: Dictionary = entities[GameBridge.active_entity_id]
		var hx := int(hero.get("x", 8))
		var hz := int(hero.get("z", 12))
		var lpath := scene_builder.compute_local_path(Vector2i(hx, hz), Vector2i(hx, maxi(2, hz - 3)))
		var lcells: Array = lpath.get("cells", [])
		print("[IWAutoTest] LOCAL_ASTAR Steps=%d DistFt=%d" % [lcells.size(), int(lpath.get("dist_ft", 0))])
		GameBridge.send_action("move", {"targetX": hx, "targetZ": maxi(2, hz - 3)}, false)
		await get_tree().create_timer(0.65).timeout
		await _capture_shot("autotest_03_midwalk.png")
		if scene_builder.units_by_id.has(GameBridge.active_entity_id):
			var u: UnitController = scene_builder.units_by_id[GameBridge.active_entity_id]
			var loc := u.get_visual_bounds_summary()
			var adbg := u.get_anim_debug_state()
			print("[IWAutoTest] LOCOMOTION PeakSpeed=%.2f MaxJump=%.2f Gait=%s anim_tree=%s" % [
				loc.get("peak_speed", 0.0), loc.get("max_jump", 0.0),
				str(adbg.get("current_gait", "")), str(adbg.get("anim_tree", false))
			])
			while u.is_moving():
				await get_tree().process_frame
			await get_tree().create_timer(0.3).timeout
			print("[IWAutoTest] GROUND Gap=%.3f" % absf(u.global_position.y - scene_builder.get_world_y(u.global_position.x, u.global_position.z)))
			# A second order mid-walk turns the hero from where they are, not from the first destination.
			var h2: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
			var sx := int(h2.get("x", hx))
			var sz := int(h2.get("z", hz))
			_on_ground_clicked(sx, sz + 4)
			var t_wait := Time.get_ticks_msec()
			while not u.is_moving() and Time.get_ticks_msec() - t_wait < 3000:
				await get_tree().process_frame
			await get_tree().create_timer(0.35).timeout
			var mid_cell := _hero_walking_cell()
			while GameBridge.is_busy:
				await get_tree().process_frame
			_on_ground_clicked(sx + 3, sz + 1)
			t_wait = Time.get_ticks_msec()
			while GameBridge.is_busy and Time.get_ticks_msec() - t_wait < 3000:
				await get_tree().process_frame
			var h3: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
			var path_after: Array = GameBridge.last_paths.get(GameBridge.active_entity_id, [])
			print("[IWAutoTest] REDIRECT Mid=%s Start=%s End=%d,%d" % [str(mid_cell), str(path_after[0] if not path_after.is_empty() else "?"), int(h3.get("x", -1)), int(h3.get("z", -1))])
			while u.is_moving():
				await get_tree().process_frame

	if not await _test_dm_presentation():
		push_error("DM presentation (narration, dialogue, leave) failed")
		get_tree().quit(1)
		return

	_set_action_bar_tab("skills")
	_set_pending_mode("cast")
	await get_tree().create_timer(0.45).timeout
	print("[IWAutoTest] TARGETING BannerVisible=%s" % str(targeting_banner.visible))
	await _capture_shot("autotest_04_skills_tab.png")
	_cancel_targeting()

	await get_tree().create_timer(0.5).timeout
	GameBridge.send_action("enter_camp", {}, false)
	await get_tree().create_timer(1.3).timeout
	var is_camp := bool(GameBridge.game_state.get("scene", {}).get("isCamp", false))
	var camp_units := scene_builder.units_by_id.size()
	print("[IWAutoTest] CAMP_AUDIT IsCamp=%s VisibleUnits=%d CHOICE_CHIPS=%d" % [str(is_camp), camp_units, quick_chips_row.get_child_count()])
	await _capture_shot("autotest_05_camp.png")

	GameBridge.send_action("leave_camp", {}, false)
	await get_tree().create_timer(1.0).timeout

	# Live Combat Encounter Verification: initiate combat, verify Initiative Bar, attack & End Turn
	var enemy_eid := ""
	var enemy_x := 0
	var enemy_z := 0
	var ents_combat: Dictionary = GameBridge.game_state.get("entities", {})
	for eid_c: Variant in ents_combat.keys():
		var e_dict: Dictionary = ents_combat[eid_c]
		if str(e_dict.get("faction", "")) == "enemy" and int(e_dict.get("hp", 0)) > 0:
			enemy_eid = str(eid_c)
			enemy_x = int(e_dict.get("x", 0))
			enemy_z = int(e_dict.get("z", 0))
			break
	if not enemy_eid.is_empty():
		var hero_c: Dictionary = ents_combat.get(GameBridge.active_entity_id, {})
		_cancel_targeting()
		var previous_sig := GameBridge.last_action_sig
		_on_entity_clicked(enemy_eid)
		if not quick_context_menu.visible or GameBridge.is_busy or GameBridge.last_action_sig != previous_sig:
			push_error("Neutral hostile click committed an action")
			get_tree().quit(1)
			return
		quick_context_menu.hide()
		var attacker: UnitController = scene_builder.units_by_id[enemy_eid]
		var test_beat := {"entityId":enemy_eid, "actionType":"attack", "targetX":hero_c.x, "targetZ":hero_c.z, "hitIds":[]}
		var original_pos := attacker.model_root.position
		scene_builder.trigger_action_vfx([], [test_beat, test_beat])
		if not GameBridge.enemy_playback:
			push_error("Expected enemy playback")
			get_tree().quit(1)
			return
		var animated := false
		var deadline := Time.get_ticks_msec() + 5000
		while GameBridge.enemy_playback and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
			animated = animated or attacker.model_root.position.distance_to(original_pos) > 0.04 or attacker.one_shot_timer > 0
		if not animated or GameBridge.enemy_playback:
			push_error("Enemy attack playback failed")
			get_tree().quit(1)
			return
		print("[IWAutoTest] Neutral hostile click and enemy playback passed")
		var approach := scene_builder.compute_local_path(Vector2i(int(hero_c.get("x", 0)), int(hero_c.get("z", 0))), Vector2i(enemy_x, enemy_z))
		var acells: Array = approach.get("cells", [])
		if acells.size() >= 2:
			var adj: Dictionary = acells[maxi(0, acells.size() - 2)]
			GameBridge.send_action("move", {"targetX": int(adj.get("x", enemy_x)), "targetZ": int(adj.get("z", enemy_z))}, false)
			await get_tree().create_timer(0.85).timeout
		GameBridge.send_action("attack", {"targetId": enemy_eid}, true)
		await get_tree().create_timer(1.1).timeout
		d20_overlay.visible = false
		await get_tree().process_frame
		var combat_on := bool(GameBridge.game_state.get("combat", {}).get("active", false))
		var init_vis := initiative_bar.visible
		var init_slot_n := init_hbox.get_child_count()
		print("[IWAutoTest] COMBAT Active=%s InitVisible=%s InitSlots=%d" % [str(combat_on), str(init_vis), init_slot_n])
		await _capture_shot("autotest_04b_combat.png")
		if not await _test_typing_focus():
			push_error("Typing triggered gameplay or failed to reach the DM field")
			get_tree().quit(1)
			return
		# HUD widgets survive a state update, and letter hotkeys work from any tab.
		var card_before: Control = roster_cards.get(GameBridge.active_entity_id)
		_on_state_updated(GameBridge.game_state, {})
		var kept: bool = card_before != null and is_instance_valid(card_before) and roster_cards.get(GameBridge.active_entity_id) == card_before
		_set_action_bar_tab("skills")
		var key_ev := InputEventKey.new()
		key_ev.keycode = KEY_R
		key_ev.pressed = true
		_unhandled_input(key_ev)
		var hot_ok := GameBridge.pending_action == "attack"
		_cancel_targeting()
		_set_action_bar_tab("combat")
		await get_tree().create_timer(0.3).timeout
		await _capture_shot("autotest_04c_hotbar.png")
		# Zoom: mouse wheel, trackpad pinch and two-finger scroll all move the camera.
		var z0 := tactical_cam.distance
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.factor = 1.0
		tactical_cam._unhandled_input(wheel)
		await get_tree().create_timer(0.5).timeout
		var z1 := tactical_cam.distance
		var pinch := InputEventMagnifyGesture.new()
		pinch.factor = 0.8
		tactical_cam._unhandled_input(pinch)
		await get_tree().create_timer(0.5).timeout
		var z2 := tactical_cam.distance
		var swipe := InputEventPanGesture.new()
		swipe.delta = Vector2(0, -3.0)
		tactical_cam._unhandled_input(swipe)
		await get_tree().create_timer(0.5).timeout
		var z3 := tactical_cam.distance
		var zoom_ok := z1 < z0 - 0.5 and z2 > z1 + 0.5 and z3 < z2 - 0.5
		print("[IWAutoTest] ZOOM wheel %.1f->%.1f pinch->%.1f swipe->%.1f ok=%s" % [z0, z1, z2, z3, str(zoom_ok)])
		var swing_u: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
		if swing_u:
			swing_u.play_one_shot("attack", swing_u.global_position + Vector3(1, 0, 0))
			print("[IWAutoTest] HIT_FRAME attack lands after %.2fs" % swing_u.last_impact_delay)
		var probe_state: Dictionary = GameBridge.game_state.duplicate(true)
		var probe_appr: Dictionary = {"probe_comp": {"score": 10, "tier": "Neutral"}}
		probe_state["companionApproval"] = probe_appr
		_check_approval_changes(probe_state)
		probe_appr["probe_comp"] = {"score": 22, "tier": "Warm", "recentReason": "Spared the thief"}
		_check_approval_changes(probe_state)
		print("[IWAutoTest] APPROVAL Reactions=%d" % approval_stack.get_child_count())
		print("[IWAutoTest] HUD CardKept=%s HotkeyAttack=%s Tiles=%d" % [str(kept), str(hot_ok), tiles_flow.get_child_count()])
		if not (kept and hot_ok and zoom_ok):
			get_tree().quit(1)
			return
		d20_overlay.visible = false
		if GameBridge.game_state.combat.active:
			var space := InputEventKey.new()
			space.keycode = KEY_SPACE
			space.pressed = true
			_input(space)
			print("[IWAutoTest] SPACE ended turn=", GameBridge.is_busy)
			if not GameBridge.is_busy:
				get_tree().quit(1)
				return
		await get_tree().create_timer(1.1).timeout
		d20_overlay.visible = false

	modals_overlay.open_mode("sheet")
	await get_tree().create_timer(0.4).timeout
	await _capture_shot("autotest_06_sheet_modal.png")
	modals_overlay.current_sheet_tab = "abilities"
	modals_overlay.refresh()
	await get_tree().create_timer(0.3).timeout
	await _capture_shot("autotest_06a_sheet_features.png")
	modals_overlay.current_sheet_tab = "stats"

	# Pack: equip the first wearable item by "dropping" it on its slot, then take it off again.
	modals_overlay.open_mode("bag")
	await get_tree().create_timer(0.5).timeout
	await _capture_shot("autotest_06b_pack.png")
	var pack_item: Dictionary = {}
	for it_v: Variant in GameBridge.game_state.get("inventory", []):
		if typeof(it_v) == TYPE_DICTIONARY and (it_v as Dictionary).has("slot"):
			pack_item = it_v
			break
	if pack_item.is_empty():
		print("[IWAutoTest] PACK no wearable item in pack")
	else:
		var hid := GameBridge.active_entity_id
		var slot_key := str(pack_item.get("slot"))
		modals_overlay._equip_from_pack(hid, {"type": "pack", "item": pack_item}, slot_key)
		await get_tree().create_timer(1.2).timeout
		var worn: Variant = GameBridge.game_state.get("entities", {}).get(hid, {}).get("equipment", {}).get(slot_key)
		var equipped := typeof(worn) == TYPE_DICTIONARY and str(worn.get("name")) == str(pack_item.get("name"))
		await _capture_shot("autotest_06c_pack_equipped.png")
		GameBridge.send_action("unequip", {"slot": slot_key, "actorId": hid}, false)
		await get_tree().create_timer(1.0).timeout
		print("[IWAutoTest] PACK Item=%s Slot=%s Equipped=%s Tip=%s" % [pack_item.get("name"), slot_key, equipped, modals_overlay._item_tooltip(pack_item, {}).replace("\n", " | ")])

	modals_overlay.open_mode("settings")
	await get_tree().create_timer(0.35).timeout
	await _capture_shot("autotest_07_settings_modal.png")
	# Every settings page renders, and the new options take effect in the scene.
	for tab: Array in modals_overlay.SETTINGS_TABS:
		modals_overlay.current_settings_tab = tab[0]
		modals_overlay.refresh()
		await get_tree().create_timer(0.25).timeout
		await _capture_shot("autotest_07%s_settings.png" % tab[0])
	modals_overlay.current_settings_tab = "ai"
	Prefs.apply_tier("performance")
	Prefs.set_v("show_grid", true)
	await get_tree().create_timer(0.3).timeout
	var grid_node := scene_builder.get_node_or_null("TileGrid") as MeshInstance3D
	var amb_on := false
	for pl in Prefs.ambience.find_children("*", "AudioStreamPlayer", false, false):
		amb_on = amb_on or (pl as AudioStreamPlayer).playing
	print("[IWAutoTest] SETTINGS Tabs=%d Scale=%.2f AA=%d Grid=%s Ambience=%s Buses=%d Tier=%s" % [modals_overlay.SETTINGS_TABS.size(),
		get_viewport().scaling_3d_scale, get_viewport().screen_space_aa, grid_node != null and grid_node.visible and grid_node.mesh != null,
		amb_on, AudioServer.bus_count, Prefs.get_v("gfx_tier")])
	if not is_equal_approx(get_viewport().scaling_3d_scale, 0.7) or grid_node == null or not amb_on:
		push_error("Settings did not apply")
		get_tree().quit(1)
		return
	modals_overlay.close()
	await get_tree().create_timer(0.3).timeout
	await _capture_shot("autotest_07z_performance_grid.png")
	Prefs.apply_tier("high")
	Prefs.set_v("show_grid", false)
	modals_overlay.open_mode("settings")

	modals_overlay.visible = false
	d20_overlay.show_roll({"actorName": "Brannoc Ironvow", "label": "Perception", "dice": [17], "modifier": 3, "total": 20, "dc": 14, "success": true}, true)
	await get_tree().create_timer(0.45).timeout
	await _capture_shot("autotest_08_d20_roll.png")

	d20_overlay.visible = false
	hero_studio.open_studio()
	for cls in HeroStudioModal.CLASS_MODELS:
		hero_studio.select_class_by_name(cls)
		await get_tree().process_frame
		# The preview is a real unit on the class's split body, standing in its idle.
		var pu := hero_studio.preview_unit
		var st: Dictionary = pu.get_anim_debug_state() if pu else {}
		if pu == null or pu.body_id != str(HeroStudioModal.CLASS_MODELS[cls]) or not bool(st.get("anim_tree", false)) or str(st.get("current_gait", "")) != "idle":
			push_error("Incorrect standing pose for %s: %s" % [cls, str(st)])
			get_tree().quit(1)
			return
	hero_studio.select_class_by_name("Warlock")
	# Trait picks follow the class: a Warlock sees Pact Vitality, not the Vanguard's Shield Bastion.
	var warlock_traits := PackedStringArray()
	for i in range(hero_studio.trait_opts[0].item_count):
		warlock_traits.append(str(hero_studio.trait_opts[0].get_item_metadata(i)))
	if not "pact_vitality" in warlock_traits or "shield_bastion" in warlock_traits:
		push_error("Trait picks should follow the class: %s" % str(warlock_traits))
		get_tree().quit(1)
		return
	hero_studio.trait_opts[0].select(warlock_traits.find("pact_vitality"))
	hero_studio._on_trait_picked()
	var saved_traits := hero_studio.picked_traits()
	hero_studio._restore_traits([])
	hero_studio._restore_traits(saved_traits)
	if hero_studio.picked_traits() != ["pact_vitality"]:
		push_error("Picked traits should reach the new hero: %s" % str(hero_studio.picked_traits()))
		get_tree().quit(1)
		return
	await get_tree().create_timer(0.55).timeout
	await _capture_shot("autotest_09_hero_studio.png")

	hero_studio.close_studio()
	if not is_camp or total_units == 0 or upright_count != total_units or GameBridge.game_state.is_empty():
		push_error("Campaign walkthrough failed")
		get_tree().quit(1)
		return
	var original := GameBridge.game_state.duplicate(true)
	var scene: Dictionary = GameBridge.game_state.scene
	var hero: Dictionary = GameBridge.game_state.entities[GameBridge.active_entity_id]
	var index := int(hero.z) * int(scene.width) + int(hero.x)
	var elevations := []
	elevations.resize(int(scene.width) * int(scene.depth))
	elevations.fill(0)
	elevations[index] = 1
	scene.heights = elevations
	scene.surfaces = [{"x": hero.x, "z": hero.z, "type": "water"}]
	for biome in ["glacier", "forest", "island", "volcano", "cyberpunk"]:
		scene.theme = biome
		scene.id = "preview_" + biome
		_on_state_updated(GameBridge.game_state, {})
		await get_tree().create_timer(0.22).timeout
		var unit := scene_builder.units_by_id[GameBridge.active_entity_id] as UnitController
		if not is_equal_approx(unit.global_position.y, 0.45) or scene_builder.surface_container.get_child_count() == 0:
			push_error("Incorrect terrain alignment in " + biome)
			get_tree().quit(1)
			return
	GameBridge.game_state = original
	_on_state_updated(original, {})
	for panel in ["bag", "journal", "map", "camp_roster", "level_up"]:
		modals_overlay.open_mode(panel)
		await get_tree().create_timer(0.35).timeout
	modals_overlay.visible = false
	# Cancel: a DM reply on its way can be dropped, and nothing it says is applied.
	var log_n := int(GameBridge.game_state.get("log", []).size())
	GameBridge.send_dm_chat("I hum an old marching song under my breath.", "chat")
	await get_tree().create_timer(0.8).timeout
	var pill_seen := thinking_pill.visible or (dialogue_stage.is_streaming())
	await _capture_shot("autotest_08a_thinking.png")
	GameBridge.cancel_dm_reply()
	var freed := not GameBridge.is_busy
	await get_tree().create_timer(9.0).timeout
	print("[IWAutoTest] DM_CANCEL Pill=%s Freed=%s LogUnchanged=%s" % [pill_seen, freed, int(GameBridge.game_state.get("log", []).size()) == log_n])
	if not await _test_dm_stream():
		push_error("Streamed DM reply never finished")
		get_tree().quit(1)
		return
	var saved_id := str(original.scene.id)
	if not GameBridge.save_to_slot(-1) or not GameBridge.load_from_slot(-1) or GameBridge.game_state.scene.id != saved_id:
		push_error("Save round trip failed")
		get_tree().quit(1)
		return
	print("[IWAutoTest] SAVE_RESTORED")
	# Atlas: a World Bible place shows up as a rumor until it is visited.
	var atlas_state: Dictionary = GameBridge.game_state
	if not (atlas_state.get("worldBible") is Dictionary):
		atlas_state["worldBible"] = {"locations": [{"name": "The Drowned Archive", "hook": "Ledgers of the old lock guild lie under the tide."}, {"name": "Saltglass Spire", "hook": "A lighthouse that shines inward."}]}
	modals_overlay.open_mode("map")
	await get_tree().create_timer(0.6).timeout
	var atlases := modals_overlay.find_children("*", "AtlasView", true, false)
	var rumored := 0
	if not atlases.is_empty():
		for pl_v: Variant in (atlases[0] as AtlasView).places:
			if str(pl_v.get("kind", "")) == "rumored":
				rumored += 1
	print("[IWAutoTest] ATLAS Shown=%s Places=%d Rumored=%d" % [not atlases.is_empty(), (atlases[0] as AtlasView).places.size() if not atlases.is_empty() else 0, rumored])
	await _capture_shot("autotest_09_atlas.png")
	modals_overlay.close()
	await get_tree().create_timer(0.4).timeout
	await _capture_shot("autotest_10_icon_bar.png")
	modals_overlay.current_settings_tab = "access"
	modals_overlay.open_mode("settings")
	GameBridge.ui_scale = 1.15
	GameBridge.accessibility_changed.emit()
	await get_tree().create_timer(0.6).timeout
	modals_overlay.open_mode("level_up")
	var lu_t0 := Time.get_ticks_msec()
	while GameBridge.last_level_up_options.is_empty() and Time.get_ticks_msec() - lu_t0 < 8000:
		await get_tree().create_timer(0.2).timeout
	modals_overlay.refresh()
	await get_tree().create_timer(0.6).timeout
	await _capture_shot("autotest_10c_level_up.png")
	var lu_drops := modals_overlay.content_box.find_children("*", "OptionButton", true, false).size()
	var lu_plus := 0
	for b_v: Node in modals_overlay.content_box.find_children("*", "Button", true, false):
		if (b_v as Button).text == "+":
			lu_plus += 1
	print("[IWAutoTest] LEVEL_UP Options=%s Dropdowns=%d Steppers=%d" % [not GameBridge.last_level_up_options.is_empty(), lu_drops, lu_plus])
	if lu_drops > 0 or (not GameBridge.last_level_up_options.is_empty() and lu_plus != 6):
		push_error("Level-up screen should use cards and +/- steppers, not dropdowns")
		get_tree().quit(1)
		return
	modals_overlay.close()
	# Trade: drop a blacksmith into the scene, open the trade window and buy the first ware.
	GameBridge.game_state["entities"]["npc_autotest_smith"] = {"id": "npc_autotest_smith", "name": "Hollis Brandt", "role": "Blacksmith", "faction": "npc",
		"disposition": "neutral", "hp": 10, "maxHp": 10, "x": 0, "z": 0, "defense": 10, "speed": 6,
		"attributes": {"might": 10, "agility": 10, "resilience": 10, "intellect": 10, "awareness": 10, "presence": 10}}
	GameBridge.game_state["gold"] = 300
	var menu_ok := _is_merchant(GameBridge.game_state["entities"]["npc_autotest_smith"])
	modals_overlay.open_trade("npc_autotest_smith")
	var tr_t0 := Time.get_ticks_msec()
	while not GameBridge.last_shop.has("stock") and Time.get_ticks_msec() - tr_t0 < 8000:
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.4).timeout
	await _capture_shot("autotest_10d_trade.png")
	var stock_n := (GameBridge.last_shop.get("stock", []) as Array).size()
	var gold_before := int(GameBridge.game_state.get("gold", 0))
	if stock_n > 0:
		GameBridge.send_action("buy", {"npcId": "npc_autotest_smith", "itemName": str(GameBridge.last_shop["stock"][0]["name"])}, false)
		await get_tree().create_timer(1.2).timeout
	print("[IWAutoTest] TRADE Menu=%s Stock=%d GoldBefore=%d GoldAfter=%d" % [menu_ok, stock_n, gold_before, int(GameBridge.game_state.get("gold", 0))])
	modals_overlay.close()
	GameBridge.game_state["entities"].erase("npc_autotest_smith")
	var cb_before := GameBridge.colorblind_factions
	GameBridge.colorblind_factions = true
	var cb_enemy := UIStyle.faction_color("enemy")
	GameBridge.colorblind_factions = cb_before
	print("[IWAutoTest] COLORBLIND Enemy=%s Ally=%s" % [cb_enemy.to_html(false), UIStyle.faction_color("ally").to_html(false)])
	print("[IWAutoTest] ACCESS Scale=%.2f NavIcons=%s" % [get_tree().root.content_scale_factor, sheet_btn.icon != null and sheet_btn.text.is_empty()])
	await _capture_shot("autotest_10b_accessibility.png")
	modals_overlay.close()
	GameBridge.dm_failed.emit("The Dungeon Master's servers are busy right now. Nothing happened yet, so your action is safe. Try again in a moment.", "I look around.", "action")
	await get_tree().create_timer(0.5).timeout
	print("[IWAutoTest] DM_RETRY Shown=%s Pending=%s" % [retry_panel.visible, str(retry_action.get("message", ""))])
	await _capture_shot("autotest_11_dm_retry.png")
	retry_panel.visible = false
	# Area template: arm an area ability and hover an enemy.
	var area_id := ""
	for ab_v: Variant in GameBridge.abilities.keys():
		if int(GameBridge.abilities[ab_v].get("radius", 0)) > 0:
			area_id = str(ab_v)
			break
	var foe_cell := Vector2i(-1, -1)
	for e_v: Variant in GameBridge.game_state.get("entities", {}).values():
		if str(e_v.get("faction", "")) == "enemy" and int(e_v.get("hp", 0)) > 0:
			foe_cell = Vector2i(int(e_v.get("x", 0)), int(e_v.get("z", 0)))
			break
	if not area_id.is_empty() and foe_cell.x >= 0:
		GameBridge.pending_action = "ability"
		GameBridge.pending_ability_id = area_id
		_sync_targeting_ui()
		autotest_hover_lock = foe_cell
		_on_cell_hovered(foe_cell.x, foe_cell.y)
		var aoe_line := _aoe_hits_line()
		tactical_cam.focus_world_point(Vector3((foe_cell.x + 0.5) * scene_builder.tile_size, 0, (foe_cell.y + 0.5) * scene_builder.tile_size))
		await get_tree().create_timer(0.6).timeout
		print("[IWAutoTest] TOOLTIP %s" % _ability_tooltip(area_id, GameBridge.abilities.get(area_id, {})).replace("\n", " | "))
		print("[IWAutoTest] AOE Ability=%s Foe=%s Hovered=%s Shown=%s Line=%s" % [area_id, foe_cell, hovered_cell, scene_builder._aoe_node != null and scene_builder._aoe_node.visible, aoe_line])
		await _capture_shot("autotest_12_aoe.png")
		autotest_hover_lock = Vector2i(-1, -1)
		_cancel_targeting()
	else:
		print("[IWAutoTest] AOE skipped (no area ability or enemy)")
	GameBridge.ui_scale = 1.0
	GameBridge.accessibility_changed.emit()
	modals_overlay.close()
	if not _test_autosave_rotation():
		push_error("Autosave rotation failed")
		get_tree().quit(1)
		return
	scene_builder.queue_free()
	tactical_cam.set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	_stop_autotest_audio()
	var settings_ok := _test_local_settings()
	if GameBridge.config_path.begins_with("user://iw_settings.cfg.test-"):
		DirAccess.remove_absolute(GameBridge.config_path)
	print("[AutoTest] Local key storage and provider isolation: ", settings_ok)
	await get_tree().create_timer(0.35).timeout
	print("[IWAutoTest] COMPLETE")
	get_tree().quit(0 if settings_ok else 1)


func _test_movement_and_portal() -> bool:
	var state := GameBridge.game_state
	var hero: Dictionary = state.entities[GameBridge.active_entity_id]
	var unit := scene_builder.units_by_id[GameBridge.active_entity_id] as UnitController
	var origin := unit.global_position
	var start := {"x": int(hero.x), "z": int(hero.z)}
	var turn := {"x": start.x + 1, "z": start.z}
	var end := {"x": turn.x, "z": turn.z + 1}
	var simulated := hero.duplicate()
	simulated.merge(turn, true)
	unit.update_from_state(simulated, [start, turn], false)
	simulated.merge(end, true)
	unit.update_from_state(simulated, [turn, end], false)
	if unit.path_queue.size() != 2:
		print("[IWAutoTest] MOVE_FAIL route queue=%d" % unit.path_queue.size())
		return false
	unit.snap_to_grid(start.x, start.z)
	turn.jump = true
	simulated.merge(turn, true)
	unit.update_from_state(simulated, [start, turn], false)
	await get_tree().create_timer(0.28).timeout
	if unit.global_position.y < (origin.y + unit.jump_to.y) / 2 + 0.3:
		print("[IWAutoTest] MOVE_FAIL jump height y=%.2f" % unit.global_position.y)
		return false
	await _capture_shot("autotest_02_jump.png")
	await get_tree().create_timer(0.55).timeout
	if unit.jump_duration > 0 or not unit.global_position.is_equal_approx(unit.jump_to):
		print("[IWAutoTest] MOVE_FAIL jump landing dur=%.2f pos=%s to=%s" % [unit.jump_duration, str(unit.global_position), str(unit.jump_to)])
		return false
	unit.snap_to_grid(start.x, start.z)
	var exits: Array = state.scene.get("exits", [])
	var combat_active: bool = state.combat.active
	state.combat.active = false
	state.scene.exits = [{"id":"fixture", "x":start.x, "z":start.z, "label":"Test Gate"}]
	_on_exit_clicked("fixture")
	state.scene.exits = exits
	state.combat.active = combat_active
	for child in get_children():
		if child is ConfirmationDialog and child.visible and child.ok_button_text == "Travel":
			child.hide()
			print("[IWAutoTest] ROUTE_QUEUE JUMP_ARC TRAVEL_PROMPT passed")
			return true
	print("[IWAutoTest] MOVE_FAIL no travel prompt (moving=%s)" % str(unit.is_moving()))
	return false


func _test_local_settings() -> bool:
	if not GameBridge.config_path.begins_with("user://iw_settings.cfg.test-"):
		return false
	GameBridge.gemini_api_key = "fixture-gemini"
	var lookup_headers := GameBridge._build_headers("/api/gemini-models")
	if lookup_headers.size() != 3 or not lookup_headers.has("x-gemini-api-key: fixture-gemini"):
		return false
	GameBridge.gemini_api_key = ""
	GameBridge.claude_api_key = "fixture-claude"
	GameBridge.openai_api_key = "fixture-openai"
	GameBridge.dm_provider = "claude"
	var headers := GameBridge._build_headers("/api/dm")
	if not headers.has("x-claude-api-key: fixture-claude") or headers.size() != 4:
		return false
	if GameBridge._build_headers("/api/tts").size() != 3:
		return false
	for remember in [false, true, false]:
		GameBridge.remember_keys = remember
		if not GameBridge.save_config():
			return false
		GameBridge._load_config()
		if GameBridge.claude_api_key != ("fixture-claude" if remember else ""):
			return false
		if GameBridge.openai_api_key != ("fixture-openai" if remember else ""):
			return false
		GameBridge.claude_api_key = "fixture-claude"
		GameBridge.openai_api_key = "fixture-openai"
	return true


## Sends one real DM message over the streaming route. Passes if the reply finishes; reports how
## many preview updates arrived and when the first one did (0 when no AI key or quota is available).
func _test_dm_stream() -> bool:
	var stats := {"n": 0, "first_ms": 0}
	var t0 := Time.get_ticks_msec()
	var on_stream := func(txt: String, _tag: Dictionary) -> void:
		if not txt.is_empty():
			stats.n += 1
			if stats.first_ms == 0:
				stats.first_ms = Time.get_ticks_msec() - t0
	GameBridge.narration_stream.connect(on_stream)
	var log_before := int(GameBridge.game_state.get("log", []).size())
	GameBridge.send_dm_chat("I quietly study the carvings on the nearest wall.", "chat")
	await get_tree().process_frame
	while GameBridge.is_busy and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().create_timer(0.1).timeout
	GameBridge.narration_stream.disconnect(on_stream)
	var finished := not GameBridge.is_busy
	await get_tree().create_timer(1.2).timeout
	await _capture_shot("autotest_08b_streamed_reply.png")
	print("[IWAutoTest] DM_STREAM Finished=%s Updates=%d FirstWordsMs=%d TotalMs=%d LogGrew=%s" % [str(finished), stats.n, stats.first_ms,
		Time.get_ticks_msec() - t0, str(int(GameBridge.game_state.get("log", []).size()) > log_before)])
	dialogue_stage.hide_now()
	if dialogue_stage.is_conversation() or conv_speaker_id != "":
		_end_conversation()
	return finished


func _test_dm_presentation() -> bool:
	var prev_instant := GameBridge.instant_text
	var prev_speed := GameBridge.text_speed
	var prev_voice := AudioManager.voice_enabled
	AudioManager.voice_enabled = false
	GameBridge.instant_text = false
	GameBridge.text_speed = 35
	dialogue_stage.stream_text("A quiet lantern flickers over the gate.", {}, false)
	dialogue_stage._process(0.2)
	var slow := dialogue_stage.body_lbl.visible_characters
	GameBridge.text_speed = 140
	dialogue_stage._process(0.2)
	var fast := dialogue_stage.body_lbl.visible_characters - slow
	GameBridge.instant_text = true
	dialogue_stage._process(0.01)
	var complete := dialogue_stage.body_lbl.visible_ratio >= 0.99
	dialogue_stage.hide_now()
	AudioManager.voice_enabled = prev_voice
	GameBridge.instant_text = prev_instant
	GameBridge.text_speed = prev_speed
	if slow <= 0 or fast <= slow or not complete:
		push_error("Stream speed settings failed")
		return false
	print("[IWAutoTest] Stream speed passed")
	if not dm_collapsed:
		push_error("Chronicle should start collapsed")
		return false
	var sample := "The lantern gutters. **Old Brand** sets down his ale and watches you.\n* **[Insight • DC 12]** Read his face.\n* **[Dialogue]** \"What happened on the ridge?\"\n* **[Travel]** Head for the ridge."
	_present_dm(sample, {"mode": "narration"})
	await get_tree().create_timer(3.6).timeout
	var narr_choices := dialogue_stage.choices_box.get_child_count()
	await _capture_shot("autotest_03b_narration.png")
	if narr_choices != 3 or dialogue_stage.is_conversation() or not bottom_action_bar.visible:
		push_error("Narration choices=%d" % narr_choices)
		return false
	var npc_id := ""
	for eid: String in GameBridge.game_state.get("entities", {}):
		var ent: Dictionary = GameBridge.game_state.entities[eid]
		if str(ent.get("faction", "")) != "party" and scene_builder.units_by_id.has(eid):
			if npc_id.is_empty() or str(ent.get("faction", "")) == "npc":
				npc_id = eid
	var talk := "\"You have the look of someone who has seen the seal,\" the stranger says, leaning closer.\n* **[Dialogue]** \"Which seal?\"\n* **[Persuasion • DC 13]** \"Tell me everything, and I'll make it worth your while.\""
	_present_dm(talk, {"mode": "dialogue", "speakerId": npc_id})
	await get_tree().create_timer(3.4).timeout
	var conv_choices := dialogue_stage.choices_box.get_child_count()
	await _capture_shot("autotest_03c_dialogue.png")
	var probe_u: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	if probe_u and probe_u.head_look:
		probe_u.look_at_point(probe_u.global_position + probe_u.global_basis.x * 3.0 + Vector3(0, 1.5, 0))
		tactical_cam.cine_frame(probe_u.global_position, probe_u.global_position + probe_u.global_basis.x * 3.0)
		await get_tree().create_timer(1.4).timeout
		await _capture_shot("autotest_03f_head_look.png")
	var gaze_n := 0
	var gaze_max := 0.0
	for gu: Variant in scene_builder.units_by_id.values():
		if is_instance_valid(gu) and (gu as UnitController).head_look:
			gaze_n += 1
			gaze_max = maxf(gaze_max, absf((gu as UnitController).head_look._yaw))
	print("[IWAutoTest] GAZE Rigs=%d MaxHeadYawDeg=%.1f" % [gaze_n, rad_to_deg(gaze_max)])
	print("[IWAutoTest] DIALOGUE Speaker=%s Choices=%d Cinematic=%s HudHidden=%s Letterbox=%s/%s" % [npc_id, conv_choices, str(tactical_cam.cinematic), str(not bottom_action_bar.visible), str(dialogue_stage.bar_top.get_global_rect()), str(dialogue_stage.bar_bottom.get_global_rect())])
	if not dialogue_stage.is_conversation() or conv_choices != 3 or bottom_action_bar.visible:
		return false
	if not _world_click_blocked() or leave_dialog.visible:
		push_error("Clicking the world during a conversation should be ignored, not ask to leave")
		return false
	_ask_leave_conversation()
	await get_tree().create_timer(0.3).timeout
	await _capture_shot("autotest_05b_leave_prompt.png")
	if not leave_dialog.visible:
		push_error("The ✕ or Escape should ask before leaving a conversation")
		return false
	leave_dialog.hide()
	# Tight shot: ask for a camera on the far side of the nearest map edge; it must find a clear angle instead.
	var hero_u := scene_builder.units_by_id.get(GameBridge.active_entity_id) as UnitController
	if hero_u:
		var hp := hero_u.global_position
		var w := scene_builder.scene_width * scene_builder.tile_size
		var d := scene_builder.scene_depth * scene_builder.tile_size
		var edges := [[hp.x, Vector3(-1, 0, 0)], [w - hp.x, Vector3(1, 0, 0)], [hp.z, Vector3(0, 0, -1)], [d - hp.z, Vector3(0, 0, 1)]]
		edges.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		tactical_cam.cine_frame(hp, hp + (edges[0][1] as Vector3) * 3.0)
		var ok_shot := tactical_cam._shot_clear(hp + Vector3(0, 1.4, 0), tactical_cam.cine_goal_pos) or tactical_cam.cine_goal_pos.y > hp.y + 4.0
		await get_tree().create_timer(1.6).timeout
		await _capture_shot("autotest_03e_tight_shot.png")
		print("[IWAutoTest] TIGHT_SHOT EdgeDist=%.1f Clear=%s" % [float(edges[0][0]), str(ok_shot)])
		if not ok_shot:
			return false
	_end_conversation()
	await get_tree().create_timer(1.2).timeout
	if dialogue_stage.is_conversation() or tactical_cam.cinematic or not bottom_action_bar.visible:
		return false
	_present_dm("A cold draft stirs the dust along the floor.", {"mode": "ambient"})
	await get_tree().create_timer(1.0).timeout
	await _capture_shot("autotest_03d_ambient.png")
	dialogue_stage.hide_now()
	print("[IWAutoTest] PRESENTATION narration, dialogue, leave and ambient passed")
	return true


## Checks that an old autosave is kept as an earlier autosave, then puts the player's saves back.
func _test_autosave_rotation() -> bool:
	var slots: Array = [0] + GameBridge.AUTOSAVE_HISTORY
	var backup: Dictionary = {}
	for i: int in slots:
		var p := "%s/slot_%d.json" % [GameBridge.SAVES_DIR, i]
		backup[i] = FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""
	var ok := GameBridge.save_to_slot(0)
	var p0 := "%s/slot_0.json" % GameBridge.SAVES_DIR
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(p0))
	if ok and data is Dictionary:
		data["savedUnix"] = 0.0
		var f := FileAccess.open(p0, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		GameBridge._rotate_autosaves()
	var listed := 0
	for s_v: Variant in GameBridge.list_save_slots():
		if int(s_v.get("slot", -1)) in GameBridge.AUTOSAVE_HISTORY:
			listed += 1
	var kept := FileAccess.file_exists("%s/slot_%d.json" % [GameBridge.SAVES_DIR, GameBridge.AUTOSAVE_HISTORY[0]])
	for i: int in slots:
		var p := "%s/slot_%d.json" % [GameBridge.SAVES_DIR, i]
		if str(backup[i]).is_empty():
			DirAccess.remove_absolute(p)
		else:
			var bf := FileAccess.open(p, FileAccess.WRITE)
			bf.store_string(str(backup[i]))
			bf.close()
	print("[IWAutoTest] AUTOSAVE_ROTATION Kept=%s Listed=%d" % [kept, listed])
	return kept and listed >= 1


## Turns the top bar's text buttons into icon buttons, BG3 style, with the name and hotkey on hover.
func _iconify_nav() -> void:
	for spec: Array in [
		[sheet_btn, "sheet", "Character sheet (C)"], [bag_btn, "bag", "Inventory (I)"],
		[quests_btn, "journal", "Journal (J)"], [map_btn, "map", "World atlas (M)"],
		[roster_btn, "roster", "Party roster"], [camp_btn, "camp", "Go to camp"],
		[saves_btn, "saves", "Save and load"], [turns_btn, "turns", "Turn-based mode"],
		[settings_btn, "settings", "Settings"], [menu_btn, "menu", "Main menu"],
	]:
		var b: Button = spec[0]
		b.text = ""
		b.icon = UIStyle.svg_icon(NAV_ART[spec[1]], "#ead39a", 1.15)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = spec[2]
		b.accessibility_name = spec[2]
		b.custom_minimum_size = Vector2(42, 36)


## Interface size, subtitle size and the like, from Settings > Accessibility.
func _apply_accessibility() -> void:
	get_tree().root.content_scale_factor = GameBridge.ui_scale
	if dialogue_stage:
		dialogue_stage.apply_text_scale(GameBridge.subtitle_scale)


func _build_retry_panel() -> void:
	retry_panel = PanelContainer.new()
	retry_panel.visible = false
	retry_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	retry_panel.offset_left = -300
	retry_panel.offset_right = 300
	retry_panel.offset_top = -330
	retry_panel.offset_bottom = -250
	UIStyle.style_pill_panel(retry_panel)
	var m := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	retry_panel.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	m.add_child(row)
	retry_lbl = Label.new()
	retry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	retry_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_lbl.add_theme_color_override("font_color", UIStyle.TEXT_PARCHMENT)
	row.add_child(retry_lbl)
	var again := Button.new()
	again.text = "Try again"
	UIStyle.style_button_gold(again)
	again.pressed.connect(_retry_dm)
	row.add_child(again)
	var dismiss := Button.new()
	dismiss.text = "✕"
	dismiss.flat = true
	dismiss.tooltip_text = "Dismiss"
	dismiss.pressed.connect(func() -> void: retry_panel.visible = false)
	row.add_child(dismiss)
	game_hud.add_child(retry_panel)


func _on_dm_failed(text: String, message: String, kind: String) -> void:
	if dialogue_stage and dialogue_stage.is_streaming():
		dialogue_stage.hide_now()
	retry_action = {"message": message, "kind": kind}
	retry_lbl.text = text
	UIStyle.fade_in(retry_panel)


func _retry_dm() -> void:
	if retry_action.is_empty() or GameBridge.is_busy:
		return
	retry_panel.visible = false
	GameBridge.send_dm_chat(str(retry_action.get("message", "")), str(retry_action.get("kind", "action")))


## Radius of the armed ability when it hits an area, else -1.
## Extra cells of reach the active hero's feats and traits give this ability (Spell Sniper, Deadeye Sniper, Eldritch Spear).
func _range_bonus(ab_id: String) -> int:
	var me: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	var rb: Variant = me.get("rangeBonus", {})
	return int((rb as Dictionary).get(ab_id, 0)) if typeof(rb) == TYPE_DICTIONARY else 0


func _armed_aoe_radius() -> int:
	if GameBridge.pending_action != "ability" or GameBridge.pending_ability_id.is_empty():
		return -1
	var r := int(GameBridge.abilities.get(GameBridge.pending_ability_id, {}).get("radius", 0))
	return r if r > 0 else -1


func _update_aoe_template() -> void:
	var r := _armed_aoe_radius()
	if r < 0 or hovered_cell.x < 0:
		scene_builder.show_aoe_template(0, 0, -1, false)
		return
	var ents: Dictionary = GameBridge.game_state.get("entities", {})
	var me: Dictionary = ents.get(GameBridge.active_entity_id, {})
	var rng := maxi(1, int(GameBridge.abilities.get(GameBridge.pending_ability_id, {}).get("range", 6)) + _range_bonus(GameBridge.pending_ability_id))
	var in_range := maxi(absi(hovered_cell.x - int(me.get("x", 0))), absi(hovered_cell.y - int(me.get("z", 0)))) <= rng
	scene_builder.show_aoe_template(hovered_cell.x, hovered_cell.y, r, in_range)


## "Hits 2 enemies · 1 ally" for an armed area ability at the hovered cell, BG3 style.
func _aoe_hits_line() -> String:
	var r := _armed_aoe_radius()
	if r < 0 or hovered_cell.x < 0:
		return ""
	var foes := 0
	var friends := 0
	# Friendly fire: area spells and arrow volleys hit allies too, unless the caster is an Evoker (Sculpt Spells).
	var spec: Dictionary = GameBridge.abilities.get(GameBridge.pending_ability_id, {})
	var me: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	var ff := (str(spec.get("attribute", "")) in ["intellect", "awareness", "presence"] or GameBridge.pending_ability_id == "volley_of_arrows") \
		and str(spec.get("kind", "")) in ["attack", "save"] and str(spec.get("target", "")) != "self" \
		and GameBridge.pending_ability_id != "battle_roar" \
		and str(me.get("subclass", "")).to_lower() != "evoker" and not (me.get("passives", []) as Array).has("Sculpt Spells")
	for e_v: Variant in GameBridge.game_state.get("entities", {}).values():
		var e: Dictionary = e_v
		if int(e.get("hp", 0)) <= 0:
			continue
		if maxi(absi(int(e.get("x", -99)) - hovered_cell.x), absi(int(e.get("z", -99)) - hovered_cell.y)) > r:
			continue
		if str(e.get("faction", "")) == "enemy" or str(e.get("disposition", "")) == "hostile":
			foes += 1
		elif str(e.get("faction", "")) == "party":
			friends += 1
	var parts: Array[String] = ["[color=#fdba74]Area: hits %d %s[/color]" % [foes, "enemy" if foes == 1 else "enemies"]]
	if friends > 0 and ff:
		parts.append("[color=#f87171]⚠ hits %d %s[/color]" % [friends, "ally" if friends == 1 else "allies"])
	return " · ".join(parts)


func _build_thinking_pill() -> void:
	thinking_pill = PanelContainer.new()
	thinking_pill.visible = false
	thinking_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	thinking_pill.offset_left = -170
	thinking_pill.offset_right = 170
	thinking_pill.offset_top = -244
	thinking_pill.offset_bottom = -208
	UIStyle.style_pill_panel(thinking_pill)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 6)
	thinking_pill.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	m.add_child(row)
	thinking_lbl = Label.new()
	thinking_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thinking_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIStyle.apply_cinzel_heading(thinking_lbl, 12, UIStyle.GOLD_LIGHT)
	row.add_child(thinking_lbl)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.flat = true
	cancel.tooltip_text = "Stop waiting for this reply (Esc). Nothing changes."
	cancel.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	cancel.pressed.connect(GameBridge.cancel_dm_reply)
	row.add_child(cancel)
	game_hud.add_child(thinking_pill)


## Shows the pill once a reply has been on its way for a moment (quick replies never flash it), and
## hides it as soon as streamed text appears, since the words themselves show the DM is answering.
func _update_thinking_pill() -> void:
	if thinking_pill == null:
		return
	var waiting := GameBridge.dm_reply_pending and thinking_since > 0 and game_hud.visible
	var streaming := dialogue_stage != null and dialogue_stage.is_streaming()
	var show := waiting and not streaming and Time.get_ticks_msec() - thinking_since > 450
	if show:
		var secs := (Time.get_ticks_msec() - thinking_since) / 1000
		var dots := ".".repeat(1 + (Time.get_ticks_msec() / 400) % 3)
		thinking_lbl.text = "The DM is thinking%s%s" % [dots, ("   %ds" % secs) if secs >= 6 else ""]
	if thinking_pill.visible != show:
		thinking_pill.visible = show



## Autotest: keep the hold-Alt highlight on without a key press.
var reveal_hold_for_test := false


## True while the DM's last reply offered choices the player hasn't answered yet.
var prompt_open := false
## Counts DM replies put on screen (the live voice test waits on it).
var dm_present_count := 0


## When those choices have left the screen (the player walked off or dismissed them) and the place to answer
## them is hidden, the Chronicle button (or the Story tab) glows until they look.
func _update_prompt_glow() -> void:
	var waiting := prompt_open and game_hud.visible and not dialogue_stage.is_showing()
	var glow_btn: Button = null
	if waiting and dm_collapsed:
		glow_btn = dm_collapse_btn
	elif waiting and log_filter == "combat":
		glow_btn = story_tab_btn
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	for b: Button in [dm_collapse_btn, story_tab_btn]:
		if b == glow_btn:
			b.self_modulate = Color(1.0, 0.9, 0.55).lerp(Color(1.6, 1.3, 0.6), pulse)
			b.tooltip_text = "The story is waiting on your choice. Open it to answer."
		elif b.self_modulate != Color.WHITE:
			b.self_modulate = Color.WHITE
			if b == dm_collapse_btn:
				_refresh_chronicle_arrow()
			else:
				b.tooltip_text = ""


func _process(_delta: float) -> void:
	_update_prompt_glow()
	_update_thinking_pill()
	if not is_instance_valid(scene_builder) or not is_instance_valid(game_hud):
		return
	if _roster_dirty:
		_roster_dirty = false
		_fit_roster()
	if _dock_dirty:
		_dock_dirty = false
		_fit_dock()
	if _hints_dirty:
		_hints_dirty = false
		_place_hints()
		if dialogue_stage:
			_place_dialogue_stage()
	if _log_dirty:
		_log_dirty = false
		_scroll_logs_bottom()
	_check_pending_exit()
	# BG3-style: hold Alt (Option) to light up everything you can interact with or travel through.
	var reveal := reveal_hold_for_test or game_hud.visible and Input.is_key_pressed(KEY_ALT) and not (get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit)
	# Re-apply now and then while held, so props from a scene rebuild light up too.
	if reveal != scene_builder.reveal_all or (reveal and Engine.get_process_frames() % 20 == 0):
		scene_builder.set_reveal_all(reveal)


## BG3-style ability tooltip: cost, range and area, the dice with this hero's bonus folded in,
## the save and its DC, what it applies, and uses left.
func _ability_tooltip(ab_id: String, spec: Dictionary) -> String:
	var ent: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	var attrs: Dictionary = ent.get("attributes", {}) if typeof(ent.get("attributes")) == TYPE_DICTIONARY else {}
	var attr := str(spec.get("attribute", ""))
	var mod := floori((int(attrs.get(attr, 10)) - 10) / 2.0)
	var lines: Array[String] = [str(spec.get("name", ab_id.replace("_", " ").capitalize())).to_upper()]
	var cost := str(spec.get("cost", "action")).replace("_", " ").capitalize()
	var rng := int(spec.get("range", 1)) + _range_bonus(ab_id)
	var where := "Melee" if rng <= 1 else "Range %d ft" % (rng * 5)
	if str(spec.get("target", "")) == "self":
		where = "Self"
	var head := "%s · %s" % [cost, where]
	if int(spec.get("radius", 0)) > 0:
		head += " · Area %d ft" % (int(spec.get("radius", 0)) * 5)
	lines.append(head)
	var dice := str(spec.get("dice", ""))
	var kind := str(spec.get("kind", ""))
	if not dice.is_empty():
		var avg := _dice_average(dice)
		var with_mod := kind in ["attack", "heal"]
		var total_avg := avg + (mod if with_mod else 0)
		var dtype := str(spec.get("damageType", ""))
		var what := "Healing" if kind == "heal" else ("%s damage" % dtype.capitalize() if not dtype.is_empty() else "Damage")
		lines.append("%s: %s%s  (avg %d)" % [what, dice, (" %+d" % mod) if with_mod and mod != 0 else "", maxi(1, roundi(total_avg))])
	if kind == "save" or spec.has("saveAttribute"):
		var lvl := int(ent.get("level", 1))
		var dc := 8 + 2 + floori((maxi(1, lvl) - 1) / 4.0) + mod
		lines.append("Save: %s DC %d" % [str(spec.get("saveAttribute", "resilience")).capitalize(), dc])
	elif kind == "attack":
		lines.append("Attack roll: d20 %+d vs. AC" % (mod + 2 + floori((maxi(1, int(ent.get("level", 1))) - 1) / 4.0)))
	var applies: Variant = spec.get("applies")
	if typeof(applies) == TYPE_DICTIONARY:
		var cond: Dictionary = applies
		lines.append("Applies: %s (%d turn%s)" % [str(cond.get("name", cond.get("id", ""))).capitalize(), int(cond.get("turns", 1)), "" if int(cond.get("turns", 1)) == 1 else "s"])
	if spec.has("uses"):
		var uses: Dictionary = ent.get("abilityUses", {}) if typeof(ent.get("abilityUses")) == TYPE_DICTIONARY else {}
		var rech := str(spec.get("recharge", "long_rest")).replace("_", " ")
		lines.append("Uses: %d / %d · recharges on %s" % [int(uses.get(ab_id, spec.get("uses", 0))), int(spec.get("uses", 0)), rech])
	if ab_id == "lay_on_hands":
		var pool := 5 * maxi(1, int(ent.get("level", 1)))
		lines.append("Pool: %d / %d HP · refills on long rest" % [maxi(0, pool - int(ent.get("layOnHandsSpent", 0))), pool])
	var desc := str(spec.get("description", "")).strip_edges()
	if not desc.is_empty():
		lines.append("")
		lines.append(desc)
	return "\n".join(lines)


func _dice_average(expr: String) -> float:
	var re := RegEx.new()
	re.compile("(\\d*)d(\\d+)\\s*([+-]\\s*\\d+)?")
	var m := re.search(expr.replace(" ", ""))
	if m == null:
		return float(expr.to_int())
	var n := int(m.get_string(1)) if not m.get_string(1).is_empty() else 1
	var sides := int(m.get_string(2))
	var bonus := int(m.get_string(3).replace(" ", "")) if not m.get_string(3).is_empty() else 0
	return n * (sides + 1) / 2.0 + bonus


## Mirrors shared/trade.ts isMerchant, to offer Trade in the right-click menu.
## Matches the server's Extra Attack rule: an Action weapon attack with no limited uses, using Might or Agility.
func _is_plain_weapon_attack(ab_id: String) -> bool:
	var spec: Dictionary = GameBridge.abilities.get(ab_id, {}) if typeof(GameBridge.abilities.get(ab_id, {})) == TYPE_DICTIONARY else {}
	return str(spec.get("kind", "")) == "attack" and str(spec.get("cost", "")) == "action" and not spec.has("uses") \
		and str(spec.get("target", "")) == "enemy" and str(spec.get("attribute", "")) in ["might", "agility"]


func _is_merchant(ent: Dictionary) -> bool:
	if ent.is_empty() or str(ent.get("faction", "")) in ["party", "enemy"] or str(ent.get("disposition", "")) == "hostile" or int(ent.get("hp", 0)) <= 0:
		return false
	var re := RegEx.new()
	re.compile("(?i)\\b(merchant|trader|peddler|vendor|shop ?keep(er)?|store ?keeper|smith|blacksmith|armou?rer|weaponsmith|alchemist|apothecary|herbalist|innkeeper|barkeep|tavern ?keeper|quartermaster|fence|tinker|outfitter|fletcher|bowyer|jeweler|pawnbroker|chandler|sutler)\\b")
	return re.search(" ".join([str(ent.get("name", "")), str(ent.get("role", "")), str(ent.get("description", "")), str(ent.get("template", ""))])) != null


## Autotest: the worst frame time while an effect plays, to catch first-use shader stalls.
func _measure_vfx_hitch(kind: String) -> float:
	var u: UnitController = scene_builder.units_by_id.get(GameBridge.active_entity_id)
	var p := u.global_position if u else Vector3.ZERO
	var worst := 0.0
	var last := Time.get_ticks_usec()
	scene_builder.vfx_manager.spawn_action_vfx(p, p + Vector3(3, 0, 1), kind)
	if kind == "fire":
		var f := scene_builder.vfx_manager.create_fire_particles(Color(1, 0.5, 0.2))
		f.position = p
		scene_builder.vfx_manager.add_child(f)
		get_tree().create_timer(1.0).timeout.connect(f.queue_free)
	for i in 45:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	return worst


## Autotest: loads every character and creature model, plays every clip at a few points and checks
## for missing core clips, zero-length clips and broken poses (NaN, collapsed or exploded bones).
func _check_all_animations() -> Dictionary:
	var report := {"models": 0, "clips": 0, "problems": []}
	# Run is optional: units without one jog with a faster walk.
	var humanoid_needs := ["idle", "walk", "attack", "hit", "death"]
	var creature_needs := ["idle", "walk", "attack"]
	for dir_path in ["res://assets/overrides", "res://assets/characters", "res://assets/creatures"]:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for file in dir.get_files():
			if not file.ends_with(".glb"):
				continue
			var packed := load(dir_path.path_join(file)) as PackedScene
			if packed == null:
				report.problems.append("%s: won't load" % file)
				continue
			var inst := packed.instantiate() as Node3D
			inst.position = Vector3(0, -400, 0)
			add_child(inst)
			report.models += 1
			var players := inst.find_children("*", "AnimationPlayer", true, false)
			var skels := inst.find_children("*", "Skeleton3D", true, false)
			if players.is_empty() or skels.is_empty():
				if dir_path != "res://assets/characters":
					report.problems.append("%s: no animations or skeleton" % file)
				inst.queue_free()
				continue
			var ap := players[0] as AnimationPlayer
			var sk := skels[0] as Skeleton3D
			var names := ap.get_animation_list()
			var joined := " ".join(names).to_lower()
			for need in (creature_needs if dir_path.ends_with("creatures") else humanoid_needs):
				var alt: String = {"hit": "flinch", "death": "downed"}.get(need, need)
				if not (need in joined or alt in joined):
					report.problems.append("%s: no %s clip" % [file, need])
			var height := 0.0
			for b in sk.get_bone_count():
				height = maxf(height, sk.get_bone_global_rest(b).origin.y)
			for clip in names:
				report.clips += 1
				var anim := ap.get_animation(clip)
				if anim == null or anim.length <= 0.01:
					report.problems.append("%s: %s is empty" % [file, clip])
					continue
				ap.play(clip)
				for f in [0.0, 0.5, 0.95]:
					ap.seek(anim.length * f, true)
					var bad := ""
					for b in sk.get_bone_count():
						var o := sk.get_bone_global_pose(b).origin
						if not (is_finite(o.x) and is_finite(o.y) and is_finite(o.z)):
							bad = "NaN pose"
						elif height > 0.01 and o.length() > height * 4.0:
							bad = "a bone flies off (%s)" % sk.get_bone_name(b)
						if not bad.is_empty():
							break
					if not bad.is_empty():
						report.problems.append("%s: %s has %s" % [file, clip, bad])
						break
				ap.stop()
			inst.queue_free()
	return report



## Prints frame-time stats (average, 95th percentile, worst) and render counts for ~3 seconds.
func _measure_perf(label: String) -> void:
	# Uncapped, so the numbers show real cost rather than the display's refresh rate.
	var vs := DisplayServer.window_get_vsync_mode()
	var max_fps := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(0.3).timeout
	var times: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < 3000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	DisplayServer.window_set_vsync_mode(vs)
	Engine.max_fps = max_fps
	times.sort()
	var avg := 0.0
	for v in times:
		avg += v
	avg /= maxf(1.0, times.size())
	var lights := 0
	for l in get_tree().root.find_children("*", "OmniLight3D", true, false):
		if (l as Light3D).is_visible_in_tree():
			lights += 1
	print("[IWAutoTest] PERF %s Frames=%d AvgMs=%.1f P95Ms=%.1f MaxMs=%.1f Draws=%d Objects=%d Prims=%dk OmniLights=%d VideoMB=%d" % [
		label, times.size(), avg, times[int(times.size() * 0.95)], times[-1],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), lights,
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])


## Autotest: frame each kind of travel point in the scene so its look can be checked.
func _shoot_exits() -> void:
	var exits: Array = (GameBridge.game_state.get("scene", {}).get("exits", []) as Array).duplicate()
	# Visual check only: show the other kinds of travel point beside the first one (not added to the game state).
	if OS.has_environment("IW_EXIT_ONLY") and not exits.is_empty():
		var first: Dictionary = exits[0]
		var n := 0
		for k in ["path", "stairs", "portal", "door"]:
			if exits.any(func(e: Dictionary) -> bool: return str(e.get("kind", "portal")) == k):
				continue
			n += 1
			var fake := first.duplicate()
			fake["kind"] = k
			fake["id"] = "fixture_" + k
			fake["label"] = "Fixture " + k
			# On open floor near the leader, so the look can be judged away from walls.
			var lead: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
			fake["side"] = "south"
			fake["x"] = int(lead.get("x", 5)) + 3 * n - 6
			fake["z"] = int(lead.get("z", 5)) - 3
			scene_builder._spawn_exit(fake, scene_builder.scene_width, scene_builder.scene_depth)
			exits.append(fake)
	var shot_kinds := {}
	for ex_v: Variant in exits:
		var ex: Dictionary = ex_v
		var kind := str(ex.get("kind", "portal"))
		if shot_kinds.has(kind):
			continue
		shot_kinds[kind] = true
		var gx := int(ex.get("x", 0))
		var gz := int(ex.get("z", 0))
		var wp := Vector3((gx + 0.5) * scene_builder.tile_size, scene_builder.ground_y(gx, gz), (gz + 0.5) * scene_builder.tile_size)
		var prev_follow: Node3D = tactical_cam.follow_target
		tactical_cam.follow_target = null
		tactical_cam.snap_world_point(wp)
		await get_tree().create_timer(0.8).timeout
		tactical_cam.follow_target = prev_follow
		await _capture_shot("autotest_02x_exit_%s.png" % kind)
		print("[IWAutoTest] EXIT_SHOT kind=%s at %d,%d" % [kind, gx, gz])
	var hero: Dictionary = GameBridge.game_state.get("entities", {}).get(GameBridge.active_entity_id, {})
	if not hero.is_empty():
		tactical_cam.snap_world_point(Vector3((int(hero.get("x", 0)) + 0.5) * scene_builder.tile_size, 0, (int(hero.get("z", 0)) + 0.5) * scene_builder.tile_size))
	# Hold-Alt highlight of everything usable.
	reveal_hold_for_test = true
	await get_tree().create_timer(0.5).timeout
	await _capture_shot("autotest_02y_reveal.png")
	reveal_hold_for_test = false
	print("[IWAutoTest] REVEAL_SHOT interactables=%d exits=%d" % [scene_builder.interactables_by_id.size(), scene_builder.exit_labels.size()])
	# A boss wind-up zone, drawn as the client would for state.combat.telegraphs.
	if not hero.is_empty():
		scene_builder._render_telegraphs([{"casterId": "fixture", "abilityId": "fixture", "x": int(hero.get("x", 0)) + 1, "z": int(hero.get("z", 0)) - 2, "radius": 2}])
		await get_tree().create_timer(0.4).timeout
		await _capture_shot("autotest_02z_windup.png")
		scene_builder._render_telegraphs([])
		print("[IWAutoTest] WINDUP_SHOT")


## Run via node scripts/voiceSyncTest.mjs with a local delayed PCM fixture.
func _test_narration() -> bool:
	await get_tree().create_timer(0.5).timeout
	AudioManager.voice_enabled = true
	Prefs.values["auto_read_dm"] = true
	Prefs.values["tts_engine"] = "neural"
	GameBridge.instant_text = false
	GameBridge.speech_coming = true
	_present_dm("The **old** bell rings.\n• [Travel] Leave.", {"mode":"ambient"})
	var label := dialogue_stage.body_lbl
	var start := Time.get_ticks_msec()
	while (not AudioManager.narrator_player.playing or label.visible_ratio <= 0) and Time.get_ticks_msec() - start < 6000:
		await get_tree().process_frame
	print("[Voice] Initial reveal ", label.visible_ratio, " playing ", AudioManager.narrator_player.playing)
	if not AudioManager.narrator_player.playing or label.visible_ratio <= 0 or label.visible_ratio >= 1:
		return false
	GameBridge.speech_coming = true
	_present_dm("Delayed passage.", {"mode":"ambient"})
	if AudioManager.narrator_player.playing:
		return false
	await get_tree().create_timer(0.15).timeout
	GameBridge.speech_coming = true
	_present_dm("The door opens. ".repeat(50).strip_edges(), {"mode":"ambient"})
	# A long reply is read in clips (each takes several seconds to synthesize): the words must stay hidden until
	# the first clip plays, then follow it. Reading all of it would take about a minute, so skip once it is in step.
	var until := Time.get_ticks_msec() + 20000
	var hidden_before_voice := true
	while not AudioManager.narrator_player.playing and Time.get_ticks_msec() < until:
		if label.visible_ratio > 0.0:
			hidden_before_voice = false
		await get_tree().process_frame
	var t_play := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_play < 1500:
		await get_tree().process_frame
	var following := label.visible_ratio > 0.0 and label.visible_ratio < 0.5
	dialogue_stage.skip_reveal()
	await get_tree().process_frame
	print("[Voice] Long passage hidden_before_voice=%s following=%s ratio_after_skip=%.2f playing=%s" % [hidden_before_voice, following, label.visible_ratio, AudioManager.narrator_player.playing])
	return hidden_before_voice and following and label.visible_ratio >= 0.99 and not AudioManager.narrator_player.playing and label.get_parsed_text().begins_with("The door opens.")


func _test_typing_focus() -> bool:
	var collapsed := dm_collapsed
	if collapsed:
		_toggle_dm_collapse()
	dm_input.grab_focus()
	await get_tree().process_frame
	var yaw := tactical_cam.yaw_deg
	var pending := GameBridge.pending_action
	var passed := dm_input.has_focus()
	for letter in "eqwasdr ":
		var event := InputEventKey.new()
		event.keycode = letter.to_upper().unicode_at(0)
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame
		passed = passed and tactical_cam.yaw_deg == yaw and GameBridge.pending_action == pending and not GameBridge.is_busy
		var release := event.duplicate() as InputEventKey
		release.pressed = false
		Input.parse_input_event(release)
	passed = passed and dm_input.text == "eqwasdr "
	dm_input.clear()
	dm_input.release_focus()
	if collapsed:
		_toggle_dm_collapse()
	print("[IWAutoTest] Keyboard focus protected=", passed)
	return passed


func _test_parity() -> bool:
	if AudioManager.theme_scores.size() != SceneBuilder.Realms.THEMES.size():
		return false
	for theme: String in SceneBuilder.Realms.THEMES:
		var track: String = AudioManager.theme_scores.get(theme, "")
		var song := AudioManager.music_tracks.get(track) as AudioStreamOggVorbis
		if not song or not song.loop or song.get_length() < 10:
			push_error("Missing score for " + theme)
			return false
	print("[IWAutoTest] Music: ",AudioManager.REALM_TRACKS.size()," scores across ", AudioManager.theme_scores.size()," themes")
	var models := modals_overlay._gemini_choices([{"id":"gemini-test"},{"id":"gemini-test"},{"id":"other"}], "gemini-old")
	if models.size() != 3 or models[1][0] != "gemini-test" or models[2][0] != "gemini-old":
		return false
	var emitter := CPUParticles3D.new()
	emitter.amount = 100
	var initial := float(Prefs.get_v("particle_density"))
	var density_ok := true
	for ratio in [0.5,0.2,0.5,1.0]:
		Prefs.values.particle_density = ratio
		Prefs.graphics._tune_particles(emitter)
		density_ok = density_ok and emitter.amount == roundi(100*ratio)
	Prefs.values.particle_density = initial
	emitter.free()
	if not density_ok:
		return false
	print("[IWAutoTest] Model choices and CPU particle density passed")
	hero_studio.premise_path = "user://test_premises_%d.json" % OS.get_process_id()
	hero_studio._read_premises()
	hero_studio.open_studio()
	var hero := hero_studio.name_edit.text
	hero_studio.title_edit.text = "The Salt Garden"
	hero_studio.premise_edit.text = "A quiet reef rises from the sea."
	hero_studio._save_premise()
	hero_studio._read_premises()
	if hero_studio.premises != [{"title":"The Salt Garden", "text":"A quiet reef rises from the sea."}]:
		return false
	hero_studio.premise_edit.text = ""
	hero_studio._load_premise(1)
	if hero_studio.name_edit.text != hero or hero_studio.premise_edit.text != "A quiet reef rises from the sea.":
		return false
	if hero_studio.level_warning.visible:
		return false
	hero_studio.level_spin.value = 5
	if not hero_studio.level_warning.visible or not hero_studio.level_warning.text.contains("5"):
		return false
	for frame in ["masculine", "feminine"]:
		hero_studio.look.frame = frame
		hero_studio._sync_appearance_controls()
		for idx in range(1, hero_studio.hair_opt.item_count):
			hero_studio.hair_opt.item_selected.emit(idx)
			if not is_instance_valid(hero_studio.preview_unit.hairstyle):
				return false
			await get_tree().process_frame
	hero_studio.hair_opt.select(6)
	hero_studio.hair_opt.item_selected.emit(6)
	await get_tree().create_timer(0.4).timeout
	if not is_instance_valid(hero_studio.preview_unit.hairstyle):
		return false
	await _capture_shot("hero_hairstyle.png")
	var manual := hero_studio._build_current_spec()
	hero_studio.auto_hero.button_pressed = true
	await get_tree().process_frame
	if hero_studio.name_edit.get_mouse_filter_with_override() != Control.MOUSE_FILTER_IGNORE or hero_studio.name_edit.get_focus_mode_with_override() != Control.FOCUS_NONE:
		return false
	if hero_studio.premise_edit.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return false
	await _capture_shot("create_hero_for_me.png")
	var draft := hero_studio._generated_spec({
		"name":"Kelp Tidemark", "race":"gnome", "archetype":"ranger", "origin":"wandering_scholar",
		"pronouns":"they/them", "bio":"I chart the reefs where my sister vanished.", "cloth":"#116655",
		"attributes":{"might":10,"agility":15,"resilience":13,"intellect":12,"awareness":14,"presence":8}
	})
	hero_studio.auto_hero.button_pressed = false
	if hero_studio._build_current_spec() != manual or hero_studio.name_edit.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return false
	if draft.level != 5 or draft.name != "Kelp Tidemark" or draft.race != "gnome" or draft.archetype != "ranger" or draft.origin != "wandering_scholar" or draft.has("theme") or draft.appearance.race != "gnome":
		return false
	if draft.title != "The Salt Garden" or draft.premise != "A quiet reef rises from the sea.":
		return false
	for part: Array in SceneBuilder.FIXTURE_PARTS.values():
		if not scene_builder.prop_mesh_cache.has(part[0]):
			push_error("Missing fixture model " + str(part[0]))
			return false
	for biome: String in SceneBuilder.Realms.THEMES:
		for kind: String in ["tree", "pillar", "rock", "tent"]:
			var key := SceneBuilder._kit_key(kind, biome, "")
			if not scene_builder.prop_mesh_cache.has(key):
				push_error("Missing kit model " + key)
				return false
	print("[IWAutoTest] Campaign hero, 27 prop palettes and 8 fixture parts passed")
	var unit := hero_studio.preview_unit
	var entity := hero_studio._preview_entity()
	entity.hp = 10
	entity.conditions = [{"id":"warded"}, {"id":"blessed"}, {"id":"shielded"}]
	unit.update_from_state(entity, [], false)
	await get_tree().create_timer(0.7).timeout
	if unit.condition_fx.layers.size() != 2:
		return false
	await _capture_shot("premise_and_wards.png")
	entity.conditions = preload("res://scripts/ConditionFX.gd").COLORS.keys()
	unit.update_from_state(entity, [], false)
	await get_tree().process_frame
	if unit.condition_fx.layers.size() != 11:
		return false
	entity.hp = 0
	unit.update_from_state(entity, [], false)
	if not unit.condition_fx.layers.is_empty():
		return false
	hero_studio._remove_premise(0)
	hero_studio._read_premises()
	DirAccess.remove_absolute(hero_studio.premise_path)
	hero_studio.close_studio()
	var details := VBoxContainer.new()
	add_child(details)
	modals_overlay._add_quest_details(details, {"status":"active", "history":[{"text":"Found the bell."}], "rewards":{"xp":50}})
	var actions := details.get_child(1)
	if actions.get_child_count() != 2:
		return false
	actions.get_child(0).button_pressed = true
	if not details.get_child(2).visible or not hero_studio.premises.is_empty():
		return false
	details.queue_free()
	GameBridge.game_state = {
		"scene":{"isCamp":true}, "leaderId":"lead", "partyIds":["lead", "second"], "campPartyIds":["third"],
		"entities":{"lead":{"id":"lead", "name":"Asha", "isPlayer":true}, "second":{"id":"second", "name":"Rowan"}, "third":{"id":"third", "name":"Wren"}}
	}
	modals_overlay.open_mode("camp_roster")
	await get_tree().create_timer(0.45).timeout
	var menus := modals_overlay.content_box.find_children("*", "MenuButton", true, false)
	if menus.size() != 1:
		return false
	var popup: PopupMenu = menus[0].get_popup()
	await _capture_shot("camp_swap.png")
	if not (popup.item_count == 1 and popup.get_item_metadata(0) == "second"):
		return false
	modals_overlay.close()
	return await _test_saves_and_chronicle()


## Saves can be exported, moved to the Trash and imported again; the journal shows the campaign chronicle.
func _test_saves_and_chronicle() -> bool:
	var real_dir := GameBridge.SAVES_DIR
	GameBridge.game_state = {"scene": {"name": "Test Hall", "exits": []}, "entities": {}, "combat": {"active": false}, "partyIds": [],
		"campaignArc": {"act": 2, "title": "The Salt Crown", "overarchingThreat": "The tide-king wakes.",
			"beats": [{"id": "b1", "title": "Found the bell", "status": "resolved", "resolvedNote": "It rang twice."}],
			"worldConsequences": [{"id": "w1", "summary": "The harbour burned.", "ts": 1}]},
		"factions": {"guild": {"id": "guild", "name": "Lock Guild", "reputation": 35, "tier": "Friendly", "notes": ["Owes you a favour"]}}}
	modals_overlay.current_journal_tab = "chronicle"
	modals_overlay.open_mode("journal")
	await get_tree().create_timer(0.4).timeout
	var text := ""
	for l: Node in modals_overlay.content_box.find_children("*", "", true, false):
		if l is Label:
			text += (l as Label).text + "\n"
		elif l is RichTextLabel:
			text += (l as RichTextLabel).get_parsed_text() + "\n"
	await _capture_shot("journal_chronicle.png")
	modals_overlay.close()
	if not ("The Salt Crown" in text and "The harbour burned." in text and "Found the bell" in text and "Lock Guild" in text):
		print("[IWAutoTest] CHRONICLE missing: ", text.left(300))
		return false
	# Save files: write to a throwaway folder so real saves are never touched.
	GameBridge.SAVES_DIR = "user://test_saves_%d" % OS.get_process_id()
	GameBridge.game_state = {"scene": {"name": "The Obsidian Courtroom of the Thousand Suns and the Ancient Kings of the Northern Expanse", "theme":"crypt", "width":10, "depth":10}, "entities": {}, "combat": {"active": false}, "partyIds": []}
	var ok := GameBridge.save_to_slot(1)
	var out := ProjectSettings.globalize_path("user://test_export_%d.json" % OS.get_process_id())
	ok = ok and GameBridge.export_slot(1, out)
	ok = ok and GameBridge.delete_slot(1, false) and not FileAccess.file_exists("%s/slot_1.json" % GameBridge.SAVES_DIR)
	ok = ok and GameBridge.import_save(out) == 1
	modals_overlay.open_mode("saves")
	await get_tree().create_timer(0.4).timeout
	await _capture_shot("save_width.png")
	var scroll := modals_overlay.content_box.get_parent() as ScrollContainer
	ok = ok and modals_overlay.content_box.size.x <= scroll.size.x
	GameBridge.game_state["defeated"] = true
	modals_overlay.open_mode("saves")
	await get_tree().create_timer(0.35).timeout
	modals_overlay.close()
	var locked := modals_overlay.visible and not modals_overlay.close_btn.visible and not GameBridge.save_to_slot(1)
	var loads: Array[Button] = []
	for button in modals_overlay.content_box.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			locked = locked and button.text == "Load"
			loads.append(button)
	await _capture_shot("reload_only.png")
	if loads.size() == 1:
		loads[0].pressed.emit()
	ok = ok and locked and not modals_overlay.visible and not GameBridge.game_state.get("defeated", false)
	print("[IWAutoTest] RELOAD_ONLY ", ok)
	print("[IWAutoTest] SAVES export/delete/import ", ok)
	DirAccess.remove_absolute(out)
	DirAccess.remove_absolute("%s/slot_1.json" % GameBridge.SAVES_DIR)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameBridge.SAVES_DIR))
	GameBridge.SAVES_DIR = real_dir
	return ok


## Plays real DM turns (the live AI DM and voice service) and measures, per reply, how long the words
## sat on screen before the voice began, and whether the words kept pace with it. Includes a rapid
## second message sent while the first reply is still being read.
func _test_live_voice() -> bool:
	AudioManager.voice_enabled = true
	Prefs.values["auto_read_dm"] = true
	Prefs.values["tts_engine"] = "neural"
	GameBridge.instant_text = false
	GameBridge.quick_start(true)
	var t0 := Time.get_ticks_msec()
	while (GameBridge.game_state.is_empty() or GameBridge.is_busy) and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameBridge.narration.stop()
	var label := dialogue_stage.body_lbl
	var ok := true
	var prompts := ["I look around the chamber carefully.", "I ask my companion what they think of this place.", "I check the nearest door for traps."]
	for i in prompts.size():
		while GameBridge.is_busy:
			await get_tree().process_frame
		var stage_serial := dm_present_count
		if not GameBridge.pending_check.is_empty():
			print("[LiveVoice] a check is pending; dismissing it for the test")
			GameBridge.pending_check = ""
		_send_player_message(prompts[i])
		if not GameBridge.is_busy:
			print("[LiveVoice] message %d was not sent" % (i + 1))
		var voice_serial := GameBridge.narration.serial
		var sent := Time.get_ticks_msec()
		var words_at := -1
		var voice_at := -1
		var lead := 0.0
		var deadline := sent + 90000
		var early_words := 0.0
		while Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
			var now := Time.get_ticks_msec()
			var fresh := dm_present_count != stage_serial and not dialogue_stage.is_streaming()
			var showing := fresh and dialogue_stage.is_showing() and label.visible_characters != 0 and label.get_total_character_count() > 0
			if showing and words_at < 0:
				words_at = now
			if GameBridge.narration.serial != voice_serial and AudioManager.narrator_player.playing and voice_at < 0:
				voice_at = now
			if words_at >= 0 and voice_at < 0:
				early_words = maxf(early_words, label.visible_ratio)
			if voice_at >= 0 and now - voice_at > 1500:
				var stream: AudioStream = AudioManager.narrator_player.stream
				if stream and AudioManager.narrator_player.playing:
					lead = label.visible_ratio
				break
		var gap := float(voice_at - words_at) / 1000.0 if words_at >= 0 and voice_at >= 0 else -1.0
		print("[LiveVoice] turn %d reply_after=%.1fs words_before_voice=%.0f%% voice_after_words=%.2fs shown_1.5s_in=%.0f%%" % [i + 1, float((words_at if words_at >= 0 else Time.get_ticks_msec()) - sent) / 1000.0, early_words * 100.0, gap, lead * 100.0])
		if voice_at < 0 or early_words > 0.05 or gap > 0.6:
			ok = false
		if i == 1:
			# Rapid follow-up: skip the reply being read and act again at once.
			dialogue_stage.skip_reveal()
			await get_tree().process_frame
			if AudioManager.narrator_player.playing:
				print("[LiveVoice] skipping did not stop the voice")
				ok = false
	return ok
