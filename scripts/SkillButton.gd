extends Button

var skill: SkillBase
var glyph: Texture2D
var remaining := 0.0
var affordable := false
var selected := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	disabled = true

func set_skill(value: SkillBase) -> void:
	skill = value
	glyph = UIStyleFactory.skill_icon(skill.skill_id) if skill else null
	tooltip_text = skill.description if skill else "升级后可学习技能"
	queue_redraw()

func refresh(mana: float, targeting: bool) -> void:
	var seconds := skill.get_cooldown_remaining() if skill else 0.0
	var enough := skill != null and mana >= skill.mana_cost
	if remaining == seconds and affordable == enough and selected == targeting:
		return
	remaining = seconds
	affordable = enough
	selected = targeting
	disabled = not affordable or remaining > 0
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var ink := UIStyleFactory.INK
	var center := size.x * .5
	if selected:
		draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), UIStyleFactory.JADE, false, 3)
	draw_circle(Vector2(17, 17), 11, ink)
	draw_string(font, Vector2(6, 22), str(get_index() + 1), HORIZONTAL_ALIGNMENT_CENTER, 22, 14, UIStyleFactory.PAPER)
	if not skill:
		var mid := size * .5
		for i in range(4):
			var dir := Vector2.from_angle(i * PI * .5)
			var side := dir.orthogonal() * 4
			draw_colored_polygon(PackedVector2Array([mid + dir * 15, mid + side, mid - side]), Color("baa578"))
		return
	if glyph:
		var alpha := 1.0 if not disabled else .36
		draw_texture_rect(glyph, Rect2(center - 22, 11, 40, 40), false, Color(1, 1, 1, alpha))
	draw_string(font, Vector2(0, 69), skill.skill_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, ink)
	var cost_color := Color("245a91") if affordable else Color("ae363b")
	draw_string(font, Vector2(size.x - 43, 20), "%dMP" % skill.mana_cost, HORIZONTAL_ALIGNMENT_RIGHT, 36, 11, cost_color)
	if remaining > 0:
		draw_string(font, Vector2(0, 37), "%.1fs" % remaining, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, ink)
