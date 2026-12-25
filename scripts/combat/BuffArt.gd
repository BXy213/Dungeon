class_name BuffArt
extends Node2D

const Buff := BuffSystem.BuffType
const STYLES := {
	Buff.REGENERATION: &"heal", Buff.MANA_REGEN: &"mana_restore",
	Buff.FROST_ARMOR: &"frost_armor", Buff.SPEED_BOOST: &"swift_strike",
}
var kind: StringName
var age := 0.0
var travel := Vector2.ZERO
var flash := 0.0

static func attach(unit: CharacterBase, buff: BuffSystem.BuffInstance) -> void:
	if not STYLES.has(buff.buff_type):
		return
	var art := BuffArt.new()
	art.kind = STYLES[buff.buff_type]
	art.name = "Aura_" + art.kind
	unit.add_child(art)
	unit.buff_system.buff_removed.connect(art._removed)
	if art.kind == &"frost_armor":
		unit.damage_taken.connect(art._deflect)
	CombatFX.burst(unit, unit.global_position, art.kind, Vector2.UP, true)

func _removed(buff: BuffSystem.BuffInstance) -> void:
	if STYLES.get(buff.buff_type) == kind:
		hide()
		queue_free()

func _deflect(_amount: int, _source: Node) -> void:
	flash = 0.2
	CombatFX.burst(self, global_position, &"ice_spike", Vector2.UP)

func _process(delta: float) -> void:
	age += delta
	flash = maxf(0, flash - delta)
	travel = get_parent().velocity.normalized()
	queue_redraw()

func _draw() -> void:
	var tint: Color = CombatFX.COLORS[kind]
	if kind == &"frost_armor":
		for i in range(6):
			var a := i * TAU / 6.0 + 0.08 * sin(age * 2)
			draw_arc(Vector2.ZERO, 31, a + 0.10, a + 0.95, 9, Color("245389", 0.7), 4, true)
			draw_arc(Vector2.ZERO, 31, a + 0.10, a + 0.95, 9, Color(tint, 0.8), 2, true)
			draw_set_transform(Vector2.from_angle(a) * 31, a)
			var facet := PackedVector2Array([Vector2(5, 0), Vector2(0, -4), Vector2(-5, 0), Vector2(0, 4)])
			draw_colored_polygon(facet, Color("327ed2"))
			draw_colored_polygon(facet.slice(0, 3), Color.WHITE)
			draw_set_transform(Vector2.ZERO)
		if flash > 0:
			draw_circle(Vector2.ZERO, 31, Color(tint, flash * 2))
	elif kind == &"swift_strike":
		for i in range(4):
			var p := fposmod(age * 3 + i * 0.25, 1.0)
			var side := 1 if i % 2 else -1
			var at := Vector2(side * (17 + i), 16 - p * 17)
			var tail := at - travel * p * 46
			draw_line(tail, at, Color(tint, 1 - p), 3, true)
			var chevron := PackedVector2Array([at + Vector2(-4, 4), at, at + Vector2(4, 4)])
			draw_polyline(chevron, Color("804729", 1 - p), 4, true)
			draw_polyline(chevron, Color(tint, 1 - p), 2, true)
	else:
		for i in range(5):
			var heal := kind == &"heal"
			var p := fposmod(age * 1.23 + i * 0.2, 1.0)
			var at := Vector2(25 * sin(i * 5 + p), 23 - 52 * p)
			var r := 5 * sin(p * PI)
			if r < 0.4:
				continue
			if heal:
				for v in [Vector2.RIGHT, Vector2.UP]:
					draw_line(at - v * r, at + v * r, Color("156248"), 4)
				for v in [Vector2.RIGHT, Vector2.UP]:
					draw_line(at - v * r, at + v * r, tint, 2)
			else:
				at = Vector2(30 * cos(4 * p + i * 3), 32 * sin(4 * p + i * 3)) * (1 - p * 0.65)
				draw_circle(at, r, Color("2356af"))
				CombatFX.glint(self, at, r, Color("a6faff"))
