class_name CombatFX
extends Node2D

# Short-lived visuals have no physics bodies. The caller supplies a confirmed
# release, hit or obstruction and can disappear immediately afterwards.
const COLORS := {
	&"basic": Color("20dcca"), &"fireball": Color("ff8425"),
	&"ice_spike": Color("44caff"), &"arrow": Color("ff5740"),
	&"slash": Color("ff7232"), &"stone": Color("c9a983"),
}
const WHITE := Color("fffee3")

var style: StringName
var age := 0.0
var duration: float
var launch := false
var aura := false

static func burst(source: Node2D, point: Vector2, kind: StringName, direction: Vector2, is_launch := false) -> void:
	var effect := CombatFX.new()
	effect.style = kind
	effect.launch = is_launch
	effect.duration = 0.14 if is_launch else (0.34 if kind == &"fireball" else 0.25)
	var scene := source.get_tree().current_scene
	var layer := scene.get_node_or_null("SkillEffects")
	(layer if layer else scene).add_child(effect)
	effect.global_position = point
	effect.rotation = direction.angle()
	effect.z_index = 3

static func show_embers(player: Node2D) -> void:
	var effect := CombatFX.new()
	effect.name = "FireEmbers"
	effect.aura = true
	player.add_child(effect)
	player.buff_system.buff_removed.connect(effect._on_buff_removed)

func _on_buff_removed(buff: BuffSystem.BuffInstance) -> void:
	if buff.buff_type == BuffSystem.BuffType.DAMAGE_BOOST:
		queue_free()

func _process(delta: float) -> void:
	age += delta
	if not aura and age >= duration:
		queue_free()
	else:
		queue_redraw()

static func glint(canvas: Node2D, at: Vector2, radius: float, color: Color) -> void:
	if radius < 0.5:
		return
	var points := PackedVector2Array()
	for i in range(8):
		var offset := Vector2.from_angle(i * PI / 4) * radius * (1.0 if i % 2 == 0 else 0.24)
		points.append(at + offset)
	canvas.draw_colored_polygon(points, color)

func _draw() -> void:
	if aura:
		for i in range(6):
			var p := fposmod(age * 1.65 + i / 6.0, 1.0)
			var dot := Vector2((19 + sin(age * 7 + i) * 5) * (-1 if i % 2 else 1), 21 - p * 45)
			var size := (1 - p) * 3.0
			draw_circle(dot, size + 1, Color("f54a1e", 1 - p))
			glint(self, dot, size, WHITE)
		return

	var t := minf(1, age / duration)
	var fade := 1 - t
	var color: Color = COLORS[style]
	var hot := style == &"fireball"
	var rock := style == &"stone"
	var scale_factor := 0.53 if launch else (1.18 if hot else 1.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	if not rock:
		var radius := 6 + (1 - fade * fade) * 23
		draw_circle(Vector2.ZERO, radius, Color(color, 0.24 * fade))
		draw_circle(Vector2.ZERO, radius, Color(color, fade), false, 4 * fade, true)
		draw_circle(Vector2.ZERO, radius, Color(WHITE, fade), false, 2 * fade, true)
		glint(self, Vector2.ZERO, 21 * fade * fade, WHITE)
	for i in range(7 if launch or rock else 13):
		var angle := i * 2.4
		var axis := Vector2.from_angle(angle)
		var distance := (1 - fade * fade) * (22 + (i * 13) % 27)
		var at := axis * distance
		at += Vector2(0, -18 * t if hot else 15 * t * t).rotated(-rotation)
		var r := (3 + i % 4) * fade
		if r < 0.45:
			continue
		if rock:
			draw_circle(at * 0.55, r, Color("61434b", fade))
			draw_circle(at * 0.55, r * 0.7, color)
		elif style == &"ice_spike":
			var side := axis.orthogonal() * r * 0.7
			var tip := at + axis * r * 1.8
			var tail := at - axis * r
			draw_colored_polygon(PackedVector2Array([tip, at + side, tail, at - side]), Color("2272bc"))
			draw_colored_polygon(PackedVector2Array([tip, tail, at - side]), WHITE)
		else:
			var tip := at + axis * r * 2
			draw_line(at, tip, color.darkened(0.3), r, true)
			draw_line(at, tip, WHITE if i % 3 else color, r * 0.5, true)
			if hot and i % 2:
				draw_circle(tip, r * 0.7, Color("ffda4c"))
