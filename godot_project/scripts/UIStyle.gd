extends RefCounted
class_name UIStyle

const OBSIDIAN_BG := Color(0.051, 0.067, 0.102, 0.90)
const HUD_GLASS_BG := Color(0.042, 0.056, 0.092, 0.68)
const HUD_ROSTER_BG := Color(0.038, 0.050, 0.082, 0.56)
const OBSIDIAN_ELEVATED := Color(0.078, 0.102, 0.155, 0.80)
const OBSIDIAN_DEEP := Color(0.027, 0.031, 0.051, 0.92)
const GOLD_PRIMARY := Color(0.831, 0.686, 0.216, 1.0)
const GOLD_LIGHT := Color(0.953, 0.839, 0.471, 1.0)
const GOLD_DIM := Color(0.831, 0.686, 0.216, 0.30)
const GOLD_BORDER := Color(0.831, 0.686, 0.216, 0.44)
const GOLD_BORDER_BRIGHT := Color(0.953, 0.839, 0.471, 0.85)
const CRIMSON_BG := Color(0.55, 0.14, 0.10, 1.0)
const CRIMSON_HOVER := Color(0.70, 0.19, 0.13, 1.0)
const CRIMSON_BORDER := Color(0.91, 0.30, 0.24, 1.0)
const ARCANE_BG := Color(0.11, 0.26, 0.44, 0.95)
const EMERALD_BG := Color(0.11, 0.36, 0.22, 0.95)
const TEXT_PARCHMENT := Color(0.91, 0.92, 0.95, 1.0)
const TEXT_MUTED := Color(0.62, 0.66, 0.75, 1.0)
const DANGER := Color(0.95, 0.45, 0.45, 1.0)
const SUCCESS := Color(0.45, 0.92, 0.65, 1.0)
## Spacing scale for margins and separations, and the type scale. New UI should use these.
const SPACE_XS := 4
const SPACE_S := 8
const SPACE_M := 12
const SPACE_L := 16
const SPACE_XL := 24
const FONT_CAPTION := 11
const FONT_BODY := 14
const FONT_TITLE := 18
const FONT_HEADING := 24

static var _font_cinzel_bold: Font = null
static var _font_cinzel_reg: Font = null
static var _font_body: Font = null
static var _circle_shader: Shader = null
static var _vignette_shader: Shader = null


static func font_cinzel_bold() -> Font:
	if _font_cinzel_bold == null and ResourceLoader.exists("res://assets/ui/fonts/Cinzel-Bold.ttf"):
		_font_cinzel_bold = load("res://assets/ui/fonts/Cinzel-Bold.ttf") as Font
	return _font_cinzel_bold


static func font_cinzel_reg() -> Font:
	if _font_cinzel_reg == null and ResourceLoader.exists("res://assets/ui/fonts/Cinzel-Regular.ttf"):
		_font_cinzel_reg = load("res://assets/ui/fonts/Cinzel-Regular.ttf") as Font
	return _font_cinzel_reg


static func font_body() -> Font:
	if _font_body == null and ResourceLoader.exists("res://assets/ui/fonts/Inter-Variable.ttf"):
		_font_body = load("res://assets/ui/fonts/Inter-Variable.ttf") as Font
	return _font_body if _font_body != null else font_cinzel_reg()


static func rarity_color(rarity: String) -> Color:
	match rarity.to_lower():
		"uncommon":
			return Color(0.24, 0.84, 0.46)
		"rare":
			return Color(0.28, 0.64, 0.96)
		"epic", "very_rare":
			return Color(0.74, 0.42, 0.96)
		"legendary":
			return Color(0.98, 0.68, 0.22)
		_:
			return Color(0.55, 0.60, 0.68)


static func make_panel_box(bg: Color = OBSIDIAN_BG, border: Color = GOLD_BORDER, radius: int = 8, border_w: int = 1, shadow: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow > 0:
		sb.shadow_size = shadow
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_button_box(bg: Color, border: Color, glow_col: Color = Color(0, 0, 0, 0), radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if glow_col.a > 0.01:
		sb.shadow_size = 9
		sb.shadow_color = glow_col
	return sb


static func build_global_theme() -> Theme:
	var t := Theme.new()
	var f_body := font_body()
	var f_cinzel := font_cinzel_bold()
	if f_body:
		t.default_font = f_body
	t.default_font_size = 13

	# Panels
	t.set_stylebox("panel", "PanelContainer", make_panel_box(HUD_GLASS_BG, GOLD_DIM, 10, 1, 14))

	# Buttons (sleek translucent obsidian & subtle gold hairline)
	t.set_stylebox("normal", "Button", make_button_box(Color(0.095, 0.125, 0.195, 0.78), Color(0.83, 0.69, 0.22, 0.34), Color(0, 0, 0, 0), 7))
	t.set_stylebox("hover", "Button", make_button_box(Color(0.165, 0.205, 0.300, 0.92), GOLD_LIGHT, Color(0.83, 0.69, 0.22, 0.34), 7))
	t.set_stylebox("pressed", "Button", make_button_box(Color(0.065, 0.085, 0.135, 0.95), GOLD_PRIMARY, Color(0, 0, 0, 0), 7))
	t.set_stylebox("focus", "Button", make_button_box(Color(0.125, 0.165, 0.245, 0.90), GOLD_LIGHT, Color(0, 0, 0, 0), 7))
	t.set_stylebox("disabled", "Button", make_button_box(Color(0.07, 0.09, 0.13, 0.38), Color(0.45, 0.40, 0.28, 0.20), Color(0, 0, 0, 0), 7))
	t.set_color("font_color", "Button", Color(0.95, 0.89, 0.72))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.84))
	t.set_color("font_pressed_color", "Button", GOLD_LIGHT)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.58, 0.65, 0.55))
	if f_cinzel:
		t.set_font("font", "Button", f_cinzel)
	t.set_font_size("font_size", "Button", 12)

	# Inputs
	var inp_norm := make_panel_box(OBSIDIAN_DEEP, Color(0.83, 0.69, 0.22, 0.36), 6, 1, 0)
	inp_norm.content_margin_left = 10
	inp_norm.content_margin_right = 10
	inp_norm.content_margin_top = 6
	inp_norm.content_margin_bottom = 6
	var inp_foc := make_panel_box(Color(0.04, 0.05, 0.08, 0.98), GOLD_LIGHT, 6, 1, 6)
	inp_foc.content_margin_left = 10
	inp_foc.content_margin_right = 10
	inp_foc.content_margin_top = 6
	inp_foc.content_margin_bottom = 6
	for tp: String in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", tp, inp_norm)
		t.set_stylebox("focus", tp, inp_foc)
		t.set_stylebox("read_only", tp, inp_norm)
		t.set_color("font_color", tp, TEXT_PARCHMENT)
		t.set_color("font_placeholder_color", tp, Color(0.52, 0.56, 0.66, 0.75))

	# OptionButton & PopupMenu
	t.set_stylebox("panel", "PopupMenu", make_panel_box(Color(0.055, 0.070, 0.110, 0.98), GOLD_PRIMARY, 6, 1, 14))
	t.set_stylebox("hover", "PopupMenu", make_button_box(Color(0.20, 0.24, 0.34, 0.95), GOLD_LIGHT))
	t.set_color("font_color", "PopupMenu", TEXT_PARCHMENT)
	t.set_color("font_hover_color", "PopupMenu", GOLD_LIGHT)

	# Tooltips
	var tip_sb := make_panel_box(Color(0.04, 0.05, 0.08, 0.97), GOLD_PRIMARY, 6, 1, 10)
	tip_sb.content_margin_left = 10
	tip_sb.content_margin_right = 10
	tip_sb.content_margin_top = 6
	tip_sb.content_margin_bottom = 6
	t.set_stylebox("panel", "TooltipPanel", tip_sb)
	t.set_color("font_color", "TooltipLabel", Color(0.95, 0.92, 0.84))

	# Scrollbars
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.03, 0.04, 0.06, 0.45)
	sb_track.set_corner_radius_all(3)
	sb_track.content_margin_left = 3
	sb_track.content_margin_right = 3
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.83, 0.69, 0.22, 0.45)
	sb_grab.set_corner_radius_all(3)
	var sb_grab_h := StyleBoxFlat.new()
	sb_grab_h.bg_color = Color(0.95, 0.84, 0.47, 0.75)
	sb_grab_h.set_corner_radius_all(3)
	for stp: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", stp, sb_track)
		t.set_stylebox("grabber", stp, sb_grab)
		t.set_stylebox("grabber_highlight", stp, sb_grab_h)
		t.set_stylebox("grabber_pressed", stp, sb_grab_h)

	# TabBar
	t.set_stylebox("tab_selected", "TabBar", make_button_box(Color(0.18, 0.22, 0.30, 0.96), GOLD_LIGHT))
	t.set_stylebox("tab_unselected", "TabBar", make_button_box(Color(0.07, 0.09, 0.14, 0.88), Color(0.83, 0.69, 0.22, 0.28)))
	t.set_stylebox("tab_hovered", "TabBar", make_button_box(Color(0.14, 0.18, 0.26, 0.95), GOLD_PRIMARY))
	t.set_color("font_selected_color", "TabBar", GOLD_LIGHT)
	t.set_color("font_unselected_color", "TabBar", TEXT_MUTED)

	t.set_color("font_color", "Label", TEXT_PARCHMENT)
	t.set_color("default_color", "RichTextLabel", TEXT_PARCHMENT)
	return t


## Pop-up confirmations are their own windows and don't pick up the HUD theme: give them the
## same obsidian-and-gold look as the rest of the UI. danger_ok paints the confirm button crimson.
static func style_dialog(d: AcceptDialog, danger_ok: bool = false) -> void:
	if d == null:
		return
	var t := build_global_theme()
	var frame := make_panel_box(Color(0.045, 0.058, 0.092, 0.98), GOLD_PRIMARY, 10, 1, 18)
	frame.expand_margin_top = 34
	frame.content_margin_left = 18
	frame.content_margin_right = 18
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	var body := StyleBoxFlat.new()
	body.bg_color = Color(0, 0, 0, 0)
	body.content_margin_left = 18
	body.content_margin_right = 18
	body.content_margin_top = 14
	body.content_margin_bottom = 14
	t.set_stylebox("panel", "AcceptDialog", body)
	t.set_color("title_color", "Window", GOLD_LIGHT)
	t.set_font("title_font", "Window", font_cinzel_bold())
	t.set_font_size("title_font_size", "Window", 16)
	t.set_color("title_outline_modulate", "Window", Color(0, 0, 0, 0.8))
	t.set_color("close_color", "Window", GOLD_LIGHT)
	t.set_color("font_color", "Label", TEXT_PARCHMENT)
	t.set_font("font", "Label", font_body())
	t.set_font_size("font_size", "Label", 15)
	d.theme = t
	d.get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if danger_ok:
		style_button_primary_crimson(d.get_ok_button())
	else:
		style_button_gold(d.get_ok_button())
	for b: Button in [d.get_ok_button()] + ([d.get_cancel_button()] if d is ConfirmationDialog else []):
		b.custom_minimum_size = Vector2(110, 34)
		b.add_theme_font_override("font", font_cinzel_bold())
		b.add_theme_font_size_override("font_size", 14)


static func style_ornate_panel(panel: PanelContainer, add_filigree: bool = true, radius: int = 8) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", make_panel_box(OBSIDIAN_BG, Color(0.83, 0.69, 0.22, 0.65), radius, 2, 16))
	if not add_filigree or panel.has_node("CornerFiligree"):
		return
	var holder := Control.new()
	holder.name = "CornerFiligree"
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)

	for spec in [
		[Control.PRESET_TOP_LEFT, Vector2(5, 2), Vector2(18, 18)],
		[Control.PRESET_TOP_RIGHT, Vector2(-17, 2), Vector2(-3, 18)],
		[Control.PRESET_BOTTOM_LEFT, Vector2(5, -18), Vector2(18, -2)],
		[Control.PRESET_BOTTOM_RIGHT, Vector2(-17, -18), Vector2(-3, -2)],
	]:
		var f := Label.new()
		f.text = "❖"
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.set_anchors_preset(spec[0])
		f.offset_left = spec[1].x
		f.offset_top = spec[1].y
		f.offset_right = spec[2].x
		f.offset_bottom = spec[2].y
		f.add_theme_font_size_override("font_size", 11)
		f.add_theme_color_override("font_color", Color(0.83, 0.69, 0.22, 0.68))
		holder.add_child(f)


static func apply_frosted_glass(panel: PanelContainer, tint_alpha: float = 0.68, radius: int = 12, border_alpha: float = 0.32) -> void:
	if panel == null:
		return
	var sb := make_panel_box(
		Color(0.042, 0.056, 0.092, tint_alpha),
		Color(0.831, 0.686, 0.216, border_alpha),
		radius,
		1,
		16
	)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	panel.add_theme_stylebox_override("panel", sb)


static func style_pill_panel(panel: PanelContainer) -> void:
	if panel == null:
		return
	var sb := make_panel_box(Color(0.045, 0.060, 0.098, 0.74), Color(0.831, 0.686, 0.216, 0.42), 20, 1, 14)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	panel.add_theme_stylebox_override("panel", sb)


static func style_button_primary_crimson(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_button_box(CRIMSON_BG, CRIMSON_BORDER, Color(0.75, 0.22, 0.17, 0.42)))
	btn.add_theme_stylebox_override("hover", make_button_box(CRIMSON_HOVER, Color(1.0, 0.46, 0.46), Color(0.91, 0.30, 0.24, 0.60)))
	btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.36, 0.09, 0.06, 1.0), CRIMSON_BORDER))
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.94))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)


static func style_button_gold(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_button_box(Color(0.49, 0.37, 0.11, 0.98), GOLD_LIGHT, Color(0.83, 0.69, 0.22, 0.32)))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.62, 0.47, 0.14, 1.0), Color(1.0, 0.92, 0.62), Color(0.83, 0.69, 0.22, 0.62)))
	btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.32, 0.24, 0.06, 1.0), GOLD_PRIMARY))
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)


static func style_button_emerald(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_button_box(EMERALD_BG, Color(0.24, 0.80, 0.48, 0.90), Color(0.15, 0.68, 0.38, 0.25)))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.15, 0.46, 0.28, 0.98), Color(0.42, 0.92, 0.62), Color(0.15, 0.68, 0.38, 0.45)))
	btn.add_theme_color_override("font_color", Color(0.92, 1.0, 0.94))


static func style_button_arcane(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_button_box(ARCANE_BG, Color(0.36, 0.68, 0.95, 0.88)))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.16, 0.36, 0.58, 0.98), Color(0.55, 0.82, 1.0), Color(0.20, 0.55, 0.85, 0.42)))
	btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))


static func style_ability_tile(btn: Button, selected: bool = false, spent: bool = false) -> void:
	if btn == null:
		return
	var norm_bg := Color(0.088, 0.118, 0.188, 0.78) if not selected else Color(0.36, 0.28, 0.10, 0.90)
	var border := Color(0.831, 0.686, 0.216, 0.34) if not selected else GOLD_LIGHT
	if spent:
		norm_bg = Color(0.07, 0.09, 0.13, 0.42)
		border = Color(0.45, 0.40, 0.28, 0.22)
	btn.add_theme_stylebox_override("normal", make_button_box(norm_bg, border, GOLD_BORDER if selected else Color(0, 0, 0, 0), 7))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.16, 0.21, 0.32, 0.94), GOLD_LIGHT, Color(0.83, 0.69, 0.22, 0.35), 7))
	btn.add_theme_font_size_override("font_size", 11)


static func apply_cinzel_heading(lbl: Label, sz: int = 20, col: Color = GOLD_LIGHT) -> void:
	if lbl == null:
		return
	var f := font_cinzel_bold()
	if f:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func make_hp_bar(cur: int, max_v: int, fill_col: Color, h_px: int = 12, text_inside: String = "") -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, h_px)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.04, 0.05, 0.08, 0.95)
	bg_sb.border_color = Color(0.83, 0.69, 0.22, 0.32)
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(4)

	# Ghost bar: lags behind the real value so damage just taken stays visible for a moment.
	var ghost := ProgressBar.new()
	ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ghost.show_percentage = false
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.add_theme_stylebox_override("background", bg_sb)
	var ghost_sb := StyleBoxFlat.new()
	ghost_sb.bg_color = Color(0.98, 0.86, 0.62, 0.85)
	ghost_sb.set_corner_radius_all(3)
	ghost.add_theme_stylebox_override("fill", ghost_sb)
	wrap.add_child(ghost)

	var bar := ProgressBar.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill_sb)
	wrap.add_child(bar)
	for b: ProgressBar in [ghost, bar]:
		b.max_value = maxf(1.0, float(max_v))
		b.value = clampf(float(cur), 0.0, float(max_v))
	wrap.set_meta("bar", bar)
	wrap.set_meta("ghost", ghost)

	if not text_inside.is_empty():
		var lbl := Label.new()
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = text_inside
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", font_body())
		lbl.add_theme_font_size_override("font_size", maxi(9, h_px - 5))
		lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
		lbl.add_theme_constant_override("outline_size", 3)
		wrap.add_child(lbl)
		wrap.set_meta("label", lbl)

	return wrap


## Updates a bar from make_hp_bar in place: the fill slides to the new value and,
## on damage, the pale ghost holds for a beat and then drains down to it.
static func set_hp_bar(wrap: Control, cur: int, max_v: int, text_inside: String = "") -> void:
	if not is_instance_valid(wrap) or not wrap.has_meta("bar"):
		return
	var bar: ProgressBar = wrap.get_meta("bar")
	var ghost: ProgressBar = wrap.get_meta("ghost")
	var mx := maxf(1.0, float(max_v))
	var target := clampf(float(cur), 0.0, mx)
	if wrap.has_meta("label") and not text_inside.is_empty():
		(wrap.get_meta("label") as Label).text = text_inside
	if is_equal_approx(bar.max_value, mx) and is_equal_approx(bar.value, target) and is_equal_approx(ghost.value, target):
		return
	bar.max_value = mx
	ghost.max_value = mx
	if wrap.has_meta("tw"):
		var old: Tween = wrap.get_meta("tw")
		if old and old.is_valid():
			old.kill()
	if not wrap.is_inside_tree():
		bar.value = target
		ghost.value = target
		return
	var tw := wrap.create_tween()
	wrap.set_meta("tw", tw)
	if target < bar.value:
		ghost.value = maxf(ghost.value, bar.value)
		tw.tween_property(bar, "value", target, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.45)
		tw.tween_property(ghost, "value", target, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		ghost.value = target
		tw.tween_property(bar, "value", target, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func make_circular_portrait(tex: Texture2D, size_px: int, ring_col: Color, active_glow: bool = false) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(size_px, size_px)
	var r := int(ceilf(size_px * 0.5))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.15, 1.0)
	sb.border_color = ring_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(r)
	if active_glow:
		sb.shadow_size = 10
		sb.shadow_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.72)
	frame.add_theme_stylebox_override("panel", sb)

	if _circle_shader == null:
		_circle_shader = Shader.new()
		_circle_shader.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float dist = length(UV - vec2(0.5));
	float mask = smoothstep(0.49, 0.45, dist);
	COLOR = vec4(c.rgb, c.a * mask);
}"""

	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = _circle_shader
		tr.material = sm
		frame.add_child(tr)

	return frame


static func create_vignette_overlay() -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _vignette_shader == null:
		_vignette_shader = Shader.new()
		_vignette_shader.code = """shader_type canvas_item;
void fragment() {
	float d = length(UV - vec2(0.5)) * 1.42;
	float a = smoothstep(0.32, 1.05, d) * 0.72;
	COLOR = vec4(0.02, 0.024, 0.045, a);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = _vignette_shader
	rect.material = sm
	return rect


# Small line illustrations for the core actions. Cache textures across dock refreshes.
const ACTION_ART := {
	"Attack": "M3 21l5-5m-3-4 7 7M8 14 16 4l5-1-1 5-10 8z",
	"Cleaving Strike": "M3 21 17 4M10 4q7 1 11 8l-6 5-4-6-5-3zM3 14q1-9 10-12",
	"Javelin": "M3 21 17 7M13 6l9-4-4 9zM2 17l4-4M7 22l4-4",
	"Second Wind": "M12 21 3 12C-2 4 8 0 12 7 16 0 26 4 21 12zM8 12h8M12 8v8",
	"Shove": "M2 7h6l5 5-5 5H2M16 4l5 8-5 8M2 12h10",
	"Dash": "M2 6h9M1 12h6M3 18h8M11 9l3 3-3 3M15 5l7 7-7 7",
	"Riposte": "M3 21l5-5m-3-4 7 7M8 14 16 4l5-1-1 5-10 8zM3 9V4h6M3 4l5 5",
	"Jump": "M2 19h5m10 0h5M4 15Q11-6 20 13M14 11l6 3 1-7",
	"Hide": "M2 12Q12-1 22 12 12 25 2 12zM9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0M3 3l18 18",
	"Help": "M9 3h6v6h6v6h-6v6H9v-6H3V9h6z",
	"Dip Weapon": "M4 21h16M6 17h12M7 3l8 10-1 3-3-1L3 6M4 11l7-6M18 11q5-5 2-8-5 5-2 8z",
	"Disengage": "M11 3H4v18h7M8 12h13m-6-6 6 6-6 6",
	"Throw": "M2 17Q6 3 14 6M15 8a3.5 3.5 0 1 0 7 0 3.5 3.5 0 1 0-7 0M6 20l5-7m0 8 3-5",
	"Dodge": "M12 2 3 6q0 12 9 16 9-4 9-16zM7 13l5-5 5 5M9 17l3-3 3 3",
	"End Turn": "M4 3h16M4 21h16M6 3v4l10 10v4M18 3v4L8 17v4M8 18h8",
	"Cast Bolt": "M14 2 4 14h7l-1 8 10-13h-7z",
	"Inspect": "M2 10a8 8 0 1 0 16 0 8 8 0 1 0-16 0M16 16l6 6",
	"Parley": "M3 4h18v13h-8l-6 4v-4H3zM7 9h10M7 13h6",
	"Open Bag": "M4 8h16l1 13H3zM8 8V6a4 4 0 0 1 8 0v2M4 12h16M11 12v3h2v-3",
}
static var action_textures: Dictionary = {}


## A line icon from 24x24 SVG path data, cached per path and colour.
static func svg_icon(path_d: String, color: String, scale: float = 1.0) -> Texture2D:
	var key := "%s|%s|%s" % [path_d, color, scale]
	if action_textures.has(key):
		return action_textures[key]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path fill="none" stroke="%s" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>' % [color, path_d]
	var image := Image.new()
	if image.load_svg_from_string(svg, scale) != OK:
		return null
	action_textures[key] = ImageTexture.create_from_image(image)
	return action_textures[key]


static func action_texture(caption: String) -> Texture2D:
	if not ACTION_ART.has(caption):
		return null
	if not action_textures.has(caption):
		var color := "#ffab83"
		if caption in ["Help", "Second Wind"]:
			color = "#87edb1"
		elif caption in ["Dash", "Jump", "Dodge", "Disengage", "Cast Bolt"]:
			color = "#83d9fe"
		elif caption in ["Hide", "Parley", "Inspect", "Open Bag", "End Turn"]:
			color = "#ffdf91"
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>' % [color, ACTION_ART[caption]]
		var image := Image.new()
		if image.load_svg_from_string(svg, 2.0) != OK:
			return null
		action_textures[caption] = ImageTexture.create_from_image(image)
	return action_textures[caption]


## Shows an overlay with a short fade, and a slight scale-up on `card` (150-200 ms, BG3-like).
static func fade_in(overlay: Control, card: Control = null) -> void:
	var was_visible := overlay.visible and overlay.modulate.a > 0.99
	# Reopening during a fade-out: stop it, or it hides the overlay we just opened.
	if overlay.has_meta("fade_tw"):
		var old: Tween = overlay.get_meta("fade_tw")
		if old and old.is_valid():
			old.kill()
	overlay.visible = true
	if was_visible or not overlay.is_inside_tree():
		overlay.modulate.a = 1.0
		return
	overlay.modulate.a = 0.0
	var tw := overlay.create_tween().set_parallel(true)
	overlay.set_meta("fade_tw", tw)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.16)
	if card:
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.965, 0.965)
		tw.tween_property(card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Hides an overlay after a short fade.
static func fade_out(overlay: Control) -> void:
	if not overlay.visible:
		return
	if not overlay.is_inside_tree():
		overlay.visible = false
		return
	if overlay.has_meta("fade_tw"):
		var old: Tween = overlay.get_meta("fade_tw")
		if old and old.is_valid():
			old.kill()
	var tw := overlay.create_tween()
	overlay.set_meta("fade_tw", tw)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void:
		overlay.visible = false
		overlay.modulate.a = 1.0
	)


## Ally, enemy and neutral colors. With the colorblind setting on, allies are blue and enemies
## orange (Okabe-Ito pairs that stay distinct with red-green color blindness) instead of green/red.
static func faction_color(kind: String, alpha: float = 1.0) -> Color:
	var cb := GameBridge.colorblind_factions
	var c: Color
	match kind:
		"ally":
			c = Color(0.34, 0.62, 0.95) if cb else Color(0.22, 0.76, 0.50)
		"enemy":
			c = Color(0.95, 0.58, 0.10) if cb else Color(0.88, 0.22, 0.22)
		_:
			c = Color(0.78, 0.80, 0.86) if cb else Color(0.28, 0.74, 0.74)
	c.a = alpha
	return c

