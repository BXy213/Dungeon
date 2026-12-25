class_name ProjectileArt
extends Node2D

const INK := Color("19334b")
const STYLES := [&"basic", &"fireball", &"ice_spike", &"arrow"]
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
		&"arrow":
			draw_arrow(self, Vector2(15, 0), 0)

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
static func draw_arrow(canvas: Node2D, tip: Vector2, angle: float) -> void:
	canvas.draw_set_transform(tip, angle)
	canvas.draw_line(Vector2(-39, 0), Vector2(-7, 0), INK, 4, true)
	canvas.draw_line(Vector2(-39, 0), Vector2(-7, 0), Color("ffda89"), 1.7, true)
	var head := PackedVector2Array([Vector2.ZERO, Vector2(-14, -7), Vector2(-11, 0), Vector2(-14, 7)])
	canvas.draw_colored_polygon(head, Color("ff4835"))
	head.append(Vector2.ZERO)
	canvas.draw_polyline(head, Color("712234"), 1.8, true)
	canvas.draw_line(Vector2(-3, 0), Vector2(-11, -3), LIGHT, 1.5, true)
	for side in [-4, 4]:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-28, 0), Vector2(-34, side), Vector2(-41, side), Vector2(-37, 0)]), Color("d52836"))
	canvas.draw_set_transform(Vector2.ZERO)
