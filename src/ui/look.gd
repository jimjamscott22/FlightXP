class_name Look
extends RefCounted
## Colors and drawing helpers shared by every screen.

const INK := Color("#11130f")
const PANEL := Color("#3a3d38")
const PANEL_DARK := Color("#2a2d29")
const EDGE := Color("#565a52")
const FACE := Color("#151714")
const CREAM := Color("#f1e9d2")
const MUTED := Color("#b4b09f")
const AMBER := Color("#ffb52e")
const NEXT := Color("#4fd8ff")  ## "do this next", and nothing else
const GREEN := Color("#58c26a")
const YELLOW := Color("#f2cf4a")
const RED := Color("#ef5a45")
const SKY := Color("#79bfe8")
const SKY_LOW := Color("#b9def0")
const GRASS := Color("#5f9a4b")


static func box(fill: Color, border := Color.TRANSPARENT, width := 0, radius := 4, pad := 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(pad)
	return style


static func label(text: String, size: int, color := CREAM) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	return made


static func button(text: String, size := 16, strong := false) -> Button:
	var made := Button.new()
	made.text = text
	made.add_theme_font_size_override("font_size", size)
	var fill := AMBER if strong else PANEL_DARK
	var ink := INK if strong else CREAM
	made.add_theme_stylebox_override("normal", box(fill, AMBER if strong else EDGE, 2, 4, 9))
	made.add_theme_stylebox_override("hover", box(fill.lightened(0.15), AMBER, 2, 4, 9))
	made.add_theme_stylebox_override("pressed", box(fill.darkened(0.2), AMBER, 2, 4, 9))
	made.add_theme_stylebox_override("disabled", box(PANEL_DARK, PANEL, 2, 4, 9))
	made.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, CREAM, 2, 4, 9))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		made.add_theme_color_override(state, ink)
	made.add_theme_color_override("font_disabled_color", Color("#85877d"))
	return made


static func text_centered(on: Control, text: String, center: Vector2, size: int, color: Color) -> void:
	var font := on.get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var drop := (font.get_ascent(size) - font.get_descent(size)) / 2.0
	on.draw_string(font, center + Vector2(-width / 2.0, drop), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
