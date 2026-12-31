# 地域蓝图 00：风车绿野 · 艾尔兰德（序章 Demo）

> **所属章节**：序章《压在腌菜缸上的古代圣器》｜**区域 ID**：`greenfield`  
> [序章分场与对白](00_greenfield_story.md) · [故事总纲](../story_bible.md) · [开关登记](../flag_registry.md) · [数据契约](../data_schema.md) · [视觉色板](../art_bible.md)
>
> **M4 主线已至送别**　现有 20 个房间，主路 6 个、回风地窖 1 个、[响铃牧场](../chimes/README.md) 1 个、[商街与驿站](../market/README.md) 8 个、四间居民会客室。西境关口可原路返回，署名后可从北侧进入[山口工坊](../reforge.md)。

---

## 一、地域核心档案

| 项目 | 设定值 |
| :--- | :--- |
| **在队主角** | 莱恩（【勘察】）+ 希尔达（【请客】）；新游戏阁楼独醒，麦穗镇广场石井边希尔达提前入队同行 |
| **核心配角** | 老巴叔、骑士团长·罗兰、老镇长·巴顿、老邮差·乔。两名副官仅在设定中 |
| **视觉与音频** | 麦黄 `#E8C56B` / 草绿 `#6FA85B` / 红瓦 `#D95B43`｜已接入地图、战斗与交印配乐，见[房间与事件](../audio.md#房间与事件) |
| **专属迷宫机关** | **风车风道与叶片转向**（转动风向转盘切换气流，吹散遮住铜扣箱的干草、驱动古代风力石桥） |
| **镇域风信印** | **青风之印**（M3.4 交印后解锁共鸣原型，效果见[数值预算](../balance_and_formulas.md)） |
| **预计体验时长** | M4 主路目标 `10~15` 分钟，见[分段计时与待验收项](../prologue_playtest.md) |

---

## 二、主路、牧场与麦穗镇室内地图

```mermaid
flowchart TB
    RH["莱恩家二楼阁楼"] <--> RL["一楼客厅"]
    RL <--> WT["麦穗镇 · 广场与南街集市"]
    WT <--> ST["六间独立店铺"]
    WT <--> HOME["四户人家 · 按接待时段开放"]
    WT <--> WI["风铃驿站一楼大堂"]
    WI <--> GU["二楼客房"]
    WT <-->|"东出镇口"| WR["风铃驿道"]
    WR <-->|"南侧小径"| BM["响铃牧场"]
    WR <-->|"东端石拱门"| RU["旧风车岭遗迹"]
    WR <-->|"北侧双灯石阶"| BG["西境关口"]
```

### 2.1 房间与传送门清单

[房间数据](../../data/regions/greenfield/rooms.json)中的坐标以逻辑像素计，每格 32 × 32 像素。下表列出目的房间和出生点。四个摊位同在南街集市，摊位间的通道向南通往手艺街。

| 房间 ID | 名称 | 宽 × 高（格） | 主要用途 | 出口目标（`target_room:target_spawn`） |
| --- | --- | --- | --- | --- |
| `room_raine_house` | 莱恩家 · 二楼阁楼 | 18 × 14 | 开场、个人物件与藏书 | `room_raine_living:from_attic` |
| `room_raine_living` | 莱恩家 · 一楼客厅 | 18 × 15 | 餐桌希尔达早饭留条、玄关旧地图筒与海靴、窗檐倒响铜风铃，南门去广场 | `room_wheat_town:from_house`<br/>`room_raine_house:from_town` |
| `room_wheat_town` | 麦穗镇 | 46 × 74 | 调查腌菜缸、交信、逛集市、查看导览、走访[十户民宅](../market/commons.md) | `room_raine_living:from_town`<br/>`room_windbell_road:from_town`<br/>`room_red_anvil:from_town`<br/>`room_field_goods:from_town`<br/>`room_mint_leaf:from_town`<br/>`room_golden_loaf:from_town`<br/>`room_blue_stitch:from_town`<br/>`room_north_star:from_town`<br/>`room_windbell_inn:from_town`<br/>`room_home_post:from_town`<br/>`room_home_fisher:from_town`<br/>`room_home_farm:from_town`<br/>`room_home_bird:from_town` |
| `room_home_post` | 麦穗镇 · 红邮筒小屋 | 18 × 15 | 乔和派珀的分信间，拜访居民和调查家具 | `room_wheat_town:from_home_post` |
| `room_home_fisher` | 麦穗镇 · 河湾渔家 | 18 × 15 | 韦德和奈拉的河边客厅，拜访居民和调查家具 | `room_wheat_town:from_home_fisher` |
| `room_home_farm` | 麦穗镇 · 麦秆小院 | 18 × 15 | 伯特家的谷物间，拜访居民和调查家具 | `room_wheat_town:from_home_farm` |
| `room_home_bird` | 麦穗镇 · 蓝雀小屋 | 18 × 15 | 伊里丝与朵莉的起居室，拜访居民和调查家具 | `room_wheat_town:from_home_bird` |
| `room_red_anvil` | 麦穗镇 · 红砧铁匠铺 | 18 × 15 | [布兰 · 武器与腕扣](../market/README.md#找店与认人) | `room_wheat_town:from_forge` |
| `room_field_goods` | 麦穗镇 · 四季杂货店 | 18 × 15 | 奈拉 · 旅行补给 | `room_wheat_town:from_supply` |
| `room_mint_leaf` | 麦穗镇 · 薄荷药房 | 18 × 15 | 奥里 · 药汤和茶 | `room_wheat_town:from_herbs` |
| `room_golden_loaf` | 麦穗镇 · 金穗面包坊 | 18 × 15 | 贝丝 · 麦包与蓝莓塔 | `room_wheat_town:from_bakery` |
| `room_blue_stitch` | 麦穗镇 · 蓝线裁缝铺 | 18 × 15 | 伊里丝 · 夹棉护带 | `room_wheat_town:from_tailor` |
| `room_north_star` | 麦穗镇 · 北辰地图店 | 18 × 15 | 索伦 · 黄铜路针 | `room_wheat_town:from_charts` |
| `room_windbell_inn` | 风铃驿站 · 一楼大堂 | 18 × 15 | 莫德 · 餐饮、账簿与大铁灶 | `room_wheat_town:from_inn`<br/>`room_inn_upstairs:from_lobby` |
| `room_inn_upstairs` | 风铃驿站 · 二楼客房 | 18 × 15 | 两间客房，任选一床休整 | `room_windbell_inn:from_guestroom` |
| `room_windbell_road` | 风车绿野 · 风铃驿道 | 30 × 18 | 史莱姆、补给箱与通往关口的石阶 | `room_wheat_town:from_road`<br/>`room_bell_meadow:from_road`<br/>`room_old_windmill_ruin:from_road`<br/>`room_west_border_gate:from_road` |
| `room_bell_meadow` | 风车绿野 · 响铃牧场 | 32 × 24 | 四组任务怪、五组游荡怪、三份证词、铜铃悬挂选择 | `room_windbell_road:from_meadow` |
| `room_old_windmill_ruin` | 旧风车岭 · 古代风道遗迹 | 26 × 22 | 双转盘、隐藏宝箱、桥后傀儡战与交印 | `room_windbell_road:from_ruin`<br/>`room_wind_cellar:from_ruin` |
| `room_wind_cellar` | 旧风车岭 · 回风地窖 | 34 × 26 | 练级支路、麦汤和星铃兔 | `room_old_windmill_ruin:from_cellar` |
| `room_west_border_gate` | 风车绿野 · 西境关口 | 24 × 17 | 送别演出与序章回访 | `room_copper_forge:from_gate`<br/>`room_windbell_road:from_gate` |

---

## 三、主线剧情流与 Flag 状态机（防软锁闭环）

### 3.1 M4 实际流程

```mermaid
flowchart LR
    Dream["黄窗惊梦 · 30秒"] --> Flash["点亮黄窗 → 青光惊醒"] --> A["破晓阁楼 08:00"]
    Dream -.跳过.-> A
    A --> Clues["自由查三线索+《永春之祸》残卷"] --> Living["客厅留条、旧筒与风铃"] --> B["进镇引导"]
    B --> Mail["蓝信箱退信遇乔"] --> Well["石井早饭 · 希尔达入队"] --> Jar["东北院勘察青风之印、现场响钟"]
    Jar --> D["东口直接放行"]
    D --> R["驿道东端石拱门进入遗迹"]
    R --> E["左北右东放桥，过桥触碰傀儡"]
    R -.断柱与盘座的红刻痕.-> S["测绘师的暗格 · 鹰嘴分规"]
    R -.左盘朝东.-> T["铜扣箱 · 旧风车铜徽"]
    E --> K["首次演罗兰守车，随后开战"]
    K --> F["胜利结算、自动保存"]
    F --> Redraw["原图补绘新桥（flag_bridge_redrawn）"]
    Redraw --> Return["回麦穗镇老巴叔院借印、赠镜与红烟堡急单"]
    Return --> N["整备后沿驿道北上西境关口"]
    N --> Book["翻面、填写去向、共同署名"] --> P["标题结束自动保存，可回访"]
    K -->|全灭| G["广场石井复活"]
    G --> D
    Well -.自由逛镇.-> H["老巴叔、乔与巴顿、草垛手帕"]
    D -.可绕行.-> I["双史莱姆"]
    D -.可选.-> J["响铃牧场 · 第七声铃"]
```

东口仍读 `flag_seen_pickle_seal`。阁楼调查期不锁楼梯；独行出门后在蓝信箱遇乔、石井边遇希尔达即正式双人同行，随后可自由逛镇再去东北角腌菜缸触发青风之印与路钟，一次写入调查与东口放行。补绘新桥后返回麦穗镇触发老巴叔院子交印。普通调查与【勘察】分开计数。史莱姆胜利只清本组明雷。全灭保留物件、开关和已扣消耗品，满血回城并支付[热茶费](../balance_and_formulas.md)。

### 3.2 演出、旧档入口与后续规划

| 阶段 | 触发与结果 | 失败、重访与存读档 |
| --- | --- | --- |
| M3.4 战前 | 第一次触碰傀儡先演罗兰守车，统一因果为破晓怪风早唤醒、落桥风鸣触发拔楔，结束写 `flag_roland_headed_to_ruin` 后开战 | 再战不重播。老巴叔、旧罗盘只影响用词 |
| M3.4 战后 | 已有 `flag_boss_windmill_defeated` 且尚无 `flag_bridge_redrawn` 时接分场 05，在父亲原图补绘风车湾新桥后写入 `flag_bridge_redrawn` | 胜利结算、进入遗迹或读回驿道均检查。未改图的中断档从分场 05 重来，不重发战利品 |
| B1 回镇交印 | 已有 `flag_bridge_redrawn` 且尚无 `flag_prologue_seal_obtained` 时，返回麦穗镇由 `room_wheat_town.arrival` 触发分场 06：老巴叔借印换锅、罗兰赠镜发通行证、红烟堡米娅急单，写 `flag_prologue_seal_obtained` | 完整提交后更新自动档并恢复罗兰巡逻。未勘察缸者仍可通过缸盖上的星纹压痕补全原见闻与探索度 |
| M4 遗迹 | 新路线先解双盘，写 `flag_ruin_wind_puzzle_solved` 后过桥。战斗和战前演出迁至桥后 | 保留旧通关状态，已胜利者可直接过桥。已战败未改图者在驿道或遗迹补演分场 05 |
| M4 送别 | 携印到西境关口，署名并确认标题后写 `flag_prologue_completed`，序章完结 | 可回访交信、归还手帕、看修灶回忆和搜集。北上可在山口工坊重铸，向西进入[第一章主线](01_red_canyon_story.md) |

---

## 四、已实装房间内容清单（阁楼与广场，驿道见 §5.1）

### 4.1 `room_raine_house`（7 物件，地图探索度 `+29%`）

阁楼的制图桌在房间配置绑定后绘制接长的油纸与黄窗，正常、跳过和旧档共用同一桌面。

| `id` | 名称 | 普通多阶段产出 | 莱恩【勘察】产出 | 希尔达【请客】 |
| :--- | :--- | :--- | :--- | :---: |
| `raine_bed` | 莱恩的单人床 | 第 2 次 `+25 G`、`flag_found_bed_coins` | 探索度 `+4%` | — |
| `raine_compass` | 父亲留下的旧罗盘 | 第 1 次旋转翻盖勘察星纹、看寄件签并解锁 `codex_raine_compass` | `flag_compass_inspected`、探索度 `+6%` | — |
| `raine_map_poster` | 墙上的苍环大陆草图 | 第 1 次点读苍环四处图钉、见父亲红字“大司南仪并非兵器” | 探索度 `+5%` | — |
| `raine_window` | 朝向广场的阁楼木窗 | 第 1 次推窗观象、放大拓描缺角「登」字；第 2 次解锁 `codex_wheat_slime` | 探索度 `+4%` | — |
| `raine_bookshelf` | 塞满游记的松木书架 | 第 1 次翻阅四幅插画版 `book_sol_chronicle`；第 2 次解锁 `book_greenfield_guide` | 解锁 `book_battle_memo`、探索度 `+5%` | — |
| `raine_wardrobe` | 旅行斗篷衣柜 | 三件长短不同的旧披风 | — | — |
| `raine_desk` | 沾满墨水的制图桌 | 独行时看童年油纸；结伴后一起对照菜单上的缺口 | 探索度 `+5%` | — |

### 4.2 `room_wheat_town`（9 物件 + 10 户门前调查点 + 10 名室外登记居民，地图探索度 `+57%`）

[十户民宅](../market/commons.md)的门前见闻不增加地图探索度。[四户](../market/family.md)可在接待时段进屋，每户有两件可调查的物品。

室外登记的居民包括下表四位任务角色、四名摊主（韦德、萝文、紫罗、塔里克）、信使派珀与学徒吉普。另有十名居民登记在店内。实际位置和人数随[作息与剧情](../market/life.md)变化。

| `id` | 名称 | 普通多阶段产出 | 莱恩【勘察】产出 | 希尔达【请客】产出 |
| :--- | :--- | :--- | :--- | :--- |
| `pickle_jar_01` | 老巴叔的腌菜缸 | 双人首次调查上演青风之印共鸣与东门路钟，写入 `flag_seen_pickle_seal`、计一次调查并解锁 `skit_shield_egg`。第二次看到缸里冒泡 | `codex_pickle_jar`、探索度 `+10%` | 消耗 `roast_skewer` → `wind_pickle ×1`、`flag_traded_wind_pickle` |
| `cat_dough` | 橘猫“面团” | 投喂前两段，投喂后改为摸肚皮 | 探索度 `+5%` | 消耗 `baked_small_fish` → `old_copper_coin ×1`、`codex_cat_dough`、`flag_fed_cat_dough` |
| `notice_board_01` | 风铃驿站告示牌 | 第 1 次解锁 `skit_noah_lost` | `codex_windmill_golem`、探索度 `+8%` | — |
| `town_windmill` | 麦穗镇旧风车 | 呼应《防呆指南》炒面梗 | 揭示旧帝国白石塔基、探索度 `+8%` | — |
| `town_haystack` | 压出人形坑的干草堆 | 第 2 次获得 `roland_kerchief ×1` | 循草梗找到靴跟印、探索度 `+5%` | — |
| `town_well` | 广场古石井 | 许愿铜板和莱恩小时候的愿望 | — | — |
| `town_mailbox` | 老邮差乔的蓝色信箱 | 旧告示提及上一趟送信，接信后可看到茶杯印 | 探索度 `+5%` | — |
| `town_market_sign` | 南街路标 | 四个摊位的分区与导览按键 | — | — |
| `town_south_sign` | 手艺街路牌 | 铁匠铺、裁缝铺与地图店方位 | — | — |
| `npc_uncle_ba` | 老巴叔 | 2 个分支选项 → `flag_talked_uncle_ba` | 围裙黄瓜彩蛋 | 消耗 `roast_skewer` → `+30 G` |
| `npc_roland` | 骑士团长·罗兰 | 首次解锁 `codex_roland_cape`，交印后可归还手帕 | 发现盔甲补丁、探索度 `+6%` | 消耗 `roast_skewer` → `old_gear ×1` |
| `npc_postman_joe` | 老邮差·乔 | 首次交谈开始第一封信支线并解锁 `codex_postman_joe` | `codex_dandelion_sprite`、探索度 `+5%` | 烤肉串换香烤小鱼 |
| `npc_mayor_barton` | 老镇长·巴顿 | 首次交谈或交信解锁稻草人见闻，交信另得 `35 G` 与账簿夹页 | `codex_lost_ram`、探索度 `+5%` | 烤肉串换 `25 G` |

---

## 五、M3 / M4 新增房间详设（按标记分阶段接入）

### 5.1 `room_windbell_road`（风铃驿道与遗迹外围 · M3.2 已实装）

从腌菜棚经南侧石阶和围栏缺口上大路，向东出镇。沿驿道从东端石拱门进入独立遗迹。驿道保留旧胜利档补交印入口。西南草地有落单的史莱姆，东南草地有稻草人与史莱姆结伴巡游。

- **布局结构**（`30 × 18` 瓦片）：西接麦穗镇广场，中段为麦田与风铃木路牌构成的乡间小路（麦田边有旅行补给箱），东端石拱门通旧风车岭，北侧石阶的三列踏步均可进入西境关口（取得青风之印后放行）。
- **明雷遇敌编队**（教学强度，玩家 Lv.3 轻松体验 Break + Boost）：
  - 固定编队 `windbell_slimes`：`wheat_slime ×2`（路牌提示：火/风弱点。敌人配表为护盾 2，鼓励用莱恩疾风二连矢与希尔达火技破防）。
  - 暴躁稻草人与邮袋鼹在响铃牧场西南的 `meadow_mail` 同场出现。
- **核心物件与 NPC（已实装 `+6%` 探索度）**：
  - `road_signpost_01`（风铃驿道路标）：普通调查标明西往麦穗镇、东往旧风车岭、南往响铃牧场及风火提示；莱恩【勘察】发现刻着父亲十年前留下的制图基准点标记（探索度 `+3%`）。
  - `road_chest_01`（麦田边旅行木箱）：获得 `roast_skewer ×2` + `baked_small_fish ×1`（战前料理，防玩家把初始烤串请光）。
  - `road_stone_pillar`（倾斜的古代风纹界碑）：莱恩【勘察】记录旧帝国风脉边界（探索度 `+3%`）。
  - 牧场收尾后，路牌多出七枚蹄印，仍可查四个方向。乔的接信和交信都在麦穗镇。

#### 5.1.1 `room_bell_meadow`（响铃牧场 · 已实装支路）

从补给箱南下，北口原路返回。东西田埂各有一组游荡怪，南侧另有一头 Lv.5 麦穗野猪。东北有桃瓣仙带队，西北有受蜂群和花瓣吸引的苔冠鹿王。[五组都可反复挑战](../balance_and_formulas.md#混编游荡怪)。四场任务战可乱序，战后向莉娜、米拉、芬恩分别取证，再带喜鹊衔走的铃回托夫处。高挂与系在扶手上共享结算，四位当事人各自记住挂铃的选择。路牌出现七枚蹄印，四位新人物的勘察不加探索度。详见[第七声铃](../chimes/README.md)。不参与乔的六封信或风信印主线。

### 5.2 `room_old_windmill_ruin`（旧风车岭遗迹 · M4 独立地图）
- **[两岸布局](../market/ridge.md)**（26 × 22 格）　南庭石碑居中，西支路通断柱暗格，东支路通干草堆。风盘嵌铜线指向中央石桥。北岸双鹰护栏外接两座风塔，圆形星纹广场给守卫、面粉车和队员留出站位。翼门封闭，南阶原路返回。
- **专属迷宫机关设计（M4）：风车风道与叶片转向**
  - 广场左右各设 1 座 **`ruin_wind_dial_l` / `ruin_wind_dial_r`**（古代青铜风向转盘），按 `Z` 顺时针旋转 `90°`（北/东/南/西）。
  - 石碑 `ruin_mural_01` 初读提示北风和朝阳，重读可反复查看左右盘的箭头。莱恩【勘察】可立即读出方向和干草线索。落桥后普通调查优先说明桥已锁定。
  - **解谜反馈**　左盘朝东会吹散干草，露出「旧风车铜徽」宝箱。左盘朝北、右盘朝东时，两股风在东北相遇，中央石桥落下，写入 `flag_ruin_wind_puzzle_solved`。两个盘都只用四向，已放下的桥保持开启。
  - **初始左南右北**　按左盘两次、右盘一次即可过桥。铜扣箱可在放桥前后开启，干草和宝箱各有独立开关。铜徽仅发放一次，领队饰品Ⅰ已有装备时存入行囊，饰品Ⅱ由玩家选择。机关和关口不另计探索度。
- **西侧可选机关 · 测绘师的暗格**　左盘西侧的 `ruin_survey_plate` 位于南岸，靠近才有调查提示。[现场](../market/gallery.html#ridge/marks.png)的两枚红三角呼应驿道路标，石碑仍只教放桥和干草。无需先查路标、转盘或触发任何剧情。
  - 按 Z 观察刻线石板。沿断柱尖头往下看，菱形钉与方钉在同一列。沿风盘座尖头向左看，圆钉与菱形钉在同一行。按菱形钉开暗格。两个错误各提示偏离的那一条线，随时可重试。Tab 选莱恩【勘察】可听一次解法，不代按也不领奖。
  - `flag_ruin_dividers_found` 只在选对且读完后写入。给 `hawk_dividers` 一把（饰品，攻击 +2），石板改为敞开的暗格，再查可读留言。可留到放桥、交印或送别后再来，不加探索度，不影响东侧宝箱。
- **[回风地窖](../market/ridge.md)**　交印后再读风道石碑可知入口。沿北岸罗盘向上推开铜门，南阶可原路返回。地窖的双怪、发条狮、星铃兔和麦汤都可反复体验，不占探索度。
- **南庭游荡怪**　刻线石板以西的发条鸮用「换班双啄」连击一人，弱盾和风。干草堆以东的麦穗松鼠用「麦芒扫尾」抢先横扫全队，弱弓和火。东南的铜盔兜虫会替伞帽邮差挡箭。三组都能从石铺路绕开，开桥和取宝无需交战。
- **序章 Boss**　`windmill_guardian` 内含 `windmill_golem` 一只，仅在遗迹北岸可挑战，桥未降下时也拒绝直接请求战斗。当前 HP 320、盾 4、弱点弓 / 火 / 斧，不可撤退。
  - **已实装**　胜利得队伍经验 45、铜币 80、`old_gear ×1` 与对应见闻，写 `flag_boss_windmill_defeated`。
  - **已实装**　战前守车、战后辨认车辙补绘桥址与交印见[分场 04–06](00_greenfield_story.md)。护目镜只随交印发放一次。

### 5.3 风铃驿站（`room_windbell_inn` 与 `room_inn_upstairs`）

一楼可向莫德购买餐饮。西北备餐区左边是账簿 `inn_display`，右边是大铁灶 `inn_stove_01`。东北角楼梯通往二楼。调查 `inn_west_bed` 或 `inn_east_bed` 可免费恢复 HP、SP，选择起床时间后自动保存。详见[休整与营业时间](../market/life.md)。手动存档和营火回看沿用通用菜单。

**已实装的账簿夹页**　把乔的书迷来信交给巴顿后，再调查一楼柜台账簿，可读《给老镇长的欠条与鱼干清单》。夹页讲述莱恩父亲借指南针、喂胖面团太奶奶的往事。交信前读过账簿、旧档已经交信都能回看。只在交信时获得 35 铜币，夹页不另计一封信或一本藏书。

**修灶回忆**　面向大铁灶按 Z，听两人讲初遇时希尔达拍飞恶霸、莱恩画烟道、两人一起修好烟囱的经过。可随时回看。只计普通调查次数，不发物品、不加探索度，也不要求先交信。

### 镇内回访 · 交还手帕

1. 在麦穗镇东门边，对 `town_haystack` 普通调查两次。第一次看到白布，第二次取得 `roland_kerchief`。勘察只给探索度，取过后再调查只能看到一张纸条。
2. 交印前可以一直带着手帕。东门路钟一响，罗兰就离镇守车。此时回镇、跨时段或读档均不会见到他，交印后恢复巡逻。按 M 查他的位置。空手时他会提示去草堆找，送别后仍可补做。
3. 持有手帕时与 `npc_roland` 交谈。选「先替他保管」保留物品，下次仍可交付。选「把金线手帕还给罗兰」，听完对白扣除一条手帕，写入 [`flag_returned_roland_kerchief`](../flag_registry.md)，获得 `roast_skewer ×2`、40 G 和 30 EXP。再访能看到手帕的新用途。任一选择均可补录罗兰见闻。
4. 支线沿用普通调查的存档时机，可按 F5 手动保存或切图自动保存。旧档按背包和交印状态判断，无需重取手帕。归还不改变【请客】次数，也不会自动招募罗兰。

### 5.4 `room_west_border_gate`（西境峡谷关口 · M4 已开放，24 × 17）
- 通往第一章赤铜峡谷的界碑山道；当 `flag_prologue_seal_obtained == true` 且玩家踏入关口，触发老巴叔与罗兰（披风再次挂在界碑树枝上）送别主线对白，亲手翻过纸条、填写去向、共同署名。标题结束确认时置 `flag_prologue_completed = true`，自动保存。若中途退出，读取入场自动档会重播送别。南侧可回驿道，再来可以在东侧里程碑旁重读签名页。

---

### 5.5 莱恩家客厅与专门店

`home_kettle`（餐桌与希尔达早饭留条）、`home_map_tube`（玄关父亲空皮地图筒与海靴）、`home_door_chime`（被东北怪风吹响的窗檐铜风铃）均在莱恩家一楼，与驿站一楼的铁灶分开。六间店的展示物分别为铁匠铺 `forge_display`、杂货店 `supply_display`、药房 `herbs_display`、面包坊 `bakery_display`、裁缝铺 `tailor_display`、地图店 `charts_display`。调查展示物读当地对白，找当班店员交易。货品见[商街清单](../market/README.md)，店员与访客到岗时间见[作息](../market/life.md)。

---

## 六、风车绿野探索度 `100%` 核算表

| 来源模块 | 阶段 | 探索度增量 | 明细 |
| :--- | :---: | :---: | :--- |
| 新游戏初始值 | 已实装 | `10%` | `GameState.reset_new_game()` 默认给莱恩家乡基础认知 `10%` |
| `room_raine_house`（6 处【勘察】） | 已实装 | `+29%` | 床(4) + 罗盘(6) + 草图(5) + 木窗(4) + 书架(5) + 制图桌(5) |
| `room_wheat_town`（9 处【勘察】） | 已实装 | `+57%` | 腌菜缸(10) + 面团(5) + 告示牌(8) + 罗兰(6) + 风车(8) + 草堆(5) + 信箱(5) + 乔(5) + 巴顿(5) |
| `room_windbell_road`（2 处【勘察】） | 已实装 | `+6%` | 驿道路标(3) + 古代风纹界碑(3) |
| **原始合计 / 显示上限** | **M4** | **`102% / 100%`** | 初始 10 + 阁楼 29 + 广场 57 + 驿道 6，现有存储与显示上限 100% |

共 17 处计分勘察，最小单项为 3 点，所以漏掉任意一处最多只有 99%。为兼容旧档保留原分配，最后一次只提示到 100% 实际增加的点数。牧场、交印和独立遗迹不加点，主线不以探索度为门槛。

---

## 七、中后期回访彩蛋清单（给未来章节预留接口）

等其他 4 位主角陆续入队后，带他们回到麦穗镇可触发专属地图指令隐藏反馈，强化“世界是活的”的沉浸感：
- **诺亚【考据】→ `notice_board_01`**：慌张辩解《绿野野菇图鉴》明明托邮差鸽还回来了，“好吧，它半路飞去追面包车了”。
- **阿木【安抚】→ `cat_dough`**：听懂橘猫面团打哈欠放话：“风车根本不是风吹动的，是我半夜用眼神盯着它才不敢偷懒。”
- **菲娜【议价/顺手】→ `npc_roland`**：顺手摸出《白风骑士团本月披风缝补报销单（被拒第 7 次）》，解锁隐藏趣味见闻录。
- **卡西姆【讲古】→ `room_windbell_inn`**：向老镇长讲起十年前在白沙偶遇莱恩父亲的往事，触发隐藏营火小剧场。
