# 《沉睡之章》设计文档（Godot 4 像素风 JRPG）

## 1. 项目定位与核心体验

本项目是一款受《沉睡的法则》等经典中文独立像素 JRPG 启发的作品，基于 **Godot 4 + GDScript** 构建，主打四大核心支柱：

1. **高密度场景交互**：几乎每个室内外物件都可调查，且具备 **多阶段渐进式吐槽文本**（初探 → 深挖 → 彩蛋/奖励 → 尾句循环），鼓励玩家把每张地图“翻个底朝天”。
2. **轻松吐槽剧情**：以反差感、日常冷幽默、元吐槽（Meta-humor）串联冒险日常与主线悬念。
3. **书籍与图鉴收集**：通过调查书架、废纸篓、NPC 对话与战斗解锁可阅读书籍、奇闻录、怪物图鉴与道具志，形成持续的探索正反馈。
4. **传统回合制战斗（后续里程碑）**：经典 4 人小队/单体起步的回合制菜单战斗（攻击 / 技能 / 道具 / 防御 / 逃跑），敌人自带吐槽文案与特色行为模式。

---

## 2. 分辨率与混合像素渲染架构

| 项目 | 规格 | 说明 |
| --- | --- | --- |
| 窗口基础分辨率 | `1080 × 960`（9:8 复古方形比例） | `window/stretch/mode = "canvas_items"`, `aspect = "keep"` |
| 像素地图逻辑分辨率 | `360 × 320` | 地图精确 **3 倍整数缩放**（`360×3=1080`, `320×3=960`） |
| 单图块尺寸 | `16 × 16` 逻辑像素 | 屏幕上显示为清晰的 `48 × 48` 物理像素 |
| UI 渲染层 | 原生 `1080 × 960` `CanvasLayer` | 中文字体高清抗锯齿渲染，不随低分辨率像素模糊 |

### 场景层级结构

```text
Main (Node)
├── WorldViewportContainer (SubViewportContainer, 1080×960, stretch=true, stretch_shrink=3, NEAREST)
│   └── WorldViewport (SubViewport, 360×320, default_texture_filter=NEAREST, snap_2d=true)
│       └── RoomBedroom (Node2D, Y-sort 实体层 + 静态家具碰撞 + 玩家 + 相机)
└── UILayer (CanvasLayer, 原生 1080×960 高清渲染)
    ├── HudOverlay (房间名牌、探索度统计、交互按键提示、获得物品 Toast)
    ├── DialogueBox (高清中文对话框、说话人名牌、阶段角标、打字机、选项菜单)
    └── BookReaderUI (手账面板：书籍阅读 / 图鉴浏览 / 背包查看)
```

> **为什么使用 `SubViewportContainer (stretch_shrink = 3)` + 外部 `CanvasLayer`？**
> 这样地图和像素精灵在任何相机移动下都严格锁在 `360×320` 逻辑像素网格中，不会产生像素抖动或非整数边缘；同时对话框、书籍正文、图鉴说明等大量中文排版在 `1080×960` 上以高清字体显示，阅读体验极佳。

---

## 3. 数据驱动架构（`data/*.json`）

所有剧情、物体调查、书籍、图鉴、道具与敌人配置均与代码解耦，统一存于 `res://data/` 下，由 `DataManager` 自动加载校验。

| 文件 | 职责 | 关键字段 |
| --- | --- | --- |
| `data/interactables.json` | 房间元信息与物体多阶段吐槽数据 | `id`, `room`, `display_name`, `stages[]`, `override_stages[]`, `choices[]`, `effects[]` |
| `data/dialogues.json` | 剧情对话与事件脚本 | `id`, `lines[]`, `effects[]` |
| `data/books.json` | 可收集、可翻页阅读的书籍 | `id`, `title`, `author`, `category`, `summary`, `pages[]` |
| `data/codex.json` | 图鉴条目（奇闻 / 怪物 / 伙伴 / 道具） | `id`, `category`, `title`, `subtitle`, `description`, `roast_note` |
| `data/items.json` | 道具、消耗品、关键物品与装备 | `id`, `name`, `category`, `description`, `roast`, `price`, `battle_effect` |
| `data/enemies.json` | 回合制敌人数据与技能配置 | `id`, `name`, `hp`, `mp`, `atk`, `def`, `spd`, `skills[]`, `drops[]`, `flavor_text` |

### 3.1 物体多阶段交互模型

每个可交互物体（`Interactable`）在 `GameState.interact_progress[id]` 中记录当前阶段索引（从 `0` 开始）：

1. **条件覆写检查（`override_stages`）**：优先按顺序检查是否满足条件（如 `min_explored_objects`、`has_flag`、`not_flag`），命中则执行对应剧情。
2. **阶段推进（`stages`）**：默认执行 `stages[min(progress, stages.size() - 1)]`。
   - 阶段内支持多句对话（含说话人、情绪标签 `mood`）、选项分支（`choices`）以及副作用指令（`effects`）。
   - 执行完毕后，若 `advance_stage` 不为 `false` 且尚未到最后阶段，则推进到下一阶段。
   - 到达最后阶段后，继续调查将循环播放尾句（可体现“已经翻到底了”的幽默收尾）。
3. **支持的副作用指令（`effects`）**：
   - `give_item`: 获得指定数量道具，并触发 Toast 提示。
   - `add_gold`: 增加金币。
   - `unlock_book`: 收集书籍至手账书架，可按 `B` 随时阅读。
   - `unlock_codex`: 解锁图鉴条目。
   - `set_flag`: 写入全局剧情标记。
   - `toast`: 显示自定义状态提示。

---

## 4. 工程目录规范

```text
game1/
├── project.godot              # Godot 4 工程配置（1080×960、Autoload、输入映射）
├── autoload/                  # 全局单例（不声明同名 class_name）
│   ├── event_bus.gd           # 全局事件总线
│   ├── data_manager.gd        # data/*.json 统一加载与查询
│   └── game_state.gd          # 探索进度、背包、书库、图鉴、标记、存档结构
├── data/                      # 纯 JSON 内容数据（策划/文案可直接编辑）
├── docs/                      # 设计文档与迭代规划
├── scenes/                    # Godot 场景文件（.tscn）
│   ├── main.tscn
│   ├── world/room_bedroom.tscn
│   ├── entities/player.tscn
│   ├── entities/interactable.tscn
│   └── ui/
│       ├── dialogue_box.tscn
│       ├── hud_overlay.tscn
│       └── book_reader_ui.tscn
├── scripts/                   # 模块化 GDScript 脚本
│   ├── core/                  # 像素图生成、高清中文 UI 主题工厂
│   ├── world/                 # 玩家移动、交互物体、房间脚本
│   └── ui/                    # 对话框、HUD、手账阅读器
└── assets/                    # 美术、字体与音频资源占位目录
```

---

## 5. 开发里程碑规划

- **Step 1（当前已完成原型）**：工程骨架、数据驱动加载、卧室 12 处高密度物体多阶段吐槽交互、条件对话、对话分支选项、手账（书籍/图鉴/背包）高清中文阅读界面。
- **Step 2（地图扩展与无缝切换）**：客厅/村庄街道地图、门/传送点场景切换、NPC 巡逻与多阶段对话、TileMap 美术素材替换流程。
- **Step 3（传统回合制战斗）**：遭遇触发、战斗场景与状态机（玩家指令 → 速度排序行动 → 伤害/状态结算 → 掉落与图鉴收录）、`enemies.json` 与 `items.json` 接入。
- **Step 4（存档、音效与主线第一章）**：多槽位 JSON 存档/读档、BGM 与对话打字音效、完整第一章剧情流程。

---

## 6. 操作说明（Step 1 原型）

- **移动**：`W A S D` 或 `方向键`
- **调查 / 推进对话 / 确认选项**：`Z` / `Enter` / `Space` / `E`
- **加速显示当前文本 / 取消 / 关闭手账**：`X` / `Esc`
- **打开手账（查看收集的书籍、图鉴与背包）**：`B` / `Tab`
