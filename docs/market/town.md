# 麦穗镇街景与小物件

[切换同机位前后对照](town.html) · [莱恩家与风铃驿站](houses.md) · [六间商铺](guild.md) · [街景改造时的导览](proof/town/guide.png) · [当前导览](proof/family/market.png) · [广场制作基准](plaza.md) · [返回商街](README.md)

![蓝色信箱的两版实机画面局部](proof/town/mailbox-comparison.png)

## 验收路线

机位来自 Godot 4.8 主场景。原图 1080×960，坐标为玩家脚下的逻辑像素。除夜景外，截图均在镇内时间上午十点录制。两组用同一位置和朝向，风吹、云影、人物巡游与风车的瞬时位置可能不同。

| 地点 | 机位 | 对照 | 观察重点 |
| --- | --- | --- | --- |
| 莱恩家 | 288, 286 | [前](proof/town/before_home.png) · [后](proof/town/home.png) | 出门右手边能认出蓝箱红旗。[站到箱前](proof/town/read.png)仍可按 Z 调查 |
| 北街 | 440, 300 | [前](proof/town/before_mail.png) · [后](proof/town/mail.png) | 沿浅色石道去告示板，检查树冠、台阶与邮差巡游 |
| 告示板 | 730, 343 | [前](proof/town/before_north.png) · [后](proof/town/north.png) | 纸张、钉子、火漆与彩旗立柱 |
| 风车与腌菜缸 | 1220, 348 | [前](proof/town/before_windmill.png) · [后](proof/town/windmill.png) | 叶片绕轮毂旋转，缸上的圆盘可辨认 |
| 取印后回镇 | 1204, 320 | [前](proof/town/before_pan.png) · [后](proof/town/pan.png) | 缸盖换成旧平底锅，保留同一缸身 |
| 东门 | 1250, 624 | [前](proof/town/before_east.png) · [后](proof/town/east.png) | 麦田边缘清楚，草堆上保留人形坑和白色一角 |
| 驿站河岸 | 352, 656 | [前](proof/town/before_bridge.png) · [后](proof/town/bridge.png) | 桥面与南北通道重合，河岸有芦苇和睡莲，过桥可沿路前往面包坊 |
| 手艺街 | 742, 1710 | [前](proof/town/before_south.png) · [后](proof/town/south.png) | 路面镶边、南端树林和座椅留出通道 |
| 入夜 20:50 | 352, 656 | [前](proof/town/before_night.png) · [后](proof/town/night.png) | 桥与岸线在低照度下仍可分辨 |

## 复用与维护

- [房间数据](../../data/rooms.json)中的 `room_wheat_town` 使用[专用 TileSet](../../assets/tilesets/wheat_town.tres)。原有墙层控制通行。地面图例中的 `n a s t` 表示北、东、南、西路沿，`z x c k` 表示东北、东南、西南、西北转角。修路时一起查看 `guide.roads` 与实机拼接。
- 河岸、睡莲和水面由墙层的 32×32 四帧动画绘制。导览从地面读取 `~` 作为水面，`b` 作为可走的桥。木桥装饰在背层，桥下六格不设墙。改河道时一起核对两层与桥的位置。
- 树干、灯柱和长椅沿用原有碰撞矩形。草地底色、路沿用图块，麦穗、芦苇、花丛和树冠分层绘制。邮筒等交互物沿用[原有交互 ID](../../data/interactables.json)，更换画布时一起检查脚底和提示图标。
- 小物件先在正常游戏窗口下观察轮廓和功能，再放大检查高光、边缘、落地阴影。邮箱用投信口和信封说明用途，路牌用箭头指路，剧情道具需要检查状态切换前后两张图。
- 运行 `python3 -B tools/art/market/plaza/landscape.py` 可用 Pillow 从[绘制脚本](../../tools/art/market/plaza/landscape.py)重建 26 张场景 PNG、图块集 PNG 和 TileSet。游戏不依赖 Python。提交时保留对应导入文件，尺寸见[清单](../../data/asset_manifest.json)。
- `./tools/check.sh` 覆盖图集、导览、河岸阻挡、过桥、邮箱交互、腌菜缸状态及居民巡游。对照页保留升级时的截图，后续变化需重新采集。
