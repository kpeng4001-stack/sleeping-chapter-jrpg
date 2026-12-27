# 《风信旅团》技术架构与模块接口（Architecture）

> **定位**：AI 与开发者阅读和扩展代码时的“单一技术事实来源（SSOT）”。  
> **引擎与渲染**：Godot 4.8（`GL Compatibility`）｜主窗口 `1080×960`（`canvas_items` + `keep`）｜传统 2.5D 像素逻辑视口 `540×480`（`SubViewportContainer.stretch_shrink = 2` + `NEAREST` + `snap_2d`，`32×32` 2.5D 图块 + `32×48` 四向 6 帧角色规范 + `Player/Camera2D` 平滑大卷轴）｜UI 高清层 `CanvasLayer(layer=10)`。
> **角色资源**　六位伙伴的地图图集每方向有六格，人物约 `32×48`，在 `64×64` 透明画布内对齐脚底。走、跑各按八拍播放。25 位具名 NPC 中，麦穗镇 20 人按[日程](market/life.md)活动，响铃牧场 4 人在各自的工作点附近踱步，24 人都按实际位移选择行走帧，米娅在红烟堡守闸。见[角色图集](windbell/README.md)。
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
│   ├── data_manager.gd            # 启动时加载全局表和地域表、资源缓存、InputMap 兜底
│   └── game_state.gd              # 唯一状态写口、条件解析、批量副作用、存档序列化
├── scripts/
│   ├── core/constants.gd          # GameConstants：枚举、动作名、效果类型、碰撞层、常量唯一收口
│   ├── core/region_tables.gd     # 地域分片结构、归属和重复 ID 检查
│   ├── core/quest_log.gd          # 主线和支线的目标与进度
│   ├── core/commission_board.gd   # 日常轮换、连续委托和领奖记录
│   ├── core/hero_growth.gd        # 等级、技艺点和研习前置条件
│   ├── core/town_schedule.gd      # 营业时间与居民行程查询
│   ├── main.gd                    # 根节点编排：渲染初始化、开场/进镇演出、统一输入模态仲裁
│   ├── world/                     # 像素世界层（WorldMap, Player, Follower, Interactable, MapPortal, TownPatrol, FieldEnemy, FieldGait, MapGeometry）
│   ├── ui/                        # 1080×960 高清 UI 层（HudOverlay, DialogueBox / BridgeSurvey, PathActionMenu, BookReaderUI, TownGuide, ShopMenu, SaveMenu, AudioMenu）
│   ├── battle/                    # BattleUI / BattleCast / BattlePoses / BattleMotion / BattleFootwork / BattleWarning / BattleInk / CommandFeedback 表现
│   │   └── logic/                 # BattleEngine / BattleUnit 纯战斗规则
│   └── systems/                   # 运行时子系统（SfxPlayer 混音与 AudioLayer 循环播放；SaveSystem 存档读写、TravelPreferences 文字与移动偏好）
├── scenes/
│   ├── main.tscn                  # 主入口场景
│   ├── world/world_map.tscn       # 通用房间容器（TileMapLayer + Entities + Portals）
│   ├── entities/                  # player.tscn, follower.tscn, interactable.tscn, portal.tscn
│   ├── ui/                        # hud_overlay.tscn, dialogue_box.tscn, path_action_menu.tscn, book_reader_ui.tscn
│   └── battle/                    # 战斗场景与独立像素战场
├── data/                          # 15 张全局表 + 3 张按地域合并的表 + 资产清单
├── assets/
│   ├── shaders/                   # 世界与手账着色器
│   ├── themes/jrpg_theme.tres     # 统一 UI 主题资源（禁止代码内 StyleBoxFlat.new）
│   ├── tilesets/                  # 麦穗镇室外图集和 TileSet
│   ├── third_party/               # Cainos、LPC 图块与物件
│   ├── sprites/                   # windbell/, market/, chimes/, portraits/, props/, enemies/, effects/, ui/
│   └── audio/                     # bgm/, ambience/, sfx/
├── map_editor/                    # 独立地图编辑场景、画布与文件接口
├── tests/                         # test_runner.tscn + test_runner.gd（完整 SceneTree + Autoload 自动化测试）
└── tools/
    ├── map_file.py                # 地图草稿校验、局部写回和地域副本导出
    ├── check.sh                   # 一键门禁（静态校验 + Godot Import + 自动化测试）
    ├── validate_project.py        # 零注释、零硬编码、JSON Schema/外键、场景路径静态检查
    ├── validation/                # 层间依赖、API 索引和数据契约
    ├── run_tests.py               # 逐项核对 Python 用例声明和执行结果
    ├── tests/                     # 静态检查与门禁的 Python 回归
    └── art/                       # 素材导入与清单维护
```

---

## 2. 单向数据流与场景树层级

### 2.1 分层依赖规则

[公共 API 索引](api.md)按模块列出方法、信号和公开字段。下表列的是代码可以引用谁，图中箭头表示数据和事件流向。各层可引用本层。新功能先放进负责该规则的目录，目录内可以再按功能分子目录。

| 模块 | 可以依赖 | 职责 |
| --- | --- | --- |
| `scripts/core/` | Godot 基础类型 | 常量、无场景纯规则，如日程查询 |
| `scripts/battle/logic/` | core | 只处理战斗快照与显式种子，禁止读单例、时钟、输入或场景 |
| `autoload/event_bus.gd` | core、战斗逻辑类型 | 声明信号，事件参数有类型 |
| `autoload/data_manager.gd` | core | 加载与冻结数据、缓存资源、补键位 |
| `autoload/game_state.gd` | core、战斗逻辑、DataManager、EventBus | 唯一状态写口，提交前复核，提交后通知 |
| `scripts/systems/` | core、EventBus | 存档读写、音效等基础服务 |
| `scripts/world/`、`scripts/ui/`、`scripts/battle/` 表现层 | core、三个单例，战斗表现还可引用战斗逻辑 | 三层彼此通过 EventBus 通信。场景分别在 `scenes/world/` 与 `scenes/entities/`、`scenes/ui/`、`scenes/battle/` |
| `scripts/main.gd`、`scenes/main.tscn` | 全部运行期模块 | 组装模块，编排场景、全局输入与存档 |
| [地图编辑器](map_editor.md) `map_editor/` | core、三个单例、world、editor_io | 独立场景用 `WorldMap.build_layout` 绘制可写副本，正式 `load_room` 仍负责取表、切换当前房间和发送加载通知。游戏模块禁止反向引用编辑器 |
| `map_editor/editor_io.gd` | DataManager | 独立的文件接口，负责版本摘要、临时草稿、调用 Python 校验与保存、成功后刷新配置 |
| `tests/unit/`、`tests/integration/` | 全部模块 | 规则测试与真实场景测试，运行时代码不得反向引用 |

**接口调用约定**

- 业务代码直接引用单例上声明的成员。禁止用字符串调用单例方法、按根节点路径取单例，或通过局部别名修改共享容器。
- 通过 [DataManager 查询](#32-datamanagerautoloaddata_managergd)取得可修改的配置副本。缓存的纹理和动画资源只读。
- 区分预览与提交。`shop_quote` 只报价，`trade` 再校验并提交，失败返回 `false`。`resolve_path_action` 是执行入口，成功时已扣消耗品并登记使用，对话结束才结算奖励。预览用 `get_interactable_summary`。
- 普通交付用[`has_item` 条件和 `handover` 动作](data_schema.md)。可交付时重新显示交互提示。`GameState` 在对话结束时复核前置、未完成和物品数量，扣物、登记与奖励共用一次批量通知。背包、开关和调查次数沿用 v5 字段，旧档无需迁移。
- `begin_battle` 拒绝请求时返回 `null`。结算仅接受当前已结束的实例，`finish_battle` 返回 `false` 时不得发奖。存档由 Main 协调，`write_slot` 返回 `Error`，读档先检查 `status`。
- 通知只表达已经发生的变化。批量操作结束合并一次 `state_changed`，监听方刷新投影。外部不改字典、不调用单例的下划线私有方法。新增信号同时明确发射方、监听方、触发时机和重复处理策略。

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

### 2.2 主场景树（`scenes/main.tscn`）
```text
Main (scripts/main.gd)
├── SfxPlayer (scripts/systems/sfx_player.gd, 音乐和环境声各 2 路交叉淡化，短音效共 6 路)
├── WorldViewportContainer (SubViewportContainer, NEAREST, stretch_shrink=2)
│   └── WorldViewport (SubViewport, 540×480, snap_2d=true)
│       └── WorldMap (scripts/world/world_map.gd)
│           ├── WorldModulate (CanvasModulate) / Backdrop (ColorRect)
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
│               ├── CloudShadowOverlay (ColorRect, z=20)
│               ├── LightsLayer (Node2D, 动态 PointLight2D)
│               └── AmbienceParticles (CPUParticles2D, z=22, 浮尘/微风花瓣)
└── UILayer (CanvasLayer, layer=10)
    └── UIRoot (Control, 1080×960, theme=assets/themes/jrpg_theme.tres)
        ├── HudOverlay
        ├── DialogueBox
        ├── PathActionMenu
        ├── BookReaderUI
        ├── BattleUI（Field/View 像素战场、Actors、指令与结算）
        ├── TownGuide（镇内导览、居民行踪与街坊人家）
        ├── ShopMenu（交易与休整）
        ├── SaveMenu（继续旅程、槽位卡片、二次确认）
        └── AudioMenu（系统设置与音量）
```

---

### 2.3 界面动效的边界

[AtlasMotion](../scripts/ui/atlas_motion.gd) 是手账和通用菜单内部的 `Node2D` 绘制节点，按需挂在控件下，复用同一节点。它不参与容器排版或鼠标命中。`PartyPanel` 先调用 `GameState.equip` 或 `set_study`，状态刷新完成且返回成功后，才在新控件上播放确认反馈。

[BookLeaf](../scripts/ui/book_leaf.gd) 只服务双页书架。换书时按需在禁用输入的 `SubViewport` 中绘制旧跨页及新纸背面，单次更新后直接使用视口纹理。沿中缝分条投影，不回读屏幕，不单独维护书目、页码或输入状态。标签、档案与导览使用各自的书签或高光。

战斗单独使用 [CommandFeedback](../scripts/battle/command_feedback.gd) 画指令和蓄力。`BattleEngine` 仍负责即时结算。[BattleMotion](../scripts/battle/battle_motion.gd) 按目标的命中序号将 `effects` 分组，同段并行。`BattleUI` 每帧只推进一个动作时钟。[BattleFootwork](../scripts/battle/battle_footwork.gd) 根据武器、施法风格或敌招安排步法、出手帧与命中时间。弓的离弦帧与弹道共用飞行时间。[BattleWarning](../scripts/battle/battle_warning.gd) 从首段伤害记录取得实际目标，首击时收起。掉帧时依次补齐跨过的命中，`BattleCast.displayed_unit` 用本段 HP、盾数覆盖展示快照，动作完毕后恢复权威读数。[BattleInk](../scripts/battle/battle_ink.gd) 绘制弹道和命中特效。`BattleCast.impact(hits)` 只通知 `BattleUI` 更新显示，不能再扣资源、发奖或推进回合。时间与中断规则见[界面规范](ui_ux_spec.md#41-操作与动画时序)。

## 3. Autoload 与核心模块契约

### 3.1 `EventBus`（`autoload/event_bus.gd`）全量信号清单

| 信号 | 参数 | 发射方 | 监听方 |
| :--- | :--- | :--- | :--- |
| `dialogue_requested` | `(payload: Dictionary)` | `Main`, `Interactable`, `PathActionMenu` | `DialogueBox`, `WorldMap`, `SfxPlayer` |
| `battle_requested` | `(encounter_id: String)` | `FieldEnemy` | `Main` |
| `battle_finished` | `(battle: BattleEngine)` | `BattleUI` | `Main` |
| `dialogue_id_requested` | `(dialogue_id: String)` | `MapPortal` | `Main` |
| `stage_motion` | `(targets: Dictionary)` | `DialogueBox` | `WorldMap` |
| `dialogue_started` | `()` | `DialogueBox` | `HudOverlay`, `SfxPlayer` |
| `dialogue_finished` | `(meta: Dictionary)` | `DialogueBox` | `HudOverlay`, `WorldMap`, `Main`, `SfxPlayer` |
| `path_action_menu_requested` | `(target_info: Dictionary)` | `Main` | `PathActionMenu`, `HudOverlay`, `SfxPlayer` |
| `path_action_menu_closed` | `()` | `PathActionMenu` | `HudOverlay` |
| `interaction_target_changed` | `(target_info: Dictionary)` | `Player` | `HudOverlay`, `SfxPlayer` |
| `room_transition_requested` | `(target_room: String, target_spawn: String)` | `MapPortal` | `Main` |
| `room_loaded` | `(room_id: String)` | `WorldMap` | `Main`, `HudOverlay`, `SfxPlayer` |
| `item_received` | `(id: String, quantity: int)` | `GameState` | `HudOverlay`, `SfxPlayer` |
| `party_leveled` | `(changes: Array[Dictionary])` | `GameState` | `HudOverlay` |
| `toast_requested` | `(message: String, accent_type: String)` | `GameState`, `Main`, `MapPortal`, `ShopMenu` | `HudOverlay`, `SfxPlayer` |
| `state_changed` | `()` | `GameState`（带重入保护） | `HudOverlay`, `BookReaderUI`, `Player`, `Interactable`, `WorldMap`, `FieldEnemy` |
| `journal_toggle_requested` | `(default_tab: int)` | `HudOverlay`, `GameState` | `BookReaderUI`, `SfxPlayer` |
| `skit_play_requested` | `(skit_id: String)` | `HudOverlay`, `BookReaderUI` | `Main` |
| `audio_menu_requested` | `()` | `AtlasIndex`, `BookReaderUI`, `HudOverlay`, `SaveMenu` | `Main` |
| `footstep` | `()` | `Player` | `SfxPlayer` |
| `battle_music_changed` | `(encounter_id: String)` | `Main` | `SfxPlayer`，空串表示结算成功 |
| `sfx_requested` | `(sfx_key: String, volume_db: float)` | `Main`, `GameState`, `DialogueBox`, `Prelude`, `Passbook`, `BridgeSurvey`, `BookReaderUI`, `AudioMenu`, `SaveMenu`, `BattleUI`, `BattleCast`, `BattleMotion` | `SfxPlayer` |
| `town_minute_changed` | `(minute: int)` | `GameState` | `WorldMap`, `HudOverlay` |
| `commission_changed` | `()` | `GameState` | `Main` 自动保存 |
| `shop_transaction_completed` | `()` | `GameState` | `Main` 自动保存 |
| `save_menu_requested` | `(loading: bool)` | `AtlasIndex`, `HudOverlay`, `BookReaderUI` | `Main` |
| `save_slot_requested` / `load_slot_requested` | `(slot: int)` | `SaveMenu` | `Main` |
| `new_journey_requested` | `()` | `SaveMenu` | `Main` |
| `save_completed` | `(slot: int)` | `Main` | `SfxPlayer` 只为手动存档播放提示，HUD 由 Main 更新 |

**对白中的制图**　[BridgeSurvey](../scripts/ui/bridge_survey.gd) 是 DialogueBox 的子控件。只有带 `bridge_survey` 的台词才展开地图，保持 `DIALOGUE`，沿用原站位和音乐。Main 优先把制图中的鼠标事件交给 DialogueBox，键盘继续走对白输入。选对后控件发出本地 `located` 信号，DialogueBox 保留地图两句。第二句读完后确认落笔，再次确认收图。笔迹动画可打断，不驱动剧情。选址和提示只在控件内存在，交印与战后存档仍由原流程处理。

**跨模块传参**　`dialogue_requested` 的 `payload` 使用 `lines`、可选 `choices` / `actions` 和 `meta`。剧情演出还可传 `staging` 与 `stage_offset`。Main 根据战后 `outro` 顺序设置 `meta.has_next_scene`，仅供对白框选择末页提示，缺省为假。`meta.type` 区分普通调查、地图指令、独立对白和小剧场，结束时原样送回。`dialogue_finished` 发出前已完成计数和副作用，监听者不要重复结算。`state_changed` 没有参数，监听者重新读取所需状态。

### 3.2 `DataManager`（`autoload/data_manager.gd`）
- 启动 `_ready()` 时执行 `_ensure_input_actions()`（补齐按键映射兜底）与 `reload_all()`（读取 `data/` 下 18 张运行期表）。
- `DATA_PATHS` 登记全局表，`REGION_DIRS` 登记地域目录。DataManager 读取文件，[RegionTables](../scripts/core/region_tables.gd) 逐片核对并合并房间、交互与对白。分片读入失败时报告路径并中止本次重载，保留原有数据。成功后再用完整房间表构造日程。
- 原表的字典和数组递归只读。[按 ID 查询](api.md#datamanager)统一用 `_copy_record` 返回深拷贝，记录缺失或类型错误时返回空字典。按房间查询交互物时，列表中的每条记录也是独立副本。
- 提供带缓存的资源加载器：`load_texture(path)`、`load_sprite_frames(path)`、`get_portrait_texture(portrait_key, mood)`。省略情绪时使用中性头像。简短键缺少对应表情时回退到该角色的头像，未知键使用旁白。显式 `res://` 路径直接加载，路径失效时报错并返回空值。

### 3.3 `GameState`（`autoload/game_state.gd`）
- [公开状态字段](api.md#gamestate)供其他模块读取。位置和朝向在采集存档时记录，实时坐标取自 Player。
- `journey_progress()` 按顺序查已发生的主线开关，返回当前里程碑、已完成 ID、目标和剧情物件副本。旧档按最远开关推导此前必经事件，不补写开关或重发物品。主线页一直显示主线目标。
- `quest_log()` 汇总主线、支线和委托进度。手账中 `track_quest(id)` 切换追踪，`tracked_goal()` 提供 HUD 和目录文字。完成后恢复房间路标，原有任务发奖路径保持独立。
- `CommissionBoard` 按世界日生成委托，保留进度和领奖记录。普通调查结束、战斗胜利、炼金成交时由 GameState 记账。告示牌对话或代办地图指令通过 `open_commissions` 进入手账专页。接取和结算复核来源、房间、班次和模式，交付先扣物，再记入铜币，完成后由 Main 自动存档。
- **关键方法**：
  - `can_player_move() -> bool`：仅当 `ui_mode == UIMode.EXPLORE` 时允许移动与触发传送门。
  - `resolve_default_interaction(interactable_id) -> Dictionary`：按顺序匹配 `default[]` 的 `condition`；无命中则回退末项。当前房间的班次若含 `remark`，短对白会替代整条记录，包括原有选项和奖励。家庭时段的闲谈不计入默认调查次数。
  - `TownSchedule` 负责根据住所和时间计算接待人、下次开门时刻和正常出勤时间。`MapPortal` 在进屋前检查接待人。回到街上的出口始终有效。
  - `resolve_path_action(interactable_id, action_id) -> Dictionary`：校验目标反应、幂等防重复（`used_key = "<id>::<action_id>"`）与 `cost_item` 扣除。
  - `apply_actions_batch(actions: Array)`：空数组直接返回。非空批次顺序执行副作用后合并发射一次 `EventBus.state_changed`，并通过 `_emitting_state_changed` 阻止递归重入风暴。
  - `to_save_dict()` / `from_save_dict(data)`：按 `GameConstants.SAVE_SCHEMA_VERSION` 写入版本。旧档缺少的第二饰品栏和研习记录按空值恢复，字段及迁移规则见[存档契约](data_schema.md#3-存档-json-结构)。

### 3.4 战斗核心（M3.1 已实现）

`BattleEngine` 和 `BattleUnit` 都继承 `RefCounted`，只维护单场状态。它们不读取 Autoload、不接触场景树和全局随机数。

1. 通过 `GameState.get_battle_setup(encounter_id)` 获取队伍与行囊快照。内部由 `DataManager.get_battle_setup(encounter_id, party)` 按顺序复制角色、编队、规则、技能和物品。无效编队或空队伍返回空字典，调用方应中止开战。
2. 调用 `BattleEngine.new(setup, battle_seed, fixed_damage=false)`。构造时再次隔离传入快照，角色继承上场 HP/SP，首次满值入场。我方在前、敌方在后，槽位从 0 起算，阵亡不重排。同类敌人的血量和护盾独立，已知弱点按种类共享。
3. `current_actor()` 返回当前槽位，结束后为 -1。`unit(slot)`、`turn_order()` 和 `next_order()` 返回独立快照。同速微调使用独立的回合种子。预测以当前状态为准，后续防御、破盾、击倒会改变顺序。
4. 角色任务进度由 HeroGrowth 根据已完成开关的连续前缀推导。GameState.set_study 可选传入 active、alternate、ex，逐一复核。战斗快照仅带已装备技能。EX 事件额外返回 line 和 awakened，BattleUI 播放 1.3 秒立绘再启动原有动作时钟。

   `shield_preview(slot, id, boost)` 只按已揭示弱点、借道、归途、五阶破甲、红记和铆钉估算削盾，假定目标能承受所有段数。非法目标、未装备招式与非攻击技能返回空字典。预览不抽随机数，也不写弱点记忆。EX 觉醒在出招时锁定。

   我方调用 `act(action, target=-1, id="", boost=0)`，指令见 `GameConstants.BattleAction`。单体目标填槽位，技能和物品填 ID，防御、撤退和全体技能无需指定目标。非法指令返回空字典，保留行动权和资源。`enemy_intent(slot)` 只返回本轮仍在队列的敌人待用技能 ID，无效槽位或没有待用技能时返回空串。预览不抽随机数，不写入存档。`enemy_step()` 共用这个选择结果，按实际行动次数循环技能，执行时才从存活队员中均匀选取单体目标。
5. 每次有效行动返回 `round / actor / action / id / boost / effects / outcome`。每段伤害单独记录目标、实扣 HP、弱点、暴击、是否刚破盾、剩余 HP 和盾。治疗事件返回实际回复量，鹰眼返回揭露的标签。队列耗尽自动进下一回合。
6. `result()` 返回编队 ID、回合、状态、单位快照、剩余行囊、已知弱点和奖励。仅胜利时逐敌累加 EXP、铜币并独立抽取掉落，重复读取不会重抽。掉落与剩余行囊分开。胜利、全灭、撤退均拒绝后续行动。

武器觉醒沿用战斗快照。GameState 将 +3 武器 ID 和已激活的词条交给 BattleUnit，后者仅记录佩戴者本场的行为。GameState 在胜利或普通调查完成时通过 QuestLog.trial_matches 校验地域、来源和当前步骤，按物品 ID 写入武器进度。任务展示和战斗预览只读。详见[武器 EX](weapon_ex.md)。

重铸由纯规则 Reforge 选取工艺、计算基础值和预览。GameState 校验签名、工坊所在房间、引火记录、已学工艺和材料，在 trade 内复算并一次结算，沿用交易自动存档。item_info 统一提供重铸后基础值，装备预览、炼金升品和战斗使用同一结果。

### 3.5 场景与结算（M3.2）

- `WorldMap` 从房间配置生成 `FieldEnemy`。玩家碰到明雷后，Main 调用 `GameState.begin_battle(id, seed)` 检查探索状态、当前房间和通关标志。成功时锁定唯一战斗实例，隐藏探索视口和 HUD，打开 BattleUI。原地图与玩家坐标保留。
- 每个编队成员由一个 `FieldGait` 显示。游荡时 `FieldEnemy` 把本次实际位移传给各成员，固定编队和撤退等待中的成员在原地做动作。明雷脚点、接触区和阴影独立于姿势偏移。离开自由探索时停止更新。
- 游荡编队由 WorldMap 在探索时推进 FieldEnemy 沿闭合路线移动。GameState.encounter_ready 检查固定编队的胜利开关或游荡编队的再次出现时间。开战仍核对当前房间和前置条件，战胜游荡怪时记录刷新时间、经验、铜币、掉落、战斗记忆和稀有编队进度，不写任务开关。稀有编队还须满足 `lure.wins`。GameState 在胜利结算时按来源编队计数，仅击败该稀有编队才清空其进度。离开原位 64 像素后才能在该处刷新，撤退后拉开同样的距离才恢复巡游。
- 游荡怪胜利时 BattleEngine 从快照中的持有量、品质和编队掉落表决定新物品与拆解数量。GameState 确认胜利后提交一次。`item_info` 在物品副本上计算品质加成，手账和实战共用，原始物品表保持只读。
- `BattleUI` 负责菜单、输入、回合队列、资源显示以及结算确认。`BattleCast` 负责战斗单位、鼠标选取、弱点高亮、动作与飘字。行动播放期间锁定指令，轮到敌方时自动执行。战斗引擎仍可独立模拟。
- 结算确认后，Main 将同一实例交还 `GameState.finish_battle`，只接受当前且已结束的实例。先撤销结算资格，再回写行囊、HP/SP 与弱点记忆。胜利累计队伍经验和铜币，合并掉落、登记见闻，固定编队写入通关开关。撤退保留明雷，必须离开再接触才会重战。存活队伍中的倒地成员战后恢复至 1 HP。
- 全灭时保留既有探索进度，消耗品照扣，按配表支付热茶费并清除体力快照以恢复满值。Main 加载指定房间与出生点。战斗胜利和任务经验入账时重算等级。实际升级才发出一次 `party_leveled`，携带各角色的 `id` 和升级前后成长快照 `before / after`。HUD 排队播放，隐藏时暂停，读档时随奖励提示清空。

### 成长、装备与手账

`HeroGrowth` 只做成长、前置和费用计算。`GameState.progression / study_plan` 读取结果，`set_study / equip` 校验分配和槽位后统一通知。`equipped_item` 查询指定栏位。`equipment_preview` 允许试穿未购买的商品，返回目标角色换装前后的属性、被替换的物品以及搭配变化，不兼容时返回空字典。商店、手账与开战共用同一套装备计算。`equipped_stats` 和试穿结果含铜徽速度，开战时速度和先手由 BattleUnit 一起应用一次。`training` 与 `secondary` 随 v6 保存。交印经验、送别和交信点数从剧情事实推导。

`AtlasIndex` 管目录，`PartyPanel` 管角色、装备部位与候选物，`StudyTree` 绘制 `study_paths` 并处理焦点。`Main` 用 `TravelPreferences` 加载 `user://travel.cfg` 中的默认移动和文字速度。声音通道另存，均独立于旅程槽位。计时回放与冒烟测试分开，见[回放说明](prologue_playtest.md)。

### 3.6 存档与恢复（M3.3）

- `Main` 持有可注入目录的 `SaveSystem`。启动时扫描四槽，有记录则打开启动菜单。首次建图早于 Main 订阅 `room_loaded`，不会写入自动槽。
- 切图到达、胜利和撤退完成后保存。全灭只在回城落点确定后保存一次。手动保存与自动保存共用 `GameState.capture_save()`，快照取自已结算状态和当前玩家位置。存档界面暂停计时并阻止移动。
- 使用 Godot 默认桌面目录时，项目改名后仅对新目录中主文件和备份都缺失的槽位检查原项目目录。旧档只读，保存和备份都写入当前目录。新目录已有的损坏记录仍会显示，不能用旧档静默替换。测试与回放的自定义目录默认隔离。
- `SaveSystem` 只负责版本、结构、大小校验与文件读写。临时文件写入后刷新并回读核对，保存上一份有效主文件为 `.bak`，再用同目录重命名替换主文件。主文件缺失或损坏时可回退备份，版本过高或不可访问时保护原档。
- 操作前重新读取所选槽并核对卡片快照。确认可读后由 `GameState.from_save_dict()` 迁移并清理引用，`WorldMap` 重建场景。待物理碰撞体就绪后恢复位置、朝向、跟随轨迹与镜头，非法位置保留房间默认出生点。恢复期间锁住输入并跳过自动保存，进镇演出按剧情开关继续。

---

### 3.7 遭遇剧情与装备（M3.4）

- `Main` 按当前房间的遭遇配置调度。战前对白结束写入开关后才允许开战。全灭保留开关，再挑战跳过守车。
- 每页开始按 `motion` 移动演出替身或切换取景，结束时一并释放绑定在替身上的补间。守车队列挂在明雷下，重战时按最后站位还原。首次破盾提示只记在当场 BattleUI。
- `WorldMap` 响应 `EventBus.dialogue_requested`，按 `staging` 临时切换镜头与角色精灵。真实碰撞体、跟随轨迹和存档坐标保持原位。`dialogue_finished` 先撤场，再由 `Main` 接下一段或进入战斗。
- 胜利结算后先自动保存。进图、读档和战斗返回时，若已胜利且尚未交印，接续改图和交印。最后一段的动作批次发放两件装备并写入开关，随后再次自动保存。
- `GameState.equip()` 校验行囊、队员和槽位。开战时按队员复制被动配置，战斗引擎只在本场记录触发次数与优先回合。弱点发现通过既有战后流程合并。

### 3.8 风道与关口（M4）

- `Interactable` 将风盘调查转给 `GameState.turn_wind_dial()`。状态层校验房间和输入模式，累加次数并检查风向组合。图层经 `EventBus.state_changed` 更新箭头、风粒子、干草与宝箱。落桥时 `WorldMap` 只擦除桥面覆盖的河道碰撞瓦片，再放置桥面精灵，其他河岸仍阻挡通行。
- 守卫只生成于遗迹。即使越过地形触发战斗请求，`GameState.current_encounter()` 也会核对落桥开关。已击败守卫的旧档进入遗迹时补开桥，驿道只接续交印。
- `Main._resume_room_story()` 在关口按房间配置接入分场 07。对白框内的 Passbook 独占翻面、地址选择、共同签字和标题输入，临时笔迹只在本场有效。标题结束确认后才应用完成动作。入场和完成各存一次，中断后可从开场续看，完成后回访保留自由移动。[第一章](regions/01_red_canyon_story.md)复用进房、胜利续演和自动保存。普通交互的动作若点亮主线步骤，则用章节标题展示并在对白完成后保存，不消耗普通调查次数。

## 4. 关键运行生命周期与物理/输入规则

### 4.1 统一输入仲裁（`scripts/main.gd::_unhandled_input`）
新旅程在 UIRoot 显示 `Prelude`，以 `PRELUDE` 独占按键。MemoryArt 按两倍像素比例绘制旧桥与菜单，童年站位只存在于控件。正常结束和确认跳过均由 Main 接阁楼，沿用苏醒开关。旧档直接恢复所在房间。

其余输入严格按以下模态优先级分发，未命中更高优先级才向下透传：
1. **系统设置（`UIMode.AUDIO`）**　探索、手账与空闲的存读档菜单可按 F6 打开，关闭前拦截其他界面的快捷键。
2. **镇内导览（`UIMode.TOWN_GUIDE`）**　在麦穗镇室外探索时按 M 打开，左右翻页，M 或 X 关闭。
3. **交易和休整（`UIMode.SHOP`）**　店员或客床完成默认对话后，Main 按 `interactable_id` 查表，ShopMenu 接管输入。
4. **存档（`UIMode.SAVE_MENU`）**：由 `SaveMenu` 独占输入。菜单关闭时，仅探索和手账可通过 F5/F9 进入。
5. **战斗（`UIMode.BATTLE`）**：独立接管战斗指令与 BP 蓄力输入。
6. **手账/书架（`UIMode.JOURNAL`）**：`open_journal` 合上手账，`cancel` 从候选物返回槽位或从内页返回目录。从手账进入存读档前会先关手账，退出存读档后回到探索。
7. **对话框（`UIMode.DIALOGUE`）**：透传给 `DialogueBox.handle_input(event)`（打字机跳过、翻页、选项上下与确认）。
8. **地图指令菜单（`UIMode.PATH_ACTION`）**：透传给 `PathActionMenu.handle_input(event)`。
9. **大地图探索（`UIMode.EXPLORE`）**：依次响应 `open_journal`、`open_skit`、`path_action`、`interact`；移动由 `Player._physics_process` 在 `can_player_move()` 为真时轮询 `Input.get_vector`。

`DataManager.get_shop` 返回深拷贝。`GameState.shop_entries` 生成多层货架、特色服务、炼金、强化或休整列表。炼金报价检查队伍等级和原件品质，成交后写入既有背包与品质记录。`GameState.shop_quote` 核对房间、货架、铜币、持有与装备状态。`GameState.trade` 在确认时重新报价，先核对全部材料和结果，再更新背包、铜币、弱点记忆、武器强化等级或生命与技能值，发出 `EventBus.shop_transaction_completed`。Main 复用原有自动存档流程。`GameState.switch_temper` 只在探索或手账中切换已装备的 +3 武器，失败时保持原状。武器特效由装备快照带入战斗。`GameState.forge_pairs` 在营业的锻炉所在房间列出同类异级配对。`transfer_forge` 只在商店模式复核报价并原子交换等级与 +3 锻法，成功后复用交易通知自动存档。

### 4.1.1 城镇时钟与移动

DataManager 读取时刻表并创建 `TownSchedule`，从房间和商店数据索引来访者与营业点。GameState 独占 `world_minutes`，仅探索推进，分钟变化时通过 `EventBus.town_minute_changed` 通知 WorldMap 与 HUD。休整提交时先更新时间、恢复体力，再复用自动存档流程。关闭交易和休整确认前不会推进时间。

WorldMap 切图时依据剧情离场条件组装候选居民，每分钟按班次调整在场名单和光照。`TownPatrol` 在物理帧驱动交互物、实体和感应区同步移动，读档及到岗时避让玩家。暂停菜单不消耗路线时间，读档依据当前班次重新定位，未保存临时避让造成的延迟。

### 4.2 物理碰撞层

[工程设置](../project.godot)定义层名。静态节点的碰撞层和掩码见[实体场景](../scenes/entities/)。动态创建的墙体使用 `GameConstants.COLLISION_LAYER_WORLD_SOLID`。

| 层 | 工程层名 | 掩码值 | 用途 |
| :---: | :--- | :---: | :--- |
| 1 | `world_solid` | `1` | 墙体瓦片、动态墙体和实心交互物 `SolidBody`，阻挡玩家移动 |
| 2 | `interactable` | `2` | `Interactable/InteractArea`，由 `Player/InteractSensor` 探测 |
| 3 | `player` | `4` | 玩家物理体，供传送门和明雷检测 |
| 4 | `portal` | `8` | `MapPortal` 切图区域 |

- **目标择优规则**：`Player._refresh_interact_target()` 对 `InteractSensor` 重叠区域按 `distance + (SOLID_TARGET_PRIORITY_BIAS if solid else 0)` 排序，优先锁定身前实体物件，避免地面非实心交互物抢占焦点。

### 4.3 房间加载与对话闭环
1. **切图闭环**：`Player` 踩入 `MapPortal` → 发射 `room_transition_requested(room, spawn)` → `Main` 调用 `world_map.call_deferred("load_room", ...)`（避免物理回调中改树） → `WorldMap` 清理动态节点、重绘三层 `TileMapLayer`、生成 `interactables/npcs/portals`、重置 `Player/Follower` 轨迹 → 更新 `GameState.current_room_id` → 发射 `room_loaded`。
2. **交互闭环**：`Interactable.interact()` → `GameState.resolve_default_interaction` → 发射 `dialogue_requested` → `DialogueBox` 进入 `UIMode.DIALOGUE` → 结束时恢复 `UIMode.EXPLORE` → 按 `meta.type` 自动记录 `record_default_inspection` 或 `mark_skit_watched` → 执行 `apply_actions_batch` → 发射 `dialogue_finished`。

---

## 5. 声音服务

`Main` 在初次建图后把只读音频表的深拷贝、当前房间和偏好文件路径传给 `SfxPlayer`。服务使用事件切换音轨，不读写 `GameState`。`AudioLayer` 只维护两路播放与淡化。`AudioMenu` 以 `UIMode.AUDIO` 独占输入，由 `Main` 接线到音量与保存接口，关闭后回到探索、原手账页面或存读档菜单。详见[配置、事件和复用](audio.md)。
