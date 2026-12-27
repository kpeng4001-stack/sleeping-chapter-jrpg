# 风铃驿道与序章人物

按[离线重建](#离线重建)生成 `windbell_cast.png`。前六行依次为莱恩、希尔达、诺亚、菲娜、阿木和卡西姆。从左到右是默认立绘、地图正侧背、战斗待机和攻击。最下方两排是麦穗镇与响铃牧场的八位居民。对照图里的地图帧均用最近邻放大两倍。以实机截图判断与环境的对比度。

麦穗镇对话 · 史莱姆遭遇战 · [守卫平台](../market/gallery.html#ridge/north.png) · [罗兰守车](../market/gallery.html#ridge/scene.png) · [面团与河桥](../market/gallery.html#commons/bridge.png) · 牧场居民 · 敌人四种姿势

用[麦穗镇街景](../market/gallery.html#town/mail.png)、父子过桥、图鉴和战斗技能核对同一套造型在不同尺寸下的轮廓和用色。重绘后按当前游戏资源检查剧情位置和动作节奏。

## 序幕父子

父亲的红羽三角帽和小莱恩的双尾青围巾都别着金色风向标。父亲有银鬓、短胡子和红领巾。小莱恩的栗发间露出一绺白发，耳后夹红铅笔，肩头披麦黄色短斗篷。穿过果林时，父亲光脚走在前面，靴子拎在手里。流星之夜才切换到成年莱恩。

[双人立绘原稿与提示词](family_prompt.md)记录左右朝向和画风参考。运行 `godot --headless --script tools/art/windbell/family.gd` 会沿透明间隙裁切并直接缩到对白尺寸，输出 [父亲](../../assets/sprites/portraits/father.png) 和 [小莱恩](../../assets/sprites/portraits/young_raine.png) 的 360×360 立绘。

小莱恩（`young_raine_map.png`）、穿靴的父亲（`father_map.png`）和拎靴的父亲（`father_bare_map.png`）以成年莱恩（`raine_map.png`）为行走参考。[原稿提示词](family_field_prompts.json)记录各次用图。在仓库根目录运行 `godot --headless --script tools/art/windbell/bake.gd -- "$PWD" "${WIND_ART_ROOT:-$HOME/.local/share/wind-caravan-art}/docs/windbell/lpc" --family`，按正篇的裁切、脚底定位和阴影规则输出[父亲](../../assets/sprites/windbell/field/father.png)与[小莱恩](../../assets/sprites/windbell/field/young_raine.png)的行走图。

每格 80×80，向下、左、上、右各 36 格，父亲后四行是脱靴后的动作。父亲和成年莱恩站高 60 像素，小莱恩 49 像素。地图人物在 540×480 视口内原大显示，沿用麦穗镇的脚底锚点、像素过滤和完整步态。过桥走 48 像素完成左右两步，果林追赶时改跑，每轮 72 像素。两人分别按位移迈步，入场和停下都有对应的动作。

## 伙伴适配与技能

[17 人审查与剩余工作](party_art_review.md) · [生产提示词与资产需求](party_prompts.json) · [119 招、102 被动及五阶分镜](skill_art.md)

![17 人各三招](../../assets/sprites/windbell/battle/techniques.png)

从左到右，第一排为疾风二连矢、制图师鹰眼、炙烤铁板猛击、战地铁板热餐。第二排为霜镜星落、星仪雷弧、鉴宝双刃、顺手估价。第三排为翠影清露、眠风孢子、朔风沙斩、沙舟船长战歌。第四排为顺风引箭、叩锅生火、冰彗直落、剪流苏。第五排前两格为荆条回春、左右抢风。后续按角色表第 7 至 17 位，每人两招自带和一招研习。可用 `godot --headless --script tools/art/windbell/bake.gd -- "$PWD" --techniques` 单独重建，雪团和小白随技能加入合成帧。新增的特效层（`techniques.svg`）叠在已有姿势之上。[动作表](../../tools/art/windbell/techniques.json)逐格列出角色键、技能键、底图索引和帧序列。索引从零开始，序列中的 `-1` 指本格合成帧，0～7 指基础姿势，8～15 指该角色补充图集对应的八格。每条专招轨共五拍，每秒十拍，不驱动命中判定。保留七条通用轨用于普通动作和未配置招式。

21 张战斗原稿共 168 格。17 位伙伴各有八个基础姿势，莱恩和希尔达各有八个补充动作，雪团和小白各有八个动作。人物每格 192×192，动物每格 96×96。八位居民与隐藏伙伴现在也有独立的四列两行原稿，见罗兰（`roland_action.png`）、维奥拉（`viola_action.png`）、芬恩（`finn_action.png`）、托夫（`tov_action.png`）、米拉（`mira_action.png`）、塞恩（`saen_action.png`）、苔婆婆（`moss_action.png`）和乔（`postman_joe_action.png`）。全量导出时先重建每人的基础姿势和补充动作，再合成专招。

面团（`dough.png`）是镇内橘猫，沿用青项圈、铜铃、白爪和闭眼蜷卧的姿态。游戏内用单独的 [64×48 地图贴图](../../assets/sprites/props/cat_dough_hd.png)，与小白的动作图集分开。

### 新增伙伴美术

[五人动作试演](guest/preview.html) · [本批生成提示词](recruit_prompts.json)

用 `windbell_recruits.png` 核对米娅、伊芙、弥夜的立绘、地图与战斗姿势。

| 编号与形象 | 表情 | 行走 | 战斗 | 动作辨识 |
|---|---|---|---|---|
| 07 米娅（`mia_model.png`） | 双发髻与铜护目镜（`mia_faces.png`） | [地图](../../assets/sprites/windbell/field/mia.png) | [压力斧](../../assets/sprites/windbell/battle/mia.png) | 先沉肩再抡斧，支援时蹲下检修压力表 |
| 08 伊芙（`eve_model.png`） | 兽耳与银辫（`eve_faces.png`） | [地图](../../assets/sprites/windbell/field/eve.png) | [猎弓与短哨](../../assets/sprites/windbell/battle/eve.png) | 弯弓射箭，短哨召回雪团 |
| 17 弥夜（`miye_model.png`） | 黑斗篷与金月夹（`miye_faces.png`） | [地图](../../assets/sprites/windbell/field/miye.png) | [指挥与摇铃](../../assets/sprites/windbell/battle/miye.png) | 原地指点目标，出手的是小黑猫小白 |

[雪团行走](../../assets/sprites/windbell/field/xuetuan.png) · [雪团战斗](../../assets/sprites/windbell/battle/xuetuan.png) · [小白行走](../../assets/sprites/windbell/field/xiaobai.png) · [小白战斗](../../assets/sprites/windbell/battle/xiaobai.png)

三位伙伴和两只动物的可加载资源位于 `assets/sprites/windbell/{field,battle}/`，文件名为 `mia`、`eve`、`miye`、`xuetuan`、`xiaobai`，各有同名 PNG 与 SpriteFrames。人物战斗每格 192×192，动物 96×96。地图采用 80×80 帧，猫和犬可见高度约 28 和 35 像素。动物的跑动与回身需要位置和朝向轨迹。[弥夜](../skills/miye.md)藏铃时合掌、响铃时松手。小白的普攻与弥夜的指令共用一次行动，伊芙首次放犬不开追击。攻击已接入，剧情招募与地图跟随待接。试演单独展示动作，不写入游戏状态。

[小白扑击接触帧](guest/preview.html#miye-967)

### 机制与出手帧

[莱恩补帧](../../assets/sprites/windbell/battle/raine_chart.png) · [希尔达补帧](../../assets/sprites/windbell/battle/hilda_cover.png) · 状态原稿（`party_signals.svg`） · [红记接力命中帧](guest/preview.html#raine-1650) · [护人受击帧](guest/preview.html#hilda-975)

现有鹰眼和热餐分别使用展图落笔、翻盾煎烤，仍为五拍。另有完整的 `chart`、`wind_shot`、`cover` 和 `griddle` 轨。每条四张新姿势后回待机。状态图为 `battle/party_signals.tres`，按 48×48 格读取。图标锚在敌人上方或人物下方，保持 HUD 文字与破盾优先。下表为引擎接入约定，目前可在试演内检查。

| 触发 | 轨道 | 显示规则 |
|---|---|---|
| 图边红记 | `mark_draw`、`mark_hold`、`mark_relay`、`mark_cancel` | 解锁前隐藏。落笔后保持一个红三角，接力擦除时出青色弧线。未触发而过期则直接收笔。 |
| 留火 | `fire_empty`、`fire_one`、`fire_full`、`fire_used` | 解锁后按 0、1、2 格分别显示炭槽。整招只积一次，强化猛击或热餐用尽后回到空槽。 |
| 护人 | `cover_set`、`cover_hold`、`cover_hit`、`cover_cancel` | 空心盾预告，实盾表示被保护者。单体攻击由希尔达横移挡住，整招后移除。取消或过期无冲击火花。 |

## 伙伴造型

以双人设定稿（`duo_model.png`）为准。两人共用金色星形饰扣和暖色轮廓光。莱恩的象牙白挑发、深青短披风和赭黄腰带形成冷暖对比，背面露出斜挂的地图筒。制图师护目镜是序章后段的装备奖励，换装不改变立绘。希尔达以铜红高马尾和白发带标出头部轮廓，朱红厨师短衣配白色半围裙和单肩甲，背面露出铜边火纹圆盾。

| 原画 | 表情 | 地图 | 战斗 |
| --- | --- | --- | --- |
| 莱恩 | 八种表情（`raine_faces.png`） | 正面、左侧、背面（`raine_map.png`） | 短弓、风箭、展图（`raine_action.png`） |
| 希尔达 | 八种表情（`hilda_faces.png`） | 正面、左侧、背面（`hilda_map.png`） | 盾击、火盾、料理（`hilda_action.png`） |
| 诺亚 | 八种表情（`noah_faces.png`） | 银发与星纹袍（`noah_map.png`） | 星仪杖、冰霜与法典（`noah_action.png`） |
| 菲娜 | 八种表情（`fina_faces.png`） | 紫辫与珊瑚领巾（`fina_map.png`） | 双刃与鉴宝（`fina_action.png`） |
| 阿木 | 八种表情（`amu_faces.png`） | 尖耳与药篓（`amu_map.png`） | 草木与调药（`amu_action.png`） |
| 卡西姆 | 八种表情（`kasim_faces.png`） | 靛蓝披风与金色围巾（`kasim_map.png`） | 弯刀与薄荷茶（`kasim_action.png`） |

17 人均已绑定头像、表情、地图精灵与战斗姿势。序章仍只有莱恩和希尔达入队。其余伙伴见[试演](../skill_growth.md#伙伴试演)。

## 城镇与牧场

老巴叔与巴顿（`town_faces.png`）各有四种表情，莉娜（`pasture_faces.png`）有平静和开心两种。兼任居民的罗兰（`roland_faces.png`）、乔（`postman_joe_faces.png`）、托夫（`tov_faces.png`）、米拉（`mira_faces.png`）与芬恩（`finn_faces.png`）按各自的八格原稿导出。地图分别使用麦穗镇站姿（`npcs.png`）和牧场站姿（`pasture_map.png`）。罗盘保留八芒星与青色宝石，橘猫面团系着同色铃铛项圈。

敌人对照图每行从左到右为待机、蓄势、攻击和破防。麦田史莱姆、风车傀儡和蒸汽巨像取自守卫图集（`guardians.png`），草地与牧场六种来自田野（`flock.png`）和信使（`couriers.png`）。麦穗野猪、发条狮和星铃兔取自回风地窖（`depths.png`）。发条鸮和麦穗松鼠取自旧风车岭（`ridge.png`），原画朝右。普通敌人单格 240×240，两台大型机械单格 320×320。过热蒸汽巨像镇守锻炉大厅。第 15 至 18 行来自锻炉图集（`copper.png`），依次为漏气蒸汽蟹、矿洞滚石怪、火花熔渣史莱姆和失控采矿小车。锻炉四种怪物的原画朝左，地图和战斗共用朝向配置。仅重建敌人图用 `godot --headless --script tools/art/windbell/bake.gd -- "$PWD" . --foes`。

末十二行来自河湾与牧场（`brook.png`）、旧仓与地窖（`granary.png`）和炉心（`furnace.png`）。绿野参照回风地窖的暖褐轮廓、分块明暗与黄铜配件，炉心沿用锻炉的黑铁、氧化铜与亮橙背光。四姿统一朝左，桃瓣仙用 `flip_columns` 单独校正方向。地图与战斗共用同一张待机底图和脚点。

九张重绘原稿共 30 种敌人、120 个姿势。以人物同样的左上光源区分毛发、珐琅、金属和宝石，保留熔岩与炉心的自发光。原稿在行列分界两侧均留透明带，赤窑翼龙的翼尖也在单格内。更新敌人时先烘焙四姿，再重建 30 张地图步态图，最后检查战斗、旅团手账和地图巡逻。自动检查包括分界、四姿互异、透明留边和破防恢复。

复核十二种新怪的巡逻时，按游戏原速录制。前四秒为驿道河湾、牧场东北、风车岭南庭和鹿王，后四秒为地窖西南、锻炉东北、熔背龟和赤窑翼龙。四个镜头独立取景，隐藏玩家、跟随者、传送路牌与界面。

检查地图动作时，在麦穗镇、风铃驿道、响铃牧场、回风地窖、旧风车岭和炉心取景。镜头裁去界面并隐藏玩家与跟随者，保留原速。居民交替落脚，地图怪物用[分层烘焙工具](../../tools/art/windbell/creature_walk.gd)从各自的待机图生成 32 格循环。每轮占两行，地面怪物另有两行驻足动作。守点时脚掌扎地，头部、翅膀与随身物件保留各自的摆动。

- 麦穗野猪和发条狮交替抬起对角两足。星铃兔跃起时收前爪，长耳随落地摆动。
- 稻草人摆叉迈步，角羊对角换蹄，鼹鼠背着邮袋小跑，喜鹊踏步展翅，风车傀儡慢抬脚、摆动铁拳和叶片。巡逻时支撑脚向后移动的量与行进距离对应，朝左的原稿反向计算支撑脚位移。
- 史莱姆压扁后弹起，松鼠跃起甩尾，发条鸮拍翅短跳、头顶钥匙转动。起落时放慢水平位移，腾空后追上巡逻位置。
- 护蜜蜂快速振翅，蒲公英风灵的绒球与身体错开摆动。两者按时间循环，影子留在地面。

- 蒸汽巨像交替摆拳，左右烟柱错开喷气。漏气蒸汽蟹交替抬足、摆钳，矿洞滚石怪用两臂撑地，熔渣史莱姆弹跳时岩壳稍迟落下。矿车车轮每滚动一周行进 137 个原图像素，轮缘保持透视，矿石随轨道颠动。
- 背篓鸭、苔冠鹿王、伞帽邮差、铜盔兜虫和熔背龟交替迈步。荷叶蛙、咬钥箱和炭球龙跳跃前下蹲。桃瓣仙、月纹蛾、水银浮母和赤窑翼龙按各自周期振翅或漂浮。

## 取材

- 野外使用绿野共用地表，石柱、木箱等物件沿用 Cainos 素材。其许可限制原始素材再分发，见[项目署名](../../THIRD_PARTY_LICENSES.md)。
- [LPC Revised](https://github.com/ElizaWy/LPC) 的麦穗和野花用于驿道。对应原图在外部原稿库的 `docs/windbell/lpc/`，作者和 OGA-BY 3.0 许可见 [Food](licenses/Food.txt)、[Terrain](licenses/Terrain.txt) 与[总署名](licenses/LPC.txt)。烘焙会裁切、缩放、镜像并按固定种子重新组合。
- 原稿在外部原稿库的 `docs/windbell/source/`。角色以双人设定稿为准，敌人按 [layout.json](../../tools/art/windbell/layout.json) 的 `foes` 分组裁切。制作提示词见[驿道物件](prompts.json)、[莱恩与希尔达](hero_prompts.json)、[伙伴、居民、敌人与物件](ensemble_prompts.json)及[新增伙伴与主角补帧](recruit_prompts.json)。参考图路径相对于项目根目录。同名重绘或以旧头像为造型参照时，参考图取自替换前一版。当前版本只保留新原稿和对应的游戏切片。

## 游戏接入

17 位伙伴各有 8 种表情，兼任居民的伙伴沿用同一套。每人平静时使用 `assets/sprites/portraits/` 中的默认头像，其余 142 张表情在 `assets/sprites/windbell/faces/`。制作输入来自[离线原稿库](../art_bible.md#离线原稿与验收)。

- 地图角色可见部分约 40×60，放在 80×80 透明帧中。脚底下沿对齐帧内 y=74。14 张行走原稿每张正、左、背各六姿，另有七张三视图供 24 位居民及维奥拉、塞恩和苔婆婆（`guests.png`）使用。共 333 个原画姿势，原稿分界两侧均须保留透明间隙。烘焙以每向的第一格站姿为骨架参考。头部、衣摆、手臂、腿和靴子分层处理，画出支撑、蹬地、屈膝和下一次落脚。右向由左向镜像，单侧配件随之翻转。影子留在地面。
- 队长和跟队按各自的实际位移选帧。同向每行从零开始，0～3 格为缓慢呼吸，4～19 格步行，20～35 格奔跑。走完两步为一轮，步行 54 像素，奔跑 72 像素。走跑切换保留进度。两条轨各自第 4、12 帧落脚，跑步有更明显的前倾、后踢和腾空。
- [居民与伙伴步态](../../tools/art/windbell/resident_walk.gd)共用烘焙工具。只在镇内或牧场活动的居民每方向 20 格，步幅较短，每轮 30 像素。兼任伙伴的六位居民和队伍共用完整的 36 格。村民巡游和剧情走位沿实际位移选帧，交谈时收步。其中 16 位的素材和重建步骤见[麦穗镇商街](../market/README.md)。
- 对话按角色短键和情绪选择 360×360 透明像素半身图。伙伴、城镇和商街的八格原画为 1774×887，莉娜和旧桥父子另用同尺寸的双格原画。按透明间隙切分后保留比例、底边对齐，直接输出 360×360。17 位伙伴共 136 张，另有老巴叔、巴顿与莉娜共 10 张、商街 16 人共 32 张、回忆父子 2 张，共 180 张。伙伴原稿从左到右，上排为平静、开心、心虚、惊讶，下排为生气、尴尬、伤心、认真。平静表情只导出一次，供对话回退和战斗状态栏共用。
- 战斗主角每人八张 192×192 基础姿势，上排为待机、准备、攻击、技能，下排为防守、受击、支援、胜利。普通盾击停留在前冲帧，攻击技能才显示火盾。莱恩支援时展开地图，希尔达支援时端出料理。敌人待机图由 `enemies.json` 引用，三格战斗图集位于 `windbell/battle/{id}.png`。
- 角色、NPC 和房间仍由原 JSON 字段引用。插图和战斗动作根据资源路径约定加载。地图道具只参与渲染，不改变通行、剧情、数值或遭遇点。

## 离线重建

在项目根目录执行以下命令。空项目只运行图集工具，游戏自测仍从正式项目通过场景启动。以下命令重建风铃与牧场这两批角色、怪物、场景物件和对照图，商街另按[商街重建](../market/README.md)操作。导出后核对清册。只更新行走图时，给首条烘焙命令追加 `--field`，再按商街重建步骤生成商街人物。运行下方两条 `frames.py` 后也要运行 `python3 -B tools/art/market/frames.py`。仅更新六位伙伴时，可给 `bake.gd` 与 `frames.py` 命令追加 `--heroes-only`，跳过怪物烘焙和清册同步。实机截图需另行在游戏中采集。重新生成原画后，先核对 `tools/art/windbell/layout.json` 的裁切边界、姿势高度和武器留白。以每行的实际透明带为准。重点检查诺亚的冰晶、阿木的叶弧、伊芙的冰箭和莱恩跪射后的风箭。原稿沿整条分界线两侧留空，自动测试会检查每条分界。

重建前请配置[离线原稿库](../art_bible.md#离线原稿与验收)。

```bash
export ART_REVIEW_OUT="$(mktemp -d)"
python3 -B tools/art/sources.py
scratch="$(mktemp -d)"
printf 'config_version=5\n' > "$scratch/project.godot"
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/bake.gd" -- "$PWD" "${WIND_ART_ROOT:-$HOME/.local/share/wind-caravan-art}/docs/windbell/lpc"
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/creature_walk.gd" -- "$PWD"
python3 -B tools/art/windbell/frames.py
python3 -B tools/art/windbell/skill_art.py --check
python3 -B tools/art/chimes/frames.py
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/proof.gd" -- "$PWD"
godot --headless --path "$scratch" --script "$PWD/tools/art/chimes/compare.gd" -- "$PWD"
./tools/check.sh
```

分册更新后执行 `python3 -B tools/art/windbell/skill_art.py` 同步分镜。带 `--check` 只核对内容。只更新本批角色和状态图时，给首条 Godot 烘焙命令追加 `--recruits`，再正常运行 `frames.py` 同步清册与动作，最后执行导入和门禁。试演页可用 `#raine-1640`、`#hilda-960`、`#mia-950`、`#eve-walk`、`#miye-950` 直接定位画面。
