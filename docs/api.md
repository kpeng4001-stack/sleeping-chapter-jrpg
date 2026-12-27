# 公共 API 索引

[调用边界和返回约定](architecture.md#21-分层依赖规则) · [变更流程](standards.md#31-运行与排错)

本页由 `python3 -B tools/validation/api.py --write` 生成。先检查调用方与兼容性，再更新并审查差异。签名覆盖下列模块的顶层公开字段、方法、构造函数和信号。枚举和常量见 [GameConstants](../scripts/core/constants.gd)。

## 调用前检查

- 公开字段供外部读取。按 ID 查询单条配置时，先检查返回的字典是否为空。查询结果可修改，原表只读。
- 游戏状态通过 GameState 方法修改。预览用 `GameState.get_interactable_summary` 或 `GameState.shop_quote`。`GameState.resolve_path_action` 成功即登记使用并扣除所需物品，对话结束后才结算奖励。
- `GameState.begin_battle` 可能返回 `null`。只有 `GameState.finish_battle` 返回 `true` 才表示本次结算有效。
- `SaveSystem.read_slot` 先检查 `status`，`SaveSystem.write_slot` 检查返回的 `Error`。旧档与异常路径见[存档回归](../tests/integration/test_saves.gd)。
- 业务代码直接引用单例的公开成员。跨层通知使用 [EventBus 信号表](architecture.md#31-eventbusautoloadevent_busgd全量信号清单)。

## [DataManager](../autoload/data_manager.gd)

```gdscript
func get_battle_setup(encounter_id: String, party: Array[String]) -> Dictionary
func get_book(book_id: String) -> Dictionary
func get_character(char_id: String) -> Dictionary
func get_codex_entry(codex_id: String) -> Dictionary
func get_dialogue(dialogue_id: String) -> Dictionary
func get_encounter(encounter_id: String) -> Dictionary
func get_enemy(enemy_id: String) -> Dictionary
func get_initial_party_ids() -> Array[String]
func get_interactable(interactable_id: String) -> Dictionary
func get_interactables_in_room(room_id: String) -> Array[Dictionary]
func get_item(item_id: String) -> Dictionary
func get_npc(npc_id: String) -> Dictionary
func get_path_action(action_id: String) -> Dictionary
func get_portrait_texture(portrait_key: String, mood: String = GameConstants.MOOD_NEUTRAL) -> Texture2D
func get_room(room_id: String) -> Dictionary
func get_shop(keeper: String) -> Dictionary
func get_skill(skill_id: String) -> Dictionary
func get_skit(skit_id: String) -> Dictionary
func load_sprite_frames(path: String) -> SpriteFrames
func load_texture(path: String) -> Texture2D
func reload_all() -> void
var audio: Dictionary
var battle_rules: Dictionary
var books: Dictionary
var characters: Dictionary
var codex_entries: Dictionary
var dialogues: Dictionary
var encounters: Dictionary
var enemies: Dictionary
var interactables: Dictionary
var items: Dictionary
var journey: Dictionary
var npcs: Dictionary
var path_actions: Dictionary
var rooms: Dictionary
var shops: Dictionary
var skills: Dictionary
var skits: Dictionary
var town: TownSchedule
```

## [GameState](../autoload/game_state.gd)

```gdscript
func accept_commission(id: String) -> bool
func apply_actions_batch(actions: Array) -> void
func at_commission_board() -> bool
func begin_battle(encounter_id: String, battle_seed: int) -> BattleEngine
func bestiary_entry(id: String) -> Dictionary
func can_player_move() -> bool
func capture_save(position: Vector2, facing: String) -> Dictionary
func claim_commission(id: String) -> bool
func commission_day() -> int
func consume_item(item_id: String, qty: int = 1) -> bool
func current_encounter(encounter_id: String) -> Dictionary
func day_minute() -> int
func defeat_fee() -> int
func encounter_ready(encounter_id: String) -> bool
func equip(item_id: String, wearer_id: String, second: bool = false) -> bool
func equipment_preview(actor: String, item_id: String, second: bool = false) -> Dictionary
func equipped_item(actor: String, slot: String, second: bool = false) -> String
func equipped_stats(actor: String) -> Dictionary
func evaluate_condition(condition: Dictionary, interactable_id: String) -> bool
func finish_battle(battle: BattleEngine) -> bool
func forge_pairs(keeper: String) -> Array[Dictionary]
func from_save_dict(data: Dictionary) -> void
func get_battle_setup(encounter_id: String) -> Dictionary
func get_explored_count_in_room(room_id: String) -> int
func get_follower_id() -> String
func get_inspect_count(interactable_id: String) -> int
func get_interactable_summary(interactable_id: String) -> Dictionary
func get_item_count(item_id: String) -> int
func get_leader_id() -> String
func get_party_path_actions() -> Array[Dictionary]
func get_region_progress(region_id: String) -> int
func get_unwatched_skits() -> Array[String]
func has_explored(interactable_id: String) -> bool
func has_flag(flag_name: String) -> bool
func is_commission_contact(id: String) -> bool
func item_info(id: String) -> Dictionary
func journey_progress() -> Dictionary
func mark_skit_watched(skit_id: String) -> void
func open_commissions(id: String) -> bool
func progression(actor: String, additional_exp: int = 0) -> Dictionary
func quest_log(board: bool = false) -> Dictionary
func record_default_inspection(interactable_id: String) -> void
func reset_new_game() -> void
func resolve_default_interaction(interactable_id: String) -> Dictionary
func resolve_path_action(interactable_id: String, action_id: String) -> Dictionary
func room_guidance() -> Dictionary
func room_hint() -> String
func set_current_room(room_id: String) -> void
func set_flag(flag_name: String, value: bool = true) -> void
func set_study(actor: String, ranks: Dictionary, worn: Array, selections: Dictionary = {}) -> bool
func set_ui_mode(mode: GameConstants.UIMode) -> void
func shop_entries(keeper: String, action: GameConstants.ShopAction) -> Array[String]
func shop_open(id: String) -> bool
func shop_quote(keeper: String, item_id: String, action: GameConstants.ShopAction) -> Dictionary
func study_plan(actor: String) -> Dictionary
func switch_temper(item_id: String) -> bool
func to_save_dict() -> Dictionary
func track_quest(id: String) -> bool
func tracked_goal() -> String
func trade(keeper: String, item_id: String, action: GameConstants.ShopAction, wake_index: int = 0) -> bool
func transfer_forge(keeper: String, quote: Dictionary) -> bool
func turn_wind_dial(dial_id: String) -> bool
func wake_label(index: int) -> String
func wind_direction(dial_id: String) -> int
var current_room_id: String
var equipped: Dictionary
var flags: Dictionary
var gold: int
var inspect_counts: Dictionary
var inventory: Dictionary
var known_weaknesses: Dictionary
var party_exp: int
var party_ids: Array[String]
var path_action_used: Dictionary
var played_seconds: float
var player_facing: String
var player_position: Array
var region_progress: Dictionary
var secondary: Array[String]
var training: Dictionary
var ui_mode: GameConstants.UIMode
var unlocked_books: Array[String]
var unlocked_codex: Array[String]
var unlocked_skits: Array[String]
var vitals: Dictionary
var watched_skits: Array[String]
var world_minutes: float
```

## [EventBus](../autoload/event_bus.gd)

```gdscript
signal audio_menu_requested()
signal battle_finished(battle: BattleEngine)
signal battle_music_changed(encounter_id: String)
signal battle_requested(encounter_id: String)
signal commission_changed()
signal dialogue_finished(meta: Dictionary)
signal dialogue_id_requested(dialogue_id: String)
signal dialogue_requested(payload: Dictionary)
signal dialogue_started()
signal footstep()
signal interaction_target_changed(target_info: Dictionary)
signal item_received(id: String, quantity: int)
signal journal_toggle_requested(default_tab: int)
signal load_slot_requested(slot: int)
signal new_journey_requested()
signal party_leveled(changes: Array[Dictionary])
signal path_action_menu_closed()
signal path_action_menu_requested(target_info: Dictionary)
signal room_loaded(room_id: String)
signal room_transition_requested(target_room: String, target_spawn: String)
signal save_completed(slot: int)
signal save_menu_requested(loading: bool)
signal save_slot_requested(slot: int)
signal sfx_requested(sfx_key: String, volume_db: float)
signal shop_transaction_completed()
signal skit_play_requested(skit_id: String)
signal stage_motion(targets: Dictionary)
signal state_changed()
signal toast_requested(message: String, accent_type: String)
signal town_minute_changed(minute: int)
```

## [CommissionBoard](../scripts/core/commission_board.gd)

```gdscript
func _init(rules: Dictionary) -> void
func accept(id: String, day: int) -> bool
func claim(id: String, day: int, inventory: Dictionary, take: Callable) -> int
func entries(day: int, inventory: Dictionary, board: bool) -> Dictionary
func followups(issuer: String, day: int) -> Array[String]
func inspection_job(target: String) -> String
func record(kind: String, target: String) -> void
func restore(data: Variant, day: int) -> void
func snapshot(day: int) -> Dictionary
static func valid(data: Variant) -> bool
```

## [HeroGrowth](../scripts/core/hero_growth.gd)

```gdscript
static func cost(hero: Dictionary, skill: Dictionary, rank: int, rules: Dictionary) -> int
static func courses(hero: Dictionary, skills: Dictionary) -> Array
static func plan(hero: Dictionary, skills: Dictionary, rules: Dictionary, growth: Dictionary, source: Dictionary) -> Dictionary
static func prerequisite(hero: Dictionary, id: String) -> String
static func progress(hero: Dictionary, rules: Dictionary, exp_total: int, flags: Dictionary) -> Dictionary
static func upgraded(skill: Dictionary, rank: int, rules: Dictionary, alternate: bool = false) -> Dictionary
```

## [QuestLog](../scripts/core/quest_log.gd)

```gdscript
static func entries(story: Dictionary, quests: Dictionary, flags: Dictionary, inventory: Dictionary, characters: Dictionary) -> Dictionary
static func tale_index(quest: Dictionary, flags: Dictionary) -> int
static func trial_matches(step: Dictionary, region: String, feats: Array, source: String) -> bool
static func weapon_entry(item: Dictionary, count: int, ready: bool) -> Dictionary
```

## [Reforge](../scripts/core/reforge.gd)

```gdscript
static func base(item: Dictionary, row: Dictionary) -> int
static func quote(item: Dictionary, row: Dictionary, free: bool) -> Dictionary
static func stage(rules: Array, region: String) -> Dictionary
static func target(rules: Array, crafts: Array, local: String) -> Dictionary
```

## [RegionTables](../scripts/core/region_tables.gd)

```gdscript
func add_shard(region: String, table: String, document: Variant) -> String
var sections: Dictionary
```

## [TownSchedule](../scripts/core/town_schedule.gd)

```gdscript
func _init(config: Dictionary, rooms: Dictionary, shops: Dictionary) -> void
func address(id: String) -> String
func applies(room: String) -> bool
func hours(id: String) -> String
func households() -> Dictionary
func keeper(room: String) -> String
func period(id: String, minute: int) -> Dictionary
func periods(id: String) -> Array
func placement(id: String) -> Dictionary
func residents() -> Array
func sky(minute: int) -> Dictionary
func speed(id: String) -> float
func visit(door_or_room: String, minute: int) -> Dictionary
func visitors(room: String) -> Array[Dictionary]
static func clock(minute: int) -> String
var indoor_tint: float
var night_light_gain: float
var rate: float
var start_minute: int
var wake_times: Array[int]
```

## [BattleEngine](../scripts/battle/logic/battle_engine.gd)

```gdscript
func _init(source: Dictionary, battle_seed: int, fixed_damage: bool = false) -> void
func act(action: GameConstants.BattleAction, target: int = -1, id: String = "", boost: int = 0) -> Dictionary
func current_actor() -> int
func enemy_intent(slot: int) -> String
func enemy_step() -> Dictionary
func escape_chance() -> float
func next_order() -> Array[int]
func result() -> Dictionary
func shield_preview(slot: int, id: String = "", boost: int = 0) -> Dictionary
func skill_info(id: String) -> Dictionary
func turn_order() -> Array[int]
func unit(slot: int) -> Dictionary
var opening_reveal: String
var outcome: GameConstants.BattleOutcome
var round_number: int
```

## [SaveSystem](../scripts/systems/save_system.gd)

```gdscript
func _init(directory: String = GameConstants.SAVE_DIRECTORY, legacy_directory: String = "") -> void
func read_slot(slot: int) -> Dictionary
func slots() -> Array[Dictionary]
func write_slot(slot: int, snapshot: Dictionary) -> Error
```

## [SfxPlayer](../scripts/systems/sfx_player.gd)

```gdscript
func configure(config: Dictionary, room: String, path: String = GameConstants.AUDIO_SETTINGS_PATH) -> void
func play_sfx(sfx_key: String, volume_db: float = -4.0) -> void
func save_levels() -> Error
func set_level(channel: String, value: int) -> void
var ambience: AudioLayer
var levels: Dictionary
var music: AudioLayer
```
