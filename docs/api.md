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
func get_battle_setup(encounter_id: String, party: Array[String], period: String = "day", pick: int = 0) -> Dictionary
func get_book(book_id: String) -> Dictionary
func get_character(char_id: String) -> Dictionary
func get_codex_entry(codex_id: String) -> Dictionary
func get_dialogue(dialogue_id: String) -> Dictionary
func get_encounter(encounter_id: String, period: String = "day", pick: int = 0) -> Dictionary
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
func load_tileset(path: String) -> TileSet
func prepare_visuals(paths: PackedStringArray) -> void
func reload_all() -> String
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
var story_steps: Dictionary
var town: TownSchedule
var tutorials: Dictionary
```

## [GameState](../autoload/game_state.gd)

```gdscript
func accept_commission(id: String) -> bool
func accessory_index(id: String) -> int
func apply_actions_batch(actions: Array) -> void
func at_commission_board() -> bool
func begin_battle(encounter_id: String, battle_seed: int) -> BattleEngine
func begin_journey() -> void
func bestiary_entry(id: String) -> Dictionary
func can_fast_travel(room_id: String) -> bool
func can_play_skit(id: String) -> bool
func can_player_move() -> bool
func capture_save(position: Vector2, facing: String) -> Dictionary
func claim_commission(id: String) -> bool
func combat_stats(actor: String) -> Dictionary
func commission_day() -> int
func consume_item(item_id: String, qty: int = 1) -> bool
func current_encounter(encounter_id: String) -> Dictionary
func day_minute() -> int
func defeat_fee() -> int
func departure_reminder(target_room: String) -> String
func dismiss_field_lesson(id: String) -> bool
func dual_resonance_unlocked() -> bool
func eat_meal(id: String, actor: String) -> bool
func encounter_ready(encounter_id: String) -> bool
func equip(item_id: String, wearer_id: String, index: Variant = 0) -> bool
func equipment_preview(actor: String, item_id: String, index: Variant = 0) -> Dictionary
func equipped_item(actor: String, slot: String, index: Variant = 0) -> String
func equipped_stats(actor: String) -> Dictionary
func evaluate_condition(condition: Dictionary, interactable_id: String) -> bool
func fast_travel_sites() -> Array[String]
func field_lesson() -> Dictionary
func finish_battle(battle: BattleEngine) -> bool
func finish_morning_step(id: String, target: String) -> bool
func forge_pairs(keeper: String) -> Array[Dictionary]
func from_save_dict(data: Dictionary, keep_menu: bool = false) -> void
func get_battle_setup(encounter_id: String) -> Dictionary
func get_explored_count_in_room(room_id: String) -> int
func get_follower_id() -> String
func get_follower_ids() -> Array[String]
func get_inspect_count(interactable_id: String) -> int
func get_interactable_summary(interactable_id: String) -> Dictionary
func get_item_count(item_id: String) -> int
func get_leader_id() -> String
func get_party_path_actions(interactable_id: String = "") -> Array[Dictionary]
func get_region_progress(region_id: String) -> int
func get_unwatched_skits() -> Array[String]
func has_explored(interactable_id: String) -> bool
func has_flag(flag_name: String) -> bool
func is_commission_contact(id: String) -> bool
func item_info(id: String) -> Dictionary
func join_party(actor_id: String) -> bool
func journey_progress() -> Dictionary
func lesson_index() -> Dictionary
func mark_skit_watched(skit_id: String) -> void
func meal_bonus(stat: String, minimum_minutes: int = 1) -> int
func meal_minutes(stat: String) -> int
func meal_preview(id: String, actor: String) -> Dictionary
func next_lesson_notice() -> String
func open_commissions(id: String) -> bool
func preferred_accessory_index(actor: String, item_id: String) -> int
func prefers_secondary(actor: String, item_id: String) -> bool
func progression(actor: String, additional_exp: int = 0) -> Dictionary
func quest_log(board: bool = false) -> Dictionary
func read_lesson(id: String, page: int) -> bool
func record_default_inspection(interactable_id: String) -> void
func reset_new_game() -> void
func resolve_default_interaction(interactable_id: String) -> Dictionary
func resolve_path_action(interactable_id: String, action_id: String) -> Dictionary
func room_guidance() -> Dictionary
func room_hint() -> String
func set_active_party(ids: Array[String]) -> bool
func set_current_room(room_id: String) -> void
func set_flag(flag_name: String, value: bool = true) -> void
func set_gamepad_mode(active: bool) -> void
func set_keepsake(actor: String, id: String) -> bool
func set_study(actor: String, ranks: Dictionary, worn: Array, selections: Dictionary = {}) -> bool
func set_ui_mode(mode: GameConstants.UIMode) -> void
func shop_entries(keeper: String, action: GameConstants.ShopAction) -> Array[String]
func shop_open(id: String) -> bool
func shop_quote(keeper: String, item_id: String, action: GameConstants.ShopAction, forge_target: int = 0) -> Dictionary
func story_flags() -> Dictionary
func study_plan(actor: String) -> Dictionary
func switch_temper(item_id: String) -> bool
func take_battle_lessons(engine: BattleEngine) -> Dictionary
func to_save_dict() -> Dictionary
func toggle_active_member(actor_id: String) -> bool
func track_quest(id: String) -> bool
func tracked_goal() -> String
func trade(keeper: String, item_id: String, action: GameConstants.ShopAction, wake_index: int = 0, forge_target: int = 0, wake_offset: int = 0) -> bool
func transfer_forge(keeper: String, quote: Dictionary) -> bool
func turn_wind_dial(dial_id: String) -> bool
func unspent_study_points() -> int
func visit_shop_page(keeper: String, action: GameConstants.ShopAction) -> void
func waiting_friend() -> Dictionary
func wake_label(index: int, offset: int = 0) -> String
func wind_direction(dial_id: String) -> int
var current_room_id: String
var equipped: Dictionary
var flags: Dictionary
var gamepad_mode: bool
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
var recruited_ids: Array[String]
var region_progress: Dictionary
var secondary: Array[String]
var training: Dictionary
var ui_mode: GameConstants.UIMode
var ui_revision: int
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
signal dialogue_started(payload: Dictionary)
signal footstep()
signal input_device_changed(gamepad: bool)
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
signal stage_cue(cue: Dictionary)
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

## [FieldStride](../scripts/core/field_stride.gd)

```gdscript
static func cycle(previous: float, distance: float, stride: float) -> float
static func frame(phase: float, count: int) -> int
static func landed(previous: float, current: float) -> bool
```

## [HeroGrowth](../scripts/core/hero_growth.gd)

```gdscript
static func combat_stats(stats: Dictionary, bonus: Dictionary, rules: Dictionary, meal_crit: int) -> Dictionary
static func cost(hero: Dictionary, skill: Dictionary, rank: int, rules: Dictionary) -> int
static func courses(hero: Dictionary, skills: Dictionary) -> Array
static func exp_to_level(rules: Dictionary, growth: Dictionary, target: int) -> int
static func plan(hero: Dictionary, skills: Dictionary, rules: Dictionary, growth: Dictionary, source: Dictionary) -> Dictionary
static func prerequisite(hero: Dictionary, id: String) -> String
static func progress(hero: Dictionary, rules: Dictionary, exp_total: int, flags: Dictionary, implied: Dictionary = {}) -> Dictionary
static func upgraded(skill: Dictionary, rank: int, rules: Dictionary, alternate: bool = false) -> Dictionary
```

## [InputPrompts](../scripts/core/input_prompts.gd)

```gdscript
static func bracket(action: String, gamepad: bool) -> String
static func key(action: String, gamepad: bool) -> String
```

## [InteractionRules](../scripts/core/interaction_rules.gd)

```gdscript
static func matches(condition: Dictionary, flags: Dictionary, inventory: Dictionary, count: int, explored: int, time_of_day: String) -> bool
static func valid_actions(actions: Variant, tables: Dictionary) -> bool
```

## [LessonBook](../scripts/core/lesson_book.gd)

```gdscript
func _init(catalog: Dictionary, steps: Dictionary = {}) -> void
func available_tip(id: String) -> bool
func discover(event: String) -> void
func entries() -> Array[String]
func first_notice() -> String
func fold(id: String) -> void
func restore(raw: Variant) -> void
func snapshot() -> Dictionary
func trails(room: String) -> Array[String]
func visit(id: String, page: int) -> bool
static func valid(id: String, entry: Variant) -> bool
```

## [MorningRoute](../scripts/core/morning_route.gd)

```gdscript
func _init(rules: Dictionary, id: String) -> void
func accepts(target: String, room: String) -> bool
func alone(id: String, entry: Dictionary) -> Dictionary
func attic_done(counts: Dictionary) -> int
func attic_goal(counts: Dictionary) -> String
func attic_hint(counts: Dictionary) -> String
func attic_next(counts: Dictionary) -> String
func here(room: String) -> bool
func lesson(room: Dictionary, counts: Dictionary = {}) -> Dictionary
func next_stage() -> String
func prompt(target: String, room: String) -> Dictionary
func stage() -> String
func step() -> Dictionary
static func valid(raw: Variant, rooms: Dictionary, objects: Dictionary, actors: Dictionary) -> bool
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

## [SaveRecord](../scripts/core/save_record.gd)

```gdscript
static func experience(data: Dictionary) -> int
static func integer(value: Variant, fallback: int = 0) -> int
static func party(data: Dictionary, characters: Dictionary, initial: Array[String]) -> Array[String]
static func played_seconds(data: Dictionary) -> int
static func write_protected(entry: Dictionary) -> bool
```

## [TownSchedule](../scripts/core/town_schedule.gd)

```gdscript
func _init(config: Dictionary, rooms: Dictionary, shops: Dictionary) -> void
func address(id: String) -> String
func applies(room: String) -> bool
func hours(id: String) -> String
func households() -> Dictionary
func keeper(room: String) -> String
func outdoors(room: String) -> bool
func period(id: String, minute: int) -> Dictionary
func periods(id: String) -> Array
func placement(id: String) -> Dictionary
func residents() -> Array
func sky(minute: float) -> Dictionary
func speed(id: String) -> float
func time_of_day(minute: int) -> String
func visit(door_or_room: String, minute: int) -> Dictionary
func visitors(room: String) -> Array[Dictionary]
func wake_minute(index: int, offset: int = 0) -> int
static func can_build(config: Dictionary, rooms: Dictionary) -> bool
static func clock(minute: int) -> String
var indoor_tint: float
var night_light_gain: float
var rate: float
var start_minute: int
var wake_times: Array[int]
```

## [MapGeometry](../scripts/world/map_geometry.gd)

```gdscript
static func fit_person(sprite: AnimatedSprite2D) -> void
static func pose(sprite: AnimatedSprite2D, direction: String, distance: float = 0.0, running: bool = false, phase: float = 0.0) -> float
static func vector(raw: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2
```

## [WorldMap](../scripts/world/world_map.gd)

```gdscript
@onready var ambience_particles: CPUParticles2D
@onready var backdrop_sprite: Sprite2D
@onready var cloud_shadow_overlay: ColorRect
@onready var collision_bodies: Node2D
@onready var decor_back_layer: Node2D
@onready var decor_front_layer: Node2D
@onready var entities_layer: Node2D
@onready var follower: Follower
@onready var ground_layer: TileMapLayer
@onready var lights_layer: Node2D
@onready var map_root: Node2D
@onready var overhead_layer: TileMapLayer
@onready var player: Player
@onready var portals_layer: Node2D
@onready var wall_layer: TileMapLayer
@onready var world_modulate: CanvasModulate
func build_layout(cfg: Dictionary, spawn_key: String) -> void
func landing_error(point: Vector2, check_enemies: bool) -> String
func load_room(room_id: String, spawn_key: String = GameConstants.DEFAULT_SPAWN_KEY) -> void
func restore_player(xy: Array, direction: String) -> bool
var shake_enabled: bool
```

## [BattleEngine](../scripts/battle/logic/battle_engine.gd)

```gdscript
func _init(source: Dictionary, battle_seed: int, fixed_damage: bool = false) -> void
func act(action: GameConstants.BattleAction, target: int = -1, id: String = "", boost: int = 0, supply: String = "") -> Dictionary
func current_actor() -> int
func enemy_intent(slot: int) -> String
func enemy_step() -> Dictionary
func escape_chance() -> float
func next_order() -> Array[int]
func recovery_preview(id: String, target: int, boost: int = 0) -> Dictionary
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

## [PreferenceFile](../scripts/systems/preference_file.gd)

```gdscript
func read(path: String, section: String) -> Dictionary
func write(values: Dictionary, changed: bool = true) -> Error
```

## [TravelPreferences](../scripts/systems/travel_preferences.gd)

```gdscript
func read(path: String) -> void
func set_fullscreen(enabled: bool) -> Error
func update(speed: int, run_mode: bool, full_mode: bool = false, shake_mode: bool = true) -> Error
var fullscreen: bool
var running: bool
var screen_shake: bool
var text_speed: int
```

## [AudioLayer](../scripts/systems/audio_layer.gd)

```gdscript
func position_seconds() -> float
func switch_to(id: String, library: Dictionary, seconds: float, offset: float = 0.0, pitch: float = 1.0, sync: bool = false) -> bool
static func read_stream(path: Variant) -> AudioStream
var current_id: String
var duck: float
var level: float
```

## [MusicDirector](../scripts/systems/music_director.gd)

```gdscript
func pressure(health: float, broken: bool) -> void
func progress(flags: Dictionary) -> void
func route(region: String, override: String, config: Dictionary, seconds: float) -> void
```

## [SfxPlayer](../scripts/systems/sfx_player.gd)

```gdscript
@onready var ambience: AudioLayer
@onready var music: MusicDirector
func configure(config: Dictionary, room: String, path: String = GameConstants.AUDIO_SETTINGS_PATH, minute: int = -1, on_title: bool = false) -> void
func drain() -> void
func enter_room(room: String, minute: int) -> void
func play_sfx(sfx_key: String, volume_db: float = -4.0) -> void
func save_levels(changed: bool = true) -> Error
func set_level(channel: String, value: int) -> void
func set_opening() -> void
func set_prelude(active: bool) -> void
var levels: Dictionary
```
