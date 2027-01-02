class_name InputPrompts
extends RefCounted

const LABELS := {
	GameConstants.ACTION_INTERACT: ["Z", "A"],
	GameConstants.ACTION_CANCEL: ["X", "B"],
	GameConstants.ACTION_PATH_ACTION: ["Tab", "Y"],
	GameConstants.ACTION_OPEN_JOURNAL: ["C", "X"],
	GameConstants.ACTION_BOOST_DEC: ["Q", "LB"],
	GameConstants.ACTION_BOOST_INC: ["E", "RB"],
	GameConstants.ACTION_TOWN_GUIDE: ["M", "View"],
	GameConstants.ACTION_AUDIO_MENU: ["F6", "Menu"],
	GameConstants.ACTION_OPEN_SKIT: ["H", "LT"],
	GameConstants.ACTION_DIALOGUE_LOG: ["L", "R3"],
	GameConstants.ACTION_SPRINT: ["Shift", "RT"],
	GameConstants.ACTION_SAVE_MENU: ["F5", "F5"],
	GameConstants.ACTION_LOAD_MENU: ["F9", "F9"],
	GameConstants.ACTION_LESSONS: ["F1", "F1"],
	GameConstants.ACTION_RESET_STUDY: ["R", "R"],
	GameConstants.ACTION_NEW_GAME: ["N", "N"],
	GameConstants.ACTION_RETURN_TITLE: ["T", "T"],
	GameConstants.ACTION_FULLSCREEN: ["F11", "F11"],
}


static func key(action: String, gamepad: bool) -> String:
	var pair: Array = LABELS.get(action, ["", ""])
	return String(pair[1 if gamepad else 0])


static func bracket(action: String, gamepad: bool) -> String:
	var label: String = key(action, gamepad)
	return "" if label.is_empty() else "[%s]" % label
