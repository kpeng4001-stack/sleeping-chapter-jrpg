class_name QuestLog
extends RefCounted


static func entries(story: Dictionary, quests: Dictionary, flags: Dictionary, inventory: Dictionary, characters: Dictionary) -> Dictionary:
	var main_done: bool = story.current in story.completed
	var result: Dictionary = {}
	result[GameConstants.MAIN_QUEST] = {
		"title": story.title, "kind": "主线", "goal": story.goal, "done": main_done,
		"progress": "已过 %d 个里程碑" % story.completed.size(),
		"note": "主线手记收录了 %d 张夹页。翻到主线页可以重读沿途留下的字迹。" % story.papers.size(),
		"reward": ""
	}
	for key: String in quests:
		var quest: Dictionary = quests[key]
		if quest.has("companion"):
			if flags.get(quest.unlock_flag, false):
				result[key] = _tale_entry(quest, flags, characters[quest.companion].name)
			continue
		var steps: Array = quest.steps
		var done: bool = flags.get(steps.back().flag, false)
		var goal: String = ""
		var count: int = 0
		for step: Dictionary in steps:
			var reached: bool = flags.get(step.flag, false) if step.has("flag") else inventory.get(step.has_item, 0) > 0
			if done or reached:
				count += 1
			elif goal.is_empty():
				goal = step.goal
		if count == 0 and not flags.get(quest.unlock_flag, false):
			continue
		result[key] = {
			"title": quest.title, "kind": "支线", "goal": "已办妥 · " + steps.back().goal if done else goal,
			"done": done, "progress": "%d / %d 步" % [count, steps.size()], "note": quest.note,
			"reward": quest.reward, "reward_icons": quest.reward_icons.duplicate()
		}
	return result


static func tale_index(quest: Dictionary, flags: Dictionary) -> int:
	for i: int in quest.steps.size():
		if not flags.get(quest.steps[i].flag, false):
			return i
	return quest.steps.size()


static func _tale_entry(quest: Dictionary, flags: Dictionary, actor: String) -> Dictionary:
	var count: int = tale_index(quest, flags)
	var done: bool = count == quest.steps.size()
	var notes: PackedStringArray = []
	for i: int in count:
		var step: Dictionary = quest.steps[i]
		notes.append(step.journal)
		for choice: Dictionary in step.get("choices", []):
			if flags.get(choice.flag, false):
				notes.append(choice.journal)
				break
	return {
		"title": quest.title, "kind": actor + " · 人物支线", "done": done,
		"goal": actor + "的手记" if done else quest.steps[count].goal,
		"progress": "%d / %d 幕" % [count, quest.steps.size()],
		"note": quest.note if notes.is_empty() else "\n".join(notes),
		"reward": quest.reward, "reward_icons": quest.reward_icons.duplicate()
	}


static func trial_matches(step: Dictionary, region: String, feats: Array, source: String) -> bool:
	if step.region != region or step.feat not in feats:
		return false
	return source == step.get("object", step.get("encounter", source))


static func weapon_entry(item: Dictionary, count: int, ready: bool) -> Dictionary:
	var trial: Dictionary = item.awakening
	var done: bool = count == trial.steps.size()
	var goal: String = "已觉醒 · " + trial.name
	if not done:
		goal = trial.steps[count].goal if ready else "装备 +3 " + item.name
	return {
		"title": trial.title, "kind": item.name + " · 觉醒", "goal": goal, "done": done,
		"progress": "%d / %d 步" % [count, trial.steps.size()], "note": trial.note,
		"reward": "EX · %s　%s" % [trial.name, trial.description], "reward_icons": [item.id],
	}
