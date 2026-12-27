# 《风信旅团》工程开发规范

本项目采用 **Godot 4.8 和 GDScript**，由 `data/` 下的 JSON 配置驱动。以下规范作为长期开发与提交门禁（`./tools/check.sh`）的执行标准。

---

## 1. 零注释与代码自解释（No Comments / Self-Documenting Code）

- **禁止在 `autoload/`、`scripts/`、`tests/` 的 `.gd` 源码中编写 `#` 或 `##` 注释**（静态分析器强制校验）。
- 用结构与命名直接表达意图：
  - 声明变量、参数和返回类型。仅当表达式的类型确定时使用 `:=`。读入 JSON、存档等动态数据时先用 `Variant` 接收并做类型与范围检查，再交给业务规则。
  - 使用清晰语义命名（如 `resolve_default_interaction`、`get_interactable_summary`、`apply_actions_batch`），替代“模糊命名 + 注释解释”。
  - 单个函数只做一件事，40～50 行是拆分参考，不设行数门禁；复杂分支拆分为语义明确的私有辅助函数。
- 架构说明、数据结构契约、踩坑记录与里程碑计划统一沉淀在 `docs/*.md`，不散落在源码注释里。

---

## 2. 静态分析（Static Analysis）

1. **引擎编译期告警（`project.godot`）**
   - 26 项关键诊断设为错误，覆盖无类型声明、从 Variant 推断、枚举转换、窄化、缺失 await、赋值前读取、未使用变量、基类成员遮蔽、过时关键字与不可达分支等。完整清单见 [REQUIRED_ERRORS](../tools/validation/architecture.py)。禁止 `@warning_ignore`。未开启全局 `return_value_discarded` 或所有动态属性访问告警，存档、交易与结算的返回值仍需显式检查。
   - 所有修改必须通过 `godot --headless --import --quit` 且零 `ERROR` / `SCRIPT ERROR` / 警告。离线美术脚本位于 Godot 忽略目录，门禁另用 `--check-only` 逐个编译，不执行资源生成。
2. **项目静态校验器（`tools/validate_project.py`）**
   - [代码质量检查](../tools/validation/quality.py)覆盖运行脚本、地图编辑器、测试和离线美术脚本。GDScript 用 Tab 缩进，类型和枚举用 PascalCase，常量用大写下划线，变量、方法和信号用 snake_case。分隔符后与运算符两侧留空格，省略分号。按跨文件的发送和连接核对 EventBus，清理没有使用方的游戏常量。
   - **运行代码**　控制结构最多嵌套四层。循环内避免直接加载资源、创建正则、遍历场景树和重复查同一节点。无条件循环必须有退出或挂起路径。可空查询先判空。运行代码比较浮点数用 `is_equal_approx` 或 `is_zero_approx`，测试可精确断言离散配置值。静态检查识别常见写法，复杂状态机的终止条件和逐帧开销仍需实测。
   - **安全**　GDScript 和 Python 工具不得内嵌凭据或执行外部表达式。检查常见凭据赋值、动态执行与嵌套无界量词，报错不回显凭据。外部输入按数据解析，限定格式和长度，字面匹配优先于拼接正则。
   - **零注释校验**：扫描 `autoload/`、`scripts/`、`tests/` 下全部 `.gd` 文件，拒绝包含源码注释。
   - **依赖与写口**　按[目录表](architecture.md#21-分层依赖规则)检查类名、单例启动顺序、脚本和场景路径、全局输入、直接赋值与常用容器写操作。纯规则不能访问场景、文件或全局随机数。校验三个单例与 `GameConstants` 的直接成员引用，拦截未声明的名称和部分局部别名写入。跨函数别名、动态拼接路径、反射和信号副作用仍需审查。
   - **数据契约**　校验表名、根键、记录 ID、条件字段、奖励字段与枚举。新 JSON 必须同时进入加载器、校验器和测试。未知条件键会造成误放行，作为错误处理。
   - **跨文件外键引用校验**：验证 `item_id`、`book_id`、`codex_id`、`dialogue_id`、`room`、`sprite_key` 均指向真实存在的目标定义。
   - **场景与脚本一致性校验**：验证所有 `res://` 路径存在、`.tscn` 节点路径与 `@onready $Path` 匹配、`load_steps` 准确、锚点偏移无越界、Autoload 与 `class_name` 无重名。
   - **数据与资源校验**　检查正式数据表和资源清单的重复 JSON 键、所有出生点的房间边界、PNG 与 SVG 的清单覆盖、尺寸和导入参数。
3. **文件完整性（`tools/check_integrity.py`）**　导入前核对脚本、着色器的 `.uid` 和贴图、音频、字体的 `.import`。缺失、孤立、重复 UID、导入源路径错误都会失败。新资源与元数据须在完整门禁前一并加入 Git，漏掉任一侧均会失败。检查本身不暂存任何文件。

---

## 3. 自动化测试（Automated Testing）

先由 Python 做静态校验与工具回归，再用 `godot --headless` 加载 `tests/test_runner.tscn`，运行完整 `SceneTree + Autoload` 测试。禁止仅用 `--script` 跑依赖 Autoload 的场景测试。

1. **单元测试**：覆盖 `DataManager` 加载与防御性拷贝、`GameState` 多阶段推进与尾句循环、`condition` 条件判定、地图指令幂等与消耗、`apply_actions_batch` 批量副作用、存档 `to_save_dict()` ↔ `from_save_dict()` 往返一致性及脏数据容错。
2. **数据契约**　Python 校验器合并[地域分片](data_schema.md#2-现有-18-张核心数据表契约)后，遍历每一个房间、物体、阶段、分支选项和副作用指令，验证无空文本、无未处理指令、无断链引用。
3. **集成冒烟测试**：实例化真实主场景 `scenes/main.tscn`，验证房间物体生成数量、开场对话激活、切图加载、地图指令菜单及手账目录和八页内容。`tests/integration/test_battle_flow.gd` 覆盖实际传送门、碰撞进战、键盘菜单、补绘桥址的错误落点、提示与成功反馈、战后恢复、重复结算保护、全灭回城及战后自动保存。
4. **战斗模拟**：`tests/unit/test_battle.gd` 使用正式配表和隔离快照，覆盖固定伤害、种子重放、双史莱姆和风车傀儡各 64 个种子、资源边界、破盾时序、胜负与撤退。验收值见 `balance_and_formulas.md` 第四节。
5. **持久化回归**：`tests/integration/test_saves.gd` 使用独立的 `user://tests_<进程号>_<时间戳>/` 并在结束后清理。各主场景在入树前注入测试目录。覆盖四槽隔离、覆盖与取消、旧版兼容、坏档回退、版本保护、读写失败、落点碰撞。另起 Godot 进程加载 `save_probe.tscn`，从启动菜单验证完整旅程恢复。静态检查同步核对存档示例和各房间默认出生点。
6. **剧情与装备**　静态检查对照 `flag_registry.md` §2.1 核对读写、演出引用、站位与被动参数。运行期覆盖守车后战败重试、镜头恢复、胜利和交印两次保存、v4 胜利档续接、v5 换装恢复、v6 双饰品与研习树、偏好跨槽保存、重复进图、破盾优先级和护目镜揭露。
7. **风道与送别**　检查双盘引用、四向枚举、桥面范围、剧情编队与抵达演出。集成测试验证实体碰撞、错误方向、开箱幂等、转向存读、桥后重战、旧档免解谜、关口拦截、通关与中断恢复。
8. **出生点与碰撞**　`tests/integration/test_world_spawns.gd` 逐房加载真实地图，核对三层图块与图集坐标，检查每个出生点能否精确恢复、是否撞墙或与传送门和明雷重叠。
9. **商街与居民**　`tests/integration/test_market.gd` 和 `test_town_life.gd` 覆盖室内外切换、交易、休整、居民巡游、昼夜变化、手帕交付及铁灶与账簿的独立选中。静态检查同步核对货架、班次和巡游路线。`tests/integration/test_quests.gd` 覆盖任务追踪、委托轮换、结算、旧档和读档恢复。
10. **契约与文档**　[运行期契约](../tests/unit/test_contracts.gd)逐层检查原始配置只读、查询副本可写、未知 ID 返回值、输入动作绑定、批量通知、异常输入、旧档交付及重复发奖保护、见闻与敌人数值、探索度。测试入口加载运行期和测试目录内所有脚本，覆盖未被主场景引用的脚本。[文档回归](../tools/tests/test_documentation.py)核对本地链接与标题锚点、路牌示例、EventBus 信号签名及收发方、绿野房间出口、尺寸和已实装藏书与剧场。
11. **牧场与角色美术**　[响铃牧场](../tests/integration/test_chimes.gd)覆盖战后回访、挂铃选择与奖励。[角色图集](../tests/unit/test_windbell_art.gd)检查动作轨道、帧数、尺寸与留白。
12. **界面动画**　`test_market.gd` 检查同帧连续换页、反向翻书、鼠标与键盘交替、换装后立即卸下、研习后立即退点，以及静止或退出时停止动画。`test_commands.gd` 检查蓄力预览、点击区域、目标取消、重复确认和命中时刷新。自动化覆盖时序和状态，视觉效果另看[实机演示](ui/proof/motion.mp4)。
13. **战斗演出**　[test_battle_motion.gd](../tests/integration/test_battle_motion.gd) 用实际引擎和手动推进的场景时钟检查六人的步法、出手帧、击退、全部现有敌招的预警目标、逐段血盾、破盾声、防御、治疗、侦查、连击停止、群攻并行、掉帧补播与 820 毫秒行动边界。[test_battle.gd](../tests/unit/test_battle.gd) 验证预告不消耗随机数，已行动和破防的敌人不显示预告。录制[守卫战](ui/proof/guardian-intent.mp4)使用 `godot --fixed-fps 60 --write-movie /tmp/guardian.avi res://tests/integration/battle_reel.tscn`。录制[四人试演](ui/proof/roster.mp4)更换输出路径，并在命令末尾追加 `-- --roster`。请指定空闲路径，试演不发奖、不存档。
14. **后续模块准入**：新增战斗公式、Buff/Debuff、掉落、切图系统时，必须先写脱离 UI 的纯逻辑单测再合入。

### 3.1 运行与排错

| 改动 | 最小验证 |
| --- | --- |
| 玩法规则 | `tests/unit/` 先写成功、失败、重复调用和边界值。随机规则固定种子 |
| 地图、交互、战斗与 UI | `tests/integration/` 跑真实场景，检查取消、回访、切图与中断恢复 |
| 表、开关与存档 | 正常数据和故意损坏的数据各测一次。旧档兼容、重复领取与落点单独验证 |
| 公共 API | 检索调用方与信号连接，核对失败返回值、副作用和旧档兼容性。先看 `python3 -B tools/validation/api.py` 的差异，有意改动再加 `--write` 更新[索引](api.md) |
| 门禁与目录 | 在 `tools/tests/` 增加能通过的最小例子与应拒绝的反例，失败消息能定位文件或记录 |

公共 API 优先提供带类型的查询与操作，避免暴露可变内部状态。调用方通过返回值判断操作是否成功，失败不提交半成品。新增共享模块在 [API 生成器](../tools/validation/api.py)登记，明确空值、错误、可修改的返回副本和旧档默认值。`scripts/core` 中含公开字段、函数或信号的脚本漏登记会阻断门禁。

日常改对白、调数值、摆地图时，沿用现有表结构和接口即可，无需生成 API 索引。行数和拆分建议只用于评审。需要实机观察时，可从[序章试玩与验收路线](acceptance.md)选取相关场景。

快速检查用 `python3 -B tools/validate_project.py`。只排查门禁时用 `python3 -B tools/run_tests.py`。两者都不能代替完整验收。API 索引覆盖三个单例、委托、成长、任务、重铸、地域加载、日程、战斗引擎、存档与声音服务的顶层公开声明与构造函数，公开字段、参数和返回值需有类型，方法行为和字典字段另由测试与数据契约约束。

从仓库根目录执行 `./tools/check.sh`。脚本依次检查环境、静态数据、文件与测试注册及 Python 回归、Godot 导入、运行期场景、实际执行的测试套件。需要 Bash、Python 3.10+、Git、Godot 4.8.x 和支持 `-k` 的 `timeout`。首次加入资源时先通过 Godot 生成对应元数据。

- 每条受监控命令默认最多运行 180 秒。慢速环境可用 `CHECK_TIMEOUT_SECONDS=300 ./tools/check.sh`。只接受正整数秒，超时后再给进程 5 秒退出。
- 日志实时输出。失败时显示阶段、退出码和临时日志目录。成功时自动清理日志。即使进程返回 0，Godot 的错误、警告、缺失成功标记、遗漏或重复执行的套件也会导致失败。
- 新增 `tests/**/test_*.gd` 时，在 `tests/test_runner.gd` 中通过 `await _run_suite(preload("res://tests/…"), [参数])` 注册一次。套件必须通过传入的检查回调执行断言。门禁按文件核对完成标记和正断言数。入口文件本身不计入外部套件，独立辅助场景沿用 `save_probe.gd` 这类命名。
- Python 用例放入 `tools/tests/test_*.py`。使用 `unittest.TestCase` 的 `test_*` 方法。门禁逐项核对声明和执行次数，拒绝空用例、重名覆盖、跳过和预期失败。门禁故障用例在临时目录内模拟引擎，项目正式运行期测试仍使用真实 Godot。

音频改动可先运行 `python3 -B -m unittest tools.tests.test_audio`。新增房间时同步写入 [音频表](../data/audio.json) 的 `rooms`，已有区域可以复用。新录音附[来源记录](../THIRD_PARTY_LICENSES.md#5-prologue-audio)，导入和试听见[音频规范](audio.md)。无界面运行检查解码、路由、剧情音效触发和同帧去重。影响混音时可选用[图形版录音回放](audio.md#录制完整主混音)，不增加日常门禁耗时。

### 3.2 小步提交与清理

1. **划分提交。** 先查工作区、实现、测试、调用方和开关读写点，区分实装与规划，优先扩展现有模块。按可独立验收的功能、修复或重构拆分任务。每完成一项就验证并提交，再继续下一项。实现、配套数据、测试和说明一起提交，确保可以一起回退。
2. **同步验证与文档。** 按[改动类型](#31-运行与排错)补测试。修缺陷先确认用例能在修复前失败。按[文档分工](roadmap.md#4-文档分工与待补内容)就地更新受影响的说明，里程碑有变化再更新进度。纯重构沿用能证明行为不变的测试。
3. **逐项清理。** 对本次替换的旧实现、配置和资产，按名称、路径、ID 和 UID 查调用方、场景、数据、生成脚本和文档。核对动态加载、信号连接和旧档迁移，不能仅凭文本搜索无结果就删除。保留现用资源的[受保护原稿](art_bible.md)及授权记录。确认废弃后直接删除，不另存旧图、提示词或对照截图，一起清理对应的 `.uid`、`.import` 和清单条目。能独立回退的清理单独提交。
4. **核对后提交。** 只暂存本次改动，用 `git diff --cached` 复核范围，保留他人已暂存和未暂存的工作。每次提交前完整运行 `./tools/check.sh`，失败先修复再重跑。交付时列出本地提交、验证结果和存疑保留项。

#### 并行开发

每个 AI 写入任务由当前对话主动运行 [task.py](../tools/task.py)。下例的 `town-shop` 换成唯一的小写英文任务名，可含数字和连字符。需要支持文件锁的 Linux 环境。用户另行指定分支或工作树时遵循指定范围，仍须完整验证。

1. 在主目录执行 `python3 -B tools/task.py start town-shop`。工具列出未带入任务的本地改动，从本地 main 已提交的版本创建 `ai/town-shop` 和同级独立目录。标准输出仅返回任务路径，编辑与测试都在该目录执行。只读请求无需开分支，同一对话续做沿用原工作树。重名换名重试，不能接管别人的工作树。若任务依赖尚未提交的改动，等对应任务合入再同步。
2. 在任务目录逐项开发。按路径 `git add` 并检查 `git diff --cached`，执行 `python3 -B tools/task.py commit "提交说明"`。工具在检查前列出暂存文件及状态，要求没有遗漏的未暂存或未跟踪文件，完整门禁通过且暂存内容未变化才提交。需要多项提交时重复本步。
3. 在主目录执行 `python3 -B tools/task.py finish town-shop`。并发合并通过仓库本地锁排队。工具在临时工作树合并最新 main 与任务提交，再次运行完整门禁，通过后仅快进本地 main，最后删除已合入的任务工作树和分支。没有远程推送，也不安装全局钩子。
4. 如果 main 在检查期间前进，重试 finish。出现分支冲突时在任务目录用 `git merge --no-ff --no-commit main` 合入主线，核实双方意图并解决冲突，再按第 2、3 步操作。若与主目录未提交文件重叠，保留现场等原任务处理。不要自动 stash、重置或强删。合并后清理中断可再次运行 finish。

#### 清理门禁

- `python3 -B tools/validate_project.py` 和完整门禁都运行清理检查。`[Cleanup]` 会阻止提交。以 Godot 主场景、自动加载、注册数据表、地图编辑器和制作工具的角色表为入口，按路径、UID、类名和已知的动态模板追踪文件。测试引用、资源清单和失去入口的循环引用不能证明资源在用。增加动态加载方式时，在 `tools/validation/cleanup.py` 描述实际的路径生成规则并补正反例。
- 文档、图册和截图须从 README 的 Markdown 或 HTML 链接可达。制作原稿和 LPC 素材保留在现有制作目录，由美术流程核实。检查会拒绝残留备份后缀和完全相同的媒体文件。不要按文件年龄或名字中的 old 删除资产。
- `[Review]` 根据相对 HEAD 的改动提示复核，不阻断门禁。修改 `AGENTS.md` 后超过 500 字符时提示精简。游戏或编辑器脚本、场景变更时，若未改测试或未改 API 索引以外的说明，会提示核实覆盖情况。索引变更时复核调用方、失败路径和旧档兼容性。逐项打开受影响的画面与当前游戏对比，检查图内旧名、失效操作说明、重复取景。需要时实机重截并同步引用，确认有昼夜、剧情或功能差异的对照图可保留。静态检查只追踪到文件，改动文件内的旧方法、文本和数据仍须逐项核实。

---

## 4. 硬编码治理（Hardcoding Prevention）

- **内容层归 JSON**：所有剧情文本、多阶段吐槽、书籍正文、图鉴、道具/敌人数值、房间物体布局与碰撞配置统一放在 `data/` 下的 JSON 文件中（包括 `data/regions/greenfield/rooms.json`），严禁写死在 `.gd` 中。
- **枚举与常量统一收口**：`UIMode`、`BattleAction` 等枚举与 `EFFECT_*`、`TOAST_*`、`MOOD_*`、`ACTION_*`、`COLLISION_LAYER_*` 常量、存档版本号统一定义在 `scripts/core/constants.gd`（`GameConstants`），禁止在业务脚本里散落魔法字符串或裸位掩码。
- **视觉主题集中管理**：颜色、字体与边框圆角样式统一收口到 `assets/themes/jrpg_theme.tres`（禁止在 `.gd` 中调用 `StyleBoxFlat.new()` / `SystemFont.new()` 运行时拼装样式）。
- **路径规则**：禁止绝对路径；只读资源一律 `res://`，运行期存档/配置一律 `user://`。

---

## 5. 防雪崩设计（Anti-Avalanche & Blast-Radius Control）

1. **严格单向依赖**
   - `GameConstants` → `DataManager`（只读配置） → `GameState`（状态机与规则） → `World / Battle / UI`（表现与输入）。
   - `World` 不直接操作 `UI` 节点，`UI` 不直接改写 `Player` 物理状态；表现层之间只经 `EventBus` 通信，Main 负责组装。
   - 禁止使用 `get_parent().get_parent().get_node(...)` 等脆弱相对层级路径。
2. **状态写口收口与防事件风暴**
   - 所有跨场景游戏进度变更必须通过 `GameState` 方法完成，禁止外部直接写入 `inventory`、`flags`、`inspect_counts`、`path_action_used`、`region_progress` 或直接修改状态数组。
   - 批量 `apply_actions_batch` 在结束时合并触发一次 `state_changed`，并通过重入保护防止 `state_changed` 监听者反向引发信号死循环或 UI 重绘雪崩。
3. **源数据不可变隔离**
   - `DataManager` 返回的配置视作只读，读取记录优先使用已深拷贝的 `get_*` 查询。直接从源表取出字典或数组用于本地修改时，先 `.duplicate(true)`。纹理和动画资源缓存只读。
4. **故障隔离与状态不锁死**
   - 任何单条损坏数据或缺失资源只做 `push_error` 并降级，禁止让玩家永久卡死在 `UIMode.DIALOGUE` / `UIMode.JOURNAL` 无法移动。
5. **单一输入仲裁**
   - `scripts/main.gd` 按[输入优先级](architecture.md#4-关键运行生命周期与物理输入规则)统一分发，系统设置打开时独占输入，避免按键穿透。

---

## 6. 一致性保障（Consistency）

1. **状态与配置归属**：探索总数、书籍/图鉴总数以 `DataManager` 为准，探索进度以 `GameState` 为准；HUD、场景气泡仅作状态投影。
2. **命名与 ID 规范**：使用 `snake_case`。道具与敌人用语义短名，其余按[数据契约](data_schema.md)分表命名。
3. **存档版本与向后兼容**：存档结构携带 `schema_version`，读档时执行版本迁移并过滤已删除的无效引用。
4. **渲染与 Git 规范**：
   - 像素地图严格保持 `540×480` + `NEAREST` + `snap_2d`；高清 UI 位于外部 `1080×960` `CanvasLayer`。
   - Godot 4.8 生成的 `*.uid` 与 `*.import` 纳入 Git 跟踪，避免跨机引用漂移。
