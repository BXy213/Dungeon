class_name AttackWarning
extends Node2D

const INK := Color("952437")
const AIMING := Color("ff9260")
const LOCKED := Color("fff4c6")

var points: PackedVector2Array
var progress: float
var locked: bool
var bow: bool
var tint: Color

func _ready() -> void:
	z_index = -2
	hide()

func sample(enemy: SoldierEnemy) -> void:
	visible = enemy.attack_time < enemy.release_time
	if not visible:
		return
	bow = enemy.uses_bow
	progress = enemy.attack_time / enemy.release_time
	locked = enemy.attack_time >= enemy.lock_time
	if bow:
		var distance := enemy.clear_distance(enemy.aim, enemy.attack_range * 2)
		points = PackedVector2Array([enemy.aim * minf(distance, 32), enemy.aim * distance])
	else:
		points = enemy.strike_sector()
		tint = enemy.blade_tint
	queue_redraw()

func _draw() -> void:
	var edge := LOCKED if locked else AIMING
	if bow:
		if points[0].is_equal_approx(points[1]):
			return
		if locked:
			draw_polyline(points, INK, 3.2, true)
			draw_polyline(points, edge, 1.35, true)
		else:
			draw_dashed_line(points[0], points[1], INK, 3.2, 8)
			draw_dashed_line(points[0], points[1], edge, 1.3, 8)
	else:
		draw_colored_polygon(points, Color("ee3c252a"))
		var outline := points.duplicate()
		outline.append(Vector2.ZERO)
		draw_polyline(outline, INK, 3.5, true)
		draw_polyline(outline, edge, 1.6, true)
		if progress > 0.02:
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * progress)
			draw_colored_polygon(points, Color(tint, 0.39))
			draw_polyline(points.slice(1), Color("fff1a99c"), 2.0, true)
