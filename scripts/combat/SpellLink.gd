class_name SpellLink
extends Node2D

# Positions are sampled on hit for instant skills. Moving transfers follow
# living endpoints and keep their last position if an endpoint disappears.
var kind: StringName
var start: Vector2
var end: Vector2
var sender: Node2D
var receiver: Node2D
var age := 0.0
var duration := 0.0

static func play(a: Node2D, b: Node2D, style: StringName) -> void:
	var fx := SpellLink.new()
	if style in [&"chain_lightning", &"snipe"] and a.has_method("show_release"):
		a.show_release(a.global_position.direction_to(b.global_position))
	fx.kind = style
	fx.start = a.global_position
	fx.end = b.global_position
	fx.z_index = 2
	match style:
		&"chain_lightning":
			fx.duration = 0.29
		&"snipe":
			fx.duration = 0.38
		_:
			fx.sender = a
			fx.receiver = b
			fx.duration = 0.66
	a.get_tree().current_scene.get_node("SkillEffects").add_child(fx)
	CombatFX.burst(a, fx.end, style, fx.start.direction_to(fx.end))

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	if is_instance_valid(sender):
		start = sender.global_position
	if is_instance_valid(receiver):
		end = receiver.global_position
	queue_redraw()

func _draw() -> void:
	var t := age / duration
	var distance := start.distance_to(end)
	var axis := start.direction_to(end)
	var side := axis.orthogonal()
	var fade := 1.0 - t
	var tint: Color = CombatFX.COLORS[kind]
	if kind == &"snipe":
		if t < 0.46:
			draw_line(start, end, Color("832234", fade), 8 * fade, true)
			draw_line(start, end, Color("ffffc4", fade), 4 * fade, true)
		var r := 16.0 + 19.0 * fade * fade
		for i in range(4):
			var a := i * PI / 2
			var n := Vector2.from_angle(a)
			draw_arc(end, r, a + 0.16, a + 1.41, 12, Color("652438", fade), 4, true)
			draw_arc(end, r, a + 0.16, a + 1.41, 12, Color(tint, fade), 2, true)
			draw_line(end + n * (r - 8), end + n * (r + 6), Color(tint, fade), 3, true)
	elif kind == &"chain_lightning":
		var line := PackedVector2Array([start])
		var steps := maxi(3, ceili(distance / 15.0))
		for i in range(1, steps):
			var noise := sin(i * 2.45 + floorf(age * 24) * 4.7) * 0.74 + sin(i * 4.69) * 0.4
			var knot := start.lerp(end, float(i) / steps) + side * noise * 11
			line.append(knot)
			if i % 4 == 2:
				var bend := knot + side * signf(noise) * 17 + axis * 6
				draw_polyline(PackedVector2Array([knot, bend, bend + axis * 13]), Color(tint, fade), 2, true)
		line.append(end)
		draw_polyline(line, Color("333db4", fade * 0.7), 10 * fade, true)
		draw_polyline(line, Color(tint, fade), 6 * fade, true)
		draw_polyline(line, Color(Color.WHITE, fade), 3 * fade, true)
	else:
		var healing := kind == &"mend"
		var bend := minf(42, distance * 0.22)
		var mid := (start + end) * 0.5 + Vector2.UP * bend
		var path := PackedVector2Array()
		for i in range(25):
			path.append(start.bezier_interpolate(mid, mid, end, i / 24.0))
		draw_polyline(path, Color("195952" if healing else "49204f", fade), 6, true)
		draw_polyline(path, Color(tint, fade), 3, true)
		for i in range(6):
			var u := clampf(t * 1.6 - i * 0.12, 0, 1)
			var dot := start.bezier_interpolate(mid, mid, end, u)
			var r := sin(u * PI) * 6.0
			if r < 0.1:
				continue
			draw_circle(dot, r, tint)
			if healing:
				draw_line(dot + Vector2.UP * r, dot + Vector2.DOWN * r, Color.WHITE, 2)
				draw_line(dot + Vector2.LEFT * r, dot + Vector2.RIGHT * r, Color.WHITE, 2)
			else:
				CombatFX.glint(self, dot, r, Color("ffdfdf"))
