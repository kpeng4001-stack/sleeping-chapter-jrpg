# 《风信纪行：苍环大陆》JSON 数据契约手册（Data Schema）

> **定位**：AI 批量编写或修改 `data/*.json` 时的严格结构契约。  
> **自动校验**：以下所有必需字段、枚举值与外键关系均由 [tools/validate_project.py](../tools/validate_project.py) 和 [tests/test_runner.gd](../tests/test_runner.gd) 自动检查。新增字段或新表时，须同步更新本文档与校验脚本。

---

## 1. 全局通用约定

### 1.1 ID 命名与前缀规范（全小写 `snake_case`）
| 实体类型 | 前缀 / 约定 | 示例 |
| :--- | :--- | :--- |
| 房间 | `room_*` | `room_raine_house`, `room_wheat_town` |
| 独立剧情对话 | `dlg_*` | `dlg_prologue_wakeup`, `dlg_wheat_town_intro` |
| 剧情开关 | `flag_*` | `flag_prologue_wakeup_done` |
| 藏书 | `book_*` | `book_greenfield_guide` |
| 见闻录 | `codex_*` | `codex_pickle_jar` |
| 营火小剧场 | `skit_*` | `skit_shield_egg` |
| NPC | `npc_*` | `npc_uncle_ba`, `npc_roland` |
| 技能 | `skill_*`（敌方特技可不带前缀或统一补 `skill_`） | `skill_gale_shot`, `heavy_sweep` |
| 角色 / 指令 / 道具 / 敌人 / 交互物 | 语义短名（全库唯一） | `raine`, `inspect`, `roast_skewer`, `windmill_golem`, `pickle_jar_01` |

### 1.2 通用子结构

#### A. 台词行 `DialogueLine`
```json
{
  "speaker": "莱恩",
  "portrait": "raine",
  "mood": "sweat",
  "text": "老巴叔居然真的把天降圣物拿来压酸萝卜了……"
}
```
- `text`（必填，非空字符串）。
- `speaker`（可选，默认 `"旁白"`）。
- `portrait`（可选，传 `portraits/<key>.png` 的 `<key>` 或完整 `res://...` 路径；为空或缺失自动回退 `narrator`）。
- `mood`（可选，默认 `"neutral"`），**合法枚举**（定义于 `GameConstants.VALID_MOODS`）：
  `neutral` | `happy` | `sweat` | `surprise` | `angry` | `embarrassed` | `sad` | `serious`

  简短角色键优先查找 `assets/sprites/windbell/faces/{portrait}_{mood}.png`，缺图和显式资源路径沿用原立绘。

#### B. 条件对象 `Condition`（用于 `interactables.json` 的 `default[].condition`）
所有已填键采用 **AND** 逻辑，空对象 `{}` 恒为真：
- `inspect_count_eq` (`int`)：该交互物当前调查次数等于指定值。
- `inspect_count_gte` (`int`)：该交互物当前调查次数大于等于指定值。
- `flag` (`string`) + `equals` (`bool`，默认 `true`)：判定 `GameState.has_flag(flag) == equals`。
- `min_explored_objects` (`int`)：当前房间已调查物件数 >= 指定值。

#### C. 副作用指令 `ActionEffect`（定义于 `GameConstants.VALID_EFFECT_TYPES`）
| `type` | 必填参数 | 可选参数 | 外键校验 |
| :--- | :--- | :--- | :--- |
| `add_item` | `id` (`string`) | `qty` (`int`, 默认 `1`) | `items.json` |
| `add_gold` | `amount` (`int`) | — | — |
| `unlock_book` | `id` (`string`) | — | `books.json` |
| `unlock_codex` | `id` (`string`) | — | `codex.json` |
| `unlock_skit` | `id` (`string`) | — | `skits.json` |
| `add_map_progress` | `amount` (`int`) | `region` (`string`, 默认 `"greenfield"`) | — |
| `set_flag` | `key` (`string`) | `value` (`bool`, 默认 `true`) | — |
| `toast` | `text` (`string`) | — | — |

---

## 2. 现有 16 张核心数据表契约（`data/*.json`）

> 所有文件顶层均为一个 JSON Object，包含唯一主键容器（如 `{"rooms": {...}}`）。下表按 `DataManager` 加载清单逐一列出。

### 2.1 `data/characters.json`（根键：`characters`）
可入队主角配置（当前 6 位主角）。
- **核心字段**：`id`, `name`, `english_name`, `age`, `title`, `region`, `region_name`, `role`, `weapon_type`, `element`, `path_action_id`（FK→`path_actions`）, `sprite_frames`（`res://*.tres`）, `hd_sprite`（可选，Route 1 `96×120` 高清大地图精灵 `res://*.png`）, `portrait`（`res://*.png`）, `initial_in_party` (`bool`), `stats` (`{level, max_hp, max_sp, atk, def, spd}`), `skills` (`string[]`, FK→`skills`), `bio`。

### 2.2 `data/path_actions.json`（根键：`path_actions`）
6 大地图指令元信息。
- **核心字段**：`id`, `name`, `actor_id`（FK→`characters`）, `description`, `fallback_lines` (`DialogueLine[]`，目标无专属反应时播放)。

### 2.3 `data/npcs.json`（根键：`npcs`）
可放置于房间的具名 NPC 外观与绑定。
- **核心字段**：`id`, `name`, `title`, `sprite_frames`（`res://*.tres`）, `hd_sprite`（可选，Route 1 高清精灵 `res://*.png`）, `portrait`（`res://*.png`）, `default_facing` (`up|down|left|right`), `interactable_id`（FK→`interactables`）。

### 2.4 `data/rooms.json`（根键：`rooms`）
房间地图网格、出生点、物件/NPC 布局与传送门。
- **核心字段**：
  - 基础：`id`, `name`, `region`, `subtitle`, `tileset`（`res://*.tres`）, `tile_size` (`32`), `width_tiles`, `height_tiles`, `origin` (`[x, y]`)。
  - Route 1 高清手绘场景模式（可选，存在 `backdrop_path` 时生效）：`backdrop_path`（`res://assets/maps/*.png`，`1080×810`）、`backdrop_scale`（默认 `1/3`）、`backdrop_offset` (`[x, y]`)、`collision_rects` (`[[x, y, w, h], ...]`，按逻辑坐标生成 `StaticBody2D` 墙体)；此时 `ground_grid` / `wall_grid` / `overhead_grid` 可留空 `[]`。
  - 出生点：`player_spawn` (`[x, y]`), `spawn_points` (`{ "<spawn_key>": [x, y] }`)。
  - 瓦片层：`legend` (`{ "<char>": [atlas_x, atlas_y] | null }`), `ground_grid`, `wall_grid`, `overhead_grid`（每个非空 grid 必须严格满足 `height_tiles` 行 × `width_tiles` 字符）。
  - `decorations[]`（可选纯视觉装饰层）：`sprite_path`（`res://`）、`pos` (`[x, y]`)、`layer`（`back` 底层 / `ysort` 随角色纵深排序 / `front` 顶层光束彩旗）、`flip_h`、`z_index`。
  - `ambience`（可选环境氛围）：`{ "particles": "dust_motes" | "wind_petals" }`。
  - `interactables[]`：`id`（FK→`interactables`）, `pos` (`[x, y]`), `hotspot_only`（可选 `bool`，为 `true` 时隐藏物件贴图、直接附着于底图手绘地标并显示金色呼吸闪光提示）, `hd_sprite`（可选高清精灵 `res://*.png`）, `solid`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`, `gentle_breathe`, `z_index`。
  - `npcs[]`：`npc_id`（FK→`npcs`）, `pos`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`。
  - `portals[]`：`id`, `label`, `pos`, `size`, `sprite_path`（可选 `res://`）, `target_room`（FK→`rooms`）, `target_spawn`（目标房间存在的出生点）。`show_label` 为可选布尔值，开启后显示路标。`requires_flag` 与 `blocked_dialogue` 成对出现，未达成时播放提示。
  - `encounters[]`（可选）：`id` 引用战斗编队，`pos` 为明雷脚点，`size` 为接触区域的正宽高，`scale` 为正数。以首个敌人的精灵作标记，每处明雷使用独立编队 ID。
- **强约束**：`interactables.json` 中定义的每一项都必须在 `rooms.json` 的 `interactables[]` 或 `npcs[]`（通过 `npc.interactable_id`）中被放置，禁止孤儿交互物。

- 房间 `npcs[]` 可成对指定开关 `absent_after` 与 `return_after`。前者为真且后者为假时不生成该 NPC。

#### 遗迹机关和送别（M4）

- `wind_puzzle.labels` 按北、东、南、西排列。每条 `rules[]` 的 `directions` 将同房间风盘 ID 映射至 `up/right/down/left`。首项动作须为置真的独立 `set_flag`，开关已写入时跳过整条规则。落桥要求双盘同时匹配。
- `wind_puzzle.bridge` 的 `rect` 为墙层图块矩形 `[左列, 上行, 宽, 高]`，`sprite_path` 为桥面。桥的 `flag` 对应本房间明雷的 `requires_flag`，`legacy_flag` 引用该编队的胜利开关。旧档已胜利则进遗迹时补开桥。
- `resume_encounters[]` 引用已迁走的剧情编队，只能补演已胜利的战后对白。`encounter_stage_offset` 对镜头和整组角色、道具施加房间像素平移。战斗准入只读实际的 `encounters[]`。
- `arrival` 指定 `requires_flag`、`dialogue` 和 `complete_flag`。进入或读回房间时，满足前置且未完成才播放。对白结束写入完成开关并保存。

### 2.5 `data/interactables.json`（根键：`interactables`）
场景物件与 NPC 的多阶段对话、选项分支与地图指令反应。
```json
{
  "pickle_jar_01": {
    "id": "pickle_jar_01",
    "room": "room_wheat_town",
    "display_name": "老巴叔的腌菜缸",
    "sprite_path": "res://assets/sprites/props/pickle_jar.png",
    "default": [
      {
        "condition": { "inspect_count_eq": 0 },
        "lines": [ /* DialogueLine[] */ ],
        "choices": [
          { "label": "选项文案", "lines": [ /* DialogueLine[] */ ], "actions": [ /* ActionEffect[] */ ] }
        ],
        "actions": [ /* ActionEffect[] */ ]
      }
    ],
    "path_actions": {
      "inspect": {
        "actor": "raine",
        "cost_item": "",
        "lines": [ /* DialogueLine[] */ ],
        "actions": [ /* ActionEffect[] */ ]
      }
    }
  }
}
```
- `room`（FK→`rooms`），`sprite_path`（NPC 可为空字符串，因外观走 `npcs.json` 的 `sprite_frames`）。
- 可选 `wind_dial.initial` 为初始朝向，旋转次数沿用 `inspect_counts`，按四取余恢复朝向。风盘直接响应调查键，无需默认对白。
- 可选 `sprite_variant: {flag, path, display_name?}` 在开关为真时替换贴图和可选名称，沿用原交互 ID、调查计数与见闻记录。
- `path_actions.<action_id>` 的键必须存在于 `path_actions.json`；若填 `cost_item` 必须存在于 `items.json`。

### 2.6 `data/dialogues.json`（根键：`dialogues`）
由剧情事件/进房触发的独立演出对话。
- 可选 `lines[].condition` 按对话开始时的状态筛选，支持 `{"flag": "flag_talked_uncle_ba", "equals": false}`。遭遇剧情每段至少保留一行无条件台词。
- 演出可配置标题 `title` 和 `staging`。镜头中心 `focus` 与脚底 `pos` 均为房间像素坐标 `[x,y]`。`actors[]` 指定角色或 NPC 的 `id`、`pos`、`facing`（四向）。可选 `props[]` 指定 `sprite_path`、`pos` 与正数 `scale`（默认 1）。
- **核心字段**：`id`, `lines` (`DialogueLine[]`), `actions` (`ActionEffect[]`)。

### 2.7 `data/books.json`（根键：`books`）
《风物书架》双页可翻阅藏书。
- **核心字段**：`id`, `title`, `author`, `publisher`, `category`, `pages`（非空数组，每页含必填非空 `body` 与可选 `footnotes: string[]`）。

### 2.8 `data/skits.json`（根键：`skits`）
营火小剧场（按 `H` 或在手账中回看）。
- **核心字段**：`id`, `title`, `participants` (`string[]`, FK→`characters`), `lines` (`DialogueLine[]`)。

### 2.9 `data/codex.json`（根键：`entries` —— 注意根键名不是 `codex`）
《万物见闻录》词条。
- **核心字段**：`id`, `category`, `title`, `subtitle`, `description`, `roast_note`。

### 2.10 `data/items.json`（根键：`items`）
道具、料理、关键物与战利品。
- **核心字段**：`id`, `name`, `category`, `description`, `roast`, `price` (`int`), `initial_qty` (`int`, 新游戏初始发放数量), `battle_effect`（可选对象，如 `{"type": "heal_hp", "value": 45}`）。

- M3.1 的 `battle_effect` 取 null 或 `{type, value}`，类型为 `heal_hp` 或 `heal_sp`，数值为正整数。消耗 1 件，作用于一个存活队员。物品描述中的额外状态效果待实现。

- 非消耗装备使用 `passive`。共鸣槽 `resonance` 对应 `break_priority`，`bp` 与 `limit` 分别为破盾回复量和每战上限。饰品槽 `accessory` 支持 `opening_survey`、要求正整数 `spd` 的 `swift_start`，以及 `town_craft`。后者用 `stat` 指定 `atk / def / spd`，用正整数 `value` 指定加成，每次组装战斗副本时应用一次。每人每槽限一件，每个物品 ID 只分配给一名队员。

### 2.11 `data/skills.json`（根键：`skills`）
我方与敌方战斗技能。
- **核心字段**：`id`, `name`, `sp_cost` (`int`), `element` (`wind|fire|ice|lightning|leaf|dark|none`), `weapon_type` (`bow|shield|staff|dagger|sword|axe|none`), `hits` (`int`), `power` (`float`, 技能总倍率), `target` (`single_enemy|all_enemies|single_ally|all_allies`), `description`。
- **可选特化字段**：`heal_hp` (`int`), `reveal_weakness` (`bool`, 揭露敌人未知弱点)。

- 目标阵营以玩家视角命名。`*_enemy` 指怪物，`*_ally` 指队伍。序章支持伤害、全队治疗和单敌侦查。伤害技能的段数与总倍率都必须大于零，回复和侦查均为 0 段、0 倍。敌方没有 SP 池，技能费用必须为 0。后续角色的偷窃、战歌和睡眠等附加机制尚未接入。

### 2.12 `data/enemies.json`（根键：`enemies`）
常规怪与 Boss 配置。
- **核心字段**：`id`, `name`, `level`, `max_hp`, `atk`, `def`, `spd`, `max_shield`, `weaknesses` (`string[]`, 武器或属性标签), `exp_reward`, `gold_reward`, `sprite_path`（可选，战斗怪物精灵 `res://*.png`）, `drops` (`[{ "id": "<item_id>", "chance": 0.0~1.0 }]`, FK→`items`), `skills` (`string[]`, FK→`skills`), `codex_id`（可选 FK→`codex`）, `codex_note`。

- `skills` 是非空的行动循环，`weaknesses` 是非空、无重复的武器或元素标签数组，不含 `none`。每条掉落独立抽取，命中获得 1 件。

### 2.13 `data/encounters.json`（根键 `encounters`）

每项含与键相同的 `id`、非空敌人 ID 数组 `enemies`、布尔值 `can_escape` 和已登记的独立胜利开关 `clear_flag`。按数组顺序生成，允许同种敌人重复出现。`windbell_slimes` 包含两只麦田史莱姆，可撤退。`windmill_guardian` 包含一只风车傀儡，不可撤退。

可选 `story` 指定战前对白 ID `intro` 和非空的战后对白 ID 数组 `outro`，各 ID 互异。战前末尾须写入 `intro_flag`，最后一段战后对白须写入 `outro_flag`。已写 `clear_flag` 且缺 `outro_flag` 时从战后首段恢复，跳过战斗结算。

### 2.14 `data/battle_rules.json`（根键 `battle_rules`）

| 字段 | 契约 |
| --- | --- |
| `attack_factor`, `defense_factor` | 正数，分别乘攻击、防御后相减 |
| `weakness_multiplier`, `break_multiplier`, `critical_multiplier` | 不低于 1 的伤害倍率 |
| `variance`, `critical_chance`, `tie_jitter`, `defend_multiplier` | 0～1，分别为伤害浮动半径、暴击概率、同速扰动半径、防御承伤比例 |
| `bp_initial`, `bp_cap`, `bp_recovery` | 正整数，上限至少为 3 且能容纳初始值和单次恢复量 |
| `damage_boost`, `heal_boost` | 从 1 开始严格递增的四档数组，下标对应消耗 0～3 BP |
| `escape_min`, `escape_base`, `escape_max`, `escape_speed_factor` | 前三项在 0～1 内依次非递减，最后一项为每点平均速度差的正系数 |
| `defeat` | `room` 和 `spawn` 必须指向有效复活点，整数 `min_fee ≤ max_fee` 均非负，`gold_rate` 在 0～1 范围内 |

### 2.15 `data/shops.json`（商店、休整与导览）

- `data/shops.json` 的 `shops` 以交互物 ID 为键。`name`、`caption` 是非空名称与提示，`rest` 是布尔值。`resale` 在 0 和 1 之间，回收价向下取整，至少 1 G。
- 零售点的键同时是所在房间登记的 NPC ID。`goods` 为一至三件不重复的物品 ID，只允许有战斗效果的消耗品或 `town_craft` 饰品。买价取物品的正整数 `price`。仅允许卖回货架内物品。
- 休整点的键是已置入对应房间的交互物，`host` 引用提供服务的 NPC，`goods` 为空数组。确认后免费恢复同行队员的 HP、SP。
- `rooms.*.guide` 可选。`roads / water` 由图例字符组成，`pins` 按显示顺序将本房间传送门、交互物或 NPC ID 映射为地名，最多 15 处。坐标取实体的 `pos`。传送门的 `target_spawn` 必须存在于目标房间的 `spawn_points`。
- `lights[].pulse` 可选，取值为 0 至小于 1 的能量衰减比例。省略或为 0 时保持常亮。

### 2.16 `data/town_life.json`（城镇作息）

`data/town_life.json` 使用 `town_life` 根对象，时间均为从午夜起算的分钟数。

- `start_minute` 为开局时间。`minutes_per_second` 为探索时每秒推进的分钟数。`wake_times` 按客床界面顺序列出一至三个不重复的起床时刻，每项取下一次到达该时刻的时间。
- `sky` 从 0 分钟起严格递增，每项包含 `at`、时段名 `label` 和六位 RGB 色值 `tint`。跨午夜插值。`indoors` 列出受室内日照影响的房间，`indoor_tint` 为混合比例，`night_light_gain` 为夜间路灯增益。
- `residents` 以 NPC ID 为键，含正数 `speed`（逻辑像素每秒）和有序 `periods`。时段按左闭右开区间 `[start, end)` 解释，不允许重叠，空档表示休息。商人只能在原店连续排班。角色首次摆放、碰撞形状和剧情离场条件仍由房间决定。
- 时段中 `room` 表示活动房间，`task` 用于导览和交互提示，室外 `area` 标明位置。临时访客可用 `remark` 提供当地短对白。每条路线至少两个 `stops`，每站为 `[x, y, 停留秒数, 朝向]`，朝向取 `up/down/left/right`，末站连回首站。
- 室外摊位装饰和摊灯分别用 `keeper` 引用同一摊主。摊位、灯、营业时间和导览共用商店 ID。

---

## 3. 存档 JSON 结构（`schema_version = 5`）

`GameState.capture_save()` 采集当前位置与朝向，调用 `to_save_dict()` 生成快照。`SaveSystem` 补入本地保存时间 `saved_at`，写入 `user://saves/auto.json`（槽 0）或 `slot_1.json` 至 `slot_3.json`（手动槽）。
```json
{
  "schema_version": 5,
  "equipped": {},
  "saved_at": "2026-12-26 16:20:45",
  "played_seconds": 3750,
  "world_minutes": 673.5,
  "player_position": [288.0, 256.0],
  "player_facing": "down",
  "party_exp": 28,
  "vitals": {"raine": {"hp": 108, "sp": 33}, "hilda": {"hp": 185, "sp": 16}},
  "known_weaknesses": {"wheat_slime": ["wind", "fire"]},
  "current_room_id": "room_raine_house",
  "party_ids": ["raine", "hilda"],
  "inspect_counts": { "pickle_jar_01": 2 },
  "path_action_used": { "pickle_jar_01::inspect": true },
  "flags": { "flag_prologue_wakeup_done": true },
  "inventory": { "roast_skewer": 2, "wind_pickle": 1 },
  "gold": 50,
  "region_progress": { "greenfield": 20 },
  "unlocked_books": ["book_greenfield_guide"],
  "unlocked_codex": ["codex_pickle_jar"],
  "unlocked_skits": ["skit_shield_egg"],
  "watched_skits": []
}
```

- M4 沿用 v5。双盘各自的调查次数、清草、取徽、落桥与送别开关分别保存在 `inspect_counts` 和 `flags`。
- v5 新增 `equipped`，保存物品 ID → 队员 ID 的映射，卸下时移除该项。v4 及更早版本默认空映射，读档时过滤已删除的成员与未持有的装备。
- v4 起 `player_position` 是房间内像素坐标 `[x, y]`，保留小数。旧档缺失位置、坐标越界或撞墙时，使用该房间的 `spawn_points.default`。房间已移除时回到初始房间出生点。`player_facing` 为 `up/down/left/right`，默认朝下。
- `world_minutes` 保存游戏世界累计分钟，可包含小数。v5 兼容未带此项的旧档，缺失、非数字、非有限、负值或超出支持范围时采用开局时间。一天 1440 分钟，位置与营业状态按当前时段重建。
- `played_seconds` 是非负整秒，存读档界面暂停计时。旧档从 0 开始，未记录日期时显示「旧版存档」。
- v2 及更早快照恢复为满 HP/SP、0 队伍经验、空弱点记忆。自 v3 起保存战后资源，按当前配表过滤失效 ID、重复弱点并限制数值范围。未记录的成员默认满值。战斗中的行动队列和 BP 不保存。
- 读取兼容旧版，下一次保存写为 v5。高版本与无法访问的文件禁止覆盖。单文件上限 4 MiB，忽略中断遗留的 `.tmp`。主文件缺失或损坏时优先读取同槽上一次有效的 `.bak`，不在读档时改写文件。

---

## 4. 规划新增数据表（随系统推进再建）

- `data/recipes.json`（料理系统）：食材配方 → 料理产出的映射。
- `data/regions/*.json`（中后期扩容）：当全大陆对话与房间增长到多地域时，将 `rooms` / `interactables` / `dialogues` 按地域拆分子文件并由 `DataManager` 合并加载。
