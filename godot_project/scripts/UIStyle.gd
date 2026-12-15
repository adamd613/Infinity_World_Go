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

	var bar := ProgressBar.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.max_value = maxf(1.0, float(max_v))
	bar.value = clampf(float(cur), 0.0, float(max_v))
	bar.show_percentage = false

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.04, 0.05, 0.08, 0.95)
	bg_sb.border_color = Color(0.83, 0.69, 0.22, 0.32)
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg_sb)

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill_sb)
	wrap.add_child(bar)

	if not text_inside.is_empty():
		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = text_inside
		lbl.add_theme_font_size_override("font_size", maxi(9, h_px - 4))
		lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		lbl.add_theme_constant_override("outline_size", 3)
		wrap.add_child(lbl)

	return wrap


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
