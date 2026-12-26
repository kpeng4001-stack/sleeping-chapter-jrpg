# 《风信纪行：苍环大陆》技术架构与模块接口（Architecture）

> **定位**：AI 与开发者阅读和扩展代码时的“单一技术事实来源（SSOT）”。  
> **引擎与渲染**：Godot 4.8（`GL Compatibility`）｜主窗口 `1080×960`（`canvas_items` + `keep`）｜传统 2.5D 像素逻辑视口 `540×480`（`SubViewportContainer.stretch_shrink = 2` + `NEAREST` + `snap_2d`，`32×32` 2.5D 图块 + `32×48` 四向 6 帧角色 + `Player/Camera2D` 平滑大卷轴）｜UI 高清层 `CanvasLayer(layer=10)`。  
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
│   ├── main.gd                    # 根节点编排：渲染初始化、开场/进镇演出、统一输入模态仲裁
│   ├── world/                     # 像素世界层（WorldMap, Player, Follower, Interactable, MapPortal）
│   ├── ui/                        # 1080×960 高清 UI 层（HudOverlay, DialogueBox, PathActionMenu, BookReaderUI）
│   ├── battle/                    # [规划] 回合制战斗核心逻辑（纯逻辑与表现分离）
│   └── systems/                   # 运行时子系统（SfxPlayer 音效池；规划 SaveSystem / Encounter 等）
├── scenes/
│   ├── main.tscn                  # 主入口场景
│   ├── world/world_map.tscn       # 通用房间容器（TileMapLayer + Entities + Portals）
│   ├── entities/                  # player.tscn, follower.tscn, interactable.tscn, portal.tscn
│   ├── ui/                        # hud_overlay.tscn, dialogue_box.tscn, path_action_menu.tscn, book_reader_ui.tscn
│   └── battle/                    # [规划] 战斗场景
├── data/                          # 12 个只读 JSON 配置表 + data/regions/（未来按地域拆分）
├── assets/
│   ├── themes/jrpg_theme.tres     # 统一 UI 主题资源（禁止代码内 StyleBoxFlat.new）
│   ├── tilesets/                  # 地域图块与 .tres
│   ├── sprites/                   # characters/, portraits/, props/, enemies/, effects/, ui/
│   ├── fonts/                     # 像素中文字体
│   └── audio/                     # bgm/, sfx/
├── tests/                         # test_runner.tscn + test_runner.gd（完整 SceneTree + Autoload 自动化测试）
└── tools/
    ├── check.sh                   # 一键门禁（静态校验 + Godot Import + 自动化测试）
    ├── validate_project.py        # 零注释、零硬编码、JSON Schema/外键、场景路径静态检查
    └── generate_assets.py         # 占位像素资源与 .tres 生成脚本
```

---

## 2. 单向数据流与场景树层级

### 2.1 分层依赖规则
```mermaid
flowchart LR
    C["scripts/core/constants.gd<br/>GameConstants"] --> DM["autoload/data_manager.gd<br/>只读配置 + 资源缓存"]
    DM --> GS["autoload/game_state.gd<br/>唯一状态写口 + 规则解析"]
    GS --> W["World 层<br/>WorldMap / Player / Interactable"]
    GS --> B["Battle 层 [规划]"]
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
        └── BookReaderUI
```

---

## 3. Autoload 与核心模块契约

### 3.1 `EventBus`（`autoload/event_bus.gd`）全量信号清单

| 信号 | 参数 | 发射方 | 监听方 |
| :--- | :--- | :--- | :--- |
| `dialogue_requested` | `(payload: Dictionary)` | `Main`, `Interactable`, `PathActionMenu` | `DialogueBox` |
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

> **规划新增信号（进入 M3 战斗/存档时补充）**：`battle_requested(encounter_id)`、`battle_finished(result)`、`save_completed(slot_idx)`、`bgm_requested(track_id)`。

### 3.2 `DataManager`（`autoload/data_manager.gd`）
- 启动 `_ready()` 时执行 `_ensure_input_actions()`（补齐按键映射兜底）与 `reload_all()`（读取 `data/` 下 12 个 JSON）。
- 提供只读查询接口：`get_character`、`get_initial_party_ids`、`get_path_action`、`get_npc`、`get_room`、`get_interactable`、`get_interactables_in_room`、`get_dialogue`、`get_book`、`get_skit`、`get_codex_entry`、`get_item`、`get_skill`、`get_enemy`。
- 提供带缓存的资源加载器：`load_texture(path)`、`load_sprite_frames(path)`、`get_portrait_texture(portrait_key)`（支持传入简短 key 或 `res://` 路径，缺失自动回退至 `GameConstants.DEFAULT_PORTRAIT_PATH`）。

### 3.3 `GameState`（`autoload/game_state.gd`）
- **状态字段**：`current_room_id`、`ui_mode`、`party_ids`、`inspect_counts`、`path_action_used`、`flags`、`inventory`、`gold`、`region_progress`、`unlocked_books`、`unlocked_codex`、`unlocked_skits`、`watched_skits`。
- **关键方法**：
  - `can_player_move() -> bool`：仅当 `ui_mode == UIMode.EXPLORE` 时允许移动与触发传送门。
  - `resolve_default_interaction(interactable_id) -> Dictionary`：按顺序匹配 `default[]` 的 `condition`；无命中则回退末项（尾句循环）。
  - `resolve_path_action(interactable_id, action_id) -> Dictionary`：校验目标反应、幂等防重复（`used_key = "<id>::<action_id>"`）与 `cost_item` 扣除。
  - `apply_actions_batch(actions: Array)`：顺序执行所有副作用后**仅合并发射一次** `EventBus.state_changed`，并通过 `_emitting_state_changed` 阻止递归重入风暴。
  - `to_save_dict()` / `from_save_dict(data)`：携带 `schema_version`（当前 `2`），读档时校验所有 ID 是否仍存在于 `DataManager`，自动过滤已删除的脏引用。

---

## 4. 关键运行生命周期与物理/输入规则

### 4.1 统一输入仲裁（`scripts/main.gd::_unhandled_input`）
输入严格按以下模态优先级分发，未命中更高优先级才向下透传：
1. **手账/书架（`UIMode.JOURNAL`）**：`open_journal` / `cancel` 关闭手账。
2. **对话框（`UIMode.DIALOGUE`）**：透传给 `DialogueBox.handle_input(event)`（打字机跳过、翻页、选项上下与确认）。
3. **地图指令菜单（`UIMode.PATH_ACTION`）**：透传给 `PathActionMenu.handle_input(event)`。
4. **战斗（`UIMode.BATTLE`）[规划]**：独立接管战斗指令与 BP 蓄力输入。
5. **大地图探索（`UIMode.EXPLORE`）**：依次响应 `open_journal`、`open_skit`、`path_action`、`interact`；移动由 `Player._physics_process` 在 `can_player_move()` 为真时轮询 `Input.get_vector`。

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
| **持久化存档读写** | `scripts/systems/save_system.gd` | 读写 `user://saves/slot_1..3.json` 与 `auto.json`，仅做 JSON I/O 与 `schema_version` 迁移，不持有游戏状态 |
| **回合制战斗核心** | `scripts/battle/battle_engine.gd`（纯逻辑）+ `scenes/battle/battle_scene.tscn`（表现） | 纯逻辑类不依赖节点树，可直接单元测试 Break / Boost / 行动条 / 伤害公式 |
| **世界/战斗现场切换** | `Main` 或 `scripts/systems/scene_router.gd` | 进战隐藏/暂停 `WorldMap` 保持坐标，战后无缝恢复；全灭回最近旅店并扣少量金币 |
| **音频管理器** | `autoload/audio_manager.gd`（待立项） | 管理 `BGM` 淡入淡出、`SFX` 池与对话打字音调，响应 `EventBus` 音频信号 |
