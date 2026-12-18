class_name LeavePrompt
extends PanelContainer
## A small in-game confirm card in the game's dark-and-gold style (not an OS-style window).
## Same calls as the ConfirmationDialog it replaces: popup_centered(), hide(), visible, confirmed.

signal confirmed

var _msg: Label
var _title: Label


func _init(title_text: String, message: String, ok_text: String, cancel_text: String) -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UIStyle.make_panel_box(UIStyle.OBSIDIAN_BG, UIStyle.GOLD_BORDER, 10, 1))
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	_title = Label.new()
	_title.text = title_text
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.apply_cinzel_heading(_title, 18)
	v.add_child(_title)
	_msg = Label.new()
	_msg.text = message
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_color_override("font_color", UIStyle.TEXT_PARCHMENT)
	_msg.add_theme_font_override("font", UIStyle.font_body())
	v.add_child(_msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var stay := Button.new()
	stay.text = cancel_text
	stay.custom_minimum_size = Vector2(110, 34)
	UIStyle.style_button_gold(stay)
	stay.pressed.connect(hide)
	row.add_child(stay)
	var leave := Button.new()
	leave.text = ok_text
	leave.custom_minimum_size = Vector2(110, 34)
	UIStyle.style_button_primary_crimson(leave)
	leave.pressed.connect(func() -> void:
		hide()
		confirmed.emit()
	)
	row.add_child(leave)


func popup_centered(min_size: Vector2i = Vector2i(360, 130)) -> void:
	custom_minimum_size = Vector2(min_size)
	visible = true
	reset_size()
	var vp := get_viewport_rect().size
	position = (vp - size) * 0.5
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
