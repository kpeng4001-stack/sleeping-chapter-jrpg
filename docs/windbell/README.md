# 风铃驿道与序章人物

![原立绘、地图三个方向、战斗待机和攻击](cast.png)

上两行从左到右是原立绘、地图正侧背、战斗待机和出招。地图帧用最近邻放大三倍，下排四位镇民放大两倍。以实机截图判断与环境的对比度。

[麦穗镇对话](proof/dialogue.png) · [驿道入口](proof/road.png) · [守卫平台](proof/gate.png) · [史莱姆遭遇战](proof/battle.png)

## 取材

- 场景沿用项目原有的 Cainos 地形和建筑。其许可限制原始素材再分发，见[项目署名](../../THIRD_PARTY_LICENSES.md)。
- [LPC Revised](https://github.com/ElizaWy/LPC) 的麦穗和野花用于驿道。对应原图在 `lpc/`，作者和 OGA-BY 3.0 许可见 [Food](licenses/Food.txt)、[Terrain](licenses/Terrain.txt) 与[总署名](licenses/LPC.txt)。烘焙会裁切、缩放、镜像并按固定种子重新组合。
- 角色以项目已有立绘为身份参考。莱恩的绿斗篷、风镜与地图筒在三个方向都要能分辨。希尔达正面露出围裙和铜肩甲，背面保留圆盾。早期 LPC 人形保留给尚未定稿的角色。
- 立绘表情、设定稿、地图与战斗动作、怪物动作、门拱、风铃、车与麦捆由内置图像生成工具补绘。生成说明分为 [设定与物件](prompts.json)、[主角](hero_prompts.json)、[镇民](npc_prompt.json)。参考图路径相对于项目根目录。AI 原稿在 `source/`，与 LPC 开放素材分开记录。

## 游戏接入

运行资源集中于 `assets/sprites/windbell/`，数据清册收录 33 张 PNG。原稿目录由 `.gdignore` 隔离。

- 地图角色可见部分约 32×48，放在 64×64 透明帧中与原有脚底锚点对齐。主角每方向由四张原姿势配合换脚、重心变化与眼部像素修正组成六格，走跑使用不同的八拍序列和速度。右向由左向镜像，左右配件也会翻转。四位镇民只做四向站姿。
- 对话按角色短键和情绪选择 360×360 表情。莱恩和希尔达各八张。缺图时回落至原始立绘。新增的伤心、认真可供新台词使用。
- 战斗主角每人八张 192×192 姿势，组合成待机、攻击、技能、支援、防守、受击和胜利动作。麦田史莱姆和风车魔像沿用原待机图，三格动作分别用于蓄势、攻击和破防。
- 角色、NPC 和房间仍由原 JSON 字段引用。插图和战斗动作根据资源路径约定加载。地图道具只参与渲染，不改变通行、剧情、数值或遭遇点。

## 离线重建

在项目根目录执行以下命令。空项目只运行图集工具，游戏自测仍从正式项目通过场景启动。重建会覆盖本套 PNG、SpriteFrames 和对应的清册条目。再次生成 AI 原画的构图可能不同，使用已保存的原稿可复现切图。换原稿后应先检查 `tools/art/windbell/layout.json` 的裁切边界、双眼坐标和武器留白。

```bash
scratch="$(mktemp -d)"
printf 'config_version=5\n' > "$scratch/project.godot"
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/bake.gd" -- "$PWD" "$PWD/docs/windbell/lpc"
python3 tools/art/windbell/frames.py
godot --headless --path "$scratch" --script "$PWD/tools/art/windbell/proof.gd" -- "$PWD"
./tools/check.sh
```
