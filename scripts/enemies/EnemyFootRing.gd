class_name EnemyFootRing
extends Node2D

# Keep crowd control readable when several effects share the front of the ring.
# Dictionary insertion order is the display priority.
const Buff := BuffSystem.BuffType
const COLORS := {
	Buff.STUN: Color("ffda4e"),
	Buff.SLOW: Color("66deff"),
	Buff.POISON: Color("b0f658"),
	Buff.SILENCE: Color("e79aff"),
	Buff.SHIELD: Color("90aaff"),
	Buff.FROST_ARMOR: Color("9aeaff"),
	Buff.DAMAGE_REDUCTION: Color("a4bbff"),
	Buff.REGENERATION: Color("88ef7a"),
	Buff.MANA_REGEN: Color("86c9ff"),
	Buff.SPEED_BOOST: Color("f2ef96"),
	Buff.STRENGTHEN: Color("ffab55"),
	Buff.DAMAGE_BOOST: Color("ffab55"),
}
const MAX_MARKS := 3
const RIM := Color("ff7762")
const INK := Color("512936")
const MARK_INK := Color("30243b")
const FLATTEN := 0.38

var radius: float
var muted := false
var marks: Array[BuffSystem.BuffType] = []
var _enemy: EnemyCharacter
var _charge := 0.0

func set_charge(value: float) -> void:
	_charge = value
	queue_redraw()

func _ready() -> void:
	name = "FootRing"
	z_index = -1
	_enemy = get_parent() as EnemyCharacter
	# Measure the resting pose once. Attack tweens temporarily scale the sprite.
	var height := _enemy._sprite_height()
	if _enemy.sprite is Sprite2D:
		position = _enemy.sprite.transform * _enemy.sprite.get_rect().get_center()
	position.y += roundf(height * 0.36)
	radius = maxf(18, roundf(height * 0.42))
	_enemy.character_died.connect(refresh.unbind(1))
	_enemy.character_respawned.connect(refresh.unbind(1))
	_enemy.buff_system.buff_applied.connect(refresh.unbind(1))
	_enemy.buff_system.buff_removed.connect(refresh.unbind(1))
	refresh()

func _notification(what: int) -> void:
	# Sleeping encounters disable processing. A paused game keeps its normal rings.
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
		if is_node_ready():
			refresh()

func refresh() -> void:
	visible = not _enemy.is_dead
	muted = _enemy.encounter_returning or _enemy.process_mode == PROCESS_MODE_DISABLED
	marks.clear()
	if visible and not muted:
		for type in COLORS:
			if _enemy.buff_system.has_buff(type):
				marks.append(type)
				if marks.size() == MAX_MARKS:
					break
	queue_redraw()

func _point(angle: float) -> Vector2:
	return Vector2.from_angle(angle) * Vector2(radius, radius * FLATTEN)

# Build the ellipse before stroking it so that even the front edge stays crisp.
func _arc(start: float, end: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := ceili((end - start) * 8)
	for i in range(steps + 1):
		points.append(_point(lerpf(start, end, float(i) / steps)))
	return points

func _draw() -> void:
	var rim := _arc(0, TAU)
	# The polyline closes itself. Polygon triangulation needs unique vertices.
	draw_colored_polygon(rim.slice(0, -1), Color("4425356b"))
	if muted:
		for i in range(10):
			var angle := i * TAU / 10
			draw_polyline(_arc(angle, angle + 0.41), Color("605464cb"), 2, true)
		return
	draw_polyline(rim, INK, 4.5, true)
	draw_polyline(rim, RIM, 2.2, true)
	if _charge > 0:
		var progress := _arc(PI, PI + TAU * _charge)
		draw_polyline(progress, Color("ffbf38"), 3.4, true)
		draw_polyline(progress, Color("fffbd1"), 1.6, true)
	if marks.is_empty():
		draw_polyline(_arc(1.12, 2.02), Color("ffb78b"), 1.5, true)
		return

	# Leave the red back rim visible while each status gets its own colored arc.
	var span := PI / marks.size()
	for i in range(marks.size()):
		var start := PI - (i + 1) * span
		var segment := _arc(start, start + span)
		draw_polyline(segment, MARK_INK, 5.5, true)
		draw_polyline(segment, COLORS[marks[i]], 3.2, true)
		_draw_mark(_point(start + span * 0.5), marks[i])

func _draw_mark(center: Vector2, type: BuffSystem.BuffType) -> void:
	var color: Color = COLORS[type]
	draw_circle(center, 7.5, MARK_INK, true, -1, true)
	match type:
		Buff.STUN:
			var star := PackedVector2Array()
			for i in range(10):
				star.append(center + Vector2.from_angle(i * PI / 5 - PI / 2) * (6 if i % 2 == 0 else 3))
			draw_colored_polygon(star, color)
		Buff.SLOW:
			for i in range(3):
				var arm := Vector2.UP.rotated(i * PI / 3) * 5
				draw_line(center - arm, center + arm, color, 2, true)
		Buff.POISON:
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -6),
					center + Vector2(4, 1), center + Vector2(-4, 1)]), color)
			draw_circle(center + Vector2.DOWN, 4, color, true, -1, true)
			draw_circle(center + Vector2(-1, 2), 1, Color.WHITE)
		Buff.SILENCE:
			draw_circle(center, 4, color, false, 1.8, true)
			draw_line(center + Vector2(-4, 4), center + Vector2(4, -4), color, 2, true)
		Buff.REGENERATION, Buff.MANA_REGEN:
			draw_line(center + Vector2.LEFT * 5, center + Vector2.RIGHT * 5, color, 3)
			draw_line(center + Vector2.UP * 5, center + Vector2.DOWN * 5, color, 3)
		Buff.SHIELD, Buff.FROST_ARMOR, Buff.DAMAGE_REDUCTION:
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, -4), center + Vector2(4, -4),
					center + Vector2(4, 2), center + Vector2(0, 6), center + Vector2(-4, 2)]), color)
		_:
			draw_polyline(PackedVector2Array([center + Vector2(-4, 2), center + Vector2(0, -3),
					center + Vector2(4, 2)]), color, 3, true)
