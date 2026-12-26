# 风信纪行：苍环大陆

使用 Godot 4.8 打开 [project.godot](project.godot)，或在仓库根目录运行 `godot --path .`。序章从莱恩家的二楼阁楼开始，主线可玩到西境关口送别。

下楼穿过客厅进入麦穗镇。按 **M** 看导览，用 **← / →** 查营业时间和居民行踪。靠近店员按 **Z** 交谈，按 **X** 返回。风铃驿站二楼可免费休整并自动保存。

## 按任务查文档

| 要查的内容 | 入口 |
| --- | --- |
| 当前进度和下一阶段 | [路线图](docs/roadmap.md) · [玩法](docs/gdd.md) · [操作与界面](docs/ui_ux_spec.md) |
| 序章地图、店铺与居民 | [房间与传送门](docs/regions/00_greenfield.md) · [商街与集市](docs/market/README.md) · [作息](docs/market/life.md) · [响铃牧场](docs/chimes/README.md) |
| 故事与任务 | [世界观和角色](docs/story_bible.md) · [序章分场](docs/regions/00_greenfield_story.md) · [剧情开关](docs/flag_registry.md) |
| 战斗和成长 | [伙伴定位](docs/party_combat.md) · [技能分册索引](docs/skill_growth.md#三全员招式与被动索引) · [公式与数值](docs/balance_and_formulas.md) |
| 美术与制作 | [美术规范](docs/art_bible.md) · [角色制作](docs/windbell/README.md) · [伙伴进度](docs/windbell/party_art_review.md) · [技能分镜](docs/windbell/skill_art.md) · [资产清单](data/asset_manifest.json) · [第三方授权](THIRD_PARTY_LICENSES.md) |
| 代码、数据与验证 | [架构](docs/architecture.md) · [数据契约](docs/data_schema.md) · [开发规范](docs/standards.md) |

序章可操作莱恩和希尔达。[角色数据](data/characters.json)已有 6 人配置，技能设计覆盖 17 人。分册文件名使用角色英文标识，例如 [raine.md](docs/skills/raine.md) 和 [postman_joe.md](docs/skills/postman_joe.md)。第 17 位伙伴[弥夜](docs/skills/miye.md)指挥黑猫小白攻击，招募和战斗逻辑待接入。

## 提交前检查

在仓库根目录运行 `./tools/check.sh`，需要 Godot 4.8.x、Python 3.10+、Git、Bash 和 GNU coreutils。修改技能分册的表现描述后，用 `python3 -B tools/art/windbell/skill_art.py` 更新分镜再运行检查。
