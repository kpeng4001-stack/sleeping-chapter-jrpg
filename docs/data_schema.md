# 《风信纪行：苍环大陆》JSON 数据契约手册（Data Schema）

> **定位**：AI 批量编写或修改 `data/*.json` 时的严格结构契约。  
> **自动校验**：以下所有必需字段、枚举值与外键关系均由 [tools/validate_project.py](file:///home/pengkai/Data/game1/tools/validate_project.py) 和 [tests/test_runner.gd](file:///home/pengkai/Data/game1/tests/test_runner.gd) 自动检查。新增字段或新表时，须同步更新本文档与校验脚本。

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
  `neutral` | `happy` | `sweat` | `surprise` | `angry` | `embarrassed`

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

## 2. 现有 12 张核心数据表契约（`data/*.json`）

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
  - 基础：`id`, `name`, `region`, `subtitle`, `tileset`（`res://*.tres`）, `tile_size` (`16`), `width_tiles`, `height_tiles`, `origin` (`[x, y]`)。
  - Route 1 高清手绘场景模式（可选，存在 `backdrop_path` 时生效）：`backdrop_path`（`res://assets/maps/*.png`，`1080×810`）、`backdrop_scale`（默认 `1/3`）、`backdrop_offset` (`[x, y]`)、`collision_rects` (`[[x, y, w, h], ...]`，按逻辑坐标生成 `StaticBody2D` 墙体)；此时 `ground_grid` / `wall_grid` / `overhead_grid` 可留空 `[]`。
  - 出生点：`player_spawn` (`[x, y]`), `spawn_points` (`{ "<spawn_key>": [x, y] }`)。
  - 瓦片层：`legend` (`{ "<char>": [atlas_x, atlas_y] | null }`), `ground_grid`, `wall_grid`, `overhead_grid`（每个非空 grid 必须严格满足 `height_tiles` 行 × `width_tiles` 字符）。
  - `decorations[]`（可选纯视觉装饰层）：`sprite_path`（`res://`）、`pos` (`[x, y]`)、`layer`（`back` 底层 / `ysort` 随角色纵深排序 / `front` 顶层光束彩旗）、`flip_h`、`z_index`。
  - `ambience`（可选环境氛围）：`{ "particles": "dust_motes" | "wind_petals" }`。
  - `interactables[]`：`id`（FK→`interactables`）, `pos` (`[x, y]`), `hotspot_only`（可选 `bool`，为 `true` 时隐藏物件贴图、直接附着于底图手绘地标并显示金色呼吸闪光提示）, `hd_sprite`（可选高清精灵 `res://*.png`）, `solid`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`, `gentle_breathe`, `z_index`。
  - `npcs[]`：`npc_id`（FK→`npcs`）, `pos`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`。
  - `portals[]`：`id`, `label`, `pos`, `size`, `sprite_path`（可选 `res://`）, `target_room`（FK→`rooms`）, `target_spawn`。
- **强约束**：`interactables.json` 中定义的每一项都必须在 `rooms.json` 的 `interactables[]` 或 `npcs[]`（通过 `npc.interactable_id`）中被放置，禁止孤儿交互物。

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
- `path_actions.<action_id>` 的键必须存在于 `path_actions.json`；若填 `cost_item` 必须存在于 `items.json`。

### 2.6 `data/dialogues.json`（根键：`dialogues`）
由剧情事件/进房触发的独立演出对话。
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

### 2.11 `data/skills.json`（根键：`skills`）
我方与敌方战斗技能。
- **核心字段**：`id`, `name`, `sp_cost` (`int`), `element` (`wind|fire|ice|lightning|leaf|dark|none`), `weapon_type` (`bow|shield|staff|dagger|sword|axe|none`), `hits` (`int`), `power` (`float`, 技能总倍率), `target` (`single_enemy|all_enemies|single_ally|all_allies|self`), `description`。
- **可选特化字段**：`heal_hp` (`int`), `reveal_weakness` (`bool`, 揭露敌人未知弱点)。

### 2.12 `data/enemies.json`（根键：`enemies`）
常规怪与 Boss 配置。
- **核心字段**：`id`, `name`, `level`, `max_hp`, `atk`, `def`, `spd`, `max_shield`, `weaknesses` (`string[]`, 武器或属性标签), `exp_reward`, `gold_reward`, `sprite_path`（可选，战斗怪物精灵 `res://*.png`）, `drops` (`[{ "id": "<item_id>", "chance": 0.0~1.0 }]`, FK→`items`), `skills` (`string[]`, FK→`skills`), `codex_id`（可选 FK→`codex`）, `codex_note`。

---

## 3. 存档 JSON 结构（`schema_version = 2`）

由 `GameState.to_save_dict()` 生成，未来由 `SaveSystem` 写入 `user://saves/slot_X.json`：
```json
{
  "schema_version": 2,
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
> 后续新增战斗成长字段（角色等级/当前 HP/SP/装备、玩家坐标、游玩时长）时，须将 `GameConstants.SAVE_SCHEMA_VERSION` 递增并在 `from_save_dict()` 保留向下兼容迁移。

---

## 4. 规划新增数据表（随系统推进再建）

- `data/encounters.json`（M3 战斗）：明雷遇敌编队、战后回调 `flag` 与 Boss 战配置。
- `data/recipes.json`（料理系统）：食材配方 → 料理产出的映射。
- `data/shops.json`（商店系统）：各城镇商店货架与议价折扣规则。
- `data/regions/*.json`（中后期扩容）：当全大陆对话与房间增长到多地域时，将 `rooms` / `interactables` / `dialogues` 按地域拆分子文件并由 `DataManager` 合并加载。
