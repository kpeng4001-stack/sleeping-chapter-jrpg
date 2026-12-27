# 麦穗镇 · 街坊人家

在麦穗镇室外按 **M**，再按 **←** 打开街坊人家。地图编号对应本页住址。按 **→** 回到镇内导览，再按一次查看居民行踪。门前朝上按 **Z / Enter** 可读见闻，接待中的四户还会告诉你谁在家。走近门口继续向上即可进屋，南门原路返回。拜访不收钱，也不影响主线进度。

[早上看开门时间](gallery.html#family/closed.png) · [夜间找住家](gallery.html#family/home.png) · [查居民行踪](gallery.html#family/roster.png) · [查店铺营业时间](gallery.html#family/market.png)

## 哪家现在能去

同一户至少一位成员处于室内接待时段才开门，结束时刻不含在内。**19:15 至 21:50 前**四家都能进，20:40 至 21:00 前最热闹，实际到访顺序可按脚程调整。全部住户休息后，已经进门的玩家可以继续调查和离开。保存后回到室内也能出门。

| 住处与实机图 | 关系和接待时段 | 可以发现什么 |
| --- | --- | --- |
| [红邮筒小屋](gallery.html#family/post.png) | 爷爷乔 18:45–22:15，孙女派珀 21:35–22:30 | 分信桌上有一封没写地址的信。[信柜](gallery.html#family/letters.png)最下层有一张旧签条，向巴顿交信后可看到[新回信](gallery.html#family/reply.png) |
| [河湾渔家](gallery.html#family/fisher.png) | 哥哥韦德 14:15–21:15，妹妹奈拉 20:40–21:50 | 北边补网用的绳子和杂货店的糖包有关系。隔断后的旧桨记着两人比身高的秘密 |
| [麦秆小院](gallery.html#family/farm.png) | 姐姐萝文 18:15–21:45，弟弟吉普 19:15–21:40，父亲伯特 20:35–22:00 | 秤盘底下藏着少掉的两只苹果的去向，门边的三双泥靴透露了谁去收菜 |
| [蓝雀小屋](gallery.html#family/bird.png) | 母亲伊里丝 06:45–08:20、19:15–22:15，女儿朵莉 07:00–08:20、19:35–21:00 | 窗边针线台和隔断后的[玩具架](gallery.html#family/toy.png)分别讲了那只布鸟缺一片翅膀和补好后的故事 |

家中交谈使用当班短对白，不推进街上的首次调查次数。乔仍在 06:00–18:30 接信，巴顿在 07:00–20:30 收信。摊主和店员在家时不交易。客床休整仍在风铃驿站二楼。

## 门前的街坊

| 住处 | 谁住在这里 | 门前活动 |
| --- | --- | --- |
| 小钟人家 | 哥哥巴顿和弟弟老巴叔 | 20:10 收晒架，20:40 哥哥来递盐 |
| 绣球花舍 | 紫罗把东边的房间租给索伦 | 19:10 浇花，22:05 记夜露 |
| 薄荷人家 | 奥里独居 | 21:10 采薄荷 |
| 炉边人家 | 表兄布兰和表弟塔里克 | 19:10 码柴，23:05 收炭 |
| 紫藤小院 | 贝丝独居 | 17:40 收窗纱 |
| 奶罐人家 | 罗兰驻镇期间借宿 | 沿用守夜、巡逻和剧情离镇安排 |
| 风铃驿站 | 莫德经营，卢是住客 | 保留全天服务和旅客原有班次 |

上述六处民宅只开放门前。驿站沿用已有两层。室内开放的是接待和生活区域，卧室不在可玩范围。室内外班次到点切换，行走发生在当前活动区，不模拟全镇逐步通勤。夜间休息的居民离开场景。

## 制作和回归

- [住所、亲属与时段](../../data/town_life.json)统一供地图、门口、房间和导览使用。[数据回归](../../tools/tests/test_town_life.py)检查成员、出入口与商人工作地点。[出入户和家具](../../tests/integration/test_market.gd)、[昼夜和巡游](../../tests/integration/test_town_life.gd)使用主场景运行。
- 内置 ImageGen 制作透明原图（`family_keepsakes.png`）。[提示词及风格参考](prompts.json)见 `family_keepsakes`。[分格文件](../../tools/art/market/family.json)用于裁切十二件物品。四张地面依照碰撞底座烘焙阴影，窗景随时间调色，炉火使用局部光。移动家具后重建地面。
- [游戏成品](../../assets/sprites/market/family/)共十六张。游戏不读取原图。以下命令在项目根目录执行，独立空项目只用于裁切素材。

```bash
bake_root=$(mktemp -d)
printf 'config_version=5\n' > "$bake_root/project.godot"
godot --headless --path "$bake_root" --script "$PWD/tools/art/market/guild.gd" -- "$PWD" family
python3 -B tools/art/market/plaza/family.py
./tools/check.sh
```
