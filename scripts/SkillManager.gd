extends Node

@export var initial_skills: Array[String] = []

signal skills_changed

# Slots reference learned instances so swapping never resets their cooldowns.
var owned_skills: Dictionary[String, SkillBase] = {}
var active_skills: Array[SkillBase] = [null, null, null, null]

func _ready() -> void:
	for id in initial_skills:
		learn_skill(SkillRegistry.create_skill(id, get_parent(), self))

func roll_choices() -> Array[SkillBase]:
	var ids := SkillRegistry.get_skill_ids()
	ids.shuffle()
	var choices: Array[SkillBase] = []
	for id in ids:
		if owned_skills.has(id):
			continue
		choices.append(SkillRegistry.create_skill(id, get_parent(), self))
		if choices.size() == 3:
			break
	return choices

func learn_skill(skill: SkillBase) -> void:
	if not skill or owned_skills.has(skill.skill_id):
		return
	owned_skills[skill.skill_id] = skill
	var slot := active_skills.find(null)
	if slot >= 0:
		active_skills[slot] = skill
	skills_changed.emit()

func swap_skill(slot: int, skill: SkillBase) -> void:
	if slot < 0 or slot >= active_skills.size():
		return
	if skill and (owned_skills.get(skill.skill_id) != skill or skill in active_skills):
		return
	active_skills[slot] = skill
	skills_changed.emit()

func get_skill_instance(slot: int) -> SkillBase:
	return active_skills[slot] if slot >= 0 and slot < active_skills.size() else null
