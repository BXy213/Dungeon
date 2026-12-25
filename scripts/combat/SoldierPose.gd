class_name SoldierPose
extends Node2D

# The resting sprites face left. During an attack, draw the body
# portion of the atlas and articulate the weapon and hands separately.
const STEEL := Color("adc7df")
const INK := Color("35202c")
const GOLD := Color("ffc65e")
const LIGHT := Color("fffce1")
const SWING_LEAD := 0.055
const SWING_LENGTH := 0.11

var enemy: SoldierEnemy
var body := PackedVector2Array()
var uv := PackedVector2Array()

func _ready() -> void:
	hide()
	enemy = get_parent() as SoldierEnemy
	# Keep the shield and crop out the resting blade on the 80px knight.
	if enemy is EliteEnemy:
		body = PackedVector2Array([Vector2(0, 0), Vector2(80, 0), Vector2(80, 52),
				Vector2(54, 52), Vector2(36, 72), Vector2(0, 80)])
		for i in range(body.size()):
			uv.append(body[i] / 80)
			body[i] -= Vector2(40, 40)
		return
	var edge := 20 if enemy.uses_bow else 19
	uv = PackedVector2Array([Vector2(edge, 0), Vector2(64, 0), Vector2(64, 64)])
	if enemy.uses_bow:
		uv.append_array(PackedVector2Array([Vector2(28, 64), Vector2(28, 53), Vector2(edge, 40)]))
	else:
		uv.append(Vector2(edge, 64))
	for i in range(uv.size()):
		body.append(uv[i] - Vector2(32, 32))
		uv[i] /= 64.0

func sample() -> void:
	enemy.sprite.hide()
	show()
	queue_redraw()

func _draw() -> void:
	var t := enemy.attack_time
	var after := t - enemy.release_time
	var side := 1.0 if enemy.aim.x > 0 else -1.0
	var wind := smoothstep(0.0, enemy.release_time - SWING_LEAD, t)
	var recover := smoothstep(0.0, enemy.recovery_time, after)
	var swing := smoothstep(-SWING_LEAD, SWING_LENGTH - SWING_LEAD, after)
	var motion := -4.0 * wind if enemy.uses_bow else -6.0 * wind + 16.0 * swing
	var shift: Vector2 = enemy.sprite.position + enemy.aim * motion * (1.0 - recover)
	shift.y += 2.0 * wind * (1.0 - recover)
	draw_set_transform(shift, side * motion * 0.016 * (1 - recover), Vector2(-side, 1))
	draw_polygon(body, PackedColorArray([enemy.sprite.modulate]), uv, enemy.body_texture)
	draw_set_transform(Vector2.ZERO)
	var shoulder := shift + Vector2(9 * side, 4)
	if enemy.uses_bow:
		_draw_bow(shift, shoulder, wind, after)
	else:
		_draw_sword(shoulder, side, wind, swing, after)

func _arm(start: Vector2, end: Vector2, sleeve: Color) -> void:
	draw_line(start, end, INK, 9, true)
	draw_line(start, end, sleeve, 6, true)
	draw_circle(end, 5, INK)
	draw_circle(end, 3.6, Color("986044"))
	draw_line(end + Vector2(-2, -2), end + Vector2(2, -2), GOLD, 1.6)

func _draw_bow(shift: Vector2, shoulder: Vector2, wind: float, after: float) -> void:
	var angle := enemy.aim.angle()
	var pull := wind * (1 - smoothstep(0, 0.065, after))
	var hand := shift + enemy.aim * (19 + wind * 5)
	var nock := -4.0 - 22.0 * pull
	var limb := PackedVector2Array([Vector2(-9, -19), Vector2(-4, -15), Vector2(0, -6),
			Vector2(0, 6), Vector2(-4, 15), Vector2(-9, 19)])
	_arm(shoulder, hand, Color("2f5685"))
	draw_set_transform(hand, angle)
	var string := PackedVector2Array([limb[0], Vector2(nock, 0), limb[-1]])
	draw_polyline(string, INK, 2.6, true)
	draw_polyline(string, LIGHT, 1.1, true)
	draw_polyline(limb, INK, 5, true)
	draw_polyline(limb, Color("c47735"), 3, true)
	draw_polyline(limb, GOLD, 1.2, true)
	for tip in [limb[0], limb[-1]]:
		draw_circle(tip, 2.1, GOLD)
	draw_set_transform(Vector2.ZERO)
	if after < 0:
		var back := hand + enemy.aim * nock
		_arm(shift + Vector2(-5 * signf(shoulder.x), 6), back, Color("294a79"))
		var tip := back + enemy.aim * 39
		ProjectileArt.draw_arrow(self, tip, angle)
		if enemy.attack_time >= enemy.lock_time:
			CombatFX.glint(self, tip, 6 + 2 * pull, LIGHT)

func _draw_sword(shoulder: Vector2, side: float, wind: float, swing: float, after: float) -> void:
	var return_to_guard := smoothstep(0.11, enemy.recovery_time, after)
	var angle := enemy.aim.angle() + side * lerpf(-0.83 - 0.28 * wind, 1.1, swing)
	angle = lerp_angle(angle, (0.0 if side > 0 else PI) - side * 1.05, return_to_guard)
	var axis := Vector2.from_angle(angle)
	var hand := shoulder + axis * (9 + 7 * sin(swing * PI))
	_arm(shoulder, hand, Color("a03630"))
	var blade_scale := 1.62 if enemy is EliteEnemy else 1.0
	draw_set_transform(hand, angle, Vector2(1, side) * blade_scale * (0.80 + 0.20 * sin(PI * swing)))
	var blade := PackedVector2Array([Vector2(5, -4), Vector2(23, -5), Vector2(38, -10),
			Vector2(33, 0), Vector2(25, 5), Vector2(5, 5)])
	draw_colored_polygon(blade, enemy.blade_tint if enemy is EliteEnemy else STEEL)
	draw_colored_polygon(PackedVector2Array([blade[0], blade[1], blade[2], Vector2(22, 0), Vector2(5, 1)]), LIGHT)
	blade.append(blade[0])
	draw_polyline(blade, INK, 2, true)
	draw_line(Vector2(6, -8), Vector2(6, 8), INK, 6)
	draw_line(Vector2(6, -7), Vector2(6, 7), GOLD, 3)
	if after < 0:
		CombatFX.glint(self, Vector2(32, -6), wind * 8, LIGHT)
	draw_set_transform(Vector2.ZERO)
	if after > -SWING_LEAD and after < 0.17:
		_draw_cut(side, swing, smoothstep(0.015, 0.17, after))

func _draw_cut(side: float, head: float, tail: float) -> void:
	if head - tail < 0.04:
		return
	var arc := PackedVector2Array()
	var inside := PackedVector2Array()
	var half_angle: float = enemy.half_angle
	for i in range(25):
		var u := i / 24.0
		var angle := lerpf(-half_angle, half_angle, lerpf(tail, head, u)) * side
		var axis := enemy.aim.rotated(angle)
		arc.append(axis * enemy.attack_range)
		inside.append(axis * (enemy.attack_range - (1 + 22 * sin(PI * u)) * (1 - tail)))
	inside.reverse()
	draw_colored_polygon(arc + inside, Color(enemy.blade_tint, 0.85 * (1 - tail)))
	draw_polyline(arc, Color("bd2630", 1 - tail), 6, true)
	draw_polyline(arc, Color(LIGHT, 1 - tail), 3.2, true)
	CombatFX.glint(self, arc[-1], 10 * (1 - tail), LIGHT)
