# 《风信旅团》技术架构与模块接口（Architecture）

> **定位**：AI 与开发者阅读和扩展代码时的“单一技术事实来源（SSOT）”。  
> **引擎与渲染**：Godot 4.8（`GL Compatibility`）｜主窗口 `1080×960`（`canvas_items` + `keep`）｜传统 2.5D 像素逻辑视口 `540×480`（`SubViewportContainer.stretch_shrink = 2` + `NEAREST` + `snap_2d`，`32×32` 2.5D 图块 + `40×60` 四向 16 帧角色规范 + `Player/Camera2D` 平滑大卷轴）｜UI 高清层 `CanvasLayer(layer=10)`。
> **角色资源**　17 位伙伴的地图图集每方向有 4 格待机、16 格走路、16 格跑步，人物约 `40×60`，在 `80×80` 透明画布内对齐脚底。人物在逻辑视口中按原生尺寸绘制。[FieldStride](../scripts/core/field_stride.gd) 让序幕与探索按位移选帧，脚步声在四分之一圈与四分之三圈时触发。26 位具名 NPC 中，麦穗镇 20 人按[日程](market/life.md)活动，响铃牧场 4 人在各自的工作点附近踱步，24 人都按实际位移选择行走帧，米娅在红烟堡守闸，诺亚在白雾温泉乡带路。见[角色图集](windbell/README.md)。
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
│   ├── core/field_stride.gd      # 循环进度、帧号与落脚判定
│   ├── core/region_tables.gd     # 地域分片结构、归属和重复 ID 检查
│   ├── core/quest_log.gd          # 主线和支线的目标与进度
│   ├── core/commission_board.gd   # 日常轮换、连续委托和领奖记录
│   ├── core/hero_growth.gd        # 等级、技艺点和研习前置条件
│   ├── core/town_schedule.gd      # 营业时间与居民行程查询
│   ├── main.gd                    # 根节点编排：渲染初始化、开场/进镇演出、统一输入模态仲裁
│   ├── world/                     # 像素世界层（WorldMap, RoomAssets, RoomScenery, Player, Follower, Interactable, MapPortal, TownPatrol, FieldEnemy, FieldGait, MapGeometry）
│   ├── ui/                        # 1080×960 高清 UI 层（HudOverlay, DialogueBox / BridgeSurvey / AtticExhibit, PathActionMenu, BookReaderUI, TownGuide, ShopMenu, SaveMenu, AudioMenu）
│   ├── battle/                    # BattleUI / BattleCast / BattlePoses / BattleMotion / BattleFootwork / BattleWarning / BattleInk / CommandFeedback 表现
│   │   └── logic/                 # BattleEngine / BattleUnit / BattlePartners 纯战斗规则
│   └── systems/                   # 运行时子系统（SfxPlayer 混音、MusicDirector 选曲与 AudioLayer 循环播放；SaveSystem 存档读写、TravelPreferences 文字与移动偏好）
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
│   ├── tilesets/                  # 绿野室外图集和 TileSet
│   ├── third_party/               # Cainos、LPC 图块与物件
│   ├── sprites/                   # windbell/, market/, chimes/, portraits/, props/, enemies/, effects/, ui/
│   └── audio/                     # bgm/, ambience/, sfx/
├── map_editor/                    # 独立地图编辑场景、画布与文件接口
├── tests/                         # test_runner.tscn + test_runner.gd（完整 SceneTree + Autoload 自动化测试）
└── tools/
    ├── map_file.py                # 地图草稿校验、局部写回和地域副本导出
    ├── frame_report.py            # 核对实机绘制次数并汇总逐帧耗时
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
- 行囊通过 `GameState.meal_preview` 读取封顶后的回复量，`eat_meal` 复核模式、队员和库存后一次提交。`meal_bonus(stat, minimum_minutes)` 取至少还能维持指定分钟数的最高加成，`meal_minutes(stat)` 查询当前最高值的剩余世界分钟。没有加成时都返回 0。角色面板和开战快照共用含料理加成的属性副本。暴击率增量随队员传入战斗，移速仅在探索时读取。战斗中使用物品只认 `battle_effect`。
- 区分预览与提交。`shop_quote` 只报价，`trade` 再校验并提交，失败返回 `false`。`resolve_path_action` 是执行入口，成功时已扣消耗品并登记使用，对话结束才结算奖励。预览用 `get_interactable_summary`。
- 普通交付用[`has_item` 条件和 `handover` 动作](data_schema.md)。可交付时重新显示交互提示。`GameState` 在对话结束时复核前置、未完成和物品数量，扣物、登记与奖励共用一次批量通知。背包、开关和调查次数沿用 v5 字段，旧档无需迁移。
- [InteractionRules](../scripts/core/interaction_rules.gd) 只读传入的开关、物品、次数、时段和注册表。条件不合法时返回假。`GameState` 传入 `items / books / skits / codex / regions`，整批复核动作字段、外键和交付奖励。战斗中、结算中和状态通知期间拒绝再次提交剧情动作。失败不改变状态。Python 沿嵌套分支执行同一组字段与外键检查。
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
├── SfxPlayer (scripts/systems/sfx_player.gd, 主曲、两条加奏与环境声各 2 路交叉淡化，短音效共 6 路)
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
        ├── BookReaderUI（含手账目录、旅途教学、状态与图鉴）
        ├── BattleUI（Field/View 像素战场、Actors、指令与结算）
        ├── TownGuide（镇内导览、居民行踪与街坊人家）
        ├── ShopMenu（交易与休整）
        ├── TitleScreen（标题、序幕重温与退出）
        ├── SaveMenu（继续旅程、槽位卡片、二次确认）
        ├── AudioMenu（系统设置与音量）
        ├── Prelude（开场时由 Main 挂入）
        └── ScreenCurtain（切图、读档与进出战斗的非阻塞过渡幕布，由 Main 挂入）
```

---

### 2.3 界面动效的边界

[MenuCommands](../scripts/ui/menu_commands.gd) 管理商店、手账、研习与教学的常驻按钮。按下时记录当前选择的版本，目标或确认步骤变化时作废。松开前复核版本、界面模式和按钮是否仍能接收操作。键盘和鼠标共用执行入口。动态条目随列表一起销毁。

[AtlasMotion](../scripts/ui/atlas_motion.gd) 是手账和通用菜单内部的 `Node2D` 绘制节点，按需挂在控件下，复用同一节点。它不参与容器排版或鼠标命中。`PartyPanel` 先调用 `GameState.equip` 或 `set_study`，状态刷新完成且返回成功后，才在新控件上播放确认反馈。

[BookLeaf](../scripts/ui/book_leaf.gd) 只服务双页书架。换书时按需在禁用输入的 `SubViewport` 中绘制旧跨页及新纸背面，单次更新后直接使用视口纹理。沿中缝分条投影，不回读屏幕，不单独维护书目、页码或输入状态。标签、档案与导览使用各自的书签或高光。

战斗单独使用 [CommandFeedback](../scripts/battle/command_feedback.gd) 画指令和蓄力。`BattleEngine` 仍负责即时结算。[BattleMotion](../scripts/battle/battle_motion.gd) 按目标的命中序号将 `effects` 分组，同段并行。`BattleUI` 每帧只推进一个动作时钟。[BattleFootwork](../scripts/battle/battle_footwork.gd) 根据武器、施法风格或敌招安排步法、出手帧与命中时间。弓的离弦帧与弹道共用飞行时间。双方按槽位错开呼吸，接入动作、受击时在 60 毫秒内淡出待机偏移，收招后用 180 毫秒恢复。守势和施法保留原脚点，飞行和腾跃时影子随离地高度收缩。[BattleWarning](../scripts/battle/battle_warning.gd) 从首段伤害记录取得实际目标，首击时收起。掉帧时依次补齐跨过的命中，`BattleCast.displayed_unit` 用本段 HP、盾数覆盖展示快照，动作完毕后恢复权威读数。[BattleInk](../scripts/battle/battle_ink.gd) 绘制弹道、主题字体破防字样与命中特效。[BattleCast](../scripts/battle/battle_cast.gd) 与 `BattleUI` 同步维护受击血条金色残影、名牌受击微震与可开关的战场冲击震动，不延长行动窗口。`BattleCast.impact(hits)` 只通知 `BattleUI` 更新显示，不能再扣资源、发奖或推进回合。时间与中断规则见[界面规范](ui_ux_spec.md#41-操作与动画时序)。

## 3. Autoload 与核心模块契约

### 3.1 `EventBus`（`autoload/event_bus.gd`）全量信号清单

| 信号 | 参数 | 发射方 | 监听方 |
| :--- | :--- | :--- | :--- |
| `dialogue_requested` | `(payload: Dictionary)` | `Main`, `Interactable`, `PathActionMenu` | `DialogueBox` |
| `battle_requested` | `(encounter_id: String)` | `FieldEnemy` | `Main` |
| `battle_finished` | `(battle: BattleEngine)` | `BattleUI` | `Main` |
| `dialogue_id_requested` | `(dialogue_id: String)` | `MapPortal` | `Main` |
| `stage_motion` | `(targets: Dictionary)` | `DialogueBox` | `WorldMap` |
| `stage_cue` | `(cue: Dictionary)` | `DialogueBox` | `WorldMap` |
| `dialogue_started` | `(payload: Dictionary)` | `DialogueBox` | `WorldMap`, `HudOverlay`, `SfxPlayer`, `Main` |
| `dialogue_finished` | `(meta: Dictionary)` | `DialogueBox` | `HudOverlay`, `WorldMap`, `Main`, `SfxPlayer` |
| `path_action_menu_requested` | `(target_info: Dictionary)` | `Main` | `PathActionMenu` |
| `path_action_menu_closed` | `()` | `PathActionMenu` | `HudOverlay` |
| `interaction_target_changed` | `(target_info: Dictionary)` | `Player` | `HudOverlay`, `SfxPlayer` |
| `room_transition_requested` | `(target_room: String, target_spawn: String)` | `MapPortal`, `TownGuide` | `Main` |
| `room_loaded` | `(room_id: String)` | `WorldMap` | `Main` |
| `item_received` | `(id: String, quantity: int)` | `GameState` | `HudOverlay`, `SfxPlayer` |
| `party_leveled` | `(changes: Array[Dictionary])` | `GameState` | `HudOverlay` |
| `toast_requested` | `(message: String, accent_type: String)` | `GameState`, `Main`, `MapPortal`, `ShopMenu` | `HudOverlay`, `SfxPlayer` |
| `state_changed` | `()` | `GameState`（带重入保护） | `HudOverlay`, `BookReaderUI`, `Player`, `Interactable`, `WorldMap`, `FieldEnemy`, `Main` |
| `journal_toggle_requested` | `(default_tab: int)` | `HudOverlay`, `GameState` | `BookReaderUI` |
| `skit_play_requested` | `(skit_id: String)` | `HudOverlay`, `BookReaderUI` | `Main` |
| `audio_menu_requested` | `()` | `AtlasIndex`, `BookReaderUI`, `HudOverlay`, `SaveMenu`, `TitleScreen` | `Main` |
| `footstep` | `()` | `Player` | `SfxPlayer` |
| `battle_music_changed` | `(encounter_id: String)` | `Main` | `SfxPlayer`，空串表示结算成功 |
| `sfx_requested` | `(sfx_key: String, volume_db: float)` | `Main`, `GameState`, `DialogueBox`, `DialogueLog`, `Prelude`, `Passbook`, `BridgeSurvey`, `AtticExhibit`, `AtlasIndex`, `BookReaderUI`, `PathActionMenu`, `AudioMenu`, `SaveMenu`, `BattleUI`, `BattleCast`, `BattleMotion`, `TitleScreen`, `TownGuide`, `TrailGuide`, `BattlePrimer` | `SfxPlayer` |
| `town_minute_changed` | `(minute: int)` | `GameState` | `WorldMap`, `HudOverlay`, `SfxPlayer` |
| `commission_changed` | `()` | `GameState` | `Main` 自动保存 |
| `shop_transaction_completed` | `()` | `GameState` | `Main` 自动保存 |
| `save_menu_requested` | `(loading: bool)` | `AtlasIndex`, `HudOverlay`, `BookReaderUI` | `Main` |
| `save_slot_requested` / `load_slot_requested` | `(slot: int)` | `SaveMenu` | `Main` |
| `new_journey_requested` | `()` | `SaveMenu` | `Main` |
| `save_completed` | `(slot: int)` | `Main` | `SfxPlayer` 只为手动存档播放提示，HUD 由 Main 更新 |
| `input_device_changed` | `(gamepad: bool)` | `GameState` | `HudOverlay`, `TitleScreen`, `DialogueBox`, `DialogueLog`, `BattleUI`, `AudioMenu`, `TownGuide`, `SaveMenu`, `ShopMenu`, `BookReaderUI`, `AtlasIndex`, `MemoryCaption`, `AtticExhibit` |

**探索点击**　Main 通过 WorldViewportContainer 的 gui_input 接收经过界面过滤的点击，换算为世界视口像素。Player 用画布变换核对当前目标的触发区和标记。居民的可点击范围从脚边触发区向上延伸至头顶标记，交谈距离不变。按住地面时逐帧计算方向，沿用键盘移动、碰撞和跟随。松开、失焦、切图、打开界面或键盘接管即停止鼠标引导。HudOverlay 用本地信号 `target_action_requested` 把操作与按下时的目标 ID 交给 Main。Main 核对当前模态、切图状态和玩家实际目标后，走与 Z、Tab 相同的入口。导览按钮的 `guide_requested` 与 M 共用开启逻辑。地图指令盘可见时 Main 隐藏 HUD，关闭后恢复当前目标提示。

**对白中的制图**　[BridgeSurvey](../scripts/ui/bridge_survey.gd) 是 DialogueBox 的子控件。只有带 `bridge_survey` 的台词才展开地图，保持 `DIALOGUE`，沿用原站位和音乐。Main 优先把制图中的鼠标事件交给 DialogueBox，键盘继续走对白输入。选对后控件发出本地 `located` 信号，DialogueBox 保留地图两句。第二句读完后确认落笔，再次确认收图。笔迹动画可打断，不驱动剧情。选址和提示只在控件内存在，交印与战后存档仍由原流程处理。

**跨模块传参**　`dialogue_requested` 的 `payload` 使用 `lines`、可选 `choices` / `actions` 和 `meta`。剧情演出还可传 `staging` 与 `stage_offset`。仅在探索时接收对白。有合条件的台词才进入对白模式并发出 `dialogue_started(payload)`，取景、出场与配乐只听这个通知。Main 根据战后 `outro` 顺序设置 `meta.has_next_scene`，仅供对白框选择末页提示，缺省为假。`meta.type` 区分普通调查、地图指令、独立对白和小剧场，结束时原样送回。常规调查在 `dialogue_finished` 发出前已完成计数和副作用，监听者不要重复结算。独行事件传入 `meta.morning` 与 `interactable_id`，由 Main 在结束时请求 GameState 核对步骤、地点和对象。只有核对通过的下一步才产生一次自动存档。`state_changed` 没有参数，监听者重新读取所需状态。

### 3.2 `DataManager`（`autoload/data_manager.gd`）
- 启动 `_ready()` 时执行 `_ensure_input_actions()`（补齐按键映射兜底）与 `reload_all()`（读取 `data/` 下 19 张运行期表）。
- `DATA_PATHS` 登记全局表，`REGION_DIRS` 登记地域目录。[RegionTables](../scripts/core/region_tables.gd) 逐片核对并合并房间、交互与对白。`reload_all()` 先检查根键、记录 ID、启动所需配置与日程引用，建好主线索引和日程后一次替换，返回空字符串。遇错返回出错文件和原因，旧表与索引原样保留。完整的字段、外键和资源检查仍由 Python 门禁执行。
- 首次加载失败时 `town` 为空。暂停场景树并以非零状态退出，跳过游戏、存档和地图编辑器会话初始化，图形环境同时显示需要检查的文件。运行中重载失败由调用方提示。
- `story_steps` 按主线先后建立只读索引，以开关名查章节标题与首访物件。重载时从 `journey` 重新生成。
- 原表的字典和数组递归只读。[按 ID 查询](api.md#datamanager)统一用 `_copy_record` 返回深拷贝，记录缺失或类型错误时返回空字典。按房间查询交互物时，列表中的每条记录也是独立副本。
- 提供带缓存的资源加载器：`load_texture(path)`、`load_sprite_frames(path)`、`load_tileset(path)`、`get_portrait_texture(portrait_key, mood)`。省略情绪时使用中性头像。简短键缺少对应表情时回退到该角色的头像，未知键使用旁白。显式 `res://` 路径直接加载，路径失效时报错并返回空值。
- [RoomScenery](../scripts/world/room_scenery.gd) 在离开装饰较多的正式地图时保留最多三份布景。暂存地形退出可见层并立即关闭墙体碰撞，静物、交互物和门离树并断开订阅。复用须匹配同一份冻结配置，重算时段、灯光、人物、战斗、交互状态和材质表现，标志还原时同步恢复原图与锚点。草稿、底图和风盘机关每次重建。世界退出时释放离树节点。
- `RoomAssets` 按当前地图的门选择最多四个候选房间，优先考虑有遭遇的出口和附近的门。只有一条出路且下个房间出口少时，多看一段。多出口地图每移动 192 个地图像素重新选门。只提取路径，不创建敌人、不改变日程、不发布到达事件。编辑器草稿与离场会丢弃待办。
- `DataManager.prepare_visuals` 替换候选清单，最多同时发出四个资源请求。每帧只回收已完成的后台工作，空闲后停止处理。切图、界面和战斗通过同一入口按需取图，抢先取用时接收原请求，避免同步重复加载。未命中时正常加载原文件，缺失文件沿用正式加载时的错误处理。候选变化时释放过期的预读引用，已用纹理、动画与地形图集沿用运行期缓存。退出时回收剩余请求。

### 3.3 `GameState`（`autoload/game_state.gd`）
- [公开状态字段](api.md#gamestate)供其他模块读取。位置和朝向在采集存档时记录，实时坐标取自 Player。
- `journey_progress()` 按顺序查已发生的主线开关，返回当前里程碑、已完成 ID、目标和剧情物件副本。旧档按最远开关推导此前必经事件，不补写开关或重发物品。恢复时以真正完成的最远步骤或已记录的必经首访为界。
- `GameState.story_flags()` 返回原始开关与推断结果合并后的副本。通行、敌人、委托、对白、研习入口与配乐都按恢复进度查询。存盘、任务经验、额外技艺点和旧图鉴的击杀推算仍取原始开关。缺失的首访次数至少恢复为一次。旧守卫战已胜但未交印时，缺失的守车前情留给战后对白回顾。主线页一直显示主线目标。
- `quest_log()` 汇总主线、支线和委托进度。手账中 `track_quest(id)` 切换追踪，`tracked_goal()` 提供 HUD 和目录文字。完成后恢复房间路标，原有任务发奖路径保持独立。
- [LessonBook](../scripts/core/lesson_book.gd) 只处理教学目录、提醒与书签，不读取场景或写盘。DataManager 读取可选教学表，坏记录逐条隔离。GameState 在进度变化、打开地图、读委托板、接单、进入商店功能页或战斗时登记相遇，返回只读内容与独立的进度快照。井边结伴后才开放请客及已得到的小剧场。装备与同伴两项齐备后才介绍转交。HUD 等探索恢复、奖励卡片播放完毕后合并通知。Main 仅从探索或普通手账接收 F1，委托板和其他模态保持原有独占顺序。
- [TrailGuide](../scripts/ui/trail_guide.gd) 与童年共用 TrailMark。GameState.field_lesson 按房间、地图目的地与调查次数筛选本步，独行时优先取本步的门、物件或井边同伴。HUD 在状态和模态切换后缓存目标坐标，显示期间才调用 Main 传入的投影函数，跟随镜头并在角色靠近时让开。离开房间或收起时只结束这一步，已读状态独立保存。点图解时 Main 把条目 ID 传给 BookReaderUI。Main 仅从探索或普通手账接收 F1，委托板和其他模态保持原有独占顺序。
- [BattlePrimer](../scripts/battle/battle_primer.gd) 由 BattleUI 管理。GameState.take_battle_lessons 只为活跃的战斗对象发放一次提示，独立于图文已读进度。BattleUI 在轮到我方时读取可见的盾值，在确认有效指令后计次。关闭指引不推进战斗，不改行动队列。
- [LessonReader](../scripts/ui/lesson_reader.gd) 作为 BookReaderUI 的独立页，编号 10。原先八个常规页签、图鉴页和状态页的序号不变。读到末页时调用 GameState 登记，点击、键盘与滚轮共用行选择。从手账详情按 F1 时，教学层独占输入，原页保留节点和滚动位置。X 或右键收起教学层，直接从探索进入时返回目录。关书和进入下次存档周期沿用原来的顺序。
- `CommissionBoard` 按世界日生成委托，保留进度和领奖记录。普通调查结束、战斗胜利、炼金成交时由 GameState 记账。告示牌对话或代办地图指令通过 `open_commissions` 进入手账专页。接取和结算复核来源、房间、班次和模式，交付先扣物，再记入铜币，完成后由 Main 自动存档。
- **关键方法**：
  - `can_player_move() -> bool`：仅当 `ui_mode == UIMode.EXPLORE` 时允许移动与触发传送门。
  - `resolve_default_interaction(interactable_id) -> Dictionary`：按顺序匹配 `default[]` 的 `condition`；无命中则回退末项。当前房间的班次若含 `remark`，短对白会替代整条记录，包括原有选项和奖励。家庭时段的闲谈不计入默认调查次数。
  - `TownSchedule` 负责根据住所和时间计算接待人、下次开门时刻和正常出勤时间。`MapPortal` 在进屋前检查接待人。回到街上的出口始终有效。
  - `resolve_path_action(interactable_id, action_id) -> Dictionary`：校验目标反应、幂等防重复（`used_key = "<id>::<action_id>"`）与 `cost_item` 扣除。
  - `apply_actions_batch(actions: Array)`：空数组直接返回。非空批次顺序执行副作用后合并发射一次 `EventBus.state_changed`，并通过 `_emitting_state_changed` 阻止递归重入风暴。
  - `to_save_dict()` / `from_save_dict(data)`：按 `GameConstants.SAVE_SCHEMA_VERSION` 写入版本。旧档缺少的第二饰品栏和研习记录按空值恢复，字段及迁移规则见[存档契约](data_schema.md#3-存档-json-结构)。

### 3.4 战斗核心（M3.1 已实现）

`BattleEngine`、`BattlePartners` 和 `BattleUnit` 都继承 `RefCounted`，只维护单场状态。它们不读取 Autoload、不接触场景树和全局随机数。

1. 通过 `GameState.get_battle_setup(encounter_id)` 获取队伍与行囊快照。内部由 `DataManager.get_battle_setup(encounter_id, party)` 按顺序复制角色、编队、规则、技能和物品。无效编队或空队伍返回空字典，调用方应中止开战。
2. 调用 `BattleEngine.new(setup, battle_seed, fixed_damage=false)`。`BattlePartners` 负责同伴的目标限制、行动联动和延迟投递。`act` 可选的第五个参数指定补给 ID，未投递时只预留。构造时再次隔离传入快照，角色继承上场 HP/SP，首次满值入场。我方在前、敌方在后，槽位从 0 起算，阵亡不重排。同类敌人的血量和护盾独立，已知弱点按种类共享。
3. `current_actor()` 返回当前槽位，结束后为 -1。`unit(slot)`、`turn_order()` 和 `next_order()` 返回独立快照。同速微调使用独立的回合种子。预测以当前状态为准，后续防御、破盾、击倒会改变顺序。
4. 角色任务进度由 HeroGrowth 根据已完成开关的连续前缀推导。GameState.set_study 可选传入 active、alternate、ex，逐一复核。战斗快照仅带已装备技能。EX 事件额外返回 line 和 awakened，BattleUI 播放 1.3 秒立绘再启动原有动作时钟。

   `shield_preview(slot, id, boost)` 只按已揭示弱点、借道、归途、五阶破甲、红记和铆钉估算削盾，假定目标能承受所有段数。非法目标、未装备招式与非攻击技能返回空字典。预览不抽随机数，也不写弱点记忆。EX 觉醒在出招时锁定。

   `recovery_preview(id, target, boost)` 校验技能、道具与目标，在存活队员副本上复用本次技能或补给的结算，不进入下一回合。返回 `gains`（按槽位记录实回 HP、增加的护盾，道具还包含实回 SP）、剩余留火 `heat`、每轮回春上限 `soup` 和轮数 `turns`。不计回合推进或其他角色延迟生效的行动。非法指令返回空字典。静态检查阻止战斗表现层自行索引回复倍率表。

   我方调用 `act(action, target=-1, id="", boost=0)`，指令见 `GameConstants.BattleAction`。单体目标填槽位，技能和物品填 ID，防御、撤退和全体技能无需指定目标。非法指令返回空字典，保留行动权和资源。`enemy_intent(slot)` 只返回本轮仍在队列的敌人待用技能 ID，无效槽位或没有待用技能时返回空串。预览不抽随机数，不写入存档。`enemy_step()` 共用这个选择结果，按实际行动次数循环技能，执行时才从存活队员中均匀选取单体目标。
5. 每次有效行动返回 `round / actor / action / id / boost / effects / outcome`。每段伤害单独记录目标、实扣 HP、弱点、暴击、是否刚破盾、剩余 HP 和盾。治疗事件返回实际回复量，鹰眼返回揭露的标签。队列耗尽自动进下一回合。
6. `result()` 返回编队 ID、回合、状态、单位快照、剩余行囊、已知弱点和奖励。仅胜利时逐敌累加 EXP、铜币并独立抽取掉落，重复读取不会重抽。掉落与剩余行囊分开。胜利、全灭、撤退均拒绝后续行动。

武器觉醒沿用战斗快照。GameState 将 +3 武器 ID 和已激活的词条交给 BattleUnit，后者仅记录佩戴者本场的行为。GameState 在胜利或普通调查完成时通过 QuestLog.trial_matches 校验地域、来源和当前步骤，按物品 ID 写入武器进度。任务展示和战斗预览只读。详见[武器 EX](weapon_ex.md)。

重铸由纯规则 Reforge 选取工艺、计算基础值和预览。GameState 校验签名、工坊所在房间、引火记录、已学工艺和材料，在 trade 内复算并一次结算，沿用交易自动存档。item_info 统一提供重铸后基础值，装备预览、炼金升品和战斗使用同一结果。

### 3.5 场景与结算（M3.2）

- `WorldMap` 从房间配置生成 `FieldEnemy`。收到进入信号时，先按双方当前碰撞形状复核接触，避免切图时沿用旧坐标触发战斗。接触有效后，Main 调用 `GameState.begin_battle(id, seed)` 检查探索状态、当前房间和通关标志。成功时锁定唯一战斗实例，隐藏探索视口和 HUD，打开 BattleUI。原地图与玩家坐标保留。
- 每组一至三只，共用接触区。每个编队成员由一个 `FieldGait` 显示。游荡时 `FieldEnemy` 把本次实际位移传给各成员，地面成员以实际步幅走完 32 帧，固定编队和撤退等待时按同一进度切入驻足动作。飞行动作按时间播放。明雷脚点、接触区和阴影独立于姿势偏移。离开自由探索时停止更新。
- 游荡编队由 WorldMap 在探索时推进 FieldEnemy 沿闭合路线移动。GameState.encounter_ready 检查固定编队的胜利开关或游荡编队的再次出现时间。开战仍核对当前房间和前置条件，战胜游荡怪时记录刷新时间、经验、铜币、掉落、战斗记忆和稀有编队进度，不写任务开关。稀有编队还须满足 `lure.wins`。GameState 在胜利结算时按来源编队计数，仅击败该稀有编队才清空其进度。离开原位 64 像素后才能在该处刷新，撤退后拉开同样的距离才恢复巡游。
- GameState 按巡逻点保存阵容序号。战胜后以战斗种子和地点 ID 初始化的独立随机数生成器等概率抽取其他序号，不消耗战斗随机数。同一时段里切图、撤退和读档保留阵容。DataManager 按时段和序号返回副本，地图显现和战斗快照共用该规则。换班时 FieldEnemy 隐去旧队，等玩家离开出生点后再显示新成员。战斗中保持开战时的成员，见闻按结算快照登记。
- 游荡怪胜利时 BattleEngine 从快照中的持有量、品质和编队掉落表决定新物品与拆解数量。GameState 确认胜利后提交一次。`item_info` 在物品副本上计算品质加成，手账和实战共用，原始物品表保持只读。
- `BattleUI` 负责菜单、输入、回合队列、资源显示以及结算确认。`BattleCast` 负责战斗单位、鼠标选取、弱点高亮、动作与飘字。行动播放期间锁定指令，轮到敌方时自动执行。战斗引擎仍可独立模拟。
- `BattleEngine` 按编队顺序查找能行动的协作怪。削盾预览和实际出手共用代挡判定，仅结算时消耗次数。助威在敌方命中时结算，疗伤在本次攻击全部结束后结算。
- 结算确认后，Main 将同一实例交还 `GameState.finish_battle`，只接受当前且已结束的实例。先撤销结算资格，再回写行囊、HP/SP 与弱点记忆。胜利累计队伍经验和铜币，合并掉落、登记见闻，固定编队写入通关开关。撤退保留明雷，必须离开再接触才会重战。存活队伍中的倒地成员战后恢复至 1 HP。
- 全灭时保留既有探索进度，消耗品照扣，按配表支付热茶费并清除体力快照以恢复满值。Main 加载指定房间与出生点。战斗胜利和任务经验入账时重算等级。实际升级才发出一次 `party_leveled`，携带各角色的 `id` 和升级前后成长快照 `before / after`。HUD 排队播放，隐藏时暂停，读档时随奖励提示清空。

### 成长、装备与手账

`HeroGrowth.progress` 随等级计算四项属性、战斗数值与 `healing_bonus`，研习预览和战斗治疗都在升阶后加这份智力增量和饰品治疗加成。`HeroGrowth.combat_stats` 由穿戴属性、饰品专长与料理暴击率计算九项能力。`GameState.combat_stats` 对非队员返回空字典。换装预览的 `combat_before / combat_after` 和开战快照使用同一公式。`set_keepsake` 只允许探索或手账中为在队角色选用自己的信物，空 ID 卸下，无变化或不合法返回 false。信物不改装备数值。开战以 `basic_element` 和 `keepsake_trait` 传递元素与特性，默认均为空。BattleEngine 在行动结算后、换回合前判定一次，触发时将特性 ID 写入事件 `keepsake`。每战次数只保存在参战者上。蓄雷通过 `charged` 独立预览和扣盾，可与归途叠加。

开战快照只带本组装备的未掉落次数 `gear_misses`。BattleEngine 按胜利时的背包和该次数抽取装备，尚未持有且未掉落时在战果返回剩余胜场 `gear_remaining`。GameState 仅在胜利确认时记录一次，入手后清除。

`HeroGrowth` 只做成长、前置和费用计算。`GameState.progression / study_plan` 读取结果，`set_study / equip` 校验分配和槽位后统一通知。`equipped_item` 查询指定栏位。饰品栏位下标为 0、1、2，兼容旧参数 false、true 对应前两栏。`accessory_index` 查询所在栏，非饰品或未装备返回 0。`preferred_accessory_index` 供商店试穿和行囊快捷装备共用，不要求已持有。饰品优先填空栏，满栏保留生效中的搭配，其余优先Ⅰ。已穿戴在目标角色身上的饰品沿用原栏。无效目标或非饰品返回 0。旧查询 `prefers_secondary` 仅在建议栏位为Ⅱ时返回 true。手动选栏仍由调用方指定。

`equipment_preview` 允许试穿未购买的商品，返回目标角色换装前后的属性、被替换的物品以及搭配变化，不兼容时返回空字典。返回值的 `actor` 标识目标角色。跨角色转交时，`source` 为原佩戴者的 `actor / before / after / replaced / pair / lost_pair`，按卸下转出物计算。同角色移栏或无人佩戴时 `source` 为空字典。预览只读，不写入存档。商店、手账与开战共用同一套装备计算。`equipped_stats` 和试穿结果含铜徽速度，开战时速度和先手由 BattleUnit 一起应用一次。`training`、`secondary`、`tertiary` 与 `keepsakes` 随 v6 保存。交印经验、送别和交信点数从剧情事实推导。

`AtlasIndex` 管目录，`PartyPanel` 管角色、装备部位与候选物，`StudyTree` 绘制 `study_paths` 并处理焦点。`Main` 用 `TravelPreferences` 加载 `user://travel.cfg` 中的默认移动、文字速度、全屏显示与画面震动偏好，并在 `DialogueBox` 中挂载 [DialogueLog](../scripts/ui/dialogue_log.gd) 维护最多 64 句的对白回看记录。声音通道另存，均独立于旅程槽位。计时和截图见[回放说明](prologue_playtest.md)。

两类设置各自持有 [PreferenceFile](../scripts/systems/preference_file.gd)。先 `read(path, section)` 绑定文件并读取指定段的布尔和有限数字，读取失败返回空字典。每次开新配置都从默认值开始。关闭设置时调用 `write(values, changed)`，值未变且无待重试的写入时跳过。向同目录临时文件写入并核对内容后替换。界面通过设置服务操作，`ConfigFile` 与文件读写遵循相同分层。

### 3.6 存档与恢复（M3.3）

- `Main` 持有可注入目录的 `SaveSystem`。启动时扫描四槽，先显示标题。可读取时默认选择继续，进入列表后才选槽。另开旅程前重新扫描，发现任一非空槽就须确认。首次建图早于 Main 订阅 `room_loaded`，不会写入自动槽。
- 切图到达、胜利和撤退完成后保存。全灭只在回城落点确定后保存一次。手动保存与自动保存共用 `GameState.capture_save()`，快照取自已结算状态和当前玩家位置。存档界面暂停计时并阻止移动。
- 使用 Godot 默认桌面目录时，项目改名后仅对新目录中主文件和备份都缺失的槽位检查原项目目录。旧档只读，保存和备份都写入当前目录。新目录已有的损坏记录仍会显示，不能用旧档静默替换。测试与回放的自定义目录默认隔离。
- [SaveRecord](../scripts/core/save_record.gd) 是纯规则。存档卡片和 `GameState` 共用版本对应的队伍经验、游玩时长与队员过滤。未知和重复角色不占位置，找不到任何有效成员时返回初始队伍的副本。整数读取遇到非有限值、小数或无法精确往返 JSON 的大数时返回调用方给出的默认值。
- `SaveSystem` 负责版本、结构、大小校验与文件读写。临时文件写入后刷新并回读核对，上一份有效主文件复制并校验后才替换 `.bak`，最后同目录重命名替换主文件。主文件缺失或损坏时可回退备份。高版本或不可访问的主档和备份都受保护。主档可读但备份受保护时返回 `READY` 和 `protected_backup: true`，可继续，不能写入。自动保存与手动保存共用保护规则。
- 操作前重新读取所选槽并核对卡片快照。确认可读后由 `GameState.from_save_dict()` 迁移并清理引用，`WorldMap` 重建场景。待物理碰撞体就绪后恢复位置、朝向、跟随轨迹与镜头，非法位置保留房间默认出生点并恢复原朝向。地图编辑器与运行时共用 `WorldMap.landing_error`，按当前布局的范围和玩家脚底形状排除墙体、实体、门区。编辑器新增落点还要避开怪物。存档可位于撤退时的接触区，仍须先离开才能再次触发。确认操作后存档菜单才会进入忙碌状态并请求读写。主场景读档用 `from_save_dict(data, true)` 从第一条状态通知开始保持菜单独占，物理恢复期间忽略重复读档并跳过自动保存，进镇演出按剧情开关继续。

---

### 3.7 遭遇剧情与装备（M3.4）

- `Main` 按当前房间的遭遇配置调度。战前对白结束写入开关后才允许开战。全灭保留开关，再挑战跳过守车。
- 每页开始按 `motion` 移动演出替身或切换取景，同页或移动中收到的最后一次转身指令在抵达时生效。下一次移动先结清上一次，撤场一并取消未完成的补间和转身。守车队列挂在明雷下，重战时按最后站位还原。首次破盾提示只记在当场 BattleUI。
- `WorldMap` 响应 `EventBus.dialogue_started`，按 `staging` 临时切换镜头与角色精灵。真实碰撞体、跟随轨迹和存档坐标保持原位。收到 `stage_cue` 的 `show_variant` 时，只在场内预览该物件的替代贴图。撤场时按已结算的开关刷新，重放不提前改进度。`dialogue_finished` 先撤场，再由 `Main` 接下一段或进入战斗。
- 胜利结算后先自动保存。守卫已败而新桥未补绘时，在遗迹或驿道接续改图。改图结束保存后，玩家自行回麦穗镇。镇上的到达事件触发借印，读完借据所在的整场对白才发放两件装备、写入开关并再次自动保存。
- `GameState.equip()` 校验行囊、队员和槽位。开战时按队员复制被动配置，战斗引擎只在本场记录触发次数与优先回合。弱点发现通过既有战后流程合并。

### 3.8 风道与关口（M4）

- `Interactable` 将风盘调查转给 `GameState.turn_wind_dial()`。状态层校验房间和输入模式，累加次数并检查风向组合。图层经 `EventBus.state_changed` 更新箭头、风粒子、干草与宝箱。落桥时 `WorldMap` 只擦除桥面覆盖的河道碰撞瓦片，再放置桥面精灵，其他河岸仍阻挡通行。
- 守卫只生成于遗迹。即使越过地形触发战斗请求，`GameState.current_encounter()` 也会核对落桥开关。已击败守卫的旧档进入遗迹时补开桥。
- `Main._resume_room_story()` 在关口按房间配置接入分场 07。对白框内的 Passbook 独占翻面、地址选择、共同签字和标题输入，临时笔迹只在本场有效。标题结束确认后才应用完成动作。入场和完成各存一次，中断后可从开场续看，完成后回访保留自由移动。[第一章](regions/01_red_canyon_story.md)复用进房、胜利续演和自动保存。普通交互的主段或选项包含未完成的主线步骤时，使用章节标题。仅当所选路径推进主线时才自动保存。[温泉乡](regions/02_frost.md)的选路和画图各存一次。各章独立演出不计普通调查。腌菜缸需要按调查次数推进回访，使用 [first_inspection](data_schema.md) 将调查记在开门的同一次提交内。

## 4. 关键运行生命周期与物理/输入规则

### 4.1 统一输入仲裁（`scripts/main.gd::_unhandled_input`）
[TitleScreen](../scripts/ui/title_screen.gd) 在 `TITLE` 模式独占输入。标题、存档列表和重温序幕（`REPLAY`）暂停游戏计时，音量设置沿用进入时的计时状态。新旅程的序幕（`PRELUDE`）计入游玩时长。初始房间没有操作权。标题通过本地信号请求新旅程、重温或继续。Main 处理设置和槽位菜单的返回顺序，读档落地后才撤掉标题。重温只复用演出，不进入阁楼、触发苏醒或写盘。开始新旅程时由 GameState.begin_journey 重置临时状态，仅莱恩在队。

[MorningRoute](../scripts/core/morning_route.gd) 读取旅程表中的三段晨间流程（`attic / letter / breakfast`），解析阁楼三处任意顺序线索、蓝信箱遇乔、石井边早饭、独行旁白与提示，只有 GameState 可以更换当前段。阁楼调查期不锁楼梯，[AtticExhibit](../scripts/ui/attic_exhibit.gd) 挂载在 `DialogueBox` 中，承担推窗描字、苍环草图点读、旋转翻盖旧罗盘与四幅插画版《永春之祸》残卷翻阅；右上角轻量化的 [TrailGuide](../scripts/ui/trail_guide.gd) 在阁楼期隐藏跳动箭头以免遮挡探索。WorldMap 在麦穗镇临时放置井边的希尔达并负责信箱/石井分场，井边早饭结束后希尔达立即入队并开放自由逛镇，随后两人赴东北角老巴叔院子勘察腌菜缸并现场听钟直出东门。旧风车岭战后补绘新桥写入 `flag_bridge_redrawn`，回麦穗镇由 `room_wheat_town.arrival` 触发老巴叔院子借印与红烟堡急单。旧双人存档继续走房间原有交互。

[MenuCommands](../scripts/ui/menu_commands.gd) 在按下按钮时记录当前选项和界面的修订号。首页和存档页变更选择、取消或重开确认框时作废旧点击。GameState 切换操作模式时推进 `ui_revision`，因此按住按钮打开设置、返回再松开，也不能写入另一格或开始新旅程。修订号仅在运行期有效。

从游戏内的存读档菜单回到标题时，SaveMenu 先要求确认。Main 核对菜单、操作类型和忙碌状态，忽略迟到或重复的信号。取消旧的自动保存浮签和动画、清理通知与本局进度后先进入 TITLE，再重建默认房间，避免加载房间触发自动存档或到达事件。

新旅程在 UIRoot 显示 `Prelude`，以 `PRELUDE` 独占按键。开场直接进入简短的「黄窗惊梦」：`crossing` 信号让 Main 开启旧桥音乐与远处流水声，从两句定调黑幕淡入十年前的旧桥油纸与家门口，只保留一次点亮二楼黄窗的交互，随后以青白强光与东北瓦片闷响转入阁楼苏醒。

MemoryArt 按两倍像素比例绘制旧桥、家门与人物（十年前的父亲与小莱恩，以及十年后的莱恩），TrailMark 指向二楼木窗。Starfall 在高清层绘制破晓青白强光、六道流星与冲击波，并提供天幕残字绘制供阁楼推窗复用。MemoryCaption 复用 HUD、明信片和名牌主题，黑幕定调段居中呈现诗行，其余段按剧情显示立绘、点灯按钮或跳过确认。Prelude 统一处理键盘与鼠标输入，跳过面板冻结流星时钟。DialogueBox 用 Postmark 绘制寄件签与短笺，回忆油纸时复用 MemoryArt 的旧桥图。正常结束和确认跳过均由 Main 接阁楼，沿用苏醒开关；重温时两种出口都回到标题。旧档直接恢复所在房间。

右键和滚轮由 Main 按当前界面派发，复用取消和方向动作。战斗、过路簿和桥址选取保留独立命中逻辑。滑块和可滚动的正文优先消费指针下的滚轮。

其余输入严格按以下模态优先级分发，未命中更高优先级才向下透传：
1. **系统设置（`UIMode.AUDIO`）**　探索、手账与空闲的存读档菜单可按 F6 打开，关闭前拦截其他界面的快捷键。
2. **地图与镇内导览（`UIMode.TOWN_GUIDE`）**　探索时按 M 打开。上下切换世界、区域和镇内，镇内左右翻页，M 或 X 关闭。
3. **交易和休整（`UIMode.SHOP`）**　店员、客床或等候点完成默认对话后，Main 按 `interactable_id` 查表，ShopMenu 接管输入。
4. **存档（`UIMode.SAVE_MENU`）**：由 `SaveMenu` 独占输入。菜单关闭时，仅探索和手账可通过 F5/F9 进入。
5. **战斗（`UIMode.BATTLE`）**：独立接管战斗指令与 BP 蓄力输入。
6. **手账/书架（`UIMode.JOURNAL`）**：`open_journal`（`C / B / I`）合上手账，`cancel` 从候选物返回槽位或从内页返回目录；`Tab / Shift+Tab`、`Q / E` 与 `← / →` 负责栏目与页内切换。从手账进入存读档前会先关手账，退出存读档后回到探索。
7. **对话框（`UIMode.DIALOGUE`）**：透传给 `DialogueBox.handle_input(event)`（打字机跳过、翻页、选项上下与确认）。
8. **地图指令菜单（`UIMode.PATH_ACTION`）**：透传给 `PathActionMenu.handle_input(event)`。
9. **大地图探索（`UIMode.EXPLORE`）**：依次响应 `cancel`（优先收起新手指引，否则按 `Esc` 呼出手账）、`open_journal`、`open_skit`、`path_action`、`interact`；移动由 `Player._physics_process` 在 `can_player_move()` 为真时轮询 `Input.get_vector`。

`DataManager.get_shop` 返回深拷贝。`GameState.shop_entries` 生成多层货架、特色服务、炼金、强化或休整列表。炼金报价检查队伍等级和原件品质，成交后写入既有背包与品质记录。`GameState.shop_quote` 核对房间、货架、铜币、持有与装备状态。报价和交易末尾的可选参数 `forge_target` 默认为 0，强化时表示升一级。只有锻炉强化接受显式目标，须高于当前等级且不超过 +3。报价返回目标 `target` 和合计费用。`GameState.trade` 在确认时重新报价，先核对全部材料和结果，再更新背包、铜币、弱点记忆、武器强化等级或生命与技能值，发出 `EventBus.shop_transaction_completed`。Main 复用原有自动存档流程。`GameState.switch_temper` 只在探索或手账中切换已装备的 +3 武器，失败时保持原状。武器特效由装备快照带入战斗。`GameState.forge_pairs` 在营业的锻炉所在房间列出同类异级配对。`transfer_forge` 只在商店模式复核报价并原子交换等级与 +3 锻法，成功后复用交易通知自动存档。

### 4.1.1 世界时钟与移动

DataManager 读取时刻表并创建 `TownSchedule`，从房间和商店数据索引来访者与营业点。GameState 独占 `world_minutes`，仅探索推进，分钟变化时通过 `EventBus.town_minute_changed` 通知 WorldMap、HUD 和 SfxPlayer。客床和等候点共用 `ShopAction.REST`。提交时按目标时刻推进时钟，只有住宿恢复体力、触发住宿剧场。通知新时刻后自动存档。预览和取消不推进时间。`trade` 末尾可选的 `wake_offset` 与 `wake_label` 的 `offset` 均默认 0，按 30 分钟取 0 至 1410。`TownSchedule.wake_minute` 遇非法序号或偏移返回 -1，标签为空且交易失败。

`TownSchedule.time_of_day` 给调查条件、等候预览、地图提示和开战快照提供同一时段。`GameState.get_battle_setup` 只调整可刷新编队的敌人副本，原始图鉴与固定编队保持基础值。战斗逻辑使用入场快照。

WorldMap 切图时依据剧情离场条件组装候选居民，每分钟按班次调整在场名单和摊灯开关。渲染帧按带小数的分钟数查询 `TownSchedule.sky`，用相邻时段的平滑插值更新全图光色、窗景、路灯和云影。等候与住宿触发 1.5 秒渐变，中途再次等候从当前画面继续。切图和读档直接应用目标时刻。`TownPatrol` 在物理帧驱动交互物、实体和感应区同步移动，读档及到岗时避让玩家。暂停菜单不消耗路线时间，读档依据当前班次重新定位，未保存临时避让造成的延迟。

### 4.2 物理碰撞层

[工程设置](../project.godot)定义层名。静态节点的碰撞层和掩码见[实体场景](../scenes/entities/)。动态创建的墙体使用 `GameConstants.COLLISION_LAYER_WORLD_SOLID`。

| 层 | 工程层名 | 掩码值 | 用途 |
| :---: | :--- | :---: | :--- |
| 1 | `world_solid` | `1` | 墙体瓦片、动态墙体和实心交互物 `SolidBody`，阻挡玩家移动 |
| 2 | `interactable` | `2` | `Interactable/InteractArea`，由 `Player/InteractSensor` 探测 |
| 3 | `player` | `4` | 玩家物理体，供传送门和明雷检测 |
| 4 | `portal` | `8` | `MapPortal` 切图区域 |

- **目标择优规则**　`Player._refresh_interact_target()` 从身前的 `InteractSensor` 中心量到各候选交互区的中心，按 `distance + (SOLID_TARGET_PRIORITY_BIAS if solid else 0)` 排序。实心物件优先，同类目标重叠时可原地转向切换。例如老巴叔站在腌菜缸左侧时，朝上查缸，朝左找他。

### 4.3 房间加载与对话闭环
1. **切图闭环**　出生点须避开传送门，静态检查核对落点，实机测试再检查玩家碰撞体。切图后可立即折返，每次踏入只响应一次。传送门忽略待删除时收到的碰撞，并按双方当前的位置复核形状相交，避免相邻房间同坐标的门连续触发。Main 在提交切图请求时即进入 `TRANSITION`，停止指针移动，屏蔽菜单与重复请求。收到房间载入通知时才恢复探索。

   `Player` 踩入 `MapPortal` → 发射 `room_transition_requested(room, spawn)` → `Main` 调用 `world_map.call_deferred("load_room", ...)`（避免物理回调中改树） → `WorldMap` 清理动态节点、构建或恢复三层地形与静态布景、按当前进度生成居民和明雷、重置 `Player/Follower` 轨迹 → 更新 `GameState.current_room_id` → 由 `state_changed` 刷新 HUD 和剧情配乐状态 → 发射 `room_loaded`。对象在挂接前填入配置，离树时断开订阅。清场时先移除实体、门、灯和碰撞，再排队释放。墙层碰撞在进房和桥面贯通时立即更新，首个物理步按新地图判定。入场只读查询直接访问已冻结的房间表、居民与角色记录。需要拼接的遭遇列表和对外返回的指引仍单独复制。
2. **交互闭环**：`Interactable.interact()` → `GameState.resolve_default_interaction` → 发射 `dialogue_requested` → `DialogueBox` 进入 `UIMode.DIALOGUE` → 按 `meta.type` 自动记录 `record_default_inspection` 或 `mark_skit_watched` → 执行 `apply_actions_batch` → 恢复 `UIMode.EXPLORE` → 发射 `dialogue_finished`。

---

## 5. 声音服务

`Main` 在初次建图后把只读音频表的深拷贝、当前房间、偏好文件路径和当天分钟数传给 `SfxPlayer.configure`。省略分钟数时沿用白天配置。切图和读档时，`Main` 收到 `room_loaded` 后调用 `SfxPlayer.enter_room(room, minute)`，一次应用房间和时间。探索和休整期间，声音服务根据 `town_minute_changed` 判断是否需要切换昼夜。`Main` 让 `SfxPlayer` 在标题和破晓强光时用 `set_opening`，黄窗梦境时用 `set_prelude(true)`，苏醒时用 `set_prelude(false)`。演出期间保留实际房间及其时段。`Main` 在配置和 `state_changed` 时同步剧情进度，并将 `BattleUI.pressure_changed` 连接到 `MusicDirector.pressure`。命中时传画面显示的敌方总血量比例和破盾状态，结算时传零。声音服务只保留配乐相关的标记副本，不读写 `GameState`。`AudioLayer` 只维护两路播放与淡化。`AudioMenu` 以 `UIMode.AUDIO` 独占输入，由 `Main` 接线到音量与保存接口，关闭后回到探索、原手账页面或存读档菜单。详见[配置、事件和复用](audio.md)。

主场景作为入口运行时接管窗口关闭，嵌入测试或回放时由宿主控制。关闭窗口和确认退出都走 Main 的同一条路径，阻止重复输入，等待 `SfxPlayer.drain` 停播后退出。启动数据损坏发生在音频初始化之前，仍从 DataManager 直接报错退出。
