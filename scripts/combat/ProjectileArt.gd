class_name ProjectileArt
extends Node2D

const INK := Color("19334b")
const STYLES := [&"basic", &"fireball", &"ice_spike", &"arrow", &"split_shot", &"poison_shot",
		&"sonic_wave", &"shockwave", &"tornado", &"slime", &"slime_mini", &"boss_orb"]
const LIGHT := Color("fffce3")
const JADE := Color("31f4da")
var style: StringName
var age := 0.0

static func attach(projectile: Area2D) -> void:
	var art := ProjectileArt.new()
	art.style = projectile.visual_id
	art.z_index = 2
	projectile.modulate = Color.WHITE
	projectile.sprite.hide()
	projectile.add_child(art)
	if not projectile.primary_shot:
		return
	var facing := Vector2.RIGHT.rotated(projectile.global_rotation)
	var muzzle: Vector2 = projectile.global_position + facing * (11 if art.style == &"arrow" else 20)
	CombatFX.burst(projectile, muzzle, art.style, facing, true)

func _process(delta: float) -> void:
	age += delta
	queue_redraw()

func _draw() -> void:
	# Local +X is travel direction. Grow the tail only over ground already crossed.
	var distance: float = get_parent().traveled_distance
	var trail := minf(distance, 72)
	if style in [&"tornado", &"sonic_wave", &"shockwave"]:
		_wave()
		return
	var color: Color = CombatFX.COLORS[style]
	var width := 10.0 if style == &"fireball" else 5.0
	if trail > 1:
		var points := PackedVector2Array([Vector2(-trail, 0), Vector2(0, -width), Vector2(0, width)])
		draw_polygon(points, PackedColorArray([Color(color, 0), Color(color, 0.92), Color(color, 0.92)]))
		draw_line(Vector2(-trail * 0.7, 0), Vector2.ZERO, Color(LIGHT, 0.85), 2, true)
	match style:
		&"basic":
			draw_colored_polygon(PackedVector2Array([Vector2(-17, 0), Vector2(-4, -8), Vector2(13, 0), Vector2(-4, 8)]), INK)
			draw_colored_polygon(PackedVector2Array([Vector2(-13, 0), Vector2(-4, -6), Vector2(10, 0), Vector2(-4, 6)]), JADE)
			CombatFX.glint(self, Vector2(-3, 0), 6 + sin(28 * age), LIGHT)
		&"fireball":
			_fire(trail)
		&"ice_spike":
			_ice(trail)
		&"arrow", &"split_shot":
			draw_arrow(self, Vector2(15, 0), 0, style == &"split_shot")
		_:
			_orb(color, trail)

func _orb(color: Color, trail: float) -> void:
	var magic := style == &"boss_orb"
	var radius := 15.0 if magic else (8.0 if style == &"slime_mini" else 12.0)
	if not magic:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0 + sin(age * 22) * 0.1, 1.0 - sin(age * 22) * 0.1))
	var ink := Color("304323") if style == &"poison_shot" else Color("4d1544")
	draw_circle(Vector2.ZERO, radius + 2, ink)
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2(-1, 1), radius * 0.7, ink if magic else color.darkened(0.28))
	draw_circle(Vector2(3, -4), radius * 0.28, LIGHT)
	for i in range(5):
		var t := fposmod(age * 2.4 + 0.2 * i, 1.0)
		var at := Vector2(-t * trail, sin(i * 10 + t * 7) * 11)
		draw_circle(at, 5 * (1 - t), color)
		draw_circle(at, 2 * (1 - t), LIGHT)
	if magic:
		for i in range(3):
			var a := i * TAU / 3 + age * 6
			draw_arc(Vector2.ZERO, 21, a, a + 1.6, 12, Color("ff86e9"), 2, true)
			CombatFX.glint(self, Vector2.from_angle(a) * 21, 5, LIGHT)
		CombatFX.glint(self, Vector2.ZERO, 10, Color("ffb1fc"))

func _wave() -> void:
	var half_width: float = get_parent().skill_width / 2
	if style == &"tornado":
		# The funnel stays upright regardless of travel direction.
		for i in range(5):
			var y := 22 - i * 10
			var w := half_width * (0.32 + 0.17 * i)
			var shift := sin(16 * age + i * 0.6) * 5
			var center := Vector2(shift, y)
			draw_set_transform(center.rotated(-global_rotation), -global_rotation - 0.18, Vector2(1, 0.42))
			draw_circle(Vector2.ZERO, w, Color("1d927d85"))
			var a := age * 15 + i * 1.7
			draw_arc(Vector2.ZERO, w, a, a + 4.8, 26, Color("206878"), 8, true)
			draw_arc(Vector2.ZERO, w, a, a + 4.8, 26, Color("76ffe0"), 5, true)
			draw_arc(Vector2.ZERO, w, a, a + 1.8, 12, Color.WHITE, 3, true)
			draw_circle(Vector2.from_angle(a) * (w + 5), 3, Color("e2fa66"))
		return
	var sonic := style == &"sonic_wave"
	for i in range(3):
		var curve := PackedVector2Array()
		for j in range(17):
			var u := j / 8.0 - 1
			curve.append(Vector2(13 - i * 12 - u * u * 20, u * half_width * (1.0 - i * 0.16)))
		draw_polyline(curve, Color("90402c" if sonic else "185380"), 7, true)
		draw_polyline(curve, CombatFX.COLORS[style], 4.5, true)
		draw_polyline(curve, LIGHT, 1.5, true)
		var spark := curve[int(age * 48 + i * 6) % curve.size()]
		CombatFX.glint(self, spark, 5, LIGHT)
	if not sonic:
		for i in range(8):
			var p := fposmod(age * 3.5 + i * 0.125, 1.0)
			var chip := Vector2(-16 - p * 48, half_width * sin(i * 4))
			draw_rect(Rect2(chip, Vector2(6, 4) * (1 - p)), Color("865040"))
			draw_line(chip + Vector2.UP, chip + Vector2.LEFT * 9, Color("77fff8", 1 - p), 2)


func _fire(trail: float) -> void:
	var colors := [Color("9d2530"), Color("fc4921"), Color("ffae19"), LIGHT]
	for i in range(4):
		var r := 15.0 - i * 3.0
		var flicker := sin(age * 29 + i * 2.0)
		var tail := minf(trail + 4, r * (2.6 + flicker * 0.5))
		var center := Vector2(i * 1.8, 0)
		var flame := PackedVector2Array([center + Vector2(-tail, -r * 0.65),
				center + Vector2(-r * 0.86, -r), center + Vector2(0, -r)])
		for j in range(1, 13):
			flame.append(center + Vector2.from_angle(PI * j / 12.0 - PI / 2) * r)
		flame.append(center + Vector2(-tail * 0.87, r * 0.8))
		flame.append(center + Vector2(-tail * 0.45, r * 0.2))
		flame.append(center + Vector2(-tail * 1.26, -r * 0.1))
		flame.append(center + Vector2(-tail * 0.6, -r * 0.4))
		draw_colored_polygon(flame, colors[i])
	for i in range(10):
		var p := fposmod(i * 0.307 + age * 2.4, 1.0)
		var at := Vector2(-p * trail, 13 * sin(i * 9 + 3 * p)) + Vector2.UP.rotated(-global_rotation) * p * 10
		draw_circle(at, (1 - p) * 2.6, Color("ff6a19"))
		CombatFX.glint(self, at, (1 - p) * 3, LIGHT)

func _ice(trail: float) -> void:
	var tip := Vector2(16, 0)
	var root := Vector2(-10, -11)
	var tail := Vector2(-28, 0)
	var lower := Vector2(-10, 11)
	var edge := PackedVector2Array([tip, root, tail, lower])
	draw_colored_polygon(edge, Color("42dcff"))
	draw_colored_polygon(PackedVector2Array([tip, root, Vector2(-14, -1)]), LIGHT)
	draw_colored_polygon(PackedVector2Array([tip, lower, Vector2(-14, -1)]), Color("328ae8"))
	edge.append(tip)
	draw_polyline(edge, Color("184889"), 2, true)
	for i in range(4):
		CombatFX.glint(self, Vector2(-trail * (i + 1) / 4, 9 * sin(i * 4 + age * 16)), 3, LIGHT)

# Also used on the bowstring before the projectile exists.
static func draw_arrow(canvas: Node2D, tip: Vector2, angle: float, golden := false) -> void:
	canvas.draw_set_transform(tip, angle)
	canvas.draw_line(Vector2(-39, 0), Vector2(-7, 0), INK, 4, true)
	canvas.draw_line(Vector2(-39, 0), Vector2(-7, 0), Color("ffda89"), 1.7, true)
	var head := PackedVector2Array([Vector2.ZERO, Vector2(-14, -7), Vector2(-11, 0), Vector2(-14, 7)])
	canvas.draw_colored_polygon(head, Color("ffcf26" if golden else "ff4835"))
	head.append(Vector2.ZERO)
	canvas.draw_polyline(head, Color("712234"), 1.8, true)
	canvas.draw_line(Vector2(-3, 0), Vector2(-11, -3), LIGHT, 1.5, true)
	for side in [-4, 4]:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-28, 0), Vector2(-34, side), Vector2(-41, side), Vector2(-37, 0)]), Color("e99318" if golden else "d52836"))
	canvas.draw_set_transform(Vector2.ZERO)
