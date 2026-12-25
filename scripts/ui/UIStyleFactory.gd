class_name UIStyleFactory
extends RefCounted

const INK := Color("20474a")
const JADE := Color("14695f")
const PAPER := Color("fff7df")
const BRASS := Color("bc8844")
const ICONS := preload("res://art/skill_icons.png")
const ICON_IDS := [
	"fireball", "ice_spike", "heal", "meteor", "snipe", "mana_restore",
	"poison_shot", "swift_strike", "tornado", "sonic_wave", "blink", "drain_life",
	"chain_lightning", "flame_storm", "frost_armor", "split_shot", "shockwave", "void_prison"
]

static func skill_icon(id: String) -> AtlasTexture:
	var index := ICON_IDS.find(id)
	if index < 0:
		return null
	var icon := AtlasTexture.new()
	icon.atlas = ICONS
	var side := ICONS.get_width() / 6.0
	# Leave the uneven gutters between the illustrated rows out of the icons.
	var x := (index % 6) * side + (13 if index in [0, 1, 6, 7] else 0)
	var y := floorf(index / 6.0) * side
	var height := side - 7 if index < 12 else side + 6
	icon.region = Rect2(x, y - (6 if index >= 12 else 0), side, height)
	icon.filter_clip = true
	return icon

static func frame(fill := PAPER, trim := BRASS) -> StyleBoxFlat:
	var style := create_panel_style(fill, trim, 2, 9)
	style.shadow_color = Color("203b3c50")
	style.shadow_offset = Vector2(0, 3)
	style.shadow_size = 3
	return style

static func meadow_theme() -> Theme:
	var theme := Theme.new()
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "Panel", frame())
	theme.set_stylebox("normal", "Button", frame())
	theme.set_stylebox("hover", "Button", frame(Color("ffedb2"), Color("a36b31")))
	theme.set_stylebox("pressed", "Button", frame(Color("f8cf88"), Color("87541f")))
	theme.set_stylebox("disabled", "Button", frame(Color("eeebd6ed"), Color("aa9b71")))
	theme.set_stylebox("focus", "Button", create_panel_style(Color.TRANSPARENT, JADE, 2, 9))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("5f7169"))
	return theme

static func primary(button: Button) -> void:
	button.add_theme_stylebox_override("normal", frame(JADE, Color("ffd884")))
	button.add_theme_stylebox_override("hover", frame(Color("218479"), Color("fff2ba")))
	button.add_theme_stylebox_override("pressed", frame(INK, Color("ffc966")))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, PAPER)

static func create_panel_style(
	bg_color: Color,
	border_color: Color,
	border_width: int = 0,
	corner_radius: int = 0
) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	return style
