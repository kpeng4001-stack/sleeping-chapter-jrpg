class_name QuestLog
extends RefCounted


static func entries(story: Dictionary, quests: Dictionary, flags: Dictionary, inventory: Dictionary) -> Dictionary:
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
