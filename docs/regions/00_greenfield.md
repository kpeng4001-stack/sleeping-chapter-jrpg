# 地域蓝图 00：风车绿野 · 艾尔兰德（序章 Demo）

> **所属章节**：序章《压在腌菜缸上的古代圣器》｜**区域 ID**：`greenfield`  
> **参考母本**：世界观与人设见 [docs/story_bible.md](file:///home/pengkai/Data/game1/docs/story_bible.md)，JSON 字段契约见 [docs/data_schema.md](file:///home/pengkai/Data/game1/docs/data_schema.md)，视觉色板见 [docs/art_bible.md](file:///home/pengkai/Data/game1/docs/art_bible.md)。  
> **模板示范作用**：本文档为全作**“单章 6~8 张地图”标准地域蓝图模板**。清晰区分 **[已实装 M1-M2]**、**[M3 垂直切片]** 与 **[M4 完整序章扩展]**，AI 实现代码或填充 JSON 时严格按状态标签分阶段推进。

---

## 一、地域核心档案

| 项目 | 设定值 |
| :--- | :--- |
| **在队主角** | 莱恩（【勘察】）+ 希尔达（【请客】），开局即双人同行 |
| **核心配角** | 老巴叔、骑士团长·罗兰、老镇长·巴顿（M4）、老邮差·乔（M4 支线）、白风骑士团副官甲乙（M4） |
| **视觉与音频** | 麦黄 `#E8C56B` / 草绿 `#6FA85B` / 红瓦 `#D95B43`｜BGM：`bgm_greenfield`、`bgm_battle_normal`、`bgm_boss_chapter` |
| **专属迷宫机关** | **风车风道与叶片转向**（转动风向转盘切换气流，吹散挡路干草垛、驱动古代风力石桥） |
| **镇域风信印** | **青风之印**（通关序章后解锁首个「风信印共鸣」槽：破盾拉条 / 风属性追击） |
| **预计体验时长** | M3 切片约 `10` 分钟；M4 完整 6 图序章约 `15~20` 分钟 |

---

## 二、标准 6 图连通拓扑与分阶段规划

```mermaid
flowchart TB
    RH["room_raine_house<br/>莱恩阁楼小屋<br/>[已实装]"] <-->|"楼梯 / 屋门"| WT["room_wheat_town<br/>麦穗镇广场<br/>[已实装]"]
    WT <-->|"驿站大门"| WI["room_windbell_inn<br/>风铃驿站室内<br/>[M4 扩展]"]
    WT <-->|"东出镇口"| WR["room_windbell_road<br/>风铃驿道与遗迹外围<br/>[M3 必做]"]
    WR <-->|"遗迹石拱门"| RU["room_old_windmill_ruin<br/>旧风车岭遗迹 & Boss 厅<br/>[M3 简版 / M4 机关完整版]"]
    WR <-->|"西北石桥关口"| BG["room_west_border_gate<br/>西境峡谷关口<br/>[M4 扩展 → 接第一章赤铜峡谷]"]
```

### 2.1 房间与传送门清单（`rooms.json` / 未来 `data/regions/greenfield/rooms.json`）

| 房间 ID | 名称 | 状态 | 定位与核心玩法 | 连通传送门（`target_room` : `target_spawn`） |
| :--- | :--- | :---: | :--- | :--- |
| `room_raine_house` | 麦穗镇 · 莱恩的阁楼小屋 | **已实装** | 开场苏醒、操作引导、7 处高密度交互与 3 本藏书收录 | `portal_to_wheat_town` → `room_wheat_town:from_house` |
| `room_wheat_town` | 风车绿野 · 麦穗镇广场 | **已实装** | 腌菜缸名场面、罗兰栽草垛、橘猫收税、告示牌、7 物件 + 2 NPC | `portal_to_raine_house` → `room_raine_house:from_town`<br/>*[M3 新增]* `portal_to_windbell_road` → `room_windbell_road:from_town`<br/>*[M4 新增]* `portal_to_windbell_inn` → `room_windbell_inn:from_town` |
| `room_windbell_road` | 风车绿野 · 风铃驿道 | **M3 必做** | 明雷遇敌教学（麦田史莱姆）、采集点与宝箱、罗兰奔赴遗迹过场、老邮差乔初遇点 | `from_town` ↔ `room_wheat_town:from_road`<br/>`to_ruin` → `room_old_windmill_ruin:from_road`<br/>*[M4]* `to_border_gate` → `room_west_border_gate:from_road` |
| `room_old_windmill_ruin` | 旧风车岭 · 古代风道遗迹 | **M3/M4** | **M3**：遗迹前厅 + 序章 Boss `windmill_golem` 战；**M4**：补齐 2 组**风车风道转向机关**轻解谜 + 隐藏词条饰品宝箱 | `from_road` ↔ `room_windbell_road:from_ruin` |
| `room_windbell_inn` | 麦穗镇 · 风铃驿站 | **M4 扩展** | 旅店免费休整/营火回看/存档点、老镇长巴顿（邮差第 1 封信收件人）、回忆前夜希尔达修灶彩蛋 | `from_town` ↔ `room_wheat_town:from_inn` |
| `room_west_border_gate` | 艾尔兰德 · 西境峡谷关口 | **M4 扩展** | 序章收尾送别、罗兰与老巴叔道别、青风之印指向西北赤铜峡谷的启程演出（序章 Demo 终点） | `from_road` ↔ `room_windbell_road:from_gate`<br/>*[M5]* `to_copper_canyon` → 第一章入口 |

---

## 三、主线剧情流与 Flag 状态机（防软锁闭环）

> 所有 `flag_*` 必须有明确写入点与消费点，后续同步登记到 `docs/flag_registry.md` 并纳入静态闭环校验。

```mermaid
flowchart LR
    F1["flag_prologue_wakeup_done<br/>[已实装] 阁楼开场演出结束"] --> F2["flag_wheat_town_intro_done<br/>[已实装] 初进麦穗镇引导"]
    F2 --> F3["flag_seen_pickle_seal<br/>[已实装] 调查腌菜缸见到青风之印"]
    F2 --> F4["flag_talked_uncle_ba<br/>[已实装] 与老巴叔对话"]
    F3 & F4 --> F5["flag_roland_headed_to_ruin<br/>[M3] 罗兰冲往风铃驿道遗迹"]
    F5 --> F6["flag_ruin_wind_puzzle_solved<br/>[M4] 遗迹风车风道机关开启"]
    F6 --> F7["flag_boss_windmill_defeated<br/>[M3] 击败锈蚀风车傀儡"]
    F7 --> F8["flag_prologue_seal_obtained<br/>[M3] 回收青风之印 + 解锁共鸣槽"]
    F8 --> F9["flag_prologue_completed<br/>[M4] 西境关口启程前往赤铜峡谷"]
```

### 关键防卡死（Anti-Softlock）规则
1. **无硬锁前置**：玩家进入 `room_windbell_road` 前，仅需已触发 `flag_seen_pickle_seal`（见到腌菜缸上的青风之印）；若直接往东走，路牌/莱恩会温和提醒“先去老巴叔院子看看那块发光石头吧”，不静默空气墙。
2. **Boss 战败保护**：在 `room_old_windmill_ruin` 挑战 `windmill_golem` 全灭时，不丢失已解开的机关 `flag_ruin_wind_puzzle_solved` 与已拾取宝箱，送回 `room_windbell_inn`（M3 暂回 `room_wheat_town` 广场石井旁）满血复活并仅扣 `10 G` 热茶费。
3. **老巴叔腌菜缸状态切换**：`flag_prologue_seal_obtained == true` 后，`pickle_jar_01` 视觉与台词切换为“换了一口旧平底锅压酸萝卜”（回收经典笑点）。

---

## 四、已实装房间内容清单（100% 对齐当前 `data/`）

### 4.1 `room_raine_house`（7 物件，地图探索度 `+29%`）

| `id` | 名称 | 普通多阶段产出 | 莱恩【勘察】产出 | 希尔达【请客】 |
| :--- | :--- | :--- | :--- | :---: |
| `raine_bed` | 莱恩的单人床 | 第 2 次 `+25 G`、`flag_found_bed_coins` | 探索度 `+4%` | — |
| `raine_compass` | 父亲留下的旧罗盘 | 第 1 次解锁 `codex_raine_compass` | `flag_compass_inspected`、探索度 `+6%` | — |
| `raine_map_poster` | 墙上的苍环大陆草图 | 揭示父亲红字“大司南仪并非兵器” | 探索度 `+5%` | — |
| `raine_window` | 朝向广场的阁楼木窗 | 第 2 次解锁 `codex_wheat_slime` | 探索度 `+4%` | — |
| `raine_bookshelf` | 塞满游记的松木书架 | 第 1 次 `book_greenfield_guide`；第 2 次 `book_sol_chronicle` | 解锁 `book_battle_memo`、探索度 `+5%` | — |
| `raine_wardrobe` | 旅行斗篷衣柜 | 像素主角穿搭铁律彩蛋 | — | — |
| `raine_desk` | 沾满墨水的制图桌 | 提示带烤肉串与烤小鱼出门 | 探索度 `+5%` | — |

### 4.2 `room_wheat_town`（7 物件 + 2 NPC，地图探索度 `+47%`）

| `id` | 名称 | 普通多阶段产出 | 莱恩【勘察】产出 | 希尔达【请客】产出 |
| :--- | :--- | :--- | :--- | :--- |
| `pickle_jar_01` | 老巴叔的腌菜缸 | 第 1 次 `flag_seen_pickle_seal` + 解锁 `skit_shield_egg` | `codex_pickle_jar`、探索度 `+10%` | 消耗 `roast_skewer` → `wind_pickle ×1`、`flag_traded_wind_pickle` |
| `cat_dough` | 橘猫“面团” | 2 阶段萌系吐槽 | 探索度 `+5%` | 消耗 `baked_small_fish` → `old_copper_coin ×1`、`codex_cat_dough`、`flag_fed_cat_dough` |
| `notice_board_01` | 风铃驿站告示牌 | 第 1 次解锁 `skit_noah_lost` | `codex_windmill_golem`、探索度 `+8%` | — |
| `town_windmill` | 麦穗镇旧风车 | 呼应《防呆指南》炒面梗 | 揭示旧帝国白石塔基、探索度 `+8%` | — |
| `town_haystack` | 压出人形坑的干草堆 | 第 2 次获得 `roland_kerchief ×1` | 45° 抛物线吐槽、探索度 `+5%` | — |
| `town_well` | 广场古石井 | JRPG 井底彩蛋吐槽 | — | — |
| `town_mailbox` | 老邮差乔的蓝色信箱 | 埋下老邮差乔与父亲手绘图伏笔 | 探索度 `+5%` | — |
| `npc_uncle_ba` | 老巴叔 | 2 个分支选项 → `flag_talked_uncle_ba` | 围裙黄瓜彩蛋 | 消耗 `roast_skewer` → `+30 G` |
| `npc_roland` | 骑士团长·罗兰 | 第 1 次解锁 `codex_roland_cape` | 发现盔甲补丁、探索度 `+6%` | 消耗 `roast_skewer` → `old_gear ×1` |

---

## 五、M3 / M4 新增房间详设（可直接转 JSON 开发）

### 5.1 `room_windbell_road`（风铃驿道与遗迹外围 · M3 必做）
- **布局结构**（约 `26 × 16` 瓦片）：西接麦穗镇广场，中段为麦田与风铃木路牌构成的乡间小路（含 1 处草丛捷径宝箱），东接旧风车岭遗迹石阶，西北岔路通往西境关口（M4 解锁）。
- **明雷遇敌编队**（教学强度，玩家 Lv.3 轻松体验 Break + Boost）：
  1. 编队 A：`wheat_slime ×2`（首战引导：火/风弱点、护盾 2，鼓励用莱恩疾风二连矢与希尔达火技破防）。
  2. 编队 B：`wheat_slime ×1 + grumpy_scarecrow ×1`（M4 补齐常规怪：暴躁稻草人，弱点：弓/火，护盾 3）。
- **核心物件与 NPC（计划 `+6%` 探索度）**：
  - `road_signpost_01`（风铃驿道路标）：普通调查标明东南西北方向；莱恩【勘察】发现刻着父亲十年前留下的制图基准点标记（探索度 `+3%`）。
  - `road_chest_01`（麦田边旅行木箱）：获得 `roast_skewer ×2` + `baked_small_fish ×1`（补给料理，防玩家把初始烤串请光）。
  - `road_stone_pillar`（倾斜的古代风纹界碑）：莱恩【勘察】记录旧帝国风脉边界（探索度 `+3%`）。
  - `npc_postman_joe`（M4 登场，在路边树荫下喝茶的老邮差·乔）：触发贯穿支线 **「迟到的第一封信」**。

### 5.2 `room_old_windmill_ruin`（旧风车岭遗迹 · M3 简版 / M4 机关完整版）
- **布局结构**（约 `22 × 20` 瓦片）：古代白石与生锈铜齿轮风格；入口为风道前厅，中段为风车风道转向解谜区（M4），最深处为圆形星纹广场（序章 Boss 战场地）。
- **专属迷宫机关设计（M4）：风车风道与叶片转向**
  - 广场左右各设 1 座 **`ruin_wind_dial_L` / `ruin_wind_dial_R`**（古代青铜风向转盘），按 `Z` 顺时针旋转 `90°`（北/东/南/西）。
  - 莱恩对遗迹石碑 `ruin_mural_01` 发动【勘察】可直接读出正确风向口诀：“青风自西南生，吹向东北星门”（同时给予探索度 `+4%`）。
  - **解谜反馈**：左盘对准东（吹散挡在隐藏宝箱前的千年干草堆 → 获首枚词条饰品 **「制图师护目镜」**：战斗开场自动揭露 1 名随机敌人的 1 个弱点）；双盘同时对准北/东北风口 → 齿轮咬合、风力吊桥降下（置 `flag_ruin_wind_puzzle_solved = true`）。
- **序章 Boss 战：`windmill_golem`（锈蚀风车傀儡）**
  - 触发方式：靠近星纹广场中央，先播放短演出（罗兰的披风被傀儡风压吹翻盖在脸上，大喊“制图师，这尊古代铁疙瘩交给你殿后，我先整理仪容！”），随后进入正式回合制 Boss 战。
  - 战斗教学定位：`HP 320`、`Shield 4`、弱点 `[bow, fire, axe]`——莱恩短弓多段 + Boost 可一回合猛削护盾，希尔达秘银盾承伤 + 料理稳血，让玩家切身体验 **Break `1.5×` 爆发爽感**。
  - 战后回报：置 `flag_boss_windmill_defeated = true`；掉落 `old_gear ×1`、`+80 G`；老巴叔赶来把青风之印爽快借给莱恩（自己拎着旧平底锅回去压萝卜）→ 置 `flag_prologue_seal_obtained = true`，解锁首个 **「青风之印」共鸣槽** 与探索度 `+4%`。

### 5.3 `room_windbell_inn`（风铃驿站室内 · M4 扩展）
- **功能定位**：序章休整据点——与旅店柜台对话可免费休息回满 HP/SP、呼出存档槽、回看营火小剧场。
- **核心 NPC 与彩蛋**：
  - `npc_mayor_barton`（老镇长·巴顿）：《防呆指南》作者，兼任老邮差乔第 1 封信《给老镇长的欠条与鱼干清单》收件人；交信后讲述莱恩父亲十年前偷喂胖“面团太奶奶”的往事，奖励词条饰品 **「旧风车铜徽」**（全队探索/战斗初始速度小幅提升）。
  - `inn_stove_01`（修得锃亮的大铁灶）：调查触发回忆前夜希尔达一盾拍飞恶霸、顺手焊好漏气烟囱的温馨对话。
  - **关键物品回收彩蛋**：若背包持有 `roland_kerchief`（从广场干草堆摸出），在此或广场交还给罗兰，触发他满脸通红否认“这桂花香味绝不是本团长的！”的专属对话，并获赠 `roast_skewer ×2` + `+40 G`。

### 5.4 `room_west_border_gate`（西境峡谷关口 · M4 扩展）
- 通往第一章赤铜峡谷的界碑山道；当 `flag_prologue_seal_obtained == true` 且玩家踏入关口，触发老巴叔与罗兰（披风再次挂在界碑树枝上）送别小剧场，青风之印与旧罗盘共振指向红烟堡方向，置 `flag_prologue_completed = true`，序章 Demo 完美收官。

---

## 六、风车绿野探索度 `100%` 核算表

| 来源模块 | 阶段 | 探索度增量 | 明细 |
| :--- | :---: | :---: | :--- |
| 新游戏初始值 | 已实装 | `10%` | `GameState.reset_new_game()` 默认给莱恩家乡基础认知 `10%` |
| `room_raine_house`（6 处【勘察】） | 已实装 | `+29%` | 床(4) + 罗盘(6) + 草图(5) + 木窗(4) + 书架(5) + 制图桌(5) |
| `room_wheat_town`（7 处【勘察】） | 已实装 | `+47%` | 腌菜缸(10) + 面团(5) + 告示牌(8) + 罗兰(6) + 风车(8) + 草堆(5) + 信箱(5) |
| `room_windbell_road`（2 处【勘察】） | M3 新增 | `+6%` | 驿道路标(3) + 古代风纹界碑(3) |
| `room_old_windmill_ruin`（机关 + Boss） | M3/M4 新增 | `+8%` | 遗迹石碑勘察(4) + 回收青风之印(4) |
| **全区域合计** | — | **`100%`** | 严丝合缝达成 `100%`（`GameState.get_region_progress` 自带 `clampi(0, 100)` 兜底） |

---

## 七、中后期回访彩蛋清单（给未来章节预留接口）

等其他 4 位主角陆续入队后，带他们回到麦穗镇可触发专属地图指令隐藏反馈，强化“世界是活的”的沉浸感：
- **诺亚【考据】→ `notice_board_01`**：慌张辩解《绿野野菇图鉴》明明托邮差鸽还回来了，“好吧，它半路飞去追面包车了”。
- **阿木【安抚】→ `cat_dough`**：听懂橘猫面团打哈欠放话：“风车根本不是风吹动的，是我半夜用眼神盯着它才不敢偷懒。”
- **菲娜【议价/顺手】→ `npc_roland`**：顺手摸出《白风骑士团本月披风缝补报销单（被拒第 7 次）》，解锁隐藏趣味见闻录。
- **卡西姆【讲古】→ `room_windbell_inn`**：向老镇长讲起十年前在白沙偶遇莱恩父亲的往事，触发隐藏营火小剧场。
