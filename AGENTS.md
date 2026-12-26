# AGENTS.md — 《风信纪行：苍环大陆》

Godot 4.8 + GDScript 完整版像素风环大陆 JRPG。仅约束骨架与硬红线，文档与代码随开发同步演进。

## 文档路由（按需阅读，变更同步更新/拆分）
- 当前进度与待办 → `docs/roadmap.md`，实机路线与收藏入口 → `docs/acceptance.md`
- 目录边界、场景树与调用约定 → `docs/architecture.md`，公共接口签名 → `docs/api.md`
- JSON 数据契约与字段枚举 → `docs/data_schema.md`
- 核心玩法与系统设计 → `docs/gdd.md`
- 战斗实装与数值预算 → `docs/balance_and_formulas.md`，伙伴和招式规划 → `docs/party_combat.md`、`docs/skill_growth.md`、`docs/skills/`
- UI/UX 线框、键位与手感反馈规范 → `docs/ui_ux_spec.md`
- 剧情、世界观、角色、文风与词典 → `docs/story_bible.md`
- 全局剧情开关与闭环注册表 → `docs/flag_registry.md`
- 分地域关卡与内容蓝图 → `docs/regions/0X_*.md`（序章见 `docs/regions/00_greenfield.md`）
- 美术规范 → `docs/art_bible.md`，现有素材 → `data/asset_manifest.json`，伙伴制作进度 → `docs/windbell/party_art_review.md`
- 代码标准、防雪崩与门禁细则 → `docs/standards.md`

## 架构与不可变底线
- **单向数据流**：`scripts/core/constants.gd`（常量/枚举唯一收口）→ `DataManager`（只读，消费前 `.duplicate(true)`）→ `GameState`（唯一状态写口）→ `World / Battle / UI`（跨层仅经 `EventBus`）。
- **零硬编码**：剧情/数值/配置归 `data/*.json`，美术/字体/音频归 `assets/`，地图归 `TileMapLayer`/`.tscn`。
- **双层渲染**：传统 2.5D 像素逻辑视口 `540×480`（`NEAREST` + `snap_2d`，`2×` 整数缩放，`32×32` 图块 + `32×48` 四向 6 帧角色 + `Camera2D` 大卷轴），UI 位于 `1080×960` 高清层。
- **高频避坑**：`.gd` **严格零注释** + 完整静态类型；勿用 `godot --headless --script` 跑依赖 Autoload 的测试；`*.uid`/`*.import` 须纳入 Git。

## 小步迭代
- 改动前读相关文档和测试，检索接口的调用方及开关读写点。优先扩展现有模块，区分已实装与规划。
- 纯战斗逻辑放 `scripts/battle/logic/`，表现放 `scripts/battle/`。全局输入归 `scripts/main.gd`。新目录按 `docs/architecture.md` 确认依赖方向。
- 公共 API 变动先检查调用方、失败路径和旧档，再运行 `python3 -B tools/validation/api.py --write` 并审查差异。禁止以忽略警告替代类型修复。

## 验证与演进闭环
- 提交前必跑 `./tools/check.sh` 且全绿通过（严禁放宽或绕过门禁）。
- 新增 `data/` 字段、核心系统或新地域时，同步补充 `tools/validate_project.py`、`tests/` 与对应 `docs/`。
