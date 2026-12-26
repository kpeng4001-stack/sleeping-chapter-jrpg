# 地域蓝图 00：风车绿野 · 艾尔兰德（序章 Demo）

> **所属章节**：序章《压在腌菜缸上的古代圣器》｜**区域 ID**：`greenfield`  
> [序章分场与对白](00_greenfield_story.md) · [故事总纲](../story_bible.md) · [开关登记](../flag_registry.md) · [数据契约](../data_schema.md) · [视觉色板](../art_bible.md)
>
> **当前可玩到 M3.3**　阁楼、广场、驿道和[响铃牧场](../chimes/README.md)四图已开放。M3.4 在现有图内补演出与交印。M4 再增加驿站、独立遗迹、关口三图。示意图同时列出已实装和规划节点。

---

## 一、地域核心档案

| 项目 | 设定值 |
| :--- | :--- |
| **在队主角** | 莱恩（【勘察】）+ 希尔达（【请客】），开局即双人同行 |
| **核心配角** | 老巴叔、骑士团长·罗兰、老镇长·巴顿、老邮差·乔、白风骑士团副官甲乙（M4） |
| **视觉与音频** | 麦黄 `#E8C56B` / 草绿 `#6FA85B` / 红瓦 `#D95B43`｜BGM：`bgm_greenfield`、`bgm_battle_normal`、`bgm_boss_chapter` |
| **专属迷宫机关** | **风车风道与叶片转向**（转动风向转盘切换气流，吹散挡路干草垛、驱动古代风力石桥） |
| **镇域风信印** | **青风之印**（M3.4 交印后解锁共鸣原型，效果见[数值预算](../balance_and_formulas.md)） |
| **预计体验时长** | M3 切片约 `10` 分钟；M4 主线六图约 `10~15` 分钟 |

---

## 二、主线六图与牧场支路

```mermaid
flowchart TB
    RH["room_raine_house<br/>莱恩阁楼小屋<br/>[已实装]"] <-->|"楼梯 / 屋门"| WT["room_wheat_town<br/>麦穗镇广场<br/>[已实装]"]
    WT <-->|"驿站大门"| WI["room_windbell_inn<br/>风铃驿站室内<br/>[M4 扩展]"]
    WT <-->|"东出镇口"| WR["room_windbell_road<br/>风铃驿道与遗迹外围<br/>[M3.2 已实装]"]
    WR <-->|"补给箱南侧"| BM["room_bell_meadow<br/>响铃牧场 · 第七声铃<br/>[已实装支线]"]
    WR <-->|"遗迹石拱门"| RU["room_old_windmill_ruin<br/>旧风车岭遗迹 & Boss 厅<br/>[M4 独立地图]"]
    WR <-->|"西北石桥关口"| BG["room_west_border_gate<br/>西境峡谷关口<br/>[M4 扩展 → 接第一章赤铜峡谷]"]
```

### 2.1 房间与传送门清单（`rooms.json` / 未来 `data/regions/greenfield/rooms.json`）

| 房间 ID | 名称 | 状态 | 定位与核心玩法 | 连通传送门（`target_room` : `target_spawn`） |
| :--- | :--- | :---: | :--- | :--- |
| `room_raine_house` | 麦穗镇 · 莱恩的阁楼小屋 | **已实装** | 开场苏醒、操作引导、7 处高密度交互与 3 本藏书收录 | `portal_to_wheat_town` → `room_wheat_town:from_house` |
| `room_wheat_town` | 风车绿野 · 麦穗镇广场 | **已实装** | 腌菜缸名场面、罗兰摔倒后的草垛、橘猫收税、告示牌、7 物件 + 4 NPC | `portal_to_raine_house` → `room_raine_house:from_town`<br/>*[M3.2 已实装]* `portal_to_windbell_road` → `room_windbell_road:from_town`<br/>*[M4 新增]* `portal_to_windbell_inn` → `room_windbell_inn:from_town` |
| `room_windbell_road` | 风车绿野 · 风铃驿道 | **M3.2 已实装** | 路标、木箱、界碑、两组明雷。罗兰演出待 M3.4 | `from_town` ↔ `room_wheat_town:from_road`<br/>`portal_to_meadow` → `room_bell_meadow:from_road`<br/>*[M4]* `to_ruin` → `room_old_windmill_ruin:from_road`<br/>*[M4]* `to_border_gate` → `room_west_border_gate:from_road` |
| `room_bell_meadow` | 风车绿野 · 响铃牧场 | **已实装** | 四组明雷、三份证词、铜铃悬挂选择 | `portal_back_to_road` → `room_windbell_road:from_meadow` |
| `room_old_windmill_ruin` | 旧风车岭 · 古代风道遗迹 | **M4 扩展** | 双转盘、隐藏宝箱，承接驿道现有傀儡战与演出 | `from_road` ↔ `room_windbell_road:from_ruin` |
| `room_windbell_inn` | 麦穗镇 · 风铃驿站 | **M4 扩展** | 旅店免费休整/营火回看/存档点、巴顿的旧账簿（收信人仍在广场）、回忆前夜希尔达修灶彩蛋 | `from_town` ↔ `room_wheat_town:from_inn` |
| `room_west_border_gate` | 艾尔兰德 · 西境峡谷关口 | **M4 扩展** | 序章收尾送别、罗兰与老巴叔道别、青风之印指向西北赤铜峡谷的启程演出（序章 Demo 终点） | `from_road` ↔ `room_windbell_road:from_gate`<br/>*[M5]* `to_copper_canyon` → 第一章入口 |

---

## 三、主线剧情流与 Flag 状态机（防软锁闭环）

### 3.1 M3.3 实际流程

```mermaid
flowchart LR
    A["阁楼开场"] --> B["进镇引导"]
    B --> C["普通调查腌菜缸"]
    C --> D["东口放行"]
    D --> E["驿道东端触碰傀儡"]
    E --> F["胜利结算、清除明雷、自动保存"]
    E -->|全灭| G["广场石井复活"]
    G --> D
    B -.可选.-> H["老巴叔、乔与巴顿、草垛手帕"]
    D -.可绕行.-> I["双史莱姆"]
    D -.可选.-> J["响铃牧场 · 第七声铃"]
```

东口只读 `flag_seen_pickle_seal`。未调查时由 `dlg_road_closed` 指路。普通调查与【勘察】分开计数。史莱姆胜利只清本组明雷。全灭保留物件、开关和已扣消耗品，满血回城并支付[热茶费](../balance_and_formulas.md)。

### 3.2 后续演出与旧档入口

| 阶段 | 触发与结果 | 失败、重访与存读档 |
| --- | --- | --- |
| M3.4 战前 | 第一次触碰傀儡先演罗兰守车，结束写 `flag_roland_headed_to_ruin`，随后开战 | 再战不重播。老巴叔、旧罗盘只影响用词 |
| M3.4 战后 | 已有 `flag_boss_windmill_defeated`，尚无 `flag_prologue_seal_obtained` 时接分场 05–06 | 战后结算或读档进入驿道均检查。旧档缺战前标记也能交印，不能重发战利品 |
| M3.4 交印 | 老巴叔借印、罗兰赠制图师护目镜，开共鸣，换锅压缸，写 `flag_prologue_seal_obtained` | 完整提交后更新自动档。未勘察缸者仍可通过缸盖上的星纹压痕补全原见闻与探索度 |
| M4 遗迹 | 新路线先解双盘，写 `flag_ruin_wind_puzzle_solved` 后过桥。战斗和战前演出迁至桥后 | 保留旧通关状态，已胜利者可直接过桥。未交印者在驿道或遗迹补演同一段，首次完成后关闭两处入口 |
| M4 送别 | 携印到西境关口，写 `flag_prologue_completed`，开放第一章 | 回访仍可交信、还手帕和搜集。罗兰回广场，未完成的互动保留 |

---

## 四、已实装房间内容清单（阁楼与广场，驿道见 §5.1）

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

### 4.2 `room_wheat_town`（7 物件 + 4 NPC，地图探索度 `+57%`）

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
| `npc_postman_joe` | 老邮差·乔 | 开始第一封信支线 | `codex_dandelion_sprite`、探索度 `+5%` | 烤肉串换香烤小鱼 |
| `npc_mayor_barton` | 老镇长·巴顿 | 交信一次获得 `35 G` | `codex_lost_ram`、探索度 `+5%` | 烤肉串换 `25 G` |

---

## 五、M3 / M4 新增房间详设（按标记分阶段接入）

### 5.1 `room_windbell_road`（风铃驿道与遗迹外围 · M3.2 已实装）

当前版本将旧风车岭前厅并入驿道东端，触碰傀儡即可挑战。胜利写入 `flag_boss_windmill_defeated`。以下独立遗迹地图、演出、机关和交印情节为后续扩展。

- **布局结构**（`30 × 18` 瓦片）：西接麦穗镇广场，中段为麦田与风铃木路牌构成的乡间小路（含 1 处草丛捷径宝箱），东接旧风车岭遗迹石阶，西北岔路通往西境关口（M4 解锁）。
- **明雷遇敌编队**（教学强度，玩家 Lv.3 轻松体验 Break + Boost）：
  1. 编队 A（M3.2 可挑战 `windbell_slimes`）：`wheat_slime ×2`（路牌提示：火/风弱点、护盾 2，鼓励用莱恩疾风二连矢与希尔达火技破防）。
  2. 编队 B：`wheat_slime ×1 + grumpy_scarecrow ×1`（M4 补齐常规怪：暴躁稻草人，弱点：弓/火，护盾 3）。
- **核心物件与 NPC（已实装 `+6%` 探索度）**：
  - `road_signpost_01`（风铃驿道路标）：普通调查标明西往麦穗镇、东往旧风车岭、南往响铃牧场及风火提示；莱恩【勘察】发现刻着父亲十年前留下的制图基准点标记（探索度 `+3%`）。
  - `road_chest_01`（麦田边旅行木箱）：获得 `roast_skewer ×2` + `baked_small_fish ×1`（补给料理，防玩家把初始烤串请光）。
  - `road_stone_pillar`（倾斜的古代风纹界碑）：莱恩【勘察】记录旧帝国风脉边界（探索度 `+3%`）。
  - M4 可在驿道留乔的投递便条。接信与交信地点均保留在广场。

#### 5.1.1 `room_bell_meadow`（响铃牧场 · 已实装支路）

从补给箱南下，北口原路返回。四战可乱序，战后向莉娜、米拉、芬恩分别取证，再带喜鹊衔走的铃回托夫处。高挂与系在扶手上共享结算，回访不同。路牌出现七枚蹄印，四位新人物的勘察不加探索度。详见[第七声铃](../chimes/README.md)。不参与乔的六封信或风信印主线。

### 5.2 `room_old_windmill_ruin`（旧风车岭遗迹 · M4 独立地图）
- **布局结构**（约 `22 × 20` 瓦片）：古代白石与生锈铜齿轮风格；入口为风道前厅，中段为风车风道转向解谜区（M4），最深处为圆形星纹广场（序章 Boss 战场地）。
- **专属迷宫机关设计（M4）：风车风道与叶片转向**
  - 广场左右各设 1 座 **`ruin_wind_dial_L` / `ruin_wind_dial_R`**（古代青铜风向转盘），按 `Z` 顺时针旋转 `90°`（北/东/南/西）。
  - 莱恩对遗迹石碑 `ruin_mural_01` 发动【勘察】可直接读出正确风向口诀：“左盘迎北风，右盘向东开。两道风在东北角相会。”。
  - **解谜反馈**　左盘朝东会吹散干草，露出「旧风车铜徽」宝箱。左盘朝北、右盘朝东时，东北角风口驱动吊桥，写入 `flag_ruin_wind_puzzle_solved`。两个盘都只用四向，已放下的桥保持开启。
- **序章 Boss**　`windmill_guardian` 内含 `windmill_golem` 一只，M3.2 起在驿道东端可挑战，M4 迁入遗迹，不重复配置。当前 HP 320、盾 4、弱点弓 / 火 / 斧，不可撤退。
  - **已实装**　胜利得队伍经验 45、铜币 80、`old_gear ×1` 与对应见闻，写 `flag_boss_windmill_defeated`。
  - **待实装**　战前守车、战后改图与交印见[分场 04–06](00_greenfield_story.md)。护目镜只随交印发放一次。

### 5.3 `room_windbell_inn`（风铃驿站室内 · M4 扩展）
- **功能定位**：序章休整据点——与旅店柜台对话可免费休息回满 HP/SP、呼出存档槽、回看营火小剧场。
- **核心 NPC 与彩蛋**：
  - **巴顿的旧账簿**　交完广场的书迷来信才可翻阅夹页《给老镇长的欠条与鱼干清单》。巴顿记下莱恩父亲借指南针、喂胖面团太奶奶的往事。只补故事，保留广场已发的 35 铜币，不另计一封信。
  - `inn_stove_01`（修得锃亮的大铁灶）：调查触发回忆前夜希尔达一盾拍飞恶霸、顺手焊好漏气烟囱的温馨对话。
  - **关键物品回收彩蛋**：若背包持有 `roland_kerchief`（从广场干草堆摸出），在罗兰返回广场后交还给他，触发他满脸通红否认“这桂花香味绝不是本团长的！”的专属对话，并获赠 `roast_skewer ×2` + `+40 G`。

### 5.4 `room_west_border_gate`（西境峡谷关口 · M4 扩展）
- 通往第一章赤铜峡谷的界碑山道；当 `flag_prologue_seal_obtained == true` 且玩家踏入关口，触发老巴叔与罗兰（披风再次挂在界碑树枝上）送别小剧场，青风之印与旧罗盘共振指向红烟堡方向，置 `flag_prologue_completed = true`，序章 Demo 完美收官。

---

## 六、风车绿野探索度 `100%` 核算表

| 来源模块 | 阶段 | 探索度增量 | 明细 |
| :--- | :---: | :---: | :--- |
| 新游戏初始值 | 已实装 | `10%` | `GameState.reset_new_game()` 默认给莱恩家乡基础认知 `10%` |
| `room_raine_house`（6 处【勘察】） | 已实装 | `+29%` | 床(4) + 罗盘(6) + 草图(5) + 木窗(4) + 书架(5) + 制图桌(5) |
| `room_wheat_town`（9 处【勘察】） | 已实装 | `+57%` | 腌菜缸(10) + 面团(5) + 告示牌(8) + 罗兰(6) + 风车(8) + 草堆(5) + 信箱(5) + 乔(5) + 巴顿(5) |
| `room_windbell_road`（2 处【勘察】） | 已实装 | `+6%` | 驿道路标(3) + 古代风纹界碑(3) |
| **原始合计 / 显示上限** | **M3.3** | **`102% / 100%`** | 初始 10 + 阁楼 29 + 广场 57 + 驿道 6，现有存储与显示上限 100% |

已计入乔、巴顿的两次勘察。响铃牧场不加点。交印与独立遗迹暂不追加探索度；M4 若要求走遍主线六图才能达到 100%，需重分配已有点数并处理旧档。主线不以探索度为门槛。

---

## 七、中后期回访彩蛋清单（给未来章节预留接口）

等其他 4 位主角陆续入队后，带他们回到麦穗镇可触发专属地图指令隐藏反馈，强化“世界是活的”的沉浸感：
- **诺亚【考据】→ `notice_board_01`**：慌张辩解《绿野野菇图鉴》明明托邮差鸽还回来了，“好吧，它半路飞去追面包车了”。
- **阿木【安抚】→ `cat_dough`**：听懂橘猫面团打哈欠放话：“风车根本不是风吹动的，是我半夜用眼神盯着它才不敢偷懒。”
- **菲娜【议价/顺手】→ `npc_roland`**：顺手摸出《白风骑士团本月披风缝补报销单（被拒第 7 次）》，解锁隐藏趣味见闻录。
- **卡西姆【讲古】→ `room_windbell_inn`**：向老镇长讲起十年前在白沙偶遇莱恩父亲的往事，触发隐藏营火小剧场。
