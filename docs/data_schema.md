# 《风信旅团》JSON 数据契约手册（Data Schema）

> **适用范围**　编写或修改 `data/` 下的 JSON 文件时，请遵循本页的数据契约。
>
> **自动校验**：表注册、主要字段、枚举与外键由 [tools/validate_project.py](../tools/validate_project.py) 和 [tests/test_runner.gd](../tests/test_runner.gd) 自动检查。新增字段或新表时，须同步更新本文档、[字段清单](../tools/validation/schema.py)与[反例测试](../tools/tests/test_schema.py)。每个数据文件只允许一个登记的根键。配置表顶层、记录顶层、对白、调查分支与房间放置对象遇到未知字段均报错。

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
| 角色 / 指令 / 道具 / 敌人 / 交互物 | 语义短名（同表唯一，跨表用外键关联） | `raine`, `inspect`, `roast_skewer`, `windmill_golem`, `pickle_jar_01` |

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
- 可选 `sfx` 引用 [音频表](../data/audio.json)中的短音效。`sfx_at` 选填一个在可见文本里仅出现一次的短语，显示首字时触发。省略则在展示本句时触发。`sfx_db` 取 −60～0 dB，默认 −3 dB。后两个字段均须搭配 `sfx`。跳字和即时显示仍只触发一次。
- `speaker`（可选，默认 `"旁白"`）。
- `portrait`（可选，传 `portraits/<key>.png` 的 `<key>` 或完整 `res://...` 路径；为空或缺失自动回退 `narrator`）。
- `mood`（可选，默认 `"neutral"`），**合法枚举**（定义于 `GameConstants.VALID_MOODS`）：
  `neutral` | `happy` | `sweat` | `surprise` | `angry` | `embarrassed` | `sad` | `serious`

  平静表情直接使用基础头像。其他合法情绪配合简短角色键查找 `assets/sprites/windbell/faces/{portrait}_{mood}.png`，表情缺图时查基础头像，未知简短键在运行时回退到旁白。正式数据里的非空头像键必须能找到基础头像。显式 `res://` 路径直接加载，必须指向真实资源。

#### B. 条件对象 `Condition`（用于 `interactables.json` 的 `default[].condition`）
所有已填键采用 **AND** 逻辑，空对象 `{}` 恒为真。只允许下列键，次数均为非负整数。`equals` 必须搭配 `flag`。普通调查和地图指令的 `lines[].condition` 也可在对话开始时筛选台词，须保证至少有一行可播放。
- `inspect_count_eq` (`int`)：该交互物当前调查次数等于指定值。
- `inspect_count_gte` (`int`)：该交互物当前调查次数大于等于指定值。
- `flag` (`string`) + `equals` (`bool`，默认 `true`)：判定 `GameState.has_flag(flag) == equals`。
- `has_item` (`string`) 引用 `items.json` 中的物品 ID。背包至少持有 1 件时为真，只检查，不扣除。
- `min_explored_objects` (`int`)：当前房间已调查物件数 >= 指定值。独立剧情和小剧场没有目标物件，避免在其中使用物件次数条件。

#### C. 副作用指令 `ActionEffect`（定义于 `GameConstants.VALID_EFFECT_TYPES`）
| `type` | 必填参数 | 可选参数 | 外键校验 |
| :--- | :--- | :--- | :--- |
| `add_item` | `id` (`string`) | `qty` (正整数, 默认 `1`) | `items.json` |
| `handover` | `id`、`requires_flag`、`key`、`rewards` | — | 交付物品、前置开关、完成开关、奖励列表 |
| `add_gold` | `amount` (正整数) | — | — |
| `unlock_book` | `id` (`string`) | — | `books.json` |
| `unlock_codex` | `id` (`string`) | — | `codex.json` |
| `unlock_skit` | `id` (`string`) | — | `skits.json` |
| `add_map_progress` | `amount` (正整数) | `region` (`string`, 默认 `"greenfield"`) | — |
| `recover_party` | 无 | 战斗外恢复在队成员 HP、SP，不改变世界时间 | — |
| `set_flag` | `key` (`string`) | `value` (`bool`, 默认 `true`) | — |
| `toast` | `text` (`string`) | — | — |

**一次性交付**　参考 [`npc_roland`](../data/regions/greenfield/interactables.json)。按已完成、持有且满足前置、普通回访的顺序匹配。选择归还的分支放一条 `handover`。`requires_flag` 与 `key` 是两个不同的[已登记开关](flag_registry.md)。结束时重新检查前者为真、后者未完成及背包有货，成功才扣 1 件、设置 `key` 并按顺序结算 `rewards`。奖励数组非空，仅允许 `add_item`、`add_gold`，不要把奖励平铺在交付动作之外。主段的见闻解锁独立于是否归还。

---

## 2. 现有 18 张核心数据表契约

> 所有文件顶层均为一个 JSON Object，包含唯一主键容器（如 `{"rooms": {...}}`）。下表按 `DataManager` 加载清单逐一列出。静态检查对照实际文件、全局与地域加载登记和校验清单。Python 校验、制图脚本和回归用例通过 [tables.py](../tools/validation/tables.py) 按表名读取数据，解析时拒绝重复键。资产清单单独校验。按 ID 索引的记录必须与内部 `id` 一致，商店以交互物为键，音频、时刻表与战斗规则为配置对象。

**关口过路簿**　`journey.register` 提供地名、两列标题、两人签名和各步提示。独立送别对白的 `register` 必须依次为 `address`、`sign`、末句 `title`，不能带条件。里程碑调查只用 `read`，无完成动作。

**纸面演出**　`paper` 为随对白展示的三行短笺，每行至多 24 字。`bridge_survey.tracing` 两条说明对应选址后连续两句无条件对白，确认松手才落墨。

**分场演出**　独立对白的 `motion` 把演员 ID、按顺序编号的 `prop0` 等道具或 `camera` 映射到演出坐标，两轴都必须是有限数。编队 `story.roadside` 为真时在场上预摆战前道具和非队员，`first_break` 为首次破盾日志。

**营火剧场**　`skits` 的可选 `unlock` 只指定一种触发条件，剧情 `flag`、普通调查 `inspect` 或成交 `trade`（`rest` 休整、`food_pair` 购入后同种料理至少两份）。仅调查可加 `requires_flag`，要求该次调查前已经点亮。原先由动作发放的剧场继续使用 `unlock_skit`。读档时从已完成的开关和无前置的普通调查补录，保留已看顺序，不重复提示。

**麦穗镇委托**　`journey.commissions` 的 `board` 与 `contacts` 引用交互物。每个 `jobs` 条目只出现于一组 `rotations` 或一次性 `chain`，ID 与主支线互斥。按世界日从每组轮取一条。每条配置 `title / note / goal`，正整数 `qty / gold` 及 `kind / target`。普通调查 `inspect` 引用交互物，交付 `delivery` 限材料和料理，讨伐 `hunt` 限可再生编队，炼金 `craft` 引用配方成品。

每条委托的 `issuer` 指向已有镇民，`note` 是原纸条，`reply` 在领奖后显示，`after` 追加到委托人领奖日的普通对话中。回家后的闲聊、EX 和带选项的事件优先。只有 `inspect` 填写 `scene`，接取后首次有效调查时追加到原文。`replace_flavor` 只允许调查类使用，替换无动作的描述。显示状态由现有接单和领奖日推导，不另存对白。

**人物支线**　`journey.quests` 中的 `companion` 引用角色，`unlock_flag` 达成后按顺序读各幕。每幕包含 `object / goal / lines / flag / journal`，可选一对 `choices`，每项包含 `label / lines / flag / journal`。开关用 `flag_tale_<角色 ID>_` 前缀，全局独占。后续台词可用 `condition.flag` 回应同一角色在配置顺序上更早的选项，含先前地域，未选时跳过该句，主段可带三行 `paper`。对白结束批量写入本幕和已选分支，沿用存档开关、追踪及剧场恢复逻辑。人物剧情不增加普通调查次数。共用物件先处理 EX 或已接的调查委托。

**支线任务**　`journey.quests` 按 ID 登记标题、提示、奖励说明、开放条件 `unlock_flag` 和步骤 `steps`。每步含 `goal` 和 `flag`、`has_item` 二选一。取第一个未满足的目标，末步完成开关优先，避免交付物品消耗后进度倒退。已有任一步进度的旧档也显示该支线。奖励说明只供阅读，原事件负责发奖。`reward_icons` 与 `reward` 中以顿号分隔的一至四项逐一对应，使用物品 ID 或 gold、exp、point、book、codex、skit。日常委托按实际报酬显示铜币，个人任务使用角色 EX 技能 ID。

**journey.json**　`prelude` 按 `GameConstants.Memory` 的小写键提供标题与一至两行短句，`inscription` 和 `address` 是敕令与寄件签。键和长度由 Schema 校验。

**主线进度**　`journey.route` 按总纲顺序列八个稳定 ID，`milestones` 仅配置依序开放的部分。每项含 `title`、起始目标 `start` 和必经的 `steps`。每步以唯一已登记的 `flag` 生效，提供新目标 `goal` 和 `papers` 列表。每件纸页含唯一 `id`、`title`、笔记 `note`、页边回音 `waiting`。每项末步至少一件。可选布尔值 `on_arrival` 延迟显示本章，直到首次抵达的对白点亮首个开关。普通交互主段写入未完成的主线步骤时以章节标题显示，结束后自动保存。可选条件不能写入必经步骤。纸页不占行囊，不可卖，不可消耗，无独立存档副本。旧档以已亮的最远步骤推导缺失的前序记录，回访不重复登记。

**地域分片**　15 张全局表由 `DATA_PATHS` 登记。`REGION_DIRS` 中的绿野对应 [greenfield 目录](../data/regions/greenfield/)，赤铜峡谷对应 [red_canyon 目录](../data/regions/red_canyon/)。新增地域在 `data/regions/<地域 ID>/` 放齐 `rooms.json`、`interactables.json` 和 `dialogues.json`，再按地域 ID 升序在 `DataManager.REGION_DIRS` 登记目录。地域 ID 以小写字母开头，只用小写字母、数字和下划线。每片必须含唯一同名根对象，暂无记录时写空对象。房间的 `region` 必须匹配地域 ID。每张表内的 ID 跨地域唯一，禁止覆盖。表内保留原记录顺序。

Python 按目录核对运行时登记，拒绝漏片、未登记文件、重复键和跨片重名。所有分片合并后再校验传送门、落点、人物、对白与剧情开关，允许引用后加载的地域。存档继续使用房间和交互 ID、开关键及地域 ID，不保存文件路径。

### 2.1 `data/characters.json`（根键：`characters`）
可入队主角配置（当前 6 位主角）。

`per_level` 包含 `max_hp / max_sp / atk / def / spd` 五个正数，按累计升级数计算。`trait` 当前支持 `red_mark` 和 `embers`，配 `trait_text`。初始伙伴的 `study_skill` 引用相同武器的进修技。`talents` 按被动 ID 索引，每项含 `name`、仅一处 `%d` 占位的 `description` 和两阶正整数 `values`，文案中的百分号写作 `%%`。`study_paths` 每行从一个自带主动起步，后续节点依次依赖前一项。根可共享，非根每项恰好出现一次，覆盖首个进修技和基础被动。带 `learn_level` 的额外被动列入第三页。`advanced` 列出五项进阶主动，`ex_skills` 列出两招 EX。`quest_title / ex_quest` 定义四步角色任务，每步含 object、goal、complete_flag，可配 requires_flag 与 gate_hint。目标物件的 quest 包含 lines 和 choices，唯一正确分支写入对应完成开关。按前缀连续完成才解锁，未开放的阶段不覆盖普通调查。
- **核心字段**：`id`, `name`, `english_name`, `age`, `title`, `region`, `region_name`, `role`, `weapon_type`, `element`, `path_action_id`（FK→`path_actions`）, `sprite_frames`（`res://*.tres`）, `portrait`（`res://*.png`）, `initial_in_party` (`bool`), `stats` (`{level, max_hp, max_sp, atk, def, spd}`), `skills` (`string[]`, FK→`skills`), `bio`。

### 2.2 `data/path_actions.json`（根键：`path_actions`）
六个指令键为 `inspect` 勘察、`treat` 请客、`research` 考据、`bargain` 议价、`soothe` 安抚、`duel` 切磋。序章可选前两项。顺手、采风和讲古是后续用途，尚无独立指令键。
- **核心字段**：`id`, `name`, `actor_id`（FK→`characters`）, `description`, `fallback_lines` (`DialogueLine[]`，目标无专属反应时播放)。

### 2.3 `data/npcs.json`（根键：`npcs`）
可放置于房间的具名 NPC 外观与绑定。
- **核心字段**：`id`, `name`, `title`, `sprite_frames`（`res://*.tres`）, `portrait`（`res://*.png`）, `default_facing` (`up|down|left|right`), `interactable_id`（FK→`interactables`）。

### 2.4 `data/regions/greenfield/rooms.json`（根键：`rooms`）

可选 `hints` 是有序的 `{condition, text, pin?}` 数组。非末项用 `{"flag": "已登记开关"}`，末项用空对象兜底，首个满足条件的提示供 HUD 与手账共用。`pin` 必须引用本房 `guide.pins` 中的地标。
房间地图网格、出生点、物件/NPC 布局与传送门。
- **核心字段**：
  - 基础：`id`, `name`, `region`, `subtitle`, `tileset`（`res://*.tres`）, `tile_size` (`32`), `width_tiles`, `height_tiles`, `origin` (`[x, y]`)。
  - 可选底图模式（现有房间使用瓦片层）。`backdrop_path` 非空时使用底图，`backdrop_scale` 默认 `1.0`、`backdrop_offset` (`[x, y]`)、`collision_rects` (`[[x, y, w, h], ...]`，按逻辑坐标生成 `StaticBody2D` 墙体)；此时 `ground_grid` / `wall_grid` / `overhead_grid` 可留空 `[]`。
  - 出生点：`player_spawn` (`[x, y]`), `spawn_points` (`{ "<spawn_key>": [x, y] }`)。
  - 瓦片层：`legend` (`{ "<char>": [atlas_x, atlas_y] | null }`), `ground_grid`, `wall_grid`, `overhead_grid`（每个非空 grid 必须严格满足 `height_tiles` 行 × `width_tiles` 字符）。
  - `decorations[]`（可选，可带碰撞）：`sprite_path`（`res://`）、`pos` (`[x, y]`)、`layer`（`back` 底层 / `ysort` 随角色纵深排序 / `front` 顶层光束彩旗）、`flip_h`、`z_index`。`anchor_bottom` 以底边对齐，默认在 `ysort` 层开启，`anchor_pad` 默认 16 像素。`solid_rect` 为相对 `pos` 的 [左上角偏移 x, 偏移 y, 宽, 高]。`sway` 启用风摆，可调 `sway_speed`、`sway_strength`。`rotate_speed` 单位为弧度/秒。摊位的 `keeper` 与灯光引用同一摊主。
  - 光照与云影用 `ambient_color`（RGB 三个 0～1 分量）、`cloud_shadows`（布尔值）、`lights[]`（`pos`、`color`、`energy`、`scale`，可选 `pulse`、`keeper`）。营业、日照与导览见第 2.15、2.16 节。
  - `ambience`（可选环境氛围）：`{ "particles": "dust_motes" | "wind_petals" }`。
  - `interactables[]`：`id`（FK→`interactables`）, `pos` (`[x, y]`), `hotspot_only`（可选 `bool`，为 `true` 时隐藏物件贴图、直接附着于底图手绘地标并显示金色呼吸闪光提示）, `sprite_path`（可选，覆盖默认贴图）, `solid`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`, `gentle_breathe`, `anchor_bottom`（默认开启）, `z_index`。
  - `npcs[]`：`npc_id`（FK→`npcs`）, `pos`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`。
  - 无作息表的 NPC 可用 `pace_x` 指定相对站位的水平往返距离，整数，向左为负，绝对值 1～18 逻辑像素。NPC 图集须含四方向的 `idle_` 和 `walk_` 动画。
  - 可选 `guide` 当前只用于麦穗镇室外，地名、道路与水面字段见第 2.15 节。
  - `portals[]`：`id`, `label`, `pos`, `size`, `sprite_path`（可选 `res://`）, `target_room`（FK→`rooms`）, `target_spawn`（目标房间存在的出生点）。`show_label` 为可选布尔值，开启后显示路标。`requires_flag` 与 `blocked_dialogue` 成对出现，未达成时播放提示。
  - `encounters[]`（可选）：`id` 引用战斗编队，`pos` 为明雷脚点，`size` 为接触区域的正宽高，`scale` 为正数。按编队显示所有敌人，双怪前后错开，共用一块接触区，每处明雷使用独立编队 ID。可选 `requires_flag` 同时约束实体生成与战斗准入。
- **强约束**：`interactables.json` 中定义的每一项都必须在 `rooms.json` 的 `interactables[]` 或 `npcs[]`（通过 `npc.interactable_id`）中被放置，每项只放置一次，且房间须与记录的 `room` 一致。图层使用的字符均须登记在 `legend` 中，非空坐标须对应图集中的真实瓦片。

- 房间 `npcs[]` 可成对指定开关 `absent_after` 与 `return_after`。前者为真且后者为假时不生成该 NPC。

#### 遗迹机关和送别（M4）

- `wind_puzzle.labels` 按北、东、南、西排列。每条 `rules[]` 的 `directions` 将同房间风盘 ID 映射至 `up/right/down/left`。首项动作须为置真的独立 `set_flag`，开关已写入时跳过整条规则。落桥要求双盘同时匹配。
- `wind_puzzle.bridge` 的 `rect` 为墙层图块矩形 `[左列, 上行, 宽, 高]`，`sprite_path` 为桥面。桥的 `flag` 对应本房间明雷的 `requires_flag`，`legacy_flag` 引用该编队的胜利开关。旧档已胜利则进遗迹时补开桥。
- `resume_encounters[]` 引用已迁走的剧情编队，只能补演已胜利的战后对白。`encounter_stage_offset` 对镜头和整组角色、道具施加房间像素平移。战斗准入只读实际的 `encounters[]`。
- `arrival` 指定 `requires_flag`、`dialogue` 和 `complete_flag`。进入或读回房间时，满足前置且未完成才播放。对白结束写入完成开关并保存。

### 2.5 `data/regions/greenfield/interactables.json`（根键：`interactables`）
场景物件与 NPC 的多阶段对话、选项分支与地图指令反应。
以下是 `interactables` 容器里的一条记录，节选自[手艺街路牌](../data/regions/greenfield/interactables.json)，可用标准 JSON 解析。实际放置见 [rooms.json](../data/regions/greenfield/rooms.json) 的 `room_wheat_town.interactables`。

```json
{
  "town_south_sign": {
    "id": "town_south_sign",
    "room": "room_wheat_town",
    "display_name": "手艺街路牌",
    "sprite_path": "res://assets/sprites/market/landscape/signpost.png",
    "default": [
      {
        "condition": {},
        "lines": [
          {
            "speaker": "旁白",
            "portrait": "narrator",
            "mood": "neutral",
            "text": "西边是铁匠铺和裁缝铺，东边是地图店。穿过彩旗往南走就是南巷。街坊们常在凉亭碰头。"
          }
        ]
      }
    ],
    "path_actions": {}
  }
}
```

| 写在哪里 | 执行时机与容易出错的地方 |
| --- | --- |
| `default[]` | 调查前按数组顺序取首个匹配项。未匹配会用末项，末项应能安全重复。先写已完成分支，再写可领奖分支。可参考 `npc_mayor_barton`。 |
| `default[].lines[]` | 开始时一次筛选。调查次数在对话结束后才加一。普通调查与【勘察】独立。排班里的 `remark` 会替换整个默认条目，不能借它触发任务奖励。 |
| `default[].choice_detail` | 可选布尔。为真时要求物件有 `sprite_path`、至少两个选项。使用场景中的静态物件贴图作为选项旁的放大图，避免场景与题面不一致。无主段待执行动作且末选项无对白、无动作时，X 等效于选择该退出项。参考 `ruin_survey_plate`。 |
| `default[].choices[]` | 每项含 `label`、分支 `lines` 和可选 `actions`。主段末行后选择，分支没有第二轮条件筛选或嵌套选项。参考 `npc_uncle_ba` 和 `npc_tov`。 |
| `actions[]` | 结束时先登记普通调查或已看剧场，再按主段、所选分支的顺序执行动作。一次性奖励要能在重访时跳过。 |
| `path_actions.<指令键>` | `actor` 沿用指令表中的角色，另填 `lines`、`actions` 和可选 `cost_item`。成功即扣 1 件并记 `物件ID::指令键`，对白结束才给奖励。缺物、已用或无反应均不扣物。保留无条件台词，或对同一开关分别提供真、假两种台词且不附加其他条件，避免扣物后没有对白可结算。 |

- `room`（FK→`rooms`），`sprite_path`（NPC 可为空字符串，因外观走 `npcs.json` 的 `sprite_frames`）。
- 可选 `wind_dial.initial` 为初始朝向，旋转次数沿用 `inspect_counts`，按四取余恢复朝向。风盘直接响应调查键，无需默认对白。
- 可选 `sprite_variant: {flag, path, display_name?}` 在开关为真时替换贴图和可选名称，沿用原交互 ID、调查计数与见闻记录。若首段带选项且以同一开关未开启为条件，完成图标随开关切换，错选多次仍保留调查提示。
- `path_actions.<action_id>` 的键必须存在于 `path_actions.json`；若填 `cost_item` 必须存在于 `items.json`。

### 2.6 `data/regions/greenfield/dialogues.json`（根键：`dialogues`）
由剧情事件/进房触发的独立演出对话。
- 可选 `lines[].condition` 按对话开始时的状态筛选，支持 `{"flag": "flag_talked_uncle_ba", "equals": false}`。遭遇剧情每段至少保留一行无条件台词。
- 演出可配置 `staging`，使用时需同时填写 `title`。镜头中心 `focus` 与脚底 `pos` 均为房间像素坐标 `[x,y]`。`actors[]` 指定角色或 NPC 的 `id`、`pos`、`facing`（四向）。可选 `props[]` 指定 `sprite_path`、`pos` 与正数 `scale`（默认 1）。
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

- M3.1 的 `battle_effect` 取 null 或 `{type, value}`，类型为 `heal_hp` 或 `heal_sp`，数值为正整数。消耗 1 件，作用于一个存活队员。描述按当前效果填写。清风酸萝卜干只恢复 60 HP。

- 非消耗装备使用 `passive`。共鸣槽 `resonance` 对应 `break_priority`，`bp` 与 `limit` 分别为破盾回复量和每战上限。饰品槽 `accessory` 支持 `opening_survey`、要求正整数 `spd` 的 `swift_start`，以及 `town_craft`。后者用 `stat` 指定 `atk / def / spd`，用正整数 `value` 指定加成，每次组装战斗副本时应用一次。每人一把武器、两件饰品、一个共鸣印，每个物品 ID 只分配给一名队员。武器的 `slot` 与 `type` 均为 `weapon`，`weapon_type` 须与角色匹配，属性使用 `stat` 和 `value`。
- 武器专有 **awakening** 包含任务标题 title、特效名 name、效果标识 effect、说明 description、手记 note 和两步 steps。每步指定角色表已有的地域 region、战斗行为 feat 和目标 goal。调查另指定 object，代挡指定可重生 encounter。校验武器类型、行为顺序、交互和遭遇所在地域以及每个地域至多一个结尾。
- 工坊量产武器以 native 指定首发地域，使用当地工艺同类基础值加一和专有词条。原有武器仍要求完整的 awakening。工坊由 shops 的 forge、host 及 lesson 配置，lesson 指向同房间独立的引火交互物，host 提供工坊主人肖像。
- 武器和部分饰品的 `affix` 含 `type`、`values`、`text`。武器取两档递增正整数，强化到 +2 使用第二档，饰品仅一档。说明含一个整数占位符。+3 的额外分支取自 `GameConstants.TEMPER_PATHS`。
- `battle_rules.gear_pairs` 以主武器 ID 为键，值含饰品 ID `accessory`、属性 `stat`（`atk / def / spd`）与正整数 `value`。饰品只能登记一次。同一角色同时装备两件时额外加算一次，任一饰品槽都可以。读档从装备重算，无需保存搭配状态。

### 2.11 `data/skills.json`（根键：`skills`）
我方与敌方战斗技能。进修技指定正整数 `learn_level` 和 `learn_cost`。伤害技可带正整数 `self_heal`，命中后回复施术者。
- **核心字段**：`id`, `name`, `sp_cost` (`int`), `element` (`wind|fire|ice|lightning|leaf|dark|none`), `weapon_type` (`bow|shield|staff|dagger|sword|axe|none`), `hits` (`int`), `power` (`float`, 技能总倍率), `target` (`single_enemy|all_enemies|single_ally|all_allies`), `description`。
- **可选特化字段**：`heal_hp` (`int`), `reveal_weakness` (`bool`, 揭露敌人未知弱点)。

- 目标阵营以玩家视角命名。`*_enemy` 指怪物，`*_ally` 指队伍。序章支持伤害、单体及群体治疗、单敌侦查与支援。`technique` 指定结算规则，`unlock_flag` 指定个人任务前置，EX 独有 `line` 作为出招台词。伤害技能的段数与总倍率都必须大于零，回复和侦查均为 0 段、0 倍。敌方没有 SP 池，技能费用必须为 0。`skill_captain_shanty` 是 0 段、0 倍的支援占位，没有治疗或侦查字段。偷窃、战歌增益和睡眠尚未接入，描述文本不会自动生成效果。

### 2.12 `data/enemies.json`（根键：`enemies`）
常规怪与 Boss 配置。
- **核心字段**：`id`, `name`, `level`, `max_hp`, `atk`, `def`, `spd`, `max_shield`, `weaknesses` (`string[]`, 武器或属性标签), `exp_reward`, `gold_reward`, `sprite_path`（必填，战斗怪物精灵 `res://*.png`）, `drops` (`[{ "id": "<item_id>", "chance": 0.0~1.0 }]`, FK→`items`), `skills` (`string[]`, FK→`skills`), `codex_id`（可选 FK→`codex`），`family`（类别）、`trail_name`（足迹名）、`trace`（寻踪线索）、`codex_note`（生态笔记）。后四项必填。每种怪物至少加入一个可在地图上遇见的编队。可选布尔值 `faces_left` 标明图集原画是否朝左，默认朝右。地图巡逻与战斗站位共用此值，锻炉四种新怪设为 `true`。

- 序章地图编队的每种敌人须有 `field_walk`。其 `sheet` 为 `res://assets/sprites/gaits/<id>.png`，每行 16 格。步行 `step` 有行进和原地两行，跳跃 `hop` 与飞行 `fly` 各一行。`period_ms` 是原地动作或飞行一轮的正整数毫秒数。`stride` 是按待机图原始像素计的每轮行进距离，步行和跳跃填正整数，飞行填 0。双怪按各自实际显示比例换算步幅。
- `skills` 是非空的行动循环，`weaknesses` 是非空、无重复的武器或元素标签数组，不含 `none`。每条掉落独立抽取，命中获得 1 件。每种敌人至少有一条概率为 1 的材料掉落。相同敌人按只数累计，战败与撤退没有掉落。带 `catalyst_rate` 的材料是保留触媒，数值为大于 0、小于 1 的工费倍率，不得作为商品、普通服务原料、产物或强化消耗。

### 2.13 `data/encounters.json`（根键 `encounters`）

每项含与键相同的 `id`、含 1～2 个敌人 ID 的数组 `enemies`、布尔值 `can_escape`。固定编队另填已登记的独立胜利开关 `clear_flag`。按数组顺序生成，允许同种敌人重复出现。`windbell_slimes` 包含两只麦田史莱姆，可撤退。`windmill_guardian` 包含一只风车傀儡，不可撤退。

游荡编队可用 `gear_drop` 指定一件武器或固定属性饰品。每场胜利按 `battle_rules.field_loot` 单独结算一次。材料 `material` 指向带材料标记且不含装备或战斗效果的物品，重复拆解额外给正整数 `salvage` 份。装备概率 `chance` 在 0 与 1 之间。品质数组 `grades` 含唯一名称、总和为 100 的正整数权重和从 0 严格递增的整数属性加成。

**battle_rules.reforge** 按赤铜至白沙排序，每行包含地域 region、工艺 name、弓与盾基础值 bow 和 shield、价格 price、正整数材料用量 costs。按最高已掌握或现场可学的工艺报价，并忽略低于当前基础值的工艺。详见[数值表](reforge.md)。

稀有巡逻可加 `lure`。非空 `sources` 列出不重复的普通巡逻 ID，不能包含固定或稀有战。`wins` 为 1～99 的整数，累计胜场达标后显示非空 `hint`，玩家击败该稀有编队后才重新计数。

游荡编队改填正整数 `respawn_minutes`，单位为游戏内分钟，必须可撤退，禁止 `story` 和 `clear_flag`。房间里的对应明雷须配置 `patrol`，含每秒 1～100 逻辑像素的整数 `speed` 和非空坐标列表 `points`。从 `pos` 依次走到各点后返回起点。静态校验检查边界、重复点和出生点间距，实机测试用玩家碰撞体沿每段扫过。

可选 `story` 指定战前对白 ID `intro` 和非空的战后对白 ID 数组 `outro`，各 ID 互异。战前末尾须写入 `intro_flag`，最后一段战后对白须写入 `outro_flag`。已写 `clear_flag` 且缺 `outro_flag` 时从战后首段恢复，跳过战斗结算。

**剧情台词 `bridge_survey`**　见 `dialogues.json → dlg_redraw_bridge.lines`。放在莱恩提问的那句，本句和紧随的两句均无 `condition`，后两句不能再打开地图。`title`、`hint` 分别最多 16、32 字符。`sites` 是从左到右对应底图的三处桥址，`start`、`answer` 是两个不同的零基下标。每处提供 `label`（最多 7 字符）、`note`（最多 32 字符，按落笔结果显示），以及底图 `896×352` 内的整数坐标 `x`、`north`、`south`，分别是中心横坐标和两岸纵坐标。`120 ≤ x ≤ 776`，相邻横坐标相差超过 240，`12 ≤ north < south ≤ 340`。底图、命中框和两岸标记一起验收。只更新图上标记，不写入物品、桥体或存档。

### 2.14 `data/battle_rules.json`（根键 `battle_rules`）

`growth.milestones` 是非空数组。`level` 为 2 至等级上限之间严格递增的整数，`name` 为 1～6 字名称，`stat` 限五项成长属性，`value` 为 1～999 的整数。按当前等级累加到属性上，进度来自已有经验，无须保存领奖记录。

`growth` 的 `cap` 限制等级，`exp_factor / exp_power / exp_linear` 定义[经验公式](balance_and_formulas.md)。`quest_exp` 将任务完成开关映射到正整数经验，必须包含研习开放开关 `unlock_flag`。战斗结算只增加 `party_exp`，任务经验按已完成的开关重算。`point_flags` 为不重复的任务开关。`rank_levels / rank_costs / rank_bonus` 依次表示各阶最低等级、主动累计升阶费用和加成率。三个数组均为五项，首值分别为 1、0、0。`passive_slots / active_slots` 为 2 和 3。加载分配时按技能树前置顺序复核。

| 字段 | 契约 |
| --- | --- |
| `attack_factor`, `defense_factor` | 正数，分别乘攻击、防御后相减 |
| `weakness_multiplier`, `break_multiplier`, `critical_multiplier` | 不低于 1 的伤害倍率 |
| `variance`, `critical_chance`, `tie_jitter`, `defend_multiplier` | 0～1，分别为伤害浮动半径、暴击概率、同速扰动半径、防御承伤比例 |
| `bp_initial`, `bp_cap`, `bp_recovery` | 正整数，上限至少为 3 且能容纳初始值和单次恢复量 |
| `damage_boost`, `heal_boost` | 从 1 开始严格递增的四档数组，下标对应消耗 0～3 BP |
| `escape_min`, `escape_base`, `escape_max`, `escape_speed_factor` | 前三项在 0～1 内依次非递减，最后一项为每点平均速度差的正系数 |
| `forge` | 非空数组，每级的 `material`（消耗的野外材料数量）和 `price`（工费）均为正整数。每级提升 1 点武器属性 |
| `defeat` | `room` 和 `spawn` 必须指向有效复活点，整数 `min_fee ≤ max_fee` 均非负，`gold_rate` 在 0～1 范围内 |

### 2.15 `data/shops.json`（商店、休整与导览）

- `data/shops.json` 的 `shops` 以交互物 ID 为键。`name`、`caption` 是非空名称与提示，`rest` 是布尔值。`resale` 在 0 和 1 之间，回收价向下取整，至少 1 G。
- 零售点的键同时是所在房间登记的 NPC ID。`goods` 为一至三件不重复的物品 ID，可用 `shelves` 追加货架，每架也是一至三件，同店货品不重复。只允许标记 `material: true` 的材料、有战斗效果的消耗品、`town_craft` 饰品或 `weapon` 主武器。买价取物品的正整数 `price`，乘以 `resale` 后至少为 1 G。仅允许卖回货架内物品。
- 可选的 `service` 含标签名 `name` 和非空服务表 `offers`，与强化或休整互斥。服务 ID 不与物品重名。每项有 `name`、正整数 `price`、材料或消耗品用量表 `costs`（可空），并且仅选择一种结果。数量都用正整数。
  - `items` 列出产物，可发材料、消耗品和限一件的固定属性饰品，不可与原料重复。
  - `survey` 引用敌人 ID，查阅只写入下一项未知弱点，共用 `known_weaknesses`。
  - `restore` 含 `hp` 和 `sp`，用餐按各队员缺口实际回复，不推进世界时间。
- 药房 `alchemy` 以配方 ID 为键。产物 `product` 引用战斗消耗品或固定属性装备。正整数 `required_level` 不超过等级上限，工费 `price` 是正整数。用量表 `costs` 含一至三种可重复获得的保底材料及正整数数量。每种原料填写来源提示 `source`。
  - 装备配方须含品质下标 `tier`，同一装备从 0 起连续递增且所需等级逐阶提高。高阶以原件为基础，保留持有人、槽位和强化等级。
  - 可选的 `catalyst` 引用触媒物品。持有时自动折算工费并向上取整。缺少触媒仍可按原价炼成。
- 铁匠铺填 `forge: true`，货架至少有一件主武器。可强化已持有的全部武器，包含野外专属掉落。
- 休整点的键是已置入对应房间的交互物，`host` 引用提供服务的 NPC，`goods` 为空数组。确认后免费恢复同行队员的 HP、SP。
- `rooms.*.guide` 可选。`roads / water` 由图例字符组成，`pins` 按显示顺序将本房间传送门、交互物或 NPC ID 映射为地名，最多 15 处。坐标取实体的 `pos`。麦穗镇室外的 `home_*` 交互物另绘民宅图标，不占用地标编号。传送门的 `target_spawn` 必须存在于目标房间的 `spawn_points`。
- `lights[].pulse` 可选，取值为 0 至小于 1 的能量衰减比例。省略或为 0 时保持常亮。

### 2.16 `data/town_life.json`（城镇作息）

`data/town_life.json` 使用 `town_life` 根对象，时间均为从午夜起算的分钟数。

- `start_minute` 为开局时间。`minutes_per_second` 为探索时每秒推进的分钟数。`wake_times` 按客床界面顺序列出一至三个不重复的起床时刻，每项取下一次到达该时刻的时间。
- `sky` 从 0 分钟起严格递增，每项包含 `at`、时段名 `label` 和六位 RGB 色值 `tint`。跨午夜插值。`indoors` 列出受室内日照影响的房间，`indoor_tint` 为混合比例，`night_light_gain` 为夜间路灯增益。
- `residents` 以 NPC ID 为键，含正数 `speed`（逻辑像素每秒）和有序 `periods`。时段按左闭右开区间 `[start, end)` 解释，不允许重叠，空档表示休息。商人工作时段在原店连续排班，家庭时段不计入营业时间。角色首次摆放、碰撞形状和剧情离场条件仍由房间决定。
- 时段中 `room` 表示活动房间，`task` 用于导览和交互提示，室外 `area` 标明位置。临时访客可用 `remark` 提供当地短对白。每条路线至少两个 `stops`，每站为 `[x, y, 停留秒数, 朝向]`，朝向取 `up/down/left/right`，末站连回首站。
- `households` 以镇上十户门口的交互物 ID 和驿站入口 ID 为键。`area` 是街段，`members` 将 NPC ID 映射到家中称谓。每位居民恰好登记一次。可拜访的四户用 `room` 指向独立室内，配对登记镇上的入口和回程出生点。
- 可选的 `periods[].home` 为布尔值。家庭时段须给出非空 `remark`，位置为登记的室内或未开放住家的门前。至少一位成员在室内活动时可以拜访。家庭交谈不增加任务调查次数，时段结束不强制离屋。
- 室内 `decorations[].window_view` 为可选布尔值，只用于背景层窗景，让窗外亮度随室外天色变化。
- 室外摊位装饰和摊灯分别用 `keeper` 引用同一摊主。摊位、灯、营业时间和导览共用商店 ID。

---

### 2.17 `data/audio.json`（根键 `audio`）

- `levels` 必填 `music/ambience/effects/dialogue` 四个 0～100 整数。`fade_seconds` 取 0.01～10 秒，`duck_db` 取 −60～0 dB，`step_distance` 取 1～1024 逻辑像素。
- `victory_duck_db` 为胜利结算时配乐衰减量，范围 −60～0 dB。`typing_interval` 限制打字提示最短间隔，范围 0.05～0.5 秒。`clause_pause` 为标准速度下的标点停顿，范围 0～0.3 秒。`target_delay` 为交互目标停留时间，`bridge_delay` 为落桥音延迟，两者取 0.01～1 秒。
- `tracks` 和 `ambience` 的值为 `{path, gain_db}`，分别指向 `bgm/` 和 `ambience/` 下启用循环的 Ogg Vorbis。增益范围 −80～0 dB。`sfx` 的值为 `sfx/` 下的单次 WAV 路径。均从 `res://assets/audio/` 起写。
- `rooms` 将每个房间 ID 映射到 `zones`。每区含 `music`、`ambience`（允许空串）、非空 `steps` 音效键数组及布尔值 `indoor`。
- `battle_default` 引用配乐。`encounters`、`story` 用真实战斗和独立对白 ID 覆盖配乐，`skills`、`weapons` 用技能 ID 和武器类型覆盖出招音。各表允许空对象。`DialogueLine.sfx` 可选，值必须是已登记音效键。
- [播放规则及新增示例](audio.md) · [静态检查](../tools/validation/audio.py)。音量偏好独立保存在 `user://audio.cfg`，与下节存档无关。

## 3. 存档 JSON 结构

`GameState.capture_save(position, facing)` 采集当前位置与朝向，调用 `to_save_dict()` 生成快照。`SaveSystem` 补入本地保存时间 `saved_at`，写入 `user://saves/auto.json`（槽 0）或 `slot_1.json` 至 `slot_3.json`（手动槽）。下例表示在阁楼普通调查书架一次，又用莱恩勘察一次的进度。

```json
{
  "schema_version": 6,
  "training": {},
  "secondary": [],
  "equipped": {},
  "saved_at": "2026-12-26 16:20:45",
  "played_seconds": 45,
  "world_minutes": 620.0,
  "player_position": [288.0, 256.0],
  "player_facing": "down",
  "party_exp": 0,
  "enhancements": {},
  "tempered": [],
  "crafts": [],
  "reforged": {},
  "weapon_trials": {},
  "grades": {},
  "respawn_at": {},
  "lure_counts": {},
  "tracked_quest": "",
  "commissions": {"active": {}, "claimed": {}},
  "vitals": {},
  "known_weaknesses": {},
  "bestiary": {},
  "current_room_id": "room_raine_house",
  "party_ids": ["raine", "hilda"],
  "inspect_counts": { "raine_bookshelf": 1 },
  "path_action_used": { "raine_bookshelf::inspect": true },
  "flags": { "flag_prologue_wakeup_done": true },
  "inventory": { "roast_skewer": 3, "baked_small_fish": 2 },
  "gold": 50,
  "region_progress": { "greenfield": 15 },
  "unlocked_books": ["book_greenfield_guide", "book_battle_memo"],
  "unlocked_codex": [],
  "unlocked_skits": [],
  "watched_skits": []
}
```

`bestiary` 是可选的怪物 ID 到胜场讨伐只数的映射，范围为 0 至 2147483647。撤退或战败留下相遇记录，胜利按只数累加。已有见闻或已知弱点也能收录，不计讨伐。缺字段的旧档只从已清固定编队和仍在冷却的游荡编队还原可确认的数量。未知 ID 读入时丢弃。

- v6 延续 M4 解谜进度。双盘各自的调查次数、清草、取徽、落桥与送别开关分别保存在 `inspect_counts` 和 `flags`。
- v6 新增 `secondary`（占用饰品Ⅱ的物品 ID 数组）和 `training`（队员 ID → `{ranks: {技能或被动 ID: 阶数}, worn: [已装被动 ID], active: [已装普通技], alternate: [第二专精], ex: 选用 EX}`）。两者旧档默认空。加载按持有量、槽位、级别与点数预算过滤，等级、剩余点数与装备属性不重复存档。
- v5 新增 `equipped`，保存物品 ID → 队员 ID 的映射，卸下时移除该项。v4 及更早版本默认空映射，读档时过滤已删除的成员与未持有的装备。
- v4 起 `player_position` 是房间内像素坐标 `[x, y]`，保留小数。v4 及以上磁盘档必须提供位置数组、`played_seconds` 整数以及 `saved_at` 和 `player_facing` 字符串。更早版本未记录位置，或位置数组为空、坐标越界或撞墙时，使用该房间的 `spawn_points.default`。房间已移除时回到初始房间出生点。`player_facing` 为 `up/down/left/right`，默认朝下。
- **weapon_trials** 按武器 ID 记录已完成步数，1 为第一步，2 为已觉醒。旧档默认空，读档忽略未知武器和未署名的进度。失去武器、转移强化或切换锻法均保留记录，恢复 +3 并装备后生效。
- **crafts** 为已成功完成首炉的地域 ID 列表，**reforged** 以武器 ID 映射已完成的重铸地域。均为 v6 可选字段，缺省为空。仅保留已署名、已学会且能提高原始基础值的记录。奖励不随出售重置。
- `tempered` 记录已选第二种锻法的 +3 武器 ID 列表，旧档默认空。读档丢弃已失去、未满强化或重复的武器。售出后清除。
- `enhancements` 按持有武器 ID 保存正整数强化等级。旧档省略时为零，忽略非武器和越界值。
- `grades` 按物品 ID 记录高于普通的品质下标。旧档省略时按普通计算，忽略越界值、未持有和非属性装备。`item_info` 查询带固定属性的装备时返回对应的 `tier` 下标和 `quality` 名称，供装备边饰与文字展示。
- `commissions` 可选，旧档默认为空。按委托 ID 保存 `active` 已接计数与 `claimed` 领取日（从 0 起）。普通委托只保留当日领奖记录，连续委托保留按顺序领完的各段。交付数量由背包实时计算。
- `tracked_quest` 是可选任务 ID，旧档或空字符串默认不追踪。读档过滤未知、未开放和已完成的任务。
- `lure_counts` 可省略。按稀有编队 ID 保存非负整数胜场，读档忽略未知编队并截到门槛。旧档从零开始，撤退与战败不消耗进度。
- `respawn_at` 可省略，按游荡编队 ID 保存再次出现的世界分钟数。旧档缺省无冷却。读档过滤未知、固定、过期的记录，剩余时间不超过该编队的刷新间隔。
- `world_minutes` 保存游戏世界累计分钟，可包含小数。v5 兼容未带此项的旧档，缺失、非数字、非有限、负值或超出支持范围时采用开局时间。一天 1440 分钟，位置与营业状态按当前时段重建。
- `played_seconds` 是非负整秒，存读档界面暂停计时。旧档从 0 开始，未记录日期时显示「旧版存档」。
- v2 及更早快照恢复为满 HP/SP、0 队伍经验、空弱点记忆。自 v3 起保存战后资源，按当前配表过滤失效 ID、重复弱点并限制数值范围。未记录的成员默认满值。战斗中的行动队列和 BP 不保存。
- [SaveSystem](../scripts/systems/save_system.gd) 先验证磁盘文件结构，损坏文件不会交给 [GameState](../autoload/game_state.gd) 修补。恢复有效记录时过滤失效角色、道具、收藏、交互与战斗 ID。`flags` 保留布尔值，`region_progress` 保留区域键并将数值限制到 0～100。变更键名时要显式迁移。下一次保存写为 v6。高版本与无法访问的文件禁止覆盖。单文件上限 4 MiB，忽略中断遗留的 `.tmp`。主文件缺失或损坏时优先读取同槽上一次有效的 `.bak`，不在读档时改写文件。

---

## 4. 规划新增数据表（随系统推进再建）

- `data/recipes.json`（料理系统）：食材配方 → 料理产出的映射。

## 地图草稿与地域文件

[地图文件工具](../tools/map_file.py)读取单个房间的完整 JSON 对象和打开时地域 `rooms.json` 的 SHA-256。默认只校验，`--export 新文件路径` 导出完整地域副本，`--save` 在复核源文件后原子替换。草稿只允许编辑布局，沿用正式表的跨房间、开关、资源和存档检查。默认出生点与 `player_spawn` 同步。

未改动时保留原始字节，包括空图层和数字写法。改动时只替换有变化的值，增删数组元素时会重排该数组。写入前重新解析结果并与目标地域逐项比较。[回归测试](../tools/tests/test_map_file.py)以麦穗镇验证无损往返、单格改动、碰撞框、断链和外部修改保护。
