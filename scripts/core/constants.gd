class_name GameConstants
extends RefCounted

enum UIMode {
	EXPLORE,
	DIALOGUE,
	PATH_ACTION,
	JOURNAL,
	BATTLE,
	SAVE_MENU,
	SHOP,
	TOWN_GUIDE,
	AUDIO,
	PRELUDE,
	TRANSITION,
	TITLE,
	REPLAY,
}

const QUEST_TAB := 7
const BESTIARY_PAGE := 8
const STATUS_PAGE := 9
const LESSON_PAGE := 10
const ACTION_LESSONS := "open_lessons"
const ATTRIBUTES := {"strength": "力量", "agility": "敏捷", "vitality": "体质", "intelligence": "智力"}
const COMBAT_STATS := {
	"spell": "术攻", "ward": "术防", "penetration": "穿透",
	"crit": "暴击", "crit_power": "暴伤", "break_bonus": "追伤",
	"block": "格挡", "focus": "回气", "healing": "治疗",
}
const COMBAT_PERCENT := ["crit", "crit_power", "break_bonus"]
const GROWTH_STATS := {"max_hp": "HP", "max_sp": "SP", "atk": "攻击", "def": "防御", "spd": "速度"}
const MAX_DEFEATED := 2147483647
const MAIN_QUEST := "main"

enum Register { FRONT, TOWN, KITCHEN, ADDRESS, BAND, RAINE, HILDA, SIGNED, TITLE, READ }
enum Memory { MIST, WIND, CHART, AWAY, PROMISE, WINDOW, LIT, FLASH }

const AUDIO_CHANNELS: Array[String] = ["music", "ambience", "effects", "dialogue"]
const AUDIO_SETTINGS_PATH := "user://audio.cfg"
const ACTION_AUDIO_MENU := "audio_menu"

const BATTLE_SAVE_VERSION := 3
const POSITION_SAVE_VERSION := 4
const EQUIPMENT_SAVE_VERSION := 5
const SAVE_SCHEMA_VERSION := 6
const SLOT_ACCESSORY := "accessory"
const SLOT_WEAPON := "weapon"
const ACCESSORY_NUMERALS: Array[String] = ["Ⅰ", "Ⅱ", "Ⅲ"]
const SLOT_KEEPSAKE := "keepsake"
const SLOT_RESONANCE := "resonance"
const TRAIT_MARK := "red_mark"
const TALENT_SPARES: String = "spares"
const TALENT_SIDING: String = "siding"
const TALENT_DEN: String = "den"
const TALENT_HEEL: String = "heel"
const TALENT_BAREHAND: String = "barehand"
const TALENT_COURTESY: String = "courtesy"
const TALENT_RESERVE: String = "reserve"
const TALENT_GRAND_GUEST: String = "grand_guest"
const TALENT_SENTRY_MEAL: String = "sentry_meal"
const TALENT_ALLEY: String = "alley"
const TALENT_OVERTONE: String = "overtone"
const TALENT_HUSH: String = "hush"
const TALENT_BLOOM: String = "bloom"
const TALENT_HIVE_RETURN: String = "hive_return"
const TALENT_COMPRESS: String = "compress"
const TALENT_UNTIE: String = "untie"
const TALENT_BASKET: String = "basket"
const TALENT_PAPER: String = "paper"
const TALENT_EMPTY_BAG: String = "empty_bag"
const TALENT_RETURN_POST: String = "return_post"
const TALENT_SUNBATH: String = "sunbath"
const TALENT_VELVET: String = "velvet"
const TALENT_RANGEFINDER := "rangefinder"
const TALENT_RELAY := "relay"
const TALENT_WARMTH := "warmth"
const TALENT_BANKED := "banked"
const TALENT_ZENITH := "zenith"
const TALENT_CHART := "chart"
const TALENT_BID := "bid"
const TALENT_CHANGE := "change"
const TALENT_POULTICE := "poultice"
const TALENT_DEW := "dew"
const TALENT_BALLAST := "ballast"
const TALENT_SQUALL := "squall"
const TALENT_FAMILIAR := "familiar"
const TALENT_CO_DRAW := "co_draw"
const TALENT_INK := "ink"
const TALENT_APRON := "apron"
const TALENT_EXTRA := "extra"
const PASSIVE_BREAK_PRIORITY := "break_priority"
const PASSIVE_BOOST_BLAZE := "boost_blaze"
const PASSIVE_FROST_WARD := "frost_ward"
const PASSIVE_TIDE_FLOW := "tide_flow"
const PASSIVE_FOREST_BLOOM := "forest_bloom"
const PASSIVE_SAND_GALE := "sand_gale"
const JOE_LETTER_FLAGS: Array[String] = [
	"flag_joe_letter_01_done",
	"flag_joe_letter_02_done",
	"flag_joe_letter_03_done",
	"flag_joe_letter_04_done",
	"flag_joe_letter_05_done",
	"flag_joe_letter_06_done",
]
enum ShopAction { BUY, SELL, REST, SERVICE, ALCHEMY, TRANSFER, REFORGE }
const PASSIVE_SWIFT_START := "swift_start"
const PASSIVE_OPENING_SURVEY := "opening_survey"
const LEGACY_PROJECT_NAME := "风信纪行：苍环大陆"
const SAVE_DIRECTORY := "user://saves"
const AUTO_SLOT := 0
const MANUAL_SLOTS := 3
const MAX_SAVE_BYTES := 4194304
const ACTION_SAVE_MENU := "open_save_menu"
const ACTION_NEW_GAME := "new_game"
const ACTION_RETURN_TITLE := "return_title"
const ACTION_LOAD_MENU := "open_load_menu"

enum SlotStatus { EMPTY, READY, DAMAGED, FUTURE, UNREADABLE }
enum SavePrompt { NONE, OVERWRITE, LOAD, NEW_GAME, RETURN_TITLE }
const DEFAULT_ROOM_ID := "room_raine_house"
const DEFAULT_SPAWN_KEY := "default"
const SIGNED_PASS := "flag_prologue_completed"
const GALE_SHOT := "skill_gale_shot"
const DEFAULT_REGION_ID := "greenfield"
const DAY_MINUTES := 1440
const WAIT_STEP := 30
const ROAM_CLEARANCE := 64.0
const FIELD_CELL := 80
const WALK_STRIDE := 54.0
const RUN_STRIDE := 72.0
const IDLE_FRAMES := 4
const FIELD_PERSON_OFFSET := Vector2(0, -33)
const TOWN_PERSONAL_SPACE := 24.0
const DEFAULT_GOLD := 50
const INTRO_DIALOGUE_ID := "dlg_prologue_wakeup"
const INTRO_DONE_FLAG := "flag_prologue_wakeup_done"
const TOWN_ROOM_ID := "room_wheat_town"
const TOWN_INTRO_DIALOGUE_ID := "dlg_wheat_town_intro"
const TOWN_INTRO_DONE_FLAG := "flag_wheat_town_intro_done"

const PIXEL_SCALE := 2
const WORLD_VIEWPORT_WIDTH := 540
const WORLD_VIEWPORT_HEIGHT := 480
const DIALOGUE_CHARS_PER_SEC := 42.0
const TEXT_SPEED_FACTORS: Array[float] = [0.5, 1.0, 2.0, 0.0]
const NORMAL_TEXT_SPEED := 1
const LEGACY_HASTE := {"duration_minutes": DAY_MINUTES, "bonuses": {"haste": 20}}
const MEAL_STATS := {"atk": "攻击", "def": "防御", "spd": "战斗速度", "crit": "暴击率", "haste": "移速"}
const PLAYER_MOVE_SPEED := 104.0
const PLAYER_RUN_SPEED := 162.0
const PLAYER_ACCEL := 980.0
const PLAYER_FRICTION := 1800.0
const PLAYER_SENSOR_DISTANCE := 20.0
const PLAYER_SENSOR_OFFSET_Y := -4.0
const MAX_ACTIVE_PARTY := 4
const FOLLOWER_TRAIL_SPACING := 14
const FOLLOWER_STEP_DIST := 2.0
const FOLLOWER_FOLLOW_DIST := 42.0
const SOLID_TARGET_PRIORITY_BIAS := -100.0

const ACTION_MOVE_UP := "move_up"
const ACTION_MOVE_DOWN := "move_down"
const ACTION_MOVE_LEFT := "move_left"
const ACTION_MOVE_RIGHT := "move_right"
const ACTION_RESET_STUDY := "reset_study"
const ACTION_SPRINT := "sprint"
const ACTION_INTERACT := "interact"
const ACTION_CANCEL := "cancel"
const ACTION_PATH_ACTION := "path_action"
const ACTION_TOWN_GUIDE := "town_guide"
const ACTION_OPEN_JOURNAL := "open_journal"
const ACTION_OPEN_SKIT := "open_skit"
const ACTION_DIALOGUE_LOG := "dialogue_log"
const ACTION_FULLSCREEN := "toggle_fullscreen"

const EFFECT_HANDOVER := "handover"
const EFFECT_ADD_ITEM := "add_item"
const EFFECT_ADD_GOLD := "add_gold"
const EFFECT_UNLOCK_BOOK := "unlock_book"
const EFFECT_UNLOCK_CODEX := "unlock_codex"
const EFFECT_UNLOCK_SKIT := "unlock_skit"
const EFFECT_ADD_MAP_PROGRESS := "add_map_progress"
const EFFECT_RECOVER_PARTY := "recover_party"
const EFFECT_JOIN_PARTY := "join_party"
const EFFECT_SET_FLAG := "set_flag"
const EFFECT_TOAST := "toast"

const TOAST_INFO := "info"
const TOAST_EXP := "exp"
const TOAST_LEVEL := "level"
const TOAST_POINT := "point"
const TOAST_BOOK := "book"
const TOAST_CODEX := "codex"
const TOAST_GOLD := "gold"
const TOAST_SKIT := "skit"

const META_TYPE_INTERACTABLE := "interactable"
const META_TYPE_PATH_ACTION := "path_action"
const META_TYPE_DIALOGUE := "dialogue"
const META_TYPE_SKIT := "skit"

const MOOD_NEUTRAL := "neutral"
const MOOD_HAPPY := "happy"
const MOOD_SWEAT := "sweat"
const MOOD_SURPRISE := "surprise"
const MOOD_ANGRY := "angry"
const MOOD_EMBARRASSED := "embarrassed"

const MOOD_SAD := "sad"
const MOOD_SERIOUS := "serious"
const EXPRESSION_PATH := "res://assets/sprites/windbell/faces/%s_%s.png"
const BATTLE_POSES_PATH := "res://assets/sprites/windbell/battle/%s.tres"
const FOE_POSES_PATH := "res://assets/sprites/windbell/battle/%s.png"
const VALID_MOODS: Array[String] = [
	MOOD_NEUTRAL,
	MOOD_HAPPY,
	MOOD_SWEAT,
	MOOD_SURPRISE,
	MOOD_ANGRY,
	MOOD_EMBARRASSED,
	MOOD_SAD,
	MOOD_SERIOUS,
]

const VALID_EFFECT_TYPES: Array[String] = [
	EFFECT_HANDOVER,
	EFFECT_ADD_ITEM,
	EFFECT_ADD_GOLD,
	EFFECT_UNLOCK_BOOK,
	EFFECT_UNLOCK_CODEX,
	EFFECT_UNLOCK_SKIT,
	EFFECT_ADD_MAP_PROGRESS,
	EFFECT_RECOVER_PARTY,
	EFFECT_JOIN_PARTY,
	EFFECT_SET_FLAG,
	EFFECT_TOAST,
]

const COLLISION_LAYER_WORLD_SOLID := 1

const DIRECTION_UP := "up"
const DIRECTION_DOWN := "down"
const DIRECTION_LEFT := "left"
const DIRECTION_RIGHT := "right"
const WIND_DIRECTIONS := [DIRECTION_UP, DIRECTION_RIGHT, DIRECTION_DOWN, DIRECTION_LEFT]
const FACING_VECTORS := {
	DIRECTION_UP: Vector2.UP, DIRECTION_DOWN: Vector2.DOWN,
	DIRECTION_LEFT: Vector2.LEFT, DIRECTION_RIGHT: Vector2.RIGHT,
}

const INDICATOR_NEW_PATH := "res://assets/sprites/props/indicator_new.png"
const INDICATOR_DONE_PATH := "res://assets/sprites/props/indicator_done.png"
const DEFAULT_PORTRAIT_PATH := "res://assets/sprites/portraits/narrator.png"

enum BattleAction { ATTACK, SKILL, DEFEND, ITEM, ESCAPE }
enum BattleOutcome { ACTIVE, VICTORY, DEFEAT, ESCAPED }

const TARGET_SINGLE_ENEMY := "single_enemy"
const TARGET_ALL_ENEMIES := "all_enemies"
const TARGET_SINGLE_ALLY := "single_ally"
const TARGET_ALL_ALLIES := "all_allies"
const HEAL_HP := "heal_hp"
const HEAL_SP := "heal_sp"

enum BattleMenu { COMMAND, SKILL, ITEM, TARGET, RESOLVING, RESULT }

const ACTION_BOOST_DEC := "battle_boost_dec"
const ACTION_BOOST_INC := "battle_boost_inc"

const BATTLE_COMMANDS: Array[BattleAction] = [
	BattleAction.ATTACK, BattleAction.SKILL, BattleAction.ITEM, BattleAction.DEFEND, BattleAction.ESCAPE,
]
const COMMAND_NAMES: Array[String] = ["攻击", "技能", "防御", "道具", "撤退"]
const BATTLE_TAGS := {
	"bow": "弓", "shield": "盾", "staff": "杖", "dagger": "匕", "sword": "剑", "axe": "斧",
	"wind": "风", "fire": "火", "ice": "冰", "lightning": "雷", "leaf": "叶", "light": "光", "dark": "暗",
}

const FOE_GUARD := "guard"
const FOE_MEND := "mend"
const FOE_RALLY := "rally"
const FOE_ASSISTS := {FOE_GUARD: "代挡", FOE_MEND: "疗伤", FOE_RALLY: "助威"}

const TRAIT_EMBERS := "embers"
const EX_BP := 3
const TALENT_DRAW := "draw"
const TALENT_FOCUS := "focus"
const TALENT_TRAIL := "trail"
const TALENT_EMBER := "ember"
const TALENT_SIMMER := "simmer"
const TALENT_WALL := "wall"
const TALENT_RESCUE := "rescue"

const TEMPER_PATHS := {
	"bow": [["legacy", "传承", "击倒红记目标时转移标记"], ["pursuit", "追风", "首次破盾回复 2 SP"]],
	"shield": [["furnace", "炉心", "留火上限 +1"], ["refuge", "庇护", "代挡减伤提高至 50%"]],
	"staff": [["pursuit", "明心", "首次破盾回复 2 SP"], ["patience", "蓄势", "首次攻击已破防目标得 1 BP"]],
	"dagger": [["pursuit", "顺手", "首次破盾回复 2 SP"], ["patience", "趁虚", "首次攻击已破防目标得 1 BP"]],
	"sword": [["pursuit", "破阵", "首次破盾回复 2 SP"], ["patience", "乘胜", "首次攻击已破防目标得 1 BP"]],
	"axe": [["pursuit", "振声", "首次破盾回复 2 SP"], ["patience", "重锤", "首次攻击已破防目标得 1 BP"]],
}
