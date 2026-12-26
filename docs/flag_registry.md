# 《风信纪行：苍环大陆》全局剧情开关注册表（Flag Registry）

> **定位**：全作所有 `flag_*` 布尔开关与阶段变量的**唯一登记处**，杜绝跨章节拼错开关名、重复占用或条件死锁。  
> **工程约定（M3 门禁升级）**：后续 `tools/validate_project.py` 将新增 **Flag 闭环静态校验**：  
> 1. 所有在 `data/*.json` 或 `scripts/` 中写入或读取的 `flag_*` 必须登记于本表（或后续机器可读注册表）。  
> 2. 标记为 `gate`（主线门控）的开关，**必须同时存在至少 1 个写入点与 1 个读取点**，防止“写了没人读”或“读了永远没法置真”的软锁。

---

## 一、命名与分类规范

- **统一前缀**：`flag_<scope>_<event>`（全小写 `snake_case`）。
- **四类用途标签**：
  - `main_gate`：主线流程推进门控（必查读写闭环）。
  - `side_quest`：支线任务（如老邮差乔六封信）状态节点。
  - `world_state`：改变场景物件外观或全镇 NPC 台词的世界状态开关。
  - `telemetry`：成就/统计/彩蛋记录（允许仅写入，供二周目/图鉴统计或未来条件引用）。

---

## 二、序章：风车绿野（`greenfield`）全量开关表

### 2.1 已实装开关（当前 `data/` 与 `scripts/` 真实存在）

| Flag 名称 | 分类 | 写入点（Writer） | 读取点（Reader） | 业务含义 |
| :--- | :---: | :--- | :--- | :--- |
| `flag_prologue_wakeup_done` | `main_gate` | `dialogues.json::dlg_prologue_wakeup` | `scripts/main.gd::_play_intro_if_needed` | 序章阁楼苏醒开场演出已播放（防切回小屋重复播放） |
| `flag_wheat_town_intro_done` | `main_gate` | `dialogues.json::dlg_wheat_town_intro` | `scripts/main.gd::_on_room_loaded` | 首次踏入麦穗镇广场引导对话已播放 |
| `flag_seen_pickle_seal` | `main_gate` | `interactables.json::pickle_jar_01` (default[0]) | *[M3 接入]* 东出镇口进入 `room_windbell_road` 前置提示 | 玩家已亲眼确认老巴叔腌菜缸上的青风之印 |
| `flag_talked_uncle_ba` | `main_gate` | `interactables.json::npc_uncle_ba` (分支 0/1) | *[M3 接入]* 推进罗兰奔赴驿道遗迹对话 | 已向老巴叔打听完天降蓝石与罗兰滑倒经过 |
| `flag_found_bed_coins` | `telemetry` | `interactables.json::raine_bed` (default[1]) | 统计 / 未来成就 | 已在莱恩床缝里找到私房铜币 `+25 G` |
| `flag_compass_inspected` | `world_state` | `interactables.json::raine_compass` (勘察) | *[M3/M4 接入]* 遗迹石碑额外联想台词 | 已用【勘察】发现父亲罗盘背面星纹『六风归位，星镜自明』 |
| `flag_traded_wind_pickle` | `telemetry` | `interactables.json::pickle_jar_01` (请客) | 统计 / 美食志 | 已用赤铜烤肉串向老巴叔换取清风酸萝卜干 |
| `flag_fed_cat_dough` | `telemetry` | `interactables.json::cat_dough` (请客) | *[M4 接入]* 老镇长提及“面团今天心情很好”彩蛋 | 已投喂橘猫“面团”烤小鱼并获赠旧铜币 |
| `flag_joe_letter_01_started` | `side_quest` | `interactables.json::npc_postman_joe` (default[0]) | `interactables.json::npc_mayor_barton` 交信分支 | 接取老邮差乔第 1 封信（《防呆指南》书迷来信） |
| `flag_joe_letter_01_done` | `side_quest` | `interactables.json::npc_mayor_barton` (交信分支) | `npc_postman_joe` & `npc_mayor_barton` 后续对话防重复发奖 | 完成第 1 封信支线（+35 G） |

### 2.2 M3 / M4 规划新增开关（对齐 [docs/regions/00_greenfield.md](file:///home/pengkai/Data/game1/docs/regions/00_greenfield.md)）

| Flag 名称 | 分类 | 规划写入点 | 规划读取点 | 业务含义 |
| :--- | :---: | :--- | :--- | :--- |
| `flag_roland_headed_to_ruin` | `main_gate` | `room_wheat_town` 或 `room_windbell_road` 入口演出 | `room_old_windmill_ruin` Boss 前过场 | 罗兰离开广场前往旧风车岭遗迹 |
| `flag_ruin_wind_puzzle_solved` | `world_state` | `room_old_windmill_ruin` 风车风道双转盘机关 | `room_old_windmill_ruin` 吊桥通行 & 战败后保持开启 | 遗迹风力石桥已降下（战败不重置） |
| `flag_boss_windmill_defeated` | `main_gate` | 序章 Boss `windmill_golem` 战胜利回调 | 老巴叔交印演出 & 防重复触发 Boss 战 | 已平复锈蚀风车傀儡 |
| `flag_prologue_seal_obtained` | `world_state` | 战后老巴叔交出青风之印演出 | `pickle_jar_01` 换平底锅态、解锁「青风之印」共鸣槽、西境关口放行 | 正式获得「青风之印」 |
| `flag_prologue_completed` | `main_gate` | `room_west_border_gate` 送别启程演出 | 第一章赤铜峡谷入口 & 序章 Demo 通关弹窗 | 序章完结，启程前往赤铜峡谷 |
| `flag_returned_roland_kerchief` | `side_quest` | 交还 `roland_kerchief` 给罗兰 | 罗兰后续羞恼台词刷新 | 已归还白风骑士丝绸手帕 |

---

## 三、全作主线章节与贯穿支线预留命名段（M5 ~ M11）

为防止后续各章 AI 自由发挥起名导致混乱，先锁定各章核心主线完成与入队 Flag 命名段（细项待各地域蓝图建立时补全）：

| 章节 | 队友入队开关 | 风信印回收开关 | 章节完结开关 | 邮差乔支线开关 |
| :--- | :--- | :--- | :--- | :--- |
| **第一章 · 赤铜峡谷** | —（希尔达心结） | `flag_ch1_seal_obtained` | `flag_ch1_completed` | `flag_joe_letter_02_done` |
| **第二章 · 霜镜高地** | `flag_party_noah_joined` | `flag_ch2_seal_obtained` | `flag_ch2_completed` | `flag_joe_letter_03_done` |
| **第三章 · 珊瑚商都** | `flag_party_fina_joined` | `flag_ch3_seal_obtained` | `flag_ch3_completed` | `flag_joe_letter_04_done` |
| **第四章 · 翠影古林** | `flag_party_amu_joined` | `flag_ch4_seal_obtained` | `flag_ch4_completed` | `flag_joe_letter_05_done` |
| **第五章 · 白沙古国** | `flag_party_kasim_joined` | `flag_ch5_seal_obtained` | `flag_ch5_completed` | `flag_joe_letter_06_done` |
| **终章 · 中央星岛** | —（全 6 人） | `flag_compass_recalibrated` | `flag_game_cleared` | `flag_joe_all_letters_done` |

---

## 四、给静态校验器（`tools/validate_project.py`）的 M3 接入规则

M3 扩展静态校验器时，按以下 3 条实现 **Flag 闭环校验**：
1. 扫描所有 `data/*.json`（及后续 `data/regions/**/*.json`）中 `action.type == "set_flag"` 的 `key` 集合记为 `WRITTEN_FLAGS`；扫描所有 `condition.flag` 与 `scripts/` 中的 `has_flag(...)` 记为 `READ_FLAGS`。
2. 若存在 `READ_FLAGS - WRITTEN_FLAGS`（读取了一个从未被任何地方写入的 `flag_*`），**直接报错拦截**（必是拼写错误或死锁）。
3. 将 `flag_*` 的合法命名正则锁定为 `^flag_[a-z0-9_]+$`，拒绝驼峰或无前缀裸键混入 `GameState.flags`。
