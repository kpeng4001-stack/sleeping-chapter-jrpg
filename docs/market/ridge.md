# 旧风车岭 · 古代风道遗迹

[遗迹实机图](gallery.html#ridge) · [南庭入口](gallery.html#ridge/entry.png) · [落桥后](gallery.html#ridge/cross.png) · [北岸剧情站位](gallery.html#ridge/scene.png)

[旧风车岭两岸全图](gallery.html#ridge/full.png)

## 玩家路线

从南阶进场。暖灯夹住驿道出口，石碑可从两侧绕行。两条嵌铜线从风盘通向桥头青火，断桥两端的阶梯相向。西侧[断柱旁的红色尖头指向刻线石板](gallery.html#ridge/marks.png)。靠近调查可看清刻线。东侧干草露出铜扣，左盘转向东后可见[宝箱](gallery.html#ridge/east.png)。两边都可以稍后回来。石板以西有发条鸮，干草堆以东有麦穗松鼠。走石铺路可绕过它们，若想补给或收录见闻，可在草地上迎战。

过河后，双鹰石栏让出中央通路。[北岸罗盘](gallery.html#ridge/north.png)东侧是守卫，西侧在剧情中停放两车面粉。取得青风之印后，沿桥南返即可去关口。想找地窖可以回看南庭石碑，或直接向北推开双翼之间的铜门。解谜方向与奖励见[序章地区说明](../regions/00_greenfield.md)。

## 回风地窖

守卫战前可以先去[牧场南侧找麦穗野猪](gallery.html#ridge/tusks.png)。交印后，从北岸铜门下到地窖，在入口左侧喝麦汤能恢复全队 HP、SP。沿两侧的铜线走，白天首次到访时西边是野猪和松鼠，东边是发条鸮和野猪。刷新后队伍会变，夜里还可能遇到月纹蛾。绕回中庭可挑战发条狮。

白天初遇时，西南的咬钥箱跟着伞帽邮差和月纹蛾，东南的月纹蛾给发条鸮助威。这两队不计入星铃兔进度。每在东西两翼和中庭合计打赢三场巡逻战，北厅的星盘就会出现一只星铃兔。可以重复挑战同一队，战败、撤退或存读档都保留进度。击败兔子后重新计数。各战奖励见[练级与掉落](../balance_and_formulas.md)。

[星铃兔出现后的地窖全图](gallery.html#ridge/cellar.png)

[地窖绘制脚本](../../tools/art/market/plaza/cellar.py)从房间碰撞格读取墙体。改动地形后在仓库根目录运行 `python3 -B tools/art/market/plaza/cellar.py` 重绘铺地与墙体。

## 美术与实现

- 沿用麦穗镇的 32 像素图块、草地和四帧水面。塔身与柱头以暖白石和铜绿为主，金色羽翼用于风道设施。塔轮转动，旗帜、芒草和水草随风摆动。两色桥灯只标明位置，能否通行以桥面出现为准。
- [房间数据](../../data/regions/greenfield/rooms.json)控制两岸轮廓、遮挡、碰撞和灯光。地面画布为 832×704，河面镂空。桥面单独绘制，由存档开关控制。中央 4×3 格的过河碰撞、入口、两盘和守卫坐标不变。西侧石板画面上移 10 像素，触发区和碰撞保持原坐标。
- 石构原画（`ridge_masonry.png`）和机关原画（`ridge_relics.png`）由内置 ImageGen 生成。[提示词与参考图](prompts.json)及[裁切表](../../tools/art/market/ridge.json)对应 24 件精灵，另有[程序绘制的铺地、桥面和风帆](../../tools/art/market/plaza/ridge.py)。[运行时目录](../../assets/sprites/market/ridge/)只放成品与导入文件。
- [静态测试](../../tools/tests/test_ridge.py)核对桥面覆盖、地面锚点、盘面尺寸与开关贴图。[实机测试](../../tests/integration/test_battle_flow.gd)用角色碰撞体从南阶扫过东西两支路、石碑两侧和鹰像旁的返程。[序章回放](../prologue_playtest.md)覆盖跳过暗格和领取分规两种情况。

改动原画或地面后，在项目根目录按需重建。日常游玩无需重建。

```bash
bake_root="$(mktemp -d)"
printf 'config_version=5\n' > "$bake_root/project.godot"
godot --headless --path "$bake_root" --script "$PWD/tools/art/market/guild.gd" -- "$PWD" ridge
python3 -B tools/art/market/plaza/ridge.py
./tools/check.sh
```
