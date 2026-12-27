# 风信旅团

十年前，莱恩替父亲画了一条回家的路。今年春天，河水冲走了图上那座桥。

一款以制图师和旅伴为主角的像素风回合制冒险游戏。可从[序幕与绿野分场稿](docs/regions/00_greenfield_story.md)读起，也可以查看含剧透的[全作主线里程碑](docs/story_bible.md#主线里程碑)。新游戏从十一岁的莱恩与父亲过桥开始。方向键移动，Z 拾笔、交谈和落笔，X 收图，图外按 X 再按 Z 跳到次晨。

使用 Godot 4.8 打开 [project.godot](project.godot)，或在仓库根目录运行 `godot --path .`。序幕结束后在莱恩家的二楼阁楼醒来，到西境关口填写过路簿，和希尔达一起签下旅团的名字。主线可玩到[第一章 · 七只饭盒](docs/regions/01_red_canyon_story.md)。

下楼穿过客厅进入麦穗镇。按住 **Shift** 奔跑，在麦穗镇室外按 **M** 看导览，用 **← / →** 查营业时间、居民行踪和[街坊人家](docs/market/family.md)。靠近店员按 **Z** 交谈，按 **X** 返回。风铃驿站二楼可免费休整并自动保存。

守卫战吃力时，可在**风铃驿道南侧草地、响铃牧场田埂和旧风车岭南庭两侧**找游荡怪。碰到就会开战，击败后过一会儿会再出现。红砧铁匠铺卖短弓、锅盾和腕扣，蓝线裁缝铺卖护带。选货时可试穿，按 **B** 到随身装备页换上。莱恩的短弓配护带额外加防御，希尔达的锅盾配腕扣额外加攻击。

每场游荡战必得铁砂，另有 30% 概率掉落装备。同名装备保留最好的一件，多余的拆出铁砂。红砧铁匠铺可把武器强化到 **+3**。+2 提升特效，+3 后在随身装备页选中已装备的武器，按 H 免费切换锻造方向。铁匠铺的「转移」页可免费对调两把弓或两面盾的强化等级和锻法。

西境关口署名后，装备 **+3 蜂蜡圆盾**，在「旅团任务」追踪「薄荷与蜂蜡」。从薄荷药房的分药柜开始，完成[武器 EX 觉醒](docs/weapon_ex.md)。转移强化会保留觉醒进度，原武器回到 +3 即可恢复特效。

从西境关口北上进入赤铜峡谷的[山口工坊](docs/reforge.md)，先拉风箱，再用中央铁砧免费重铸一件旧武器。学会赤铜工艺后可回麦穗镇继续重铸。工坊还出售擅长首轮进攻的矿索弓和抵挡连击的泄压盾。工坊西边通往红烟堡。救援后回换班房找米娅吃晚饭，解锁莱恩《朝上看的街》和希尔达《这一筐我来系》。

首次试玩可按[序章路线](docs/acceptance.md)从十年前的旧桥走到关口署名。文中含解谜答案、收藏位置与可选回访。驿站一楼西北角能看[修灶回忆](docs/market/proof/inn_stove.png)。交印后可以把东门草堆里的手帕[还给罗兰](docs/market/proof/roland_kerchief.png)。

探索、查看手账或在存读档菜单空闲时按 **F6** 打开系统设置。音乐、环境声、操作与战斗、对白打字可以分别调整，文字速度和默认移动也可以调整，偏好在所有存档间共用。

按 **B** 打开[苍环手绘图](docs/ui/proof/atlas.png)。在目录按 ↑ 到「主线手记」查目标与剧情物件。在目录选[旅团任务](docs/ui/proof/tasks.png)查看主线、支线、委托和报酬，按 **Z** 切换追踪。麦穗镇告示牌每天贴出三条[日常委托](docs/market/README.md#麦穗镇委托)，接取后不限时。选择[角色状态](docs/ui/proof/status.png)查看属性来源，按 Z 翻阅[等级里程碑](docs/ui/proof/milestones.png)。选择[随身装备](docs/ui/proof/equipment.png)后按部位换装，交印后进入[技艺研习](docs/skill_growth.md)分配点数。按 M 翻页查看[两条 EX 任务](docs/ex_quests.md)，从阁楼旧罗盘和驿站大铁灶开始。详见[界面与操作](docs/ui_ux_spec.md)及[序章计时记录](docs/prologue_playtest.md)。

## 按任务查文档

| 要查的内容 | 入口 |
| --- | --- |
| 当前进度和下一阶段 | [路线图](docs/roadmap.md) · [玩法](docs/gdd.md) · [操作与界面](docs/ui_ux_spec.md) |
| 可视化铺图 | [地图编辑器](docs/map_editor.md) · [麦穗镇实机图](docs/ui/proof/map_editor.png) |
| 序章地图、店铺与居民 | [房间与传送门](docs/regions/00_greenfield.md) · [商街与集市](docs/market/README.md) · [作息](docs/market/life.md) · [响铃牧场](docs/chimes/README.md) |
| 故事与任务 | [世界观和角色](docs/story_bible.md) · [序章分场](docs/regions/00_greenfield_story.md) · [剧情开关](docs/flag_registry.md) |
| 战斗和成长 | [伙伴定位](docs/party_combat.md) · [技能分册索引](docs/skill_growth.md#三全员招式与被动索引) · [公式与数值](docs/balance_and_formulas.md) |
| 声音与混音 | [音频接入和验收](docs/audio.md) · [配置表](data/audio.json) · [原始文件与许可](THIRD_PARTY_LICENSES.md#5-prologue-audio) |
| 美术与制作 | [美术规范](docs/art_bible.md) · [角色制作](docs/windbell/README.md) · [伙伴进度](docs/windbell/party_art_review.md) · [技能分镜](docs/windbell/skill_art.md) · [资产清单](data/asset_manifest.json) · [第三方授权](THIRD_PARTY_LICENSES.md) |
| 代码、数据与验证 | [架构](docs/architecture.md) · [公共 API](docs/api.md) · [数据契约](docs/data_schema.md) · [开发规范](docs/standards.md) |

**如何判断是否已经可玩**　先看[路线图](docs/roadmap.md)，再核对实际场景、数据和测试。剧情设定、技能分册和美术试演描述的能力可能还在规划中。

序章可操作莱恩和希尔达。[角色数据](data/characters.json)已有 6 人配置，技能设计覆盖 17 人。分册文件名使用角色英文标识，例如 [raine.md](docs/skills/raine.md) 和 [postman_joe.md](docs/skills/postman_joe.md)。第 17 位伙伴[弥夜](docs/skills/miye.md)指挥黑猫小白攻击，招募和战斗逻辑待接入。

## 开发与验证

在仓库根目录运行 `godot --path . res://map_editor/editor.tscn` 打开[地图编辑器](docs/map_editor.md)，默认加载麦穗镇，可直接导出地域副本核对原始字节。

先看[目录与依赖边界](docs/architecture.md#21-分层依赖规则)，再按[变更流程](docs/standards.md#31-运行与排错)选择测试。日常可用 `python3 -B tools/validate_project.py` 快速检查脚本、API、配表和场景。类型检查和实机逻辑测试由完整门禁执行。

在仓库根目录运行 `./tools/check.sh`，需要 Godot 4.8.x、Python 3.10+、Git、Bash 和 GNU coreutils。修改技能分册的表现描述后，用 `python3 -B tools/art/windbell/skill_art.py` 更新分镜再运行检查。
