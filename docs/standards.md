# 《风信纪行：苍环大陆》工程开发规范

本项目采用 **Godot 4.8 + GDScript + `data/*.json` 数据驱动架构**。以下规范作为长期开发与提交门禁（`./tools/check.sh`）的执行标准。

---

## 1. 零注释与代码自解释（No Comments / Self-Documenting Code）

- **禁止在 `autoload/`、`scripts/`、`tests/` 的 `.gd` 源码中编写 `#` 或 `##` 注释**（静态分析器强制校验）。
- 用结构与命名直接表达意图：
  - 所有变量、参数、返回值必须有明确类型标注。
  - 使用清晰语义命名（如 `resolve_interactable_stage`、`is_stage_exhausted`、`apply_effects_batch`），替代“模糊命名 + 注释解释”。
  - 单个函数只做一件事，长度尽量控制在 40~50 行以内；复杂分支拆分为语义明确的私有辅助函数。
- 架构说明、数据结构契约、踩坑记录与里程碑计划统一沉淀在 `docs/*.md`，不散落在源码注释里。

---

## 2. 静态分析（Static Analysis）

1. **引擎编译期告警（`project.godot`）**
   - 开启 GDScript 严格静态告警：`untyped_declaration`、`unused_variable`、`unused_parameter`、`shadowed_variable`、`return_value_discarded`、`narrowing_conversion` 等。
   - 所有修改必须通过 `godot --headless --import --quit` 且零 `ERROR` / `SCRIPT ERROR` / 警告。
2. **项目静态校验器（`tools/validate_project.py`）**
   - **零注释校验**：扫描 `autoload/`、`scripts/`、`tests/` 下全部 `.gd` 文件，拒绝包含源码注释。
   - **JSON Schema 与枚举校验**：校验 `data/*.json` 的必需字段、字段类型及合法枚举值（`mood`、`effect.type`、`category` 等）。
   - **跨文件外键引用校验**：验证 `item_id`、`book_id`、`codex_id`、`dialogue_id`、`room`、`sprite_key` 均指向真实存在的目标定义。
   - **场景与脚本一致性校验**：验证所有 `res://` 路径存在、`.tscn` 节点路径与 `@onready $Path` 匹配、`load_steps` 准确、锚点偏移无越界、Autoload 与 `class_name` 无重名。
   - **像素画与资源校验**：验证程序化像素画行宽一致、调色盘键完整、`.uid` 无孤儿文件。

---

## 3. 自动化测试（Automated Testing）

通过 `tests/test_runner.tscn` 在 `godot --headless` 下运行完整 `SceneTree + Autoload` 测试套件（禁止仅用 `--script` 跑依赖 Autoload 的场景测试）：

1. **单元测试**：覆盖 `DataManager` 加载与防御性拷贝、`GameState` 多阶段推进与尾句循环、`condition` 条件判定、地图指令幂等与消耗、`apply_actions_batch` 批量副作用、存档 `to_save_dict()` ↔ `from_save_dict()` 往返一致性及脏数据容错。
2. **数据契约测试**：遍历 `data/interactables.json`、`data/rooms.json`、`data/dialogues.json` 中每一个房间、物体、阶段、分支选项和副作用指令，验证无空文本、无未处理指令、无断链引用。
3. **集成冒烟测试**：实例化真实主场景 `scenes/main.tscn`，验证房间物体生成数量、开场对话激活、切图加载、地图指令菜单及手账四标签渲染。`tests/integration/test_battle_flow.gd` 覆盖实际传送门、碰撞进战、键盘菜单、战后恢复、重复结算保护、全灭回城及战后自动保存。
4. **战斗模拟**：`tests/unit/test_battle.gd` 使用正式配表和隔离快照，覆盖固定伤害、种子重放、双史莱姆和风车傀儡各 64 个种子、资源边界、破盾时序、胜负与撤退。验收值见 `balance_and_formulas.md` 第四节。
5. **持久化回归**：`tests/integration/test_saves.gd` 使用独立的 `user://tests_<进程号>_<时间戳>/` 并在结束后清理。各主场景在入树前注入测试目录。覆盖四槽隔离、覆盖与取消、旧版兼容、坏档回退、版本保护、读写失败、落点碰撞。另起 Godot 进程加载 `save_probe.tscn`，从启动菜单验证完整旅程恢复。静态检查同步核对存档示例和各房间默认出生点。
6. **后续模块准入**：新增战斗公式、Buff/Debuff、掉落、切图系统时，必须先写脱离 UI 的纯逻辑单测再合入。

---

## 4. 硬编码治理（Hardcoding Prevention）

- **内容层归 JSON**：所有剧情文本、多阶段吐槽、书籍正文、图鉴、道具/敌人数值、房间物体布局与碰撞配置统一放 `data/*.json`（包括 `data/rooms.json`），严禁写死在 `.gd` 中。
- **枚举与常量统一收口**：`UIMode`、`EffectType`、`ToastAccent`、`MoodType`、`InputAction`、`CollisionLayer`、存档版本号统一定义在 `scripts/core/constants.gd`（`GameConstants`），禁止在业务脚本里散落魔法字符串或裸位掩码。
- **视觉主题集中管理**：颜色、字体与边框圆角样式统一收口到 `assets/themes/jrpg_theme.tres`（禁止在 `.gd` 中调用 `StyleBoxFlat.new()` / `SystemFont.new()` 运行时拼装样式）。
- **路径规则**：禁止绝对路径；只读资源一律 `res://`，运行期存档/配置一律 `user://`。

---

## 5. 防雪崩设计（Anti-Avalanche & Blast-Radius Control）

1. **严格单向依赖**
   - `GameConstants` → `DataManager`（只读配置） → `GameState`（状态机与规则） → `World / Battle / UI`（表现与输入）。
   - `World` 不直接操作 `UI` 节点，`UI` 不直接改写 `Player` 物理状态；跨层通讯只经 `EventBus` 或明确方法接口。
   - 禁止使用 `get_parent().get_parent().get_node(...)` 等脆弱相对层级路径。
2. **状态写口收口与防事件风暴**
   - 所有状态变更必须通过 `GameState` 方法完成，禁止外部直接写入 `inventory`、`flags`、`inspect_counts`、`path_action_used`、`region_progress` 或直接修改状态数组。
   - 批量 `apply_actions_batch` 在结束时合并触发一次 `state_changed`，并通过重入保护防止 `state_changed` 监听者反向引发信号死循环或 UI 重绘雪崩。
3. **源数据不可变隔离**
   - `DataManager` 返回的配置视作只读，运行时消费前必须做防御性拷贝（`.duplicate(true)`），防止一次交互污染源配置。
4. **故障隔离与状态不锁死**
   - 任何单条损坏数据或缺失资源只做 `push_error` 并降级，禁止让玩家永久卡死在 `UIMode.DIALOGUE` / `UIMode.JOURNAL` 无法移动。
5. **单一输入仲裁**
   - 模态优先级（`SAVE_MENU > BATTLE > JOURNAL > DIALOGUE > PATH_ACTION > EXPLORE`）由 `scripts/main.gd` 统一仲裁，避免多处 `_unhandled_input` 抢占或按键穿透。

---

## 6. 一致性保障（Consistency）

1. **单一事实来源（SSOT）**：探索总数、书籍/图鉴总数以 `DataManager` 为准，探索进度以 `GameState` 为准；HUD、场景气泡仅作状态投影。
2. **命名与 ID 规范**：全部使用 `snake_case` 与统一前缀：`room_*`、`book_*`、`codex_*`、`item_*`、`enemy_*`、`dlg_*`、`flag_*`。
3. **存档版本与向后兼容**：存档结构携带 `schema_version`，读档时执行版本迁移并过滤已删除的无效引用。
4. **渲染与 Git 规范**：
   - 像素地图严格保持 `540×480` + `NEAREST` + `snap_2d`；高清 UI 位于外部 `1080×960` `CanvasLayer`。
   - Godot 4.8 生成的 `*.uid` 与 `*.import` 纳入 Git 跟踪，避免跨机引用漂移。
5. **一键提交门禁**：每次提交前执行 `./tools/check.sh`，全部通过后方可提交。
