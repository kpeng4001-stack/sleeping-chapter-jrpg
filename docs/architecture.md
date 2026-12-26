# 《风信纪行：苍环大陆》技术架构与模块接口（Architecture）

> **定位**：AI 与开发者阅读和扩展代码时的“单一技术事实来源（SSOT）”。  
> **引擎与渲染**：Godot 4.8（`GL Compatibility`）｜主窗口 `1080×960`（`canvas_items` + `keep`）｜传统 2.5D 像素逻辑视口 `540×480`（`SubViewportContainer.stretch_shrink = 2` + `NEAREST` + `snap_2d`，`32×32` 2.5D 图块 + `32×48` 四向 6 帧角色规范 + `Player/Camera2D` 平滑大卷轴）｜UI 高清层 `CanvasLayer(layer=10)`。
> **角色资源**　六位伙伴的地图图集每方向有六格，人物约 `32×48`，在 `64×64` 透明画布内对齐脚底。走、跑各按八拍播放。24 位具名 NPC 中，麦穗镇 20 人按[日程](market/life.md)活动，响铃牧场 4 人使用四向待机。见[角色图集](windbell/README.md)。
>
> **维护规则**：新增 Autoload、核心脚本、`EventBus` 信号、输入模态或系统生命周期时，必须同步更新本文档。

---

## 1. 工程目录结构（真实布局）

```text
game1/
├── project.godot                  # 1080×960 窗口、Autoload、InputMap、Physics Layer、严格告警
├── AGENTS.md                      # AI 总入口与硬红线
├── autoload/                      # 全局单例（禁止同名 class_name）
│   ├── event_bus.gd               # 跨层解耦信号总线
│   ├── data_manager.gd            # 启动时加载 data/*.json、资源缓存、InputMap 兜底
│   └── game_state.gd              # 唯一状态写口、条件解析、批量副作用、存档序列化
├── scripts/
│   ├── core/constants.gd          # GameConstants：枚举、动作名、效果类型、碰撞层、常量唯一收口
│   ├── core/town_schedule.gd      # 营业时间与居民行程查询
│   ├── main.gd                    # 根节点编排：渲染初始化、开场/进镇演出、统一输入模态仲裁
│   ├── world/                     # 像素世界层（WorldMap, Player, Follower, Interactable, MapPortal, TownPatrol）
│   ├── ui/                        # 1080×960 高清 UI 层（HudOverlay, DialogueBox, PathActionMenu, BookReaderUI, TownGuide, ShopMenu, SaveMenu）
│   ├── battle/                    # BattleEngine / BattleUnit 纯逻辑 + BattleUI / BattleCast 表现
│   └── systems/                   # 运行时子系统（SfxPlayer 音效池；SaveSystem 存档读写）
├── scenes/
│   ├── main.tscn                  # 主入口场景
│   ├── world/world_map.tscn       # 通用房间容器（TileMapLayer + Entities + Portals）
│   ├── entities/                  # player.tscn, follower.tscn, interactable.tscn, portal.tscn
│   ├── ui/                        # hud_overlay.tscn, dialogue_box.tscn, path_action_menu.tscn, book_reader_ui.tscn
│   └── battle/                    # 战斗场景与独立像素战场
├── data/                          # 16 张运行期表 + 资产清单 + data/regions/（未来按地域拆分）
├── assets/
│   ├── themes/jrpg_theme.tres     # 统一 UI 主题资源（禁止代码内 StyleBoxFlat.new）
│   ├── third_party/               # Cainos、LPC 图块与物件
│   ├── sprites/                   # windbell/, market/, chimes/, portraits/, props/, enemies/, effects/, ui/, world25d/
│   ├── fonts/                     # 中文字体预留目录
│   └── audio/                     # bgm/, sfx/
├── tests/                         # test_runner.tscn + test_runner.gd（完整 SceneTree + Autoload 自动化测试）
└── tools/
    ├── check.sh                   # 一键门禁（静态校验 + Godot Import + 自动化测试）
    ├── validate_project.py        # 零注释、零硬编码、JSON Schema/外键、场景路径静态检查
    └── art/                       # 素材导入与清单维护
```

---

## 2. 单向数据流与场景树层级

### 2.1 分层依赖规则
```mermaid
flowchart LR
    C["scripts/core/constants.gd<br/>GameConstants"] --> DM["autoload/data_manager.gd<br/>只读配置 + 资源缓存"]
    DM --> GS["autoload/game_state.gd<br/>唯一状态写口 + 规则解析"]
    GS --> W["World 层<br/>WorldMap / Player / Interactable"]
    GS --> B["BattleUI 与 BattleEngine"]
    GS --> UI["UI 层<br/>HUD / Dialogue / PathAction / BookReader"]
    W <-->|"EventBus 信号"| UI
    B <-->|"EventBus 信号"| UI
```
- **禁止反向耦合**：`World` 不直接获取或操作 `UI` 节点；`UI` 不直接修改 `Player` 物理或写 `GameState` 内部字典/数组。
- **防御性拷贝**：`DataManager.get_*()` 返回配置前一律 `.duplicate(true)`，运行期禁止原地修改源配置。

### 2.2 主场景树（`scenes/main.tscn`）
```text
Main (scripts/main.gd)
├── SfxPlayer (scripts/systems/sfx_player.gd, 6 路 AudioStreamPlayer 池)
├── WorldViewportContainer (SubViewportContainer, NEAREST, stretch_shrink=2)
│   └── WorldViewport (SubViewport, 540×480, snap_2d=true)
│       └── WorldMap (scripts/world/world_map.gd)
│           └── MapRoot (Node2D, scale=(1,1))
│               ├── BackdropSprite (Sprite2D, z=-6, 可选底图模式)
│               ├── GroundLayer (TileMapLayer, 32×32 2.5D 地表/台阶/木桥/地板)
│               ├── WallLayer (TileMapLayer, 32×32 2.5D 断崖/溪流/围栏/树林边)
│               ├── CollisionBodies (Node2D, 建筑/树木 Y-Sort 底座碰撞)
│               ├── DecorBack (Node2D, z=-3, 广场星盘地砖/地毯)
│               ├── Portals (动态生成的 Portal_*)
│               ├── Entities (y_sort_enabled, Player+Camera2D+FootDust, Follower, 2.5D 建筑/树木/Obj_*/Npc_*)
│               ├── OverheadLayer (TileMapLayer, z=15)
│               ├── DecorFront (Node2D, z=18, 旋转风车叶片/彩旗)
│               └── AmbienceParticles (CPUParticles2D, z=22, 浮尘/微风花瓣)
└── UILayer (CanvasLayer, layer=10)
    └── UIRoot (Control, 1080×960, theme=assets/themes/jrpg_theme.tres)
        ├── HudOverlay
        ├── DialogueBox
        ├── PathActionMenu
        ├── BookReaderUI
        ├── BattleUI（Field/View 像素战场、Actors、指令与结算）
        ├── TownGuide（镇内导览与居民行踪）
        ├── ShopMenu（交易与休整）
        └── SaveMenu（继续旅程、槽位卡片、二次确认）
```

---

## 3. Autoload 与核心模块契约

### 3.1 `EventBus`（`autoload/event_bus.gd`）全量信号清单

| 信号 | 参数 | 发射方 | 监听方 |
| :--- | :--- | :--- | :--- |
| `dialogue_requested` | `(payload: Dictionary)` | `Main`, `Interactable`, `PathActionMenu` | `DialogueBox` |
| `battle_requested` | `(encounter_id: String)` | `FieldEnemy` | `Main` |
| `battle_finished` | `(battle: BattleEngine)` | `BattleUI` | `Main` |
| `dialogue_id_requested` | `(dialogue_id: String)` | `MapPortal` | `Main` |
| `dialogue_started` | `()` | `DialogueBox` | `HudOverlay` |
| `dialogue_finished` | `(meta: Dictionary)` | `DialogueBox` | `HudOverlay` |
| `path_action_menu_requested` | `(target_info: Dictionary)` | `Main` | `PathActionMenu`, `HudOverlay` |
| `path_action_menu_closed` | `()` | `PathActionMenu` | `HudOverlay` |
| `interaction_target_changed` | `(target_info: Dictionary)` | `Player` | `HudOverlay` |
| `room_transition_requested` | `(target_room: String, target_spawn: String)` | `MapPortal` | `Main` |
| `room_loaded` | `(room_id: String)` | `WorldMap` | `Main`, `HudOverlay` |
| `toast_requested` | `(message: String, accent_type: String)` | `GameState` | `HudOverlay` |
| `state_changed` | `()` | `GameState`（带重入保护） | `HudOverlay`, `BookReaderUI`, `Player`, `Interactable` |
| `journal_toggle_requested` | `(default_tab: int)` | `HudOverlay` | `BookReaderUI` |
| `skit_play_requested` | `(skit_id: String)` | `HudOverlay`, `BookReaderUI` | `Main` |
| `sfx_requested` | `(sfx_key: String, volume_db: float)` | `DialogueBox`, `BookReaderUI`, `Main` | `SfxPlayer` |
| `town_minute_changed` | `(minute: int)` | `GameState` | `WorldMap`, `HudOverlay` |
| `shop_transaction_completed` | `()` | `GameState` | `Main` 自动保存 |
| `save_menu_requested` | `(loading: bool)` | `HudOverlay`, `BookReaderUI` | `Main` |
| `save_slot_requested` / `load_slot_requested` | `(slot: int)` | `SaveMenu` | `Main` |
| `new_journey_requested` | `()` | `SaveMenu` | `Main` |
| `save_completed` | `(slot: int)` | `Main` | 写入成功通知 |

### 3.2 `DataManager`（`autoload/data_manager.gd`）
- 启动 `_ready()` 时执行 `_ensure_input_actions()`（补齐按键映射兜底）与 `reload_all()`（读取 `data/` 下 16 张运行期表）。
- 提供只读查询接口：`get_character`、`get_initial_party_ids`、`get_path_action`、`get_npc`、`get_room`、`get_interactable`、`get_interactables_in_room`、`get_dialogue`、`get_book`、`get_skit`、`get_codex_entry`、`get_item`、`get_skill`、`get_enemy`、`get_encounter`、`get_battle_setup`。
- 提供带缓存的资源加载器：`load_texture(path)`、`load_sprite_frames(path)`、`get_portrait_texture(portrait_key)`（支持传入简短 key 或 `res://` 路径，缺失自动回退至 `GameConstants.DEFAULT_PORTRAIT_PATH`）。

### 3.3 `GameState`（`autoload/game_state.gd`）
- **状态字段**：`current_room_id`、`ui_mode`、`party_ids`、`inspect_counts`、`path_action_used`、`flags`、`inventory`、`gold`、`region_progress`、`unlocked_books`、`unlocked_codex`、`unlocked_skits`、`watched_skits`、`vitals`、`party_exp`、`known_weaknesses`。
- **关键方法**：
  - `can_player_move() -> bool`：仅当 `ui_mode == UIMode.EXPLORE` 时允许移动与触发传送门。
  - `resolve_default_interaction(interactable_id) -> Dictionary`：按顺序匹配 `default[]` 的 `condition`；无命中则回退末项（尾句循环）。
  - `resolve_path_action(interactable_id, action_id) -> Dictionary`：校验目标反应、幂等防重复（`used_key = "<id>::<action_id>"`）与 `cost_item` 扣除。
  - `apply_actions_batch(actions: Array)`：顺序执行所有副作用后**仅合并发射一次** `EventBus.state_changed`，并通过 `_emitting_state_changed` 阻止递归重入风暴。
  - `to_save_dict()` / `from_save_dict(data)`：携带 `schema_version`（当前 `5`），读档时校验所有 ID 是否仍存在于 `DataManager`，自动过滤已删除的脏引用。

### 3.4 战斗核心（M3.1 已实现）

`BattleEngine` 和 `BattleUnit` 都继承 `RefCounted`，只维护单场状态。它们不读取 Autoload、不接触场景树和全局随机数。

1. 通过 `GameState.get_battle_setup(encounter_id)` 获取队伍与行囊快照。内部由 `DataManager.get_battle_setup(encounter_id, party)` 按顺序复制角色、编队、规则、技能和物品。无效编队或空队伍返回空字典，调用方应中止开战。
2. 调用 `BattleEngine.new(setup, battle_seed, fixed_damage=false)`。构造时再次隔离传入快照，角色继承上场 HP/SP，首次满值入场。我方在前、敌方在后，槽位从 0 起算，阵亡不重排。同类敌人的血量和护盾独立，已知弱点按种类共享。
3. `current_actor()` 返回当前槽位，结束后为 -1。`unit(slot)`、`turn_order()` 和 `next_order()` 返回独立快照。同速微调使用独立的回合种子。预测以当前状态为准，后续防御、破盾、击倒会改变顺序。
4. 我方调用 `act(action, target=-1, id="", boost=0)`，指令见 `GameConstants.BattleAction`。单体目标填槽位，技能和物品填 ID，防御、撤退和全体技能无需指定目标。非法指令返回空字典，保留行动权和资源。敌方调用 `enemy_step()`，按实际行动次数循环技能，单体目标从存活队员中均匀选取。
5. 每次有效行动返回 `round / actor / action / id / boost / effects / outcome`。每段伤害单独记录目标、实扣 HP、弱点、暴击、是否刚破盾、剩余 HP 和盾。治疗事件返回实际回复量，鹰眼返回揭露的标签。队列耗尽自动进下一回合。
6. `result()` 返回编队 ID、回合、状态、单位快照、剩余行囊、已知弱点和奖励。仅胜利时逐敌累加 EXP、金币并独立抽取掉落，重复读取不会重抽。掉落与剩余行囊分开。胜利、全灭、撤退均拒绝后续行动。

### 3.5 场景与结算（M3.2）

- `WorldMap` 从房间配置生成 `FieldEnemy`。玩家碰到明雷后，Main 调用 `GameState.begin_battle(id, seed)` 检查探索状态、当前房间和通关标志。成功时锁定唯一战斗实例，隐藏探索视口和 HUD，打开 BattleUI。原地图与玩家坐标保留。
- `BattleUI` 负责菜单、输入、回合队列、资源显示以及结算确认。`BattleCast` 负责战斗单位、鼠标选取、弱点高亮、动作与飘字。行动播放期间锁定指令，轮到敌方时自动执行。战斗引擎仍可独立模拟。
- 结算确认后，Main 将同一实例交还 `GameState.finish_battle`，只接受当前且已结束的实例。先撤销结算资格，再回写行囊、HP/SP 与弱点记忆。胜利累计队伍经验和铜币，合并掉落、登记见闻、写入通关开关。撤退保留明雷，必须离开再接触才会重战。存活队伍中的倒地成员战后恢复至 1 HP。
- 全灭时保留既有探索进度，消耗品照扣，按配表支付热茶费并清除体力快照以恢复满值。Main 加载指定房间与出生点。经验升级尚未接入。

### 3.6 存档与恢复（M3.3）

- `Main` 持有可注入目录的 `SaveSystem`。启动时扫描四槽，有记录则打开启动菜单。首次建图早于 Main 订阅 `room_loaded`，不会写入自动槽。
- 切图到达、胜利和撤退完成后保存。全灭只在回城落点确定后保存一次。手动保存与自动保存共用 `GameState.capture_save()`，快照取自已结算状态和当前玩家位置。存档界面暂停计时并阻止移动。
- `SaveSystem` 只负责版本、结构、大小校验与文件读写。临时文件写入后刷新并回读核对，保存上一份有效主文件为 `.bak`，再用同目录重命名替换主文件。主文件缺失或损坏时可回退备份，版本过高或不可访问时保护原档。
- 操作前重新读取所选槽并核对卡片快照。确认可读后由 `GameState.from_save_dict()` 迁移并清理引用，`WorldMap` 重建场景。待物理碰撞体就绪后恢复位置、朝向、跟随轨迹与镜头，非法位置保留房间默认出生点。恢复期间锁住输入并跳过自动保存，进镇演出按剧情开关继续。

---

### 3.7 遭遇剧情与装备（M3.4）

- `Main` 按当前房间的遭遇配置调度。战前对白结束写入开关后才允许开战。全灭保留开关，再挑战跳过守车。
- `WorldMap` 响应 `EventBus.dialogue_requested`，按 `staging` 临时切换镜头与角色精灵。真实碰撞体、跟随轨迹和存档坐标保持原位。`dialogue_finished` 先撤场，再由 `Main` 接下一段或进入战斗。
- 胜利结算后先自动保存。进图、读档和战斗返回时，若已胜利且尚未交印，接续改图和交印。最后一段的动作批次发放两件装备并写入开关，随后再次自动保存。
- `GameState.equip()` 校验行囊、队员和槽位。开战时按队员复制被动配置，战斗引擎只在本场记录触发次数与优先回合。弱点发现通过既有战后流程合并。

### 3.8 风道与关口（M4）

- `Interactable` 将风盘调查转给 `GameState.turn_wind_dial()`。状态层校验房间和输入模式，累加次数并检查风向组合。图层经 `EventBus.state_changed` 更新箭头、风粒子、干草与宝箱。落桥时 `WorldMap` 只擦除桥面覆盖的河道碰撞瓦片，再放置桥面精灵，其他河岸仍阻挡通行。
- 守卫只生成于遗迹。即使越过地形触发战斗请求，`GameState.current_encounter()` 也会核对落桥开关。已击败守卫的旧档进入遗迹时补开桥，驿道只接续交印。
- `Main._resume_room_story()` 在关口按房间配置接入分场 07。入场和完成各存一次，中断后可从开场续看，完成后回访保留自由移动。第一章地图尚未接入。

## 4. 关键运行生命周期与物理/输入规则

### 4.1 统一输入仲裁（`scripts/main.gd::_unhandled_input`）
输入严格按以下模态优先级分发，未命中更高优先级才向下透传：
1. **镇内导览（`UIMode.TOWN_GUIDE`）**　探索时按 M 打开，左右翻页，M 或 X 关闭。
2. **交易和休整（`UIMode.SHOP`）**　店员或客床完成默认对话后，Main 按 `interactable_id` 查表，ShopMenu 接管输入。
3. **存档（`UIMode.SAVE_MENU`）**：由 `SaveMenu` 独占输入。菜单关闭时，仅探索和手账可通过 F5/F9 进入。
4. **战斗（`UIMode.BATTLE`）**：独立接管战斗指令与 BP 蓄力输入。
5. **手账/书架（`UIMode.JOURNAL`）**：`open_journal` / `cancel` 关闭手账。
6. **对话框（`UIMode.DIALOGUE`）**：透传给 `DialogueBox.handle_input(event)`（打字机跳过、翻页、选项上下与确认）。
7. **地图指令菜单（`UIMode.PATH_ACTION`）**：透传给 `PathActionMenu.handle_input(event)`。
8. **大地图探索（`UIMode.EXPLORE`）**：依次响应 `open_journal`、`open_skit`、`path_action`、`interact`；移动由 `Player._physics_process` 在 `can_player_move()` 为真时轮询 `Input.get_vector`。

`DataManager.get_shop` 返回深拷贝。`GameState.shop_quote` 核对房间、货架、金币、持有与装备状态。`GameState.trade` 在确认时重新报价，更新背包、金币或生命与技能值，发出 `EventBus.shop_transaction_completed`。Main 复用原有自动存档流程，存档格式保持不变。

### 城镇时钟与移动

DataManager 读取时刻表并创建 `TownSchedule`，从房间和商店数据索引来访者与营业点。GameState 独占 `world_minutes`，仅探索推进，分钟变化时通过 `EventBus.town_minute_changed` 通知 WorldMap 与 HUD。休整提交时先更新时间、恢复体力，再复用自动存档流程。关闭交易和休整确认前不会推进时间。

WorldMap 切图时依据剧情离场条件组装候选居民，每分钟按班次调整在场名单和光照。`TownPatrol` 在物理帧驱动交互物、实体和感应区同步移动，读档及到岗时避让玩家。暂停菜单不消耗路线时间，读档依据当前班次重新定位，未保存临时避让造成的延迟。

### 4.2 物理碰撞层（`project.godot` & `GameConstants`）

| Layer 位 | 常量名 | 掩码值 | 用途 |
| :---: | :--- | :---: | :--- |
| Layer 1 | `COLLISION_LAYER_WORLD_SOLID` | `1` | 墙体瓦片与实心可交互物 `SolidBody` |
| Layer 2 | `COLLISION_LAYER_INTERACTABLE` | `2` | `Interactable/InteractArea`（由 `Player/InteractSensor` 探测） |
| Layer 3 | `COLLISION_LAYER_PLAYER` | `4` | `Player` 物理体 |
| Layer 4 | `COLLISION_LAYER_PORTAL` | `8` | `MapPortal` 切图区域 |

- **目标择优规则**：`Player._refresh_interact_target()` 对 `InteractSensor` 重叠区域按 `distance + (SOLID_TARGET_PRIORITY_BIAS if solid else 0)` 排序，优先锁定身前实体物件，避免地面非实心交互物抢占焦点。

### 4.3 房间加载与对话闭环
1. **切图闭环**：`Player` 踩入 `MapPortal` → 发射 `room_transition_requested(room, spawn)` → `Main` 调用 `world_map.call_deferred("load_room", ...)`（避免物理回调中改树） → `WorldMap` 清理动态节点、重绘三层 `TileMapLayer`、生成 `interactables/npcs/portals`、重置 `Player/Follower` 轨迹 → 更新 `GameState.current_room_id` → 发射 `room_loaded`。
2. **交互闭环**：`Interactable.interact()` → `GameState.resolve_default_interaction` → 发射 `dialogue_requested` → `DialogueBox` 进入 `UIMode.DIALOGUE` → 结束时恢复 `UIMode.EXPLORE` → 按 `meta.type` 自动记录 `record_default_inspection` 或 `mark_skit_watched` → 执行 `apply_actions_batch` → 发射 `dialogue_finished`。

---

## 5. 规划中的架构扩展（尚未实现，按阶段合入）

| 模块 | 规划位置 | 设计边界 |
| :--- | :--- | :--- |
| **音频管理器** | `autoload/audio_manager.gd`（待立项） | 管理 `BGM` 淡入淡出、`SFX` 池与对话打字音调，响应 `EventBus` 音频信号 |
