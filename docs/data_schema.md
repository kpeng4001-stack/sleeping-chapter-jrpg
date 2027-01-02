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
- `text` 必填，非空，每页最多 55 个字符（含标点和换行）。手动分行最多三行，行内不能全为空白。普通对白交给对话框按立绘宽度和标点断行，手动换行留给告示等需要分段的原文。角色说话时不报按键，操作提示放在旁白或界面。调查委托的 `scene` 仍需至少 18 个字符。
- 可选 `emphasis` 填正文里只出现一次的短语，最多 14 个字符，不含换行和首尾空格。每页至多一处，优先指路、操作对象和解谜线索。正文不写样式标签。
- 可选 `sfx` 引用 [音频表](../data/audio.json)中的短音效。`sfx_at` 选填一个在可见文本里仅出现一次的短语，显示首字时触发。省略则在展示本句时触发。`sfx_db` 取 −60～0 dB，默认 −3 dB。后两个字段均须搭配 `sfx`。跳字和即时显示仍只触发一次。
- `speaker`（可选，默认 `"旁白"`）。
- `portrait`（可选，传 `portraits/<key>.png` 的 `<key>` 或完整 `res://...` 路径；为空或缺失自动回退 `narrator`）。
- `mood`（可选，默认 `"neutral"`），**合法枚举**（定义于 `GameConstants.VALID_MOODS`）：
  `neutral` | `happy` | `sweat` | `surprise` | `angry` | `embarrassed` | `sad` | `serious`

  平静表情直接使用基础头像。其他合法情绪配合简短角色键查找 `assets/sprites/windbell/faces/{portrait}_{mood}.png`，表情缺图时查基础头像，未知简短键在运行时回退到旁白。正式数据里的非空头像键必须能找到基础头像。显式 `res://` 路径直接加载，必须指向真实资源。

#### B. 条件对象 `Condition`（用于 `interactables.json` 的 `default[].condition`）
所有已填键采用 **AND** 逻辑，空对象 `{}` 恒为真。只允许下列键，次数均为非负整数。`equals` 必须搭配 `flag`。普通调查和地图指令的 `lines[].condition` 也可在对话开始时筛选台词，须保证至少有一行可播放。
- `time_of_day` 取 `day` 或 `night`，按日程表的白天区间判定。默认交互含时段条件时，末项须无条件兜底。同一物件的调查次数跨时段共用，一次性奖励用独立开关防重。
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

**多段交互**　从前往后取首个满足全部条件的段落。没有匹配时只回落到末段，所以需要确保覆盖所有可能，或让兜底段不改变状态。按昼夜变化的交互必须有无条件末段。为金钱、物品和探索度设置一次性保护，选项分支也要验证相同选择不能立即再领。

**一次性交付**　参考 [`npc_roland`](../data/regions/greenfield/interactables.json)。按已完成、持有且满足前置、普通回访的顺序匹配。选择归还的分支放一条 `handover`。`requires_flag` 与 `key` 是两个不同的[已登记开关](flag_registry.md)。结束时先验证全部动作和奖励，非法字段、无效引用或数量不符会拒绝整批动作。交付时重新检查前者为真、后者未完成及背包有货，成功才扣 1 件、设置 `key` 并按顺序结算 `rewards`。奖励数组非空，仅允许 `add_item`、`add_gold`，不要把奖励平铺在交付动作之外。主段的见闻解锁独立于是否归还。

---

## 2. 现有 19 张核心数据表契约

> 所有文件顶层均为一个 JSON Object，包含唯一主键容器（如 `{"rooms": {...}}`）。下表按 `DataManager` 加载清单逐一列出。静态检查对照实际文件、全局与地域加载登记和校验清单。Python 校验、制图脚本和回归用例通过 [tables.py](../tools/validation/tables.py) 按表名读取数据。对象与数组合计最多嵌套 512 层，按最深分支计入根容器。解析时拒绝重复键、空字符、未配对的代理字符、非有限数、下溢至零和绝对值超过 9 007 199 254 740 991 的数值。Godot 以双精度数解析 JSON，整数不能超出精确范围。资产清单单独校验。按 ID 索引的记录必须与内部 `id` 一致，商店以交互物为键，音频、时刻表与战斗规则为配置对象。

**旅途教学**　[tutorials.json](../data/tutorials.json) 以 `tutorials` 为根键。稳定 ID 对应同名 `id`、1 至 10 字的 `title`、`chapter`、`event` 和非空的有序 `pages`。每页只含 8 至 92 字的 `text` 与 `image`，路径形如 `res://assets/tutorials/walk1.png`。分类顺序与允许的触发词取自 [LessonBook](../scripts/core/lesson_book.gd)，同类条目按表内次序排列。发布时检查章节、重名、资源、尺寸与孤图。运行时忽略结构错误的单条记录，图片按需读取，缺图时保留文字。

按事件开放教学。`map` 是第一次开图，`company` 对应有同行者的镇内行程，`gear` 在获得装备时登记，两项都满足会有 `exchange`。`board` 与 `delivery` 分别表示看委托和接单。`rest`、`market`、`smith`、`alchemy` 各自跟随店铺里实际打开的服务。`growth` 沿用成长表的解锁开关，`signed` 仍为关口署名，`rework` 在当地的工艺教学物件调查完成或已经学会工艺时登记。

可选 `trail` 指向 `room` 里的一个 `target`。无 `near` 时是传送门 ID，有 `near` 时是静态物件 ID，`near` 在可以交互时代替 `text`。`heading` 最多 12 字，两种正文均为一行、最多 28 字。传送门可设 `via` 为房间内石阶下沿的像素坐标。角色仍在它北边时先指石阶，越过该行再指向门。与镇图共用目的地图钉，不在表中重复填写最终坐标。同房同目标只允许一条指引。

战斗教学的可选 `cue` 为两段单行字符串，标题最多 12 字，正文最多 14 字。分别随指令、目标、技能、道具、弱点、破防和蓄力条目开放。只取本次战斗开始时已解锁且未读的条目。

**关口过路簿**　`journey.register` 提供地名、两列标题、两人签名和各步提示。独立送别对白的 `register` 必须依次为 `address`、`sign`、末句 `title`，不能带条件。里程碑调查只用 `read`，无完成动作。

**纸面演出**　`paper` 为随对白展示的三行短笺，每行至多 24 字。`bridge_survey.tracing` 两条说明对应选址后连续两句无条件对白，确认松手才落墨。

剧情对白和普通调查的 `default[].lines[]` 可在 `paper` 右侧配 `sketch`。急单补钩用 `seven`，关口饭盒用 `lunchbox`，三张缺角小票用 `tickets`，七枚煤灰印用 `prints`，温泉蛋用 `eggs`，湖岸草路用 `grass`，港口寄件签用 `harbor`，石井麦包留条用 `buns`，童年旧桥油纸特写用 `home`（不带纸条）。配图时每行限 16 字，不能与过路簿或桥址选点同页。`default[].lines[]` 另支持可选 `exhibit`（`window / world_map / compass / chronicle`），在 `AtticExhibit` 中呈现阁楼推窗描字、世界地图点读、旧罗盘翻盖勘察与插画残卷翻页，且不能与 `paper / sketch / register / bridge_survey` 同页。独行晨间的图案另见下文。

阁楼特写从 `journey.exhibits` 读取文字。木窗三处标签与批注分别放在 `spots / sky`，描完显示 `traced`。草图四处地名与说明放在 `places / pins`。罗盘的 `compass` 三段按转动前、转动后、翻盖排列，翻盖时显示 `engraving` 与 `contents`，收件地址复用 `journey.address`。`plates` 四个题签按残卷页序排列，图、正文与红笔批注取自 `book_sol_chronicle`。各项均为非空纯文本，换行由界面处理。加载时先核对列表数量和文本类型，静态校验另查字数与未知字段。

**分场演出**　独立对白的 `motion` 把演员 ID、按顺序编号的 `prop0` 等道具或 `camera` 映射到演出坐标，两轴都必须是有限数。编队 `story.roadside` 为真时在场上预摆战前道具和非队员，`first_break` 为首次破盾日志。

**营火剧场**　`skits` 的可选 `unlock` 只指定一种触发条件，剧情 `flag`、普通调查 `inspect` 或成交 `trade`（`rest` 休整、`food_pair` 购入后同种料理至少两份）。仅调查可加 `requires_flag`，要求该次调查前已经点亮。原先由动作发放的剧场继续使用 `unlock_skit`。读档时先从已完成的开关和无前置的普通调查补录，再按原顺序保留已解锁的观看记录。未知或尚未开放的剧场不能提前标为已看。

**麦穗镇委托**　`journey.commissions` 的 `board` 与 `contacts` 引用交互物。每个 `jobs` 条目只出现于一组 `rotations` 或一次性 `chain`，ID 与主支线互斥。按世界日从每组轮取一条。每条配置 `title / note / goal`，正整数 `qty / gold` 及 `kind / target`。交付类的 `goal` 只写物品名，委托板根据进度补上「备好」或「交付」和实际数量。普通调查 `inspect` 引用交互物，交付 `delivery` 限材料和料理，讨伐 `hunt` 限可再生编队，炼金 `craft` 引用配方成品。

每条委托的 `issuer` 指向已有镇民，`note` 是原纸条，`reply` 在领奖后显示，`after` 追加到委托人领奖日的普通对话中。回家后的闲聊、EX 和带选项的事件优先。只有 `inspect` 填写 `scene`，接取后首次有效调查时追加到原文。`replace_flavor` 只允许调查类使用，替换无动作的描述。显示状态由现有接单和领奖日推导，不另存对白。

**人物支线**　`journey.quests` 中的 `companion` 引用角色，`unlock_flag` 达成后按顺序读各幕。每幕包含 `object / goal / lines / flag / journal`，可选一对 `choices`，每项包含 `label / lines / flag / journal`。开关用 `flag_tale_<角色 ID>_` 前缀，全局独占。后续台词可用 `condition.flag` 回应同一角色在配置顺序上更早的选项，含先前地域，未选时跳过该句，主段可带三行 `paper`。对白结束批量写入本幕和已选分支，沿用存档开关、追踪及剧场恢复逻辑。人物剧情不增加普通调查次数。共用物件先处理 EX 或已接的调查委托。

**支线任务**　`journey.quests` 按 ID 登记标题、提示、奖励说明、开放条件 `unlock_flag` 和步骤 `steps`。每步含 `goal`、完成后显示的 `journal`（1 至 64 字）和 `flag`、`has_item` 二选一。首次显示任务引子，之后只显示连续完成的最后一步手记。乱序完成后段时保留当前线索，结案后只留末步手记，隐藏行动提示。取第一个未满足的目标，末步完成开关优先，避免交付物品消耗后进度倒退。已有任一步进度的旧档也显示该支线。奖励说明只供阅读，原事件负责发奖。`reward_icons` 与 `reward` 中以顿号分隔的一至四项逐一对应，使用物品 ID 或 gold、exp、point、book、codex、skit。日常委托按实际报酬显示铜币，个人任务使用角色 EX 技能 ID。

**journey.json**　`prelude` 按 `GameConstants.Memory` 的小写键（`mist / wind / chart / away / promise / window / lit / flash`）提供标题与一至两行短句。带立绘的 `away / promise / lit` 标题最多 10 字、每行最多 26 字，其余分别为 24 和 31 字。黑幕定调与点灯提示仅一行正文，所有单项禁止换行和控制字符。`inscription` 和 `address` 是敕令与寄件签。键和长度由 Schema 校验。

`books.json` 的每页除正文 `body` 与可选 `footnotes` 外，还可配可选 `image`（指向 `res://assets/` 下的插画），在手账翻书与阁楼翻阅《永春之祸》残卷时展示。

`morning` 描述苏醒后的独行，`friend` 指定希尔达、镇内站位和碰撞范围，`steps` 依次为 `attic`、`letter`、`breakfast`。阁楼 `attic` 阶段按任意顺序查看木窗、苍环草图与旧罗盘三处线索（不锁楼梯，直接进镇时从 `letter` 续接）。信箱遇乔与石井早饭各有两条仅改变应答的选项，石井早饭结束后希尔达立即入队同行，再赴东北角老巴叔院子触发青风之印与路钟。提前交谈、独行碰缸和单人调查由 `early`、`jar` 和 `asides` 分流。纸条 `paper` 为三行，`sketch` 可取港口 `harbor`、羊角 `ram`、石井麦包 `buns`。独立特写 `home` 展开旧桥油纸，`roll` 展示孩子留给父亲的麦包，两者均不带纸条。

**主线进度**　`journey.route` 按总纲顺序列八个稳定 ID，`milestones` 仅配置依序开放的部分。每项含 `title`、起始目标 `start` 和必经的 `steps`。每步以唯一已登记的 `flag` 生效，提供新目标 `goal` 和 `papers` 列表。每件纸页含唯一 `id`、`title`、笔记 `note`、页边回音 `waiting`。每项末步至少一件。可选布尔值 `on_arrival` 延迟显示本章，直到首次抵达的对白点亮首个开关。若普通交互主段或任一选项可写入未完成的主线步骤，则显示章节标题，整场都不累计调查次数。仅当主段或实际所选分支写入该步骤时，才在结束后自动保存。只有要按普通调查次数切换回访台词的首访步骤填写 `first_inspection`，指向写入该开关且首段条件为 `inspect_count_eq: 0` 的物件。触发时至少记一次调查。旧档若已有本步、后续主线或该物件的普通调查记录，首访至少记一次，缺失的通行条件只用于查询，原始开关保持不变，不重放奖励。地图指令记录不参与推导。可选条件不能写入必经步骤。纸页不占行囊，不可卖，不可消耗，无独立存档副本。旧档以已亮的最远步骤推导缺失的前序记录，回访不重复登记。每步必须登记为 `main_gate`。进房前提早于抵达，剧情遭遇按战前、胜利、交接排序。同一房间的主线提示按进度从后往前排列，避免旧指引挡住当前目标。

**地域分片**　15 张全局表由 `DATA_PATHS` 登记。`REGION_DIRS` 中的绿野对应 [greenfield 目录](../data/regions/greenfield/)，赤铜峡谷对应 [red_canyon 目录](../data/regions/red_canyon/)，霜镜高地对应 [frost_mirror 目录](../data/regions/frost_mirror/)。新增地域在 `data/regions/<地域 ID>/` 放齐 `rooms.json`、`interactables.json` 和 `dialogues.json`，再按地域 ID 升序在 `DataManager.REGION_DIRS` 登记目录。地域 ID 以小写字母开头，只用小写字母、数字和下划线。每片必须含唯一同名根对象，暂无记录时写空对象。房间的 `region` 必须匹配地域 ID。每张表内的 ID 跨地域唯一，禁止覆盖。表内保留原记录顺序。

Python 按目录核对运行时登记，拒绝漏片、未登记文件、重复键和跨片重名。所有分片合并后再校验传送门、落点、人物、对白与剧情开关，允许引用后加载的地域。存档继续使用房间和交互 ID、开关键及地域 ID，不保存文件路径。

### 2.1 `data/characters.json`（根键：`characters`）
角色表含 17 份伙伴配置。当前主线队伍为莱恩和希尔达，配置齐全不代表已有招募剧情。

状态页默认使用 `bio` 和 `portrait`。可选的 `bio_updates` 按主线步骤先后排列，每条含 `flag`、`label`（1～6 字）、`text`（1～68 字）与 `mood`。标题和正文都写成单段。开关须来自 `journey.milestones.*.steps`，不能重复或倒序。中性表情沿用原头像，其他表情须有对应的 `faces/<id>_<mood>.png`。打开状态页或换人时显示已达成的最后一条，读档按原有开关还原，存档不增加字段。

每名角色的 `keepsakes` 按全局唯一 ID 索引，不能与行囊物品同名。风、火、冰、雷、叶、光、暗各一件。每件仅含 `name`（1～6 字）、`element`（技能元素，排除 none）、`trait`（战斗特性，同一角色不可重复）。`battle_rules.keepsake_traits` 为每种特性登记 `name`（1～5 字）与 `description`（1～26 字）。指路限莱恩，加餐和添柴限希尔达。`battle_rules.keepsake_resistance` 为同系伤害减免比例，大于 0 且小于 1。

`stats.level` 为 1 至等级上限之间的整数。`stats` 另含力量、敏捷、体质和智力四项初值（1～999 整数）。`per_level` 只含 `strength / agility / vitality / intelligence` 四个正数，最大 99，至多一位小数。`attack_attribute` 指定攻击成长使用力量、敏捷或智力。按[属性公式](balance_and_formulas.md#31-升级经验公式与角色每级成长基准)计算自然增量。`trait` 支持 `red_mark`、`embers` 和[十一项伙伴特性](skill_growth.md#伙伴试演)，与角色固定对应，配 `trait_text`。17 名伙伴的 `study_skill` 引用相同武器的进修技。`talents` 按被动 ID 索引，每项含 `name`、仅一处 `%d` 占位的 `description` 和两阶正整数 `values`，文案中的百分号写作 `%%`。`study_paths` 每行从一个自带主动起步，后续节点依次依赖前一项。根可共享，非根每项恰好出现一次，覆盖首个进修技和基础被动。带 `learn_level` 的额外被动列入第三页。只有莱恩和希尔达开放进阶页和 EX 页，`advanced` 列出六项进阶主动，`ex_skills` 列出两招 EX。`quest_title / ex_quest` 定义四步角色任务，每步含 object、goal、complete_flag，可配 requires_flag 与 gate_hint。目标物件的 quest 包含 lines 和 choices，唯一正确分支写入对应完成开关。按前缀连续完成才解锁，未开放的阶段不覆盖普通调查。
- **核心字段**：`id`, `name`, `english_name`, `age`, `title`, `region`, `region_name`, `role`, `weapon_type`, `element`, `path_action_id`（FK→`path_actions`）, `sprite_frames`（`res://*.tres`）, `portrait`（`res://*.png`）, `initial_in_party` (`bool`), `stats` (`{level, max_hp, max_sp, atk, def, spd, strength, agility, vitality, intelligence}`), `per_level`, `attack_attribute`, `keepsakes`, `skills` (`string[]`, FK→`skills`), `bio`。

### 2.2 `data/path_actions.json`（根键：`path_actions`）
每名伙伴的 `path_action_id` 对应[指令表](../data/path_actions.json)的一项。序章开放勘察和请客，其余为后续招募预留。
- **核心字段**：`id`, `name`, `actor_id`（FK→`characters`）, `description`, `fallback_lines` (`DialogueLine[]`，目标无专属反应时播放)。
- `GameState.get_party_path_actions()` 返回在队成员的指令副本。传入目标 ID 时附加 `has_reaction`、`cost_item` 和 `used` 供指令盘使用。每次打开重新查询。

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
  - `ambience`（可选环境氛围）：`{ "particles": "dust_motes" | "wind_petals" | "snow" }`。
  - `interactables[]`：`id`（FK→`interactables`）, `pos` (`[x, y]`), `hotspot_only`（可选 `bool`，为 `true` 时隐藏物件贴图、直接附着于底图手绘地标并显示金色呼吸闪光提示）, `sprite_path`（可选，覆盖默认贴图）, `solid`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`, `gentle_breathe`, `anchor_bottom`（默认开启）, `z_index`。
  - `npcs[]`：`npc_id`（FK→`npcs`）, `pos`, `collider_size`, `collider_offset`, `trigger_size`, `trigger_offset`, `indicator_offset`。
  - 物件和 NPC 的 `trigger_size` 为正宽高，`trigger_offset` 为相对脚点的中心偏移。两者均为一对有限数值，偏移也影响多个目标重叠时的选择。
  - 无作息表的 NPC 可用 `pace_x` 指定相对站位的水平往返距离，整数，向左为负，绝对值 1～18 逻辑像素。NPC 图集须含四方向的 `idle_` 和 `walk_` 动画。
  - 可选 `guide` 当前只用于麦穗镇室外，地名、道路与水面字段见第 2.15 节。
  - `portals[]`：`id`, `label`, `pos`, `size`, `sprite_path`（可选 `res://`）, `target_room`（FK→`rooms`）, `target_spawn`（目标房间存在的出生点）。`show_label` 为可选布尔值，开启后显示路标。`requires_flag` 与 `blocked_dialogue` 成对出现，未达成时播放提示。
  - `encounters[]`（可选）：`id` 引用战斗编队，`pos` 为明雷脚点，`size` 为接触区域的正宽高，`scale` 为正数。按编队显示所有敌人，双怪前后错开，三怪前一后二，共用一块接触区，每处明雷使用独立编队 ID。可选 `requires_flag` 同时约束实体生成与战斗准入。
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
| `default[].staging` | 沿用剧情对白的站位格式，交互名称代替独立标题。主段台词可用 `motion` 移动演员。演出期间隐藏同 ID 的场内 NPC，结束时还原。 |
| `default[].choice_detail` | 可选布尔。为真时要求物件有 `sprite_path`、至少两个选项。使用场景中的静态物件贴图作为选项旁的放大图，避免场景与题面不一致。无主段待执行动作且末选项无对白、无动作时，X 等效于选择该退出项。参考 `ruin_survey_plate`。 |
| `default[].choices[]` | 每项含 `label`、分支 `lines` 和可选 `actions`。主段末行后选择，分支没有第二轮条件筛选或嵌套选项。参考 `npc_uncle_ba` 和 `npc_tov`。 |
| `actions[]` | 结束时先登记普通调查或已看剧场，再按主段、所选分支的顺序执行动作。一次性奖励要能在重访时跳过。 |
| `path_actions.<指令键>` | `actor` 沿用指令表中的角色，另填 `lines`、`actions` 和可选 `cost_item`。请客必须引用一道料理。收起指令盘回到探索后检查角色在队、物品足够和未用，按扣物前的条件筛出对白。成功时扣 1 件并记 `物件ID::指令键` 后统一通知一次，免费指令也通知。对白结束才发奖。失败不扣物。保留无条件台词，或对同一开关分别提供真、假两种台词且不附加其他条件。 |

- `room`（FK→`rooms`），`sprite_path`（NPC 可为空字符串，因外观走 `npcs.json` 的 `sprite_frames`）。
- 可选 `wind_dial.initial` 为初始朝向，旋转次数沿用 `inspect_counts`，按四取余恢复朝向。风盘直接响应调查键，无需默认对白。
- 可选 `sprite_variant: {flag, path, display_name?}` 在开关为真时替换贴图和可选名称，沿用原交互 ID、调查计数与见闻记录。若首段带选项且以同一开关未开启为条件，完成图标随开关切换，错选多次仍保留调查提示。
- `path_actions.<action_id>` 的键必须存在于 `path_actions.json`；若填 `cost_item` 必须存在于 `items.json`。

### 2.6 `data/regions/greenfield/dialogues.json`（根键：`dialogues`）
由剧情事件/进房触发的独立演出对话。
- 可选 `lines[].condition` 按对话开始时的状态筛选，支持 `{"flag": "flag_talked_uncle_ba", "equals": false}`。遭遇剧情每段至少保留一行无条件台词。
- `lines[].requires_skit`、`lines[].requires_book` 分别引用已解锁的小剧场和藏书 ID。与其他条件须同时成立。可选行不能充当保底对白。例见 [dlg_frost_arrival](../data/regions/frost_mirror/dialogues.json)。
- 演出可配置 `staging`，使用时需同时填写 `title`。镜头中心 `focus` 与脚底 `pos` 均为房间像素坐标 `[x,y]`。`actors[]` 指定角色或 NPC 的 `id`、`pos`、`facing`（四向）。可选 `props[]` 指定 `sprite_path`、`pos` 与正数 `scale`（默认 1）。
- 台词行支持轻量低成本演出：`emote`（演员 ID 到 `!` / `?` / `...` / `sweat` / `angry` 的头顶气泡映射）、`face`（演员 ID 到四向朝向的转身映射）、`shake`（`0.5..6.0` 镜头轻震强度）与 `pause`（`0.05..1.5` 秒句首停顿，点击或即时显示可跳过）。
- 转身的目标使用角色 ID、NPC ID 或队伍别名 `player`、`follower`，气泡还可指向物件 ID。别名优先命中场上对应的替身。站定时立即转身，走动时以到达前最后一条 `face` 为准。
- `lines[].show_variant` 仅用于有 `staging` 的独立分场，值为已有 `sprite_variant` 的物件 ID。本场动作须开启对应开关。从该句起显示新外观，结束时依实际开关还原。借据展开时旧锅顶缸，青风之印仍在整场读完后才入手。
- 角色未自报姓名时，`lines[].alias` 只替换名牌，保留 `speaker` 和 `portrait` 的角色对应。限单行一至六字。
- `dlg_track` 的 `staging.railcar` 以 `pos` 指定车头起点，`riders` 列出车上演员的 ID，不可重复。乘员站位仍用房间坐标，上车后随车移动。`motion` 可移动 `railcar`、左轨道岔 `points` 与车外演员，不能单独移动乘员。过轨演出不生成交互、碰撞或战斗单位。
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
- 「人物」词条另需 `portrait`，填写 `assets/sprites/portraits/` 下不带扩展名的头像名。能对应角色 ID 时，见闻录同时显示角色表中的姓名、年龄与出身。其他类别不填此字段。

### 2.10 `data/items.json`（根键：`items`）
道具、料理、关键物与战利品。
- **核心字段**：`id`, `name`, `category`, `description`, `roast`, `price`（非负整数）、`initial_qty`（非负整数，新游戏初始发放数量）。效果另见下文。

- 料理用 `meal_effect`，战斗补给用 `battle_effect`，互斥。两者必填 `type`（`heal_hp` 或 `heal_sp`）与正整数 `value`。普通物品可省略效果或保留旧的 `battle_effect: null`。界面直接读数值。
- 料理另填 `meal_effect.duration_minutes`（正整数，单位为游戏分钟，1440 分钟算一天）和非空的 `meal_effect.bonuses`。每种加成取正整数。攻击 `atk`、防御 `def`、战斗速度 `spd` 按点数增加，暴击率 `crit` 按百分点增加，探索移速 `haste` 按百分比增加，后两者各至多 100。例如 `"duration_minutes": 2160, "bonuses": {"spd": 3, "crit": 6}` 让全队获得 1 天 12 小时的战斗速度和暴击率加成。
- 在行囊里给一人吃，HP 或 SP 补到上限。全队加成从当前世界分钟起算，同一道菜再吃刷新时长。不同菜各自计时，同一属性取最高值。如果回复量为零且每项加成都已被同等或更强的效果覆盖到期，不扣库存。战斗中只可使用补给。

- 非消耗装备使用 `passive`。共鸣槽 `resonance` 支持 `break_priority`（`bp` 与 `limit` 分别为破盾回复量和每战上限）与 `boost_blaze`（`min_bp` 1～3、`damage_percent` 1～45、`burn_turns` 正整数，分别为触发所需 BP 下限、额外增伤百分比与灼烧轮数）。饰品槽 `accessory` 支持 `opening_survey`、要求正整数 `spd` 的 `swift_start`，以及 `town_craft`。后者用 `stat` 指定 `atk / def / spd`，用正整数 `value` 指定加成，每次组装战斗副本时应用一次。每人一把武器、三件饰品、一个共鸣印、一件专属信物，每个物品 ID 只分配给一名队员。武器的 `slot` 与 `type` 均为 `weapon`，`weapon_type` 须与角色匹配，属性使用 `stat` 和 `value`。
- 武器专有 **awakening** 包含任务标题 title、特效名 name、效果标识 effect、说明 description、手记 note 和两步 steps。每步指定角色表已有的地域 region、战斗行为 feat 和目标 goal。调查另指定 object，代挡指定可重生 encounter。校验武器类型、行为顺序、交互和遭遇所在地域以及每个地域至多一个结尾。
- 工坊量产武器以 native 指定首发地域，使用当地工艺同类基础值加一和专有词条。原有武器仍要求完整的 awakening。工坊由 shops 的 forge、host 及 lesson 配置，lesson 指向同房间独立的引火交互物，host 提供工坊主人肖像。
- 武器和部分饰品的 `affix` 含 `type`、`values`、`text`。武器取两档递增正整数，强化到 +2 使用第二档，饰品仅一档。说明含一个整数占位符。+3 的额外分支取自 `GameConstants.TEMPER_PATHS`。
- `battle_rules.gear_specialties` 为非空饰品 ID 映射。每项仅含 `stat` 和正整数 `value`。术攻、术防、暴击和追伤上限 10，格挡、穿透和回气上限 5，暴伤和治疗上限 20。暴击、暴伤和追伤按百分点计，其他按点计。各槽位相加，品质和强化不放大这一项。详见[战斗公式](balance_and_formulas.md#战斗属性)。
- `battle_rules.gear_pairs` 每把主武器登记一组，键为武器 ID，值含饰品 ID `accessory`、属性 `stat`（`atk / def / spd`）与整数 `value`（1 或 2）。饰品只能登记一次。同一角色同时装备两件时额外加算一次，任一饰品槽都可以。读档从装备重算，无需保存搭配状态。

### 2.11 `data/skills.json`（根键：`skills`）
我方与敌方战斗技能。进修技指定正整数 `learn_level` 和 `learn_cost`。伤害技可带正整数 `self_heal`，命中后回复施术者。
- **核心字段**：`id`, `name`, `sp_cost` (`int`), `element` (`wind|fire|ice|lightning|leaf|light|dark|none`), `weapon_type` (`bow|shield|staff|dagger|sword|axe|none`), `hits` (`int`), `power` (`float`, 技能总倍率), `target` (`single_enemy|all_enemies|single_ally|all_allies`), `description`。
- **可选特化字段**：`heal_hp` (`int`), `reveal_weakness` (`bool`, 揭露敌人未知弱点)。

- 目标阵营以玩家视角命名。`*_enemy` 指怪物，`*_ally` 指队伍。序章支持伤害、单体及群体治疗、单敌侦查与支援。`technique` 指定结算规则，`unlock_flag` 指定个人任务前置，EX 独有 `line` 作为出招台词。`tailwind` 与 `stoke` 都是单敌攻击，分别在出手后授予同伴先手和为自己积火。伙伴的盯阀、短哨、防护和邮寄等无直接伤害招式允许零段，目标、段数类别与角色由成长校验器核对。每个招式和被动 ID 在主题中都有独立的 `Technique` 图标。伤害技能的段数与总倍率都必须大于零，回复和侦查均为 0 段、0 倍。敌方没有 SP 池，技能费用必须为 0。`skill_captain_shanty` 是 0 段、0 倍的支援占位，没有治疗或侦查字段。偷窃、战歌增益和睡眠尚未接入，描述文本不会自动生成效果。

### 2.12 `data/enemies.json`（根键：`enemies`）
常规怪与 Boss 配置。
- **核心字段**：`id`, `name`, `level`, `max_hp`, `atk`, `def`, `spd`, `max_shield`, `weaknesses` (`string[]`, 武器或属性标签), `exp_reward`, `gold_reward`, `sprite_path`（必填，战斗怪物精灵 `res://*.png`）, `drops` (`[{ "id": "<item_id>", "chance": 0.0~1.0 }]`, FK→`items`), `skills` (`string[]`, FK→`skills`), `codex_id`（可选 FK→`codex`），`family`（类别）、`trail_name`（足迹名）、`trace`（寻踪线索）、`codex_note`（生态笔记）。后四项必填。每种怪物至少加入一个可在地图上遇见的编队。可选布尔值 `faces_left` 标明图集原画是否朝左，默认朝右。地图巡逻与战斗站位共用此值，河湾、旧仓、炉心和锻炉图集设为 `true`。

- 每种敌人须有 `field_walk`。其 `sheet` 为 `res://assets/sprites/gaits/<id>.png`，每行 16 格，连续两行组成一轮 32 帧动作。普通敌人每格 128 像素见方，320 像素首领每格 192 像素见方。步行 `step` 和跳跃 `hop` 前两行行进，后两行驻足。飞行 `fly` 共用一轮振翅或漂浮。`period_ms` 是原地动作或飞行一轮的正整数毫秒数。`stride` 是按待机图原始像素计的每轮行进距离，步行和跳跃填正整数，飞行填 0。混编成员按各自实际显示比例换算步幅。
- 可选 `assist` 仅对其他存活同伴生效，提供者破防时停用。`type` 为 `guard` 时不带其他字段，每轮代挡首次针对同伴的单体伤害行动。预览与行动结果的可选 `guard` 是代挡者槽位，单位快照的 `guard_round` 记录上次代挡轮次，初值 0。`mend` 与 `rally` 必须带整数 `value`（1～100），分别为行动后回复量与同伴增伤百分比。优先级见[混编游荡怪](balance_and_formulas.md#混编游荡怪)。
- `skills` 是非空的行动循环，`weaknesses` 是非空、无重复的武器或元素标签数组，不含 `none`。每条掉落独立抽取，命中获得 1 件。每种敌人至少有一条概率为 1 的材料掉落。相同敌人按只数累计，战败与撤退没有掉落。带 `catalyst_rate` 的材料是保留触媒，数值为大于 0、小于 1 的工费倍率，不得作为商品、普通服务原料、产物或强化消耗。

### 2.13 `data/encounters.json`（根键 `encounters`）

每项含与键相同的 `id`、含 1～3 个敌人 ID 的数组 `enemies`、布尔值 `can_escape`。固定编队另填已登记的独立胜利开关 `clear_flag`。按数组顺序生成，允许同种敌人重复出现。`windbell_slimes` 包含两只麦田史莱姆，可撤退。`windmill_guardian` 包含一只风车傀儡，不可撤退。

游荡编队必填 `rotation`，固定战禁填。白天序号 0 使用 `enemies`，后续序号依次使用 `rotation.day`，夜间从序号 0 起使用 `rotation.night`。昼夜总组数须相等，每个时段至少三组。每组 1～3 只，同一地点所有组忽略顺序后仍须互异。普通成员取自本地域非剧情编队的基础成员，排除稀有首领。稀有队首位必须保留原首领，讨伐委托保留基础队首种怪物及其最低数量。`get_encounter` 和 `get_battle_setup` 末尾可传时段和序号，默认取白天首组，错误参数返回空字典。

游荡编队可用 `gear_drop` 指定一件武器或固定属性饰品。每场胜利按 `battle_rules.field_loot` 单独结算一次。材料 `material` 指向带材料标记且不含装备或战斗效果的物品，重复拆解额外给正整数 `salvage` 份。装备概率 `chance` 在 0 与 1 之间。`guarantee` 为至少 2 的整数，指定未持有时最迟第几胜掉落。品质数组 `grades` 含唯一名称、总和为 100 的正整数权重和从 0 严格递增的整数属性加成。

**battle_rules.reforge** 按赤铜至白沙排序，每行包含地域 region、工艺 name、弓与盾基础值 bow 和 shield、价格 price、正整数材料用量 costs。按最高已掌握或现场可学的工艺报价，并忽略低于当前基础值的工艺。详见[数值表](reforge.md)。

稀有巡逻可加 `lure`。非空 `sources` 列出不重复的普通巡逻 ID，不能包含固定或稀有战。`wins` 为 1～99 的整数，累计胜场达标后显示非空 `hint`，玩家击败该稀有编队后才重新计数。

游荡编队改填正整数 `respawn_minutes`，单位为游戏内分钟，必须可撤退，禁止 `story` 和 `clear_flag`。房间里的对应明雷须配置 `patrol`，含每秒 1～100 逻辑像素的整数 `speed` 和非空坐标列表 `points`。从 `pos` 依次走到各点后返回起点。静态校验检查边界、重复点和出生点间距，实机测试用玩家碰撞体沿每段扫过。

可选 `story` 指定战前对白 ID `intro` 和非空的战后对白 ID 数组 `outro`，各 ID 互异。战前末尾须写入 `intro_flag`，最后一段战后对白须写入 `outro_flag`。已写 `clear_flag` 且缺 `outro_flag` 时从战后首段恢复，跳过战斗结算。

**剧情台词 `bridge_survey`**　见 `dialogues.json → dlg_redraw_bridge.lines`。放在莱恩提问的那句，本句和紧随的两句均无 `condition`，后两句不能再打开地图。`title`、`hint` 分别最多 16、32 字符。`sites` 是从左到右对应底图的三处桥址，`start`、`answer` 是两个不同的零基下标。每处提供 `label`（最多 7 字符）、`note`（最多 32 字符，按落笔结果显示），以及底图 `896×352` 内的整数坐标 `x`、`north`、`south`，分别是中心横坐标和两岸纵坐标。`120 ≤ x ≤ 776`，相邻横坐标相差超过 240，`12 ≤ north < south ≤ 340`。底图、命中框和两岸标记一起验收。只更新图上标记，不写入物品、桥体或存档。

### 2.14 `data/battle_rules.json`（根键 `battle_rules`）

`battle_rules.roaming` 的 `day / night` 分别为游荡怪 HP 与攻击倍率，白天在 (0, 1)，夜间在 (1, 2]。`night_exp` 为 [1, 2] 内的经验倍率。见[数值规则](balance_and_formulas.md)。

`growth.milestones` 是非空数组。`level` 为 2 至等级上限之间严格递增的整数，`name` 为 1～6 字名称，`stat` 限五项成长属性，`value` 为 1～999 的整数。可选 `study_points` 为 1～99 的整数，省略时没有额外技艺点。属性和额外点数都按已达到的等级累加，进度来自已有经验，无须保存领奖记录。

`growth` 的 `cap` 限制等级，`exp_factor / exp_power / exp_linear` 定义[经验公式](balance_and_formulas.md)。每级取整后至少需 1 EXP，从 Lv.1 至满级累计需求不得超过 JSON 读档可精确表示的安全整数上限（2⁵³ − 1）。`quest_exp` 将任务完成开关映射到正整数经验，必须包含研习开放开关 `unlock_flag`。战斗结算只增加 `party_exp`，任务经验按已完成的开关重算。`point_flags` 为不重复的任务开关。`rank_levels / rank_costs / rank_bonus` 依次表示各阶最低等级、主动累计升阶费用和加成率。三个数组均为五项，首值分别为 1、0、0。`passive_slots / active_slots` 为 2 和 3。加载分配时按技能树前置顺序复核。

| 字段 | 契约 |
| --- | --- |
| `attack_factor`, `defense_factor` | 正数，分别乘攻击、防御后相减 |
| `weakness_multiplier`, `break_multiplier`, `critical_multiplier` | 不低于 1 的伤害倍率 |
| `variance`, `critical_chance`, `tie_jitter`, `defend_multiplier` | 0～1，分别为伤害浮动半径、暴击概率、同速扰动半径、防御承伤比例 |
| `bp_initial`, `bp_cap`, `bp_recovery` | 正整数，上限至少为 3 且能容纳初始值和单次恢复量 |
| `damage_boost`, `heal_boost` | 从 1 开始严格递增的四档数组，下标对应消耗 0～3 BP |
| `escape_min`, `escape_base`, `escape_max`, `escape_speed_factor` | 前三项在 0～1 内依次非递减，最后一项为每点平均速度差的正系数 |
| `forge` | 按 +1、+2、+3 顺序填三项，连续强化时累加从下一级到目标等级的费用。每级的 `material`（消耗的野外材料数量）和 `price`（工费）均为正整数，两项各自逐级递增。每级提升 1 点武器属性 |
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
- 休整点的键是已置入对应房间的交互物，`host` 引用提供服务的 NPC，`goods` 为空数组。确认后免费恢复同行队员的 HP、SP。等候点同样使用 `rest: true` 和空货架，另填 `wait_only: true`，省略 `host`，不提供交易、恢复和住宿剧情。
- `rooms.*.guide` 可选。`roads / water` 由图例字符组成，`pins` 按显示顺序将本房间传送门、交互物或 NPC ID 映射为地名，最多 15 处。坐标取实体的 `pos`。麦穗镇室外的 `home_*` 交互物另绘民宅图标，不占用地标编号。传送门的 `target_spawn` 必须存在于目标房间的 `spawn_points`。
- `lights[].pulse` 可选，取值为 0 至小于 1 的能量衰减比例。省略或为 0 时保持常亮。

### 2.16 `data/town_life.json`（城镇作息）

`data/town_life.json` 使用 `town_life` 根对象，时间均为从午夜起算的分钟数。

- `start_minute` 为开局时间。`minutes_per_second` 为探索时每秒推进的分钟数。`wake_times` 按客床和等候界面顺序列出一至三个不重复的起床时刻，每项取下一次到达该时刻的时间。
- `day_start / night_start` 是 0–1439 内严格递增的整数。白天为左闭右开区间，其余均为夜间。音频表的 `night.end / night.start` 必须与两项分别一致。`outdoors` 列出麦穗镇外随天空变色的房间，不能重复或与镇内房间重叠。
- `sky` 从 0 分钟起严格递增，每项包含起始分钟 `at`、一至两字的时段名 `label`、六位 RGB 色值 `tint`、日照强度 `light`（0 至 1）和斜光 `sun`（−1 至 1，负值为晨光方向，正值为夕阳方向，0 无斜光）。光照参数跨午夜平滑插值。`indoors` 列出参与镇内作息的室内房间。`indoor_tint` 是所有非户外场景的天色混合比例，`night_light_gain` 为夜间路灯亮度倍数。
- `residents` 以 NPC ID 为键，含正数 `speed`（逻辑像素每秒）和有序 `periods`。时段按左闭右开区间 `[start, end)` 解释，不允许重叠，空档表示休息。商人工作时段在原店连续排班，家庭时段不计入营业时间。角色首次摆放、碰撞形状和剧情离场条件仍由房间决定。
- 时段中 `room` 表示活动房间，`task` 用于导览和交互提示，室外 `area` 标明位置。临时访客可用 `remark` 提供当地短对白。每条路线至少两个 `stops`，每站为 `[x, y, 停留秒数, 朝向]`，朝向取 `up/down/left/right`，末站连回首站。
- `households` 以镇上十户门口的交互物 ID 和驿站入口 ID 为键。`area` 是街段，`members` 将 NPC ID 映射到家中称谓。每位居民恰好登记一次。可拜访的四户用 `room` 指向独立室内，配对登记镇上的入口和回程出生点。
- 可选的 `periods[].home` 为布尔值。家庭时段须给出非空 `remark`，位置为登记的室内或未开放住家的门前。至少一位成员在室内活动时可以拜访。家庭交谈不增加任务调查次数，时段结束不强制离屋。
- 室内 `decorations[].window_view` 为可选布尔值，只用于背景层窗景，让窗外亮度随室外天色变化。
- 室外摊位装饰和摊灯分别用 `keeper` 引用同一摊主。摊位、灯、营业时间和导览共用商店 ID。

---

### 2.17 `data/audio.json`（根键 `audio`）

- `levels` 必填 `music/ambience/effects/dialogue` 四个 0～100 整数。`fade_seconds` 取 0.01～10 秒，`duck_db` 取 −60～0 dB。脚步声由[步态](windbell/README.md#游戏接入)的落脚时刻触发。
- `victory_duck_db` 为胜利结算时配乐衰减量，范围 −60～0 dB。`typing_interval` 限制打字提示最短间隔，范围 0.05～0.5 秒。`clause_pause` 为标准速度下的标点停顿，范围 0～0.3 秒。`target_delay` 为交互目标停留时间，`bridge_delay` 为落桥音延迟，两者取 0.01～1 秒。
- `tracks` 和 `ambience` 的基本字段为 `{path, gain_db}`，分别指向 `bgm/` 和 `ambience/` 下启用循环的 Ogg Vorbis。增益范围 −80～0 dB。`sfx` 的值为 `sfx/` 下的单次 WAV 路径。均从 `res://assets/audio/` 起写。
- `score` 以探索、夜间及战斗主题键索引，含 `bpm`（40～240）、`bar`（每小节 3 或 4 拍）和 `parts`。探索主题另需非空 `alternates`（同速度、同拍号的独占副曲列表）、已登记的剧情 `flag` 和一个加奏声部。战斗主题依次配置两个不同声部。声部在 `tracks` 中另填原始 `bpm`，主曲可用 `downbeat`（秒，默认 0，最大 6）标出首个重拍。主曲与副曲按整小节制作，探索曲至少四小节。
- `opening_track` 必须指向一首独立的标题曲。与地区主题、副曲、声部、回忆、剧情或战斗音乐共用的键和录音均不通过校验。
- `rooms` 将每个房间 ID 映射到 `zones`。`prelude_zone` 必须指向已有区域，只在童年回忆期间覆盖音乐与环境声。每区含 `music`、`ambience`（允许空串）、非空 `steps` 音效键数组及布尔值 `indoor`。
- `night` 配置跨午夜的时段。`start` 和 `end` 均为整数分钟，满足 `0 < end < start < 1440`，到达起点时切换夜间音轨，到达终点时恢复白天音轨。`fade_seconds` 取 0.01～10 秒。`music` 和 `ambience` 分别将常规音轨键映射到同一库中不同的夜间音轨键，未映射时沿用原声。
- `battle_rooms` 按房间 ID 配置地区战斗曲，覆盖所有放置编队的房间。用 `encounters` 按编队 ID 指定专曲，优先于地区曲。带 `story` 或禁止撤退的编队必须独占曲目和音频文件。未映射房间使用 `battle_default`。战斗配乐均须在 `score` 注册。
- `story` 用独立对白 ID 覆盖配乐，`skills`、`weapons` 用技能 ID 和武器类型覆盖出招音。每招都要在 `skills` 登记音效。`DialogueLine.sfx` 可选，值必须是已登记音效键。
- [播放规则及新增示例](audio.md) · [静态检查](../tools/validation/audio.py)。音量偏好独立保存在 `user://audio.cfg`，与下节存档无关。

## 3. 存档 JSON 结构

`GameState.capture_save(position, facing)` 采集当前位置与朝向，调用 `to_save_dict()` 生成快照。`SaveSystem` 补入本地保存时间 `saved_at`，写入 `user://saves/auto.json`（槽 0）或 `slot_1.json` 至 `slot_3.json`（手动槽）。下例表示在阁楼普通调查书架一次，又用莱恩勘察一次的进度。

```json
{
  "schema_version": 6,
  "training": {},
  "secondary": [],
  "tertiary": [],
  "keepsakes": {},
  "equipped": {},
  "saved_at": "2026-12-26 16:20:45",
  "played_seconds": 45,
  "world_minutes": 620.0,
  "meal_until": {},
  "player_position": [288.0, 256.0],
  "player_facing": "down",
  "party_exp": 0,
  "enhancements": {},
  "tempered": [],
  "crafts": [],
  "reforged": {},
  "weapon_trials": {},
  "grades": {},
  "gear_misses": {},
  "respawn_at": {},
  "lure_counts": {},
  "patrol_picks": {},
  "tutorials": {"events": [], "read": [], "last": "", "pages": {}, "notified": [], "guided": []},
  "tracked_quest": "",
  "commissions": {"active": {}, "claimed": {}},
  "vitals": {},
  "known_weaknesses": {},
  "bestiary": {},
  "current_room_id": "room_raine_house",
  "party_ids": ["raine", "hilda"],
  "recruited_ids": ["raine", "hilda"],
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
- v6 可选字段 `tertiary` 记录饰品Ⅲ的物品 ID，若与Ⅱ重复则采用Ⅱ。`keepsakes` 按队员 ID 保存该角色的信物 ID。两者旧档默认空，无效信物忽略。
- v6 新增 `secondary`（占用饰品Ⅱ的物品 ID 数组）和 `training`（队员 ID → `{ranks: {技能或被动 ID: 阶数}, worn: [已装被动 ID], active: [已装普通技], alternate: [第二专精], ex: 选用 EX}`）。两者旧档默认空。加载按持有量、槽位、级别与点数预算过滤，等级、剩余点数与装备属性不重复存档。
- v5 新增 `equipped`，保存物品 ID → 队员 ID 的映射，卸下时移除该项。v4 及更早版本默认空映射，读档时过滤已删除的成员与未持有的装备。
- v4 起 `player_position` 是房间内像素坐标 `[x, y]`，保留小数。v4 及以上磁盘档必须提供位置数组、`played_seconds` 整数以及 `saved_at` 和 `player_facing` 字符串。更早版本未记录位置，或位置数组为空、坐标越界或撞墙时，使用该房间的 `spawn_points.default`。房间已移除时回到初始房间出生点。`player_facing` 为 `up/down/left/right`，默认朝下。
- **weapon_trials** 按武器 ID 记录已完成步数，1 为第一步，2 为已觉醒。旧档默认空，读档忽略未知武器和未署名的进度。失去武器、转移强化或切换锻法均保留记录，恢复 +3 并装备后生效。
- **crafts** 为已成功完成首炉的地域 ID 列表，**reforged** 以武器 ID 映射已完成的重铸地域。均为 v6 可选字段，缺省为空。仅保留已署名、已学会且能提高原始基础值的记录。奖励不随出售重置。
- `tempered` 记录已选第二种锻法的 +3 武器 ID 列表，旧档默认空。读档丢弃已失去、未满强化或重复的武器。售出后清除。
- `enhancements` 按持有武器 ID 保存正整数强化等级。旧档省略时为零，忽略非武器和越界值。
- `gear_misses` 按野外装备 ID 记录未持有时未掉落的胜场。只接受大于 0 且小于 `guarantee` 的整数，忽略未知、非野外或已持有的装备。旧档缺省为空。
- `grades` 按物品 ID 记录高于普通的品质下标。旧档省略时按普通计算，忽略越界值、未持有和非属性装备。`item_info` 查询带固定属性的装备时返回对应的 `tier` 下标和 `quality` 名称，供装备边饰与文字展示。
- `commissions` 可选，旧档默认为空。按委托 ID 保存 `active` 已接计数与 `claimed` 领取日（从 0 起）。普通委托只保留当日领奖记录，连续委托保留按顺序领完的各段。交付数量由背包实时计算。
- `morning` 是 v6 的可选字符串，仅独行时保存尚未完成的步骤。读回时核对队伍、区域、遭遇和东口开关。异常步骤及旧档中的 `delivery / answer` 自动转为双人同行继续镇内主线。旧档中的 `compass` 自动映射至 `attic`，已离开阁楼的 `attic` 从 `letter` 续接。旧版没有该字段时保留原来的进度。
- `tutorials` 为 v6 可选字段。`events` 记录已遇机制，`read` 与 `notified` 分别记录已读和已提醒 ID。`guided` 记录已经收起或离场的操作提示，不替代已读位。首战领取提示后在该数组中登记 `commands`，重试和下场战斗不再展示。旧存档缺少该数组时不重放新手指引。`last` 为上次打开的条目，`pages` 按 ID 保存从零起算的页码。读档忽略已删除的条目和非法值，页码限制在现有页内。触发时机调整后，读过的页和有效书签保留。没有教学记录时由开关、队伍、所在区域、藏书、见闻、装备、工艺、委托和战斗记录推断开放内容。旧版已署名的旅程补上镇内服务，静默处理已有提醒。
- `tracked_quest` 是可选任务 ID，旧档或空字符串默认不追踪。读档过滤未知、未开放和已完成的任务。
- `patrol_picks` 可省略。按游荡编队 ID 保存昼夜共用的非负整数序号，零不写入。旧档缺省、未知 ID、固定编队及越界序号均使用默认阵容。
- `lure_counts` 可省略。按稀有编队 ID 保存非负整数胜场，读档忽略未知编队并截到门槛。旧档从零开始，撤退与战败不消耗进度。
- `respawn_at` 可省略，按游荡编队 ID 保存再次出现的世界分钟数。旧档缺省无冷却。读档过滤未知、固定、过期的记录，剩余时间不超过该编队的刷新间隔。
- `meal_until` 按料理 ID 保存未过期的到期世界分钟。读档跳过未知料理、非有限数值、已过期或超过该菜配表时长的条目。世界时间无效时清空加成。没有此字段的旧档从 `haste_until` 迁移到 `legacy_haste`，仅保留原来 20% 的移速，剩余时间最多一天。
- `world_minutes` 保存游戏世界累计分钟，可包含小数。v5 兼容未带此项的旧档，缺失、非数字、非有限、负值或超出支持范围时采用开局时间。一天 1440 分钟，位置与营业状态按当前时段重建。
- `played_seconds` 是非负整秒，存读档界面暂停计时。v1～v3 即使有同名附加字段也从 0 开始，显示「旧版存档」，位置和朝向使用默认值。v4 起日期异常时显示「日期不详」。卡片上的等级、成员顺序和时长按读档规则计算。
- v2 及更早快照恢复为满 HP/SP、0 队伍经验、空弱点记忆。自 v3 起保存战后资源，按当前配表过滤失效 ID、重复弱点并限制数值范围。未记录的成员默认满值。战斗中的行动队列和 BP 不保存。
- 铜币、经验、库存、游玩秒数等整数字段须能精确往返 JSON，非负且不超过 `2^53 - 1`，配表或玩法有更小上限时按其限制。可选的 `tertiary`、`keepsakes`、`gear_misses` 分别检查字符串列表、字符串映射和非负整数映射。
- 高版本或不可访问的备份也受保护。此时有效主档仍能载入，菜单提示另选存档，自动和手动写入都返回 `ERR_UNAVAILABLE`。备份临时文件未通过回读校验时不更换主档。
- [SaveSystem](../scripts/systems/save_system.gd) 先验证磁盘文件结构，损坏文件不会交给 [GameState](../autoload/game_state.gd) 修补。恢复有效记录时过滤失效角色、道具、收藏、交互与战斗 ID。`flags` 保留布尔值，`region_progress` 保留区域键并将数值限制到 0～100。变更键名时要显式迁移。下一次保存写为 v6。高版本与无法访问的文件禁止覆盖。单文件上限 4 MiB，忽略中断遗留的 `.tmp`。主文件缺失或损坏时优先读取同槽上一次有效的 `.bak`，不在读档时改写文件。

---

## 4. 规划新增数据表（随系统推进再建）

- `data/recipes.json`（料理系统）：食材配方 → 料理产出的映射。

## 地图草稿与地域文件

[地图文件工具](../tools/map_file.py)读取单个房间的完整 JSON 对象和打开时地域 `rooms.json` 的 SHA-256。默认只校验，`--export 新文件路径` 导出完整地域副本，`--save` 在复核源文件后原子替换。草稿只允许编辑布局，沿用正式表的跨房间、开关、资源和存档检查。默认出生点与 `player_spawn` 同步。编辑器和正式校验共用[房间规则](../tools/validation/schema.py)，检查尺寸、原点、碰撞框、偏移、交互点、门户、灯光和装饰层。装饰与光源允许在边界外取景，实体交互点、编队和出口的中心须在地图内。同一房间同组放置 ID 不重复。整数可以保留原文中的等值小数，布尔值与数字严格区分。

未改动时保留原始字节，包括空图层和数字写法。改动时只替换有变化的值，增删数组元素时会重排该数组。写入前重新解析结果并与目标地域逐项比较。[回归测试](../tools/tests/test_map_file.py)以麦穗镇验证无损往返、单格改动、碰撞框、断链和外部修改保护。
