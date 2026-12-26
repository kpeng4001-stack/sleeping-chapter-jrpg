# 麦穗镇街区与十户人家

[实机对照与南巷七景](commons.html) · [街道对比总览](proof/commons/overview.png) · [旧镇全景](proof/commons/before_town.png) · [新镇全景](proof/commons/town.png) · [导览](proof/commons/guide.png)

麦穗镇外景为 46×74 格。加上莱恩家，镇上共有 11 处住宅。新添的十户各有一段门前见闻，走近门口朝上按 **Z / Enter** 调查。其中[四户人家](family.md)可在接待时段进屋，另外六户可在门口调查。导览中的小屋标志代表可调查的私人住宅，原有 15 个编号继续指向主线地标、店铺和摊位。

## 从莱恩家出发

- 北街往东经过红邮筒小屋、分信桌、公告板和小钟人家，继续走到老巴叔的晒架。西侧台阶下到驿站东面，绕开驿站屋顶。
- 过桥看河湾渔家、晾衣绳和渔网，沿西路南行到面包坊。茶桌在店外左侧，面包篮在右边。东路经过送货车和药房的种植箱。
- 穿过集市到手艺街。铁匠铺旁有燃料，裁缝铺门边晾样布，地图店东边摆着卷图架。沿东路能到绣球花舍。
- 从手艺街中段穿过彩旗和林带就到南巷。西侧有麦秆小院、薄荷人家和炉边人家，东侧有蓝雀小屋、紫藤小院和奶罐人家。凉亭前的横街串起西边菜圃和东边温室。

傍晚按 **M** 翻到居民行踪。派珀在南巷东段送信，朵莉给蓝雀添水，伯特到西边收菜。具体时刻见[麦穗镇的一天](life.md)。

## 实机对照与验收

14 组 1080×960 画面在游戏主场景的相同站位、朝向和时刻拍摄。两张全景另将世界视口展开到地图大小，保留原比例并隐藏界面。南巷原先在地图边界以外，仅展示本次新增的七张实机图。日景为 10:00，黄昏为 17:40 和 18:40，夜景为 20:50。居民和云影会移动。

[步行测试](../../tests/integration/test_market.gd)从房间出生点搜索可达位置。[居民与交互测试](../../tests/integration/test_town_life.gd)检查每户门前的调查目标与居民路线。[数据测试](../../tools/tests/test_town_life.py)核对外观、门阶、路面和门前文字。

## 素材与重制

使用内置 ImageGen 生成两张透明图集。保留[建筑原图](source/commons_homes.png)、[院落原图](source/commons_yards.png)和[提示词及参考图路径](prompts.json)。建筑包括十栋住宅、凉亭和温室，院落有十二件物品。另有一张程序绘制的门阶。游戏只加载 [25 张成品](../../assets/sprites/market/commons/)，位置、碰撞、灯光和门口调查区域见 `data/rooms.json`。

在项目根目录运行下列命令。独立的临时 Godot 工程只用于裁切图集，测试由项目门禁运行。

```bash
bake_root=$(mktemp -d)
printf 'config_version=5\n' > "$bake_root/project.godot"
godot --headless --path "$bake_root" --script "$PWD/tools/art/market/guild.gd" -- "$PWD" commons
python3 -B tools/art/market/plaza/stoop.py
./tools/check.sh
```
