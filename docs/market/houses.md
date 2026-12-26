# 莱恩家与风铃驿站

[切换八组实机对照](town.html#interiors) · [单看四间房的家具重排](town.html#furniture) · [回到商街](README.md) · [原画与提示词](prompts.json)

同一版本的 Godot 4.8 主场景，固定时间和玩家朝向，分别载入改动前后的地图配置。点击下表可看 1080×960 原图。坐标取角色脚下的逻辑像素。白天为上午十点，夜景为晚上八点五十分。户外风车、云影和行人会随渲染时刻略有变化。

| 位置 | 升级前 | 升级后 | 验收重点 |
| --- | --- | --- | --- |
| 莱恩家 288,286 | [门前](proof/houses/before_home.png) | [门前](proof/houses/home.png) | 红瓦、大圆窗、罗盘与右手边的蓝色信箱。门口可通行 |
| 一楼客厅 288,356 | [客厅](proof/houses/before_living.png) | [客厅](proof/houses/living.png) | 西边餐厨区可调查早饭篮。北窗下是制图桌与地球仪，东南角有书架、座椅和阅读灯 |
| 二楼阁楼 288,256 | [卧室](proof/houses/before_attic.png) | [卧室](proof/houses/attic.png) | 由床头罗盘到墙上地图和书桌，南侧箭头指向下楼处 |
| 莱恩家夜景 288,286 | [入夜](proof/houses/before_night_home.png) | [入夜](proof/houses/night_home.png) | 圆窗、楼下窗和门灯对齐，门边仍能认出信箱 |
| 风铃驿站 248,574 | [门前](proof/houses/before_inn.png) | [门前](proof/houses/inn.png) | 蓝瓦、麦酒招牌、檐下风铃，二楼双窗对应两间客房 |
| 一楼大堂 288,356 | [大堂](proof/houses/before_lobby.png) | [大堂](proof/houses/lobby.png) | 莫德在柜台后露出上半身，备餐区左查账簿，右查铁灶 |
| 二楼客房 288,350 | [客房](proof/houses/before_guestroom.png) | [客房](proof/houses/guestroom.png) | 西蓝东红，两张床均可休整。隔断下方两个开口均可进入 |
| 风铃驿站夜景 248,574 | [入夜](proof/houses/before_night_inn.png) | [入夜](proof/houses/night_inn.png) | 上下两层窗光与入口分开，石路通向河桥 |

## 摆放与通行

- [客厅初版](proof/houses/first_living.png)将座椅和书柜分散在餐桌两侧。现在从南门进屋可直达中间走道。西侧从早饭篮到餐桌，东南角三件家具围成阅读区，楼梯前留出转身空间。
- [阁楼初版](proof/houses/first_attic.png)的书桌孤立在右墙中段。现在书桌紧邻北侧书架，床头有罗盘，衣柜和行李靠近楼梯。七件调查物均须能从出生点步行接近。
- [大堂初版](proof/houses/first_lobby.png)两桌一高一低。现在餐桌位于同一排，桌后留出从备餐区横穿到楼梯的通道。餐桌边仍能遇见卢。
- [客房初版](proof/houses/first_guestroom.png)两张床向西偏，东侧空间较空。现在以房间中线分隔，窗户、床和地毯居中，床头灯朝内，衣柜靠外。床体阻挡走入，床尾仍能发起休整。

## 复用与维护

- 两栋外观各用 240×240 画布。门与原传送点水平居中，沿用脚底排序和底座碰撞。夜间按门和每扇窗的位置配置局部光。
- 地图结构、通行和碰撞仍由原房间配置与 TileMapLayer 控制。每层的第一项背饰承载墙裙、地板、地毯和接触阴影。[木作脚本](../../tools/art/market/plaza/joinery.py) 从房间配置读取家具位置和碰撞宽度。移动家具后重新生成地板，阴影会跟随家具。改变分区还需检查地毯、灯位和门口的对齐。
- 可调查家具通过 [interactables.json](../../data/interactables.json) 指定贴图。摆位、指示标偏移、楼梯、隔断和灯位见 [rooms.json](../../data/rooms.json)。楼梯木牌仅给两处上楼文字衬底，文字沿用传送点配置。
- 五张透明原画由内置 ImageGen 生成，保存在 [source](source/)。按 [图集分格与尺寸](../../tools/art/market/houses.json) 的顺序从左到右逐行裁切。外观两张，家具和细节三组各九张。另有九张程序绘制的墙地、隔断、楼梯和木牌。游戏只读取 [38 张成品](../../assets/sprites/market/houses/)。

## 重建

只有修改原画、图集或木作时才需重建。在项目根目录操作，独立空项目只用于离线图集裁切，运行时测试仍由正式项目执行。

```bash
bake_root="$(mktemp -d)"
printf 'config_version=5\n' > "$bake_root/project.godot"
godot --headless --path "$bake_root" --script "$PWD/tools/art/market/houses.gd" -- "$PWD"
python3 -B tools/art/market/plaza/joinery.py
godot --headless --import --quit
./tools/check.sh
```

[资源测试](../../tools/tests/test_market.py)检查门面和入口对齐、各层画布尺寸与调查物件用图。[实机逻辑测试](../../tests/integration/test_market.gd)覆盖上下楼、调查、回看修灶往事和两张床的休整。
