# 风铃驿道与序章人物

![默认立绘、地图三个方向、战斗待机和攻击](cast.png)

前六行依次为莱恩、希尔达、诺亚、菲娜、阿木和卡西姆。从左到右是默认立绘、地图正侧背、战斗待机和攻击。地图帧用最近邻放大三倍，最下方两排是麦穗镇与响铃牧场的八位居民，地图帧放大两倍。以实机截图判断与环境的对比度。

[麦穗镇对话](../ui/proof/dialogue.png) · [史莱姆遭遇战](../ui/proof/battle.png) · [守卫平台](../market/proof/ridge/north.png) · [罗兰守车](../market/proof/ridge/scene.png) · [面团与河桥](../market/proof/commons/bridge.png) · [牧场居民](../chimes/cast.png) · [敌人四种姿势](foes.png)

## 伙伴适配与技能

[17 人审查与剩余工作](party_art_review.md) · [生产提示词与资产需求](party_prompts.json) · [102 招、68 被动及五阶分镜](skill_art.md)

![六人各两招](../../assets/sprites/windbell/battle/techniques.png)

从左到右，第一排为疾风二连矢、制图师鹰眼、炙烤铁板猛击、战地铁板热餐。第二排为霜镜星落、星仪雷弧、鉴宝双刃、顺手估价。第三排为翠影清露、眠风孢子、朔风沙斩、沙舟船长战歌。新增的[特效层](source/techniques.svg)叠在已有姿势之上。[动作表](../../tools/art/windbell/techniques.json)逐格列出角色键、技能键、底图索引和帧序列。索引从零开始，序列中的 `-1` 指本格合成帧，0～7 指基础姿势，8～15 指该角色补充图集对应的八格。每条专招轨共五拍，每秒十拍，不驱动命中判定。保留七条通用轨用于普通动作和未配置招式。

后续补画用生产提示词，先看角色的沿用项与缺少表情，再从分镜附加对应的动作要求。

### 新增伙伴美术

[五人动作试演](guest/preview.html) · [本批生成提示词](recruit_prompts.json)

![米娅、伊芙、弥夜的立绘、地图与战斗姿势](recruits.png)

| 编号与形象 | 表情 | 行走 | 战斗 | 动作辨识 |
|---|---|---|---|---|
| [07 米娅](source/mia_model.png) | [双发髻与铜护目镜](source/mia_faces.png) | [地图](../../assets/sprites/windbell/field/mia.png) | [压力斧](../../assets/sprites/windbell/battle/mia.png) | 先沉肩再抡斧，支援时蹲下检修压力表 |
| [08 伊芙](source/eve_model.png) | [兽耳与银辫](source/eve_faces.png) | [地图](../../assets/sprites/windbell/field/eve.png) | [猎弓与短哨](../../assets/sprites/windbell/battle/eve.png) | 弯弓射箭，短哨召回雪团 |
| [17 弥夜](source/miye_model.png) | [黑斗篷与金月夹](source/miye_faces.png) | [地图](../../assets/sprites/windbell/field/miye.png) | [指挥与摇铃](../../assets/sprites/windbell/battle/miye.png) | 原地指点目标，出手的是小黑猫小白 |

[雪团行走](../../assets/sprites/windbell/field/xuetuan.png) · [雪团战斗](../../assets/sprites/windbell/battle/xuetuan.png) · [小白行走](../../assets/sprites/windbell/field/xiaobai.png) · [小白战斗](../../assets/sprites/windbell/battle/xiaobai.png)

三位伙伴和两只动物的可加载资源位于 `assets/sprites/windbell/{field,battle}/`，文件名为 `mia`、`eve`、`miye`、`xuetuan`、`xiaobai`，各有同名 PNG 与 SpriteFrames。人物战斗每格 192×192，动物 96×96。地图仍用 64×64 帧，猫和犬可见高度约 22 和 28 像素。动物的跑动与回身需要位置和朝向轨迹。[弥夜](../skills/miye.md)藏铃时合掌、响铃时松手。小白的普攻与弥夜的指令共用一次行动，伊芙首次放犬不开追击。招募、跟随与攻击判定尚未接入。试演单独展示动作，不写入游戏状态。

[小白扑击接触帧](guest/preview.html#miye-967)

### 机制与出手帧

[莱恩补帧](../../assets/sprites/windbell/battle/raine_chart.png) · [希尔达补帧](../../assets/sprites/windbell/battle/hilda_cover.png) · [状态原稿](source/party_signals.svg) · [红记接力命中帧](guest/preview.html#raine-1650) · [护人受击帧](guest/preview.html#hilda-975)

现有鹰眼和热餐分别使用展图落笔、翻盾煎烤，仍为五拍。另有完整的 `chart`、`wind_shot`、`cover` 和 `griddle` 轨。每条四张新姿势后回待机。状态图为 `battle/party_signals.tres`，按 48×48 格读取。图标锚在敌人上方或人物下方，保持 HUD 文字与破盾优先。下表为引擎接入约定，目前可在试演内检查。

| 触发 | 轨道 | 显示规则 |
|---|---|---|
| 图边红记 | `mark_draw`、`mark_hold`、`mark_relay`、`mark_cancel` | 解锁前隐藏。落笔后保持一个红三角，接力擦除时出青色弧线。未触发而过期则直接收笔。 |
| 留火 | `fire_empty`、`fire_one`、`fire_full`、`fire_used` | 解锁后按 0、1、2 格分别显示炭槽。整招只积一次，强化猛击或热餐用尽后回到空槽。 |
| 护人 | `cover_set`、`cover_hold`、`cover_hit`、`cover_cancel` | 空心盾预告，实盾表示被保护者。单体攻击由希尔达横移挡住，整招后移除。取消或过期无冲击火花。 |

## 伙伴造型

以[双人设定稿](source/duo_model.png)为准。两人共用金色星形饰扣和暖色轮廓光。莱恩的象牙白挑发、深青短披风和赭黄腰带形成冷暖对比，背面露出斜挂的地图筒。制图师护目镜是序章后段的装备奖励，换装不改变立绘。希尔达以铜红高马尾和白发带标出头部轮廓，朱红厨师短衣配白色半围裙和单肩甲，背面露出铜边火纹圆盾。

| 原画 | 表情 | 地图 | 战斗 |
| --- | --- | --- | --- |
| 莱恩 | [八种表情](source/raine_faces.png) | [正面、左侧、背面](source/raine_map.png) | [短弓、风箭、展图](source/raine_action.png) |
| 希尔达 | [八种表情](source/hilda_faces.png) | [正面、左侧、背面](source/hilda_map.png) | [盾击、火盾、料理](source/hilda_action.png) |
| 诺亚 | [八种表情](source/noah_faces.png) | [银发与星纹袍](source/noah_map.png) | [星仪杖、冰霜与法典](source/noah_action.png) |
| 菲娜 | [八种表情](source/fina_faces.png) | [紫辫与珊瑚领巾](source/fina_map.png) | [双刃与鉴宝](source/fina_action.png) |
| 阿木 | [八种表情](source/amu_faces.png) | [尖耳与药篓](source/amu_map.png) | [草木与调药](source/amu_action.png) |
| 卡西姆 | [八种表情](source/kasim_faces.png) | [靛蓝披风与金色围巾](source/kasim_map.png) | [弯刀与薄荷茶](source/kasim_action.png) |

六人均已绑定专属头像、表情、地图精灵和战斗姿势。序章仍只有莱恩和希尔达入队。其余四位的图集可在上方直接检查。

## 城镇与牧场

老巴叔、罗兰、巴顿、乔依次有 4、8、4、3 种表情。莉娜、托夫、米拉、芬恩各有平静和开心两种。严肃的路况警告和支线结尾的笑话使用对应表情。原画见[老巴叔与罗兰](source/town_faces.png)、[巴顿、乔与罗兰](source/town_more.png)、[牧场四人](source/pasture_faces.png)。地图分别使用[麦穗镇站姿](source/npcs.png)和[牧场站姿](source/pasture_map.png)。罗盘保留八芒星与青色宝石，橘猫面团系着同色铃铛项圈。

[敌人对照图](foes.png)每行从左到右为待机、蓄势、攻击和破防。麦田史莱姆、风车傀儡和蒸汽巨像取自[守卫图集](source/guardians.png)，草地与牧场六种来自[田野](source/flock.png)和[信使](source/couriers.png)。麦穗野猪、发条狮和星铃兔取自[回风地窖](source/depths.png)。发条鸮和麦穗松鼠取自[旧风车岭](source/ridge.png)，原画朝右。普通敌人单格 240×240，两台大型机械单格 320×320。过热蒸汽巨像镇守锻炉大厅。末四行来自[锻炉图集](source/copper.png)，依次为漏气蒸汽蟹、矿洞滚石怪、火花熔渣史莱姆和失控采矿小车。锻炉四种怪物的原画朝左，地图和战斗共用朝向配置。仅重建敌人图用 `godot --headless --script tools/art/windbell/bake.gd -- "$PWD" . --foes`。

[地图动作实录](gaits.mp4)取自麦穗镇、响铃牧场、风铃驿道和旧风车岭。镜头裁去界面并隐藏玩家与跟随者，保留原速。居民交替落脚，地图怪物用[分层烘焙工具](../../tools/art/windbell/creature_walk.gd)从各自的待机图生成 16 格循环。

- 麦穗野猪和发条狮交替抬起对角两足。星铃兔跃起时收前爪，长耳随落地摆动。
- 稻草人摆叉迈步，角羊对角换蹄，鼹鼠背着邮袋小跑，喜鹊踏步展翅，风车傀儡慢抬脚、摆动铁拳和叶片。巡逻时支撑脚向后移动的量与行进距离对应，守点时切到第二行，落脚不后滑。
- 史莱姆压扁后弹起，松鼠跃起甩尾，发条鸮拍翅短跳、头顶钥匙转动。起落时放慢水平位移，腾空后追上巡逻位置。
- 护蜜蜂快速振翅，蒲公英风灵的绒球与身体错开摆动。两者按时间循环，影子留在地面。

## 取材

- 场景沿用项目原有的 Cainos 地形和建筑。其许可限制原始素材再分发，见[项目署名](../../THIRD_PARTY_LICENSES.md)。
- [LPC Revised](https://github.com/ElizaWy/LPC) 的麦穗和野花用于驿道。对应原图在 `lpc/`，作者和 OGA-BY 3.0 许可见 [Food](licenses/Food.txt)、[Terrain](licenses/Terrain.txt) 与[总署名](licenses/LPC.txt)。烘焙会裁切、缩放、镜像并按固定种子重新组合。
- 原稿在 `source/`。角色以双人设定稿为准，敌人按 [layout.json](../../tools/art/windbell/layout.json) 的 `foes` 分组裁切。制作提示词见[驿道物件](prompts.json)、[莱恩与希尔达](hero_prompts.json)、[伙伴、居民、敌人与物件](ensemble_prompts.json)及[新增伙伴与主角补帧](recruit_prompts.json)。参考图路径相对于项目根目录。

## 游戏接入

九位伙伴有 72 种表情，24 位居民有 59 种。每人平静时使用 `assets/sprites/portraits/` 中的默认头像，其余 98 张表情在 `assets/sprites/windbell/faces/`。原稿目录由 `.gdignore` 隔离。

- 地图角色可见部分约 32×48，放在 64×64 透明帧中与原有脚底锚点对齐。每人正、左、背各有六张完整姿势，脚底下沿对齐帧内 y=59。行走按 0、1、1、2、3、4、4、5 播放，每秒 12 拍。跑步按 2、1、1、2、5、4、4、5 播放，每秒 18 拍。右向由左向镜像，左右配件也会翻转。24 位居民每方向有一格站姿和 12 格行走姿势。[步态烘焙](../../tools/art/windbell/resident_walk.gd)分开处理支撑脚、抬起的脚、手臂、拐杖和衣摆。每两格地图像素推进一帧，完整步态走过 24 像素。镇内巡游、牧场踱步和剧情走位按实际位移取帧，交谈时停步。其中 16 位的素材和重建步骤见[麦穗镇商街](../market/README.md)。
- 对话按角色短键和情绪选择 360×360 透明像素半身图。源图每行四格，每格 180×180，头顶与腰线留透明边，烘焙时用最近邻放大两倍。罗兰的惊讶、伤心、认真在 town_faces 第三排。伙伴原稿从左到右，上排为平静、开心、心虚、惊讶，下排为生气、尴尬、伤心、认真。平静表情只导出一次，供对话回退和战斗状态栏共用。
- 战斗主角每人八张 192×192 基础姿势，上排为待机、准备、攻击、技能，下排为防守、受击、支援、胜利。普通盾击停留在前冲帧，攻击技能才显示火盾。莱恩支援时展开地图，希尔达支援时端出料理。敌人待机图由 `enemies.json` 引用，三格战斗图集位于 `windbell/battle/{id}.png`。
- 角色、NPC 和房间仍由原 JSON 字段引用。插图和战斗动作根据资源路径约定加载。地图道具只参与渲染，不改变通行、剧情、数值或遭遇点。

## 离线重建

在项目根目录执行以下命令。空项目只运行图集工具，游戏自测仍从正式项目通过场景启动。以下命令重建风铃与牧场这两批角色、怪物、场景物件和对照图，商街另按[商街重建](../market/README.md)操作。导出后核对清册。仅更新六位伙伴时，可给 `bake.gd` 与 `frames.py` 命令追加 `--heroes-only`，跳过怪物烘焙和清册同步。实机截图需另行在游戏中采集。重新生成原画后，先核对 `tools/art/windbell/layout.json` 的裁切边界、姿势高度和武器留白。诺亚第一排的第三、四格之间使用 `seams` 分段划界，保留披风与冰晶特效。莱恩补充动作第二排的第二、三格也使用分段划界，避免裁掉风箭尖端。

```bash
scratch="$(mktemp -d)"
printf 'config_version=5\n' > "$scratch/project.godot"
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/bake.gd" -- "$PWD" "$PWD/docs/windbell/lpc"
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/creature_walk.gd" -- "$PWD"
python3 -B tools/art/windbell/frames.py
python3 -B tools/art/windbell/skill_art.py --check
python3 -B tools/art/chimes/frames.py
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/proof.gd" -- "$PWD"
godot --headless --path "$scratch" --script "$PWD/tools/art/chimes/compare.gd" -- "$PWD"
./tools/check.sh
```

分册更新后执行 `python3 -B tools/art/windbell/skill_art.py` 同步分镜。带 `--check` 只核对内容。只更新本批角色和状态图时，给首条 Godot 烘焙命令追加 `--recruits`，再正常运行 `frames.py` 同步清册与动作，最后执行导入和门禁。试演页可用 `#raine-1640`、`#hilda-960`、`#mia-950`、`#eve-walk`、`#miye-950` 直接定位画面。
