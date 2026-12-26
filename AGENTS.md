# AGENTS.md — 《风信纪行：苍环大陆》

Godot 4.8 + GDScript 完整版像素风环大陆 JRPG。仅约束骨架与硬红线，文档与代码随开发同步演进。

## 文档路由（按需阅读，变更同步更新/拆分）
- 剧情、世界观、角色、文本 → `docs/story_bible.md`
- 玩法系统、架构、JSON 契约 → `docs/prototype_design.md`
- 像素规范、色板、资产清单 → `docs/art_bible.md`
- 代码标准、防雪崩与门禁细则 → `docs/standards.md`

## 架构与不可变底线
- **单向数据流**：`scripts/core/constants.gd`（常量/枚举唯一收口）→ `DataManager`（只读，消费前 `.duplicate(true)`）→ `GameState`（唯一状态写口）→ `World / Battle / UI`（跨层仅经 `EventBus`）。
- **零硬编码**：剧情/数值/配置归 `data/*.json`，美术/字体/音频归 `assets/`，地图归 `TileMapLayer`/`.tscn`。
- **双层渲染**：像素视口 `360×320`（`NEAREST` + `snap_2d`，3× 缩放），UI 位于 `1080×960` 高清层。
- **高频避坑**：`.gd` **严格零注释** + 完整静态类型；勿用 `godot --headless --script` 跑依赖 Autoload 的测试；`*.uid`/`*.import` 须纳入 Git。

## 验证与演进闭环
- 提交前必跑 `./tools/check.sh` 且全绿通过（严禁放宽或绕过门禁）。
- 新增 `data/` 字段、核心系统或新地域时，同步补充 `tools/validate_project.py`、`tests/` 与对应 `docs/`。
