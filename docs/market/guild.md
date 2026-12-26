# 麦穗镇的六间商铺

[切换 18 组同机位实机对照](guild.html) · [室内总览](proof/guild/overview_shops.png) · [门面总览](proof/guild/overview_street.png) · [营业时间与居民班次](life.md) · [交易与货品](README.md)

在游戏主场景载入同一时段，按相同的站位和朝向拍摄升级前后画面。室内站位为 288,356，室外在各门口向南 38 个逻辑像素。白天为 11:30，夜景为 20:50，所有原图均为 1080×960。街上的居民、云影与火光会随时间变化。

| 商铺 | 门面 | 室内 | 入夜 | 走进店后 |
| --- | --- | --- | --- | --- |
| 红砧铁匠铺 | [前](proof/guild/before_front_red_anvil.png) · [后](proof/guild/front_red_anvil.png) | [前](proof/guild/before_red_anvil.png) · [后](proof/guild/red_anvil.png) | [前](proof/guild/before_night_red_anvil.png) · [后](proof/guild/night_red_anvil.png) | 布兰西侧有锻炉、铁砧和淬火桶。铁锭靠近工作区，武器、护甲和工具摆在东边。 |
| 四季杂货店 | [前](proof/guild/before_front_field_goods.png) · [后](proof/guild/front_field_goods.png) | [前](proof/guild/before_field_goods.png) · [后](proof/guild/field_goods.png) | [前](proof/guild/before_night_field_goods.png) · [后](proof/guild/night_field_goods.png) | 从干货车和货箱之间走向秤台。伯特能在蔬果架前停留，东北货架可调查。 |
| 薄荷药房 | [前](proof/guild/before_front_mint_leaf.png) · [后](proof/guild/front_mint_leaf.png) | [前](proof/guild/before_mint_leaf.png) · [后](proof/guild/mint_leaf.png) | [前](proof/guild/before_night_mint_leaf.png) · [后](proof/guild/night_mint_leaf.png) | 分药柜和药锅在西边的石砖地面。东窗下种药草，东南角设座椅和灯。 |
| 金穗面包坊 | [前](proof/guild/before_front_golden_loaf.png) · [后](proof/guild/front_golden_loaf.png) | [前](proof/guild/before_golden_loaf.png) · [后](proof/guild/golden_loaf.png) | [前](proof/guild/before_night_golden_loaf.png) · [后](proof/guild/night_golden_loaf.png) | 北侧放面粉、案板和烤炉，左侧有餐桌。朵莉在右侧甜点柜与面包篮之间选购。 |
| 蓝线裁缝铺 | [前](proof/guild/before_front_blue_stitch.png) · [后](proof/guild/front_blue_stitch.png) | [前](proof/guild/before_blue_stitch.png) · [后](proof/guild/blue_stitch.png) | [前](proof/guild/before_night_blue_stitch.png) · [后](proof/guild/night_blue_stitch.png) | 西边试衣区有样衣、镜子与椅子。中央裁衣台和东侧织机之间保留伊里丝的走道。 |
| 北辰地图店 | [前](proof/guild/before_front_north_star.png) · [后](proof/guild/front_north_star.png) | [前](proof/guild/before_north_star.png) · [后](proof/guild/north_star.png) | [前](proof/guild/before_night_north_star.png) · [后](proof/guild/night_north_star.png) | 西边是卷轴和阅读角。东北角可调查旧镇地图，索伦能沿中线右转去望远镜旁。 |

## 搭建与回归

- 六栋建筑的 240×240 门面使用脚底排序。石阶与门垫放在背景层，正对传送点，不占用通行空间。调整门面时一起检查窗光、门灯、街边货物和门口出生点。
- 店内保留原有 18×15 格地图、出口与巡游路线。每间店的第一项背饰承载墙裙、地面、分区和接触阴影。移动家具后要重建地板，再检查地毯边界、灯位和隔断开口。展示物贴图由 [interactables.json](../../data/interactables.json) 指定，交互距离和实体范围在 [rooms.json](../../data/rooms.json) 中配置。
- [素材测试](../../tools/tests/test_market.py)核对门面与传送点、地板尺寸和调查对象。[商街测试](../../tests/integration/test_market.gd)从出生点检查可达性，实际从柜台前交易、从展品前按调查并关闭对白。[居民测试](../../tests/integration/test_town_life.gd)检查各时段巡游路径。
- 四张透明原稿由内置 ImageGen 生成，见 [原稿目录](source/) 和 [提示词与参考图](prompts.json) 中的 `guild_` 条目。按 [图集分格](../../tools/art/market/guild.json) 生成六栋门面和 36 件陈设。六块地板与六组门阶由 [铺地脚本](../../tools/art/market/plaza/guild.py) 绘制。[成品目录](../../assets/sprites/market/guild/) 共 54 张贴图，通用窗、椅、隔断与楼梯复用 [住宅与驿站](houses.md) 的木作。

从项目根目录执行以下命令可重建素材。空项目只用于从原画裁切图集，日常运行游戏无需执行。

```bash
bake_root="$(mktemp -d)"
printf 'config_version=5\n' > "$bake_root/project.godot"
godot --headless --path "$bake_root" --script "$PWD/tools/art/market/guild.gd" -- "$PWD"
python3 -B tools/art/market/plaza/guild.py
godot --headless --import --quit
./tools/check.sh
```
