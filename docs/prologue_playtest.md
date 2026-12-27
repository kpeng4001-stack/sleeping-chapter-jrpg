# 从旧桥到第一次署名

[验收路线](acceptance.md) · [操作与实机图](ui_ux_spec.md) · [回放脚本](../tests/integration/prologue.gd) · [混音检查](audio.md#序章有声回放记录)

Godot 4.8 图形模式，分别以空存档启动。回放向正常游戏场景发送方向键、交互和菜单输入，按碰撞寻路。两趟都在标题演出后确认，重新打开手账读[第一条风信](ui/proof/report.png)，核对关口自动档、九张夹页和 Lv.4。

| 路线 | 存档计时 | 次晨起的对白 | 双史莱姆 | 守卫 |
| --- | ---: | ---: | ---: | --- |
| 童年领路、前夜、绿野主路 | 420.37 秒 | 50 页，1429 字符 | 2 轮 | 3 轮获胜 |
| 跳过序幕、牧场、暗格、存读档、战败重试 | 464.47 秒 | 58 页，1670 字符 | 2 轮 | 防御 11 轮全灭，再战 3 轮获胜 |

计时取末尾日志的 `game`，包含翻阅手账，排除存档菜单停留和读档回退掉的时间。加速渲染下的日志行首是墙钟时间。次晨起每页按每秒 7 字符加 0.45 秒、至少 1.6 秒模拟阅读，同一句下连续填格、落墨只计一页。两条路线都知道解法，战斗有随机性。10～15 分钟的首玩目标仍待新玩家盲测。

## 操作与恢复

- 童年回头找父亲，[接上油纸](ui/proof/oilpaper.png)后向上、向右描线，追到门口涂黄窗。跳过路线从敲门开始，苏醒后三张序幕纸页仍可读。
- 支路从路标南下，先问托夫和莉娜，再回驿道。主线目标不动。牧场四场战斗和两个结局另有[专项测试](../tests/integration/test_chimes.gd)。
- 放桥后在右盘旁通过菜单保存至手动槽 01，走到壁画再读回。核对位置、开关、背包和手记。战败通过连续选择防御触发，镇上石井复活扣 10 G，无胜利经验，保留守车进度。步行返回遗迹过桥直接重战。
- 战后在[旧图](ui/proof/bridge_survey.png)上选风车湾，松手后[保留旧线](ui/proof/bridge_inked.png)。交印后北上，翻纸条、选红烟堡和井口食堂，[两人署名](ui/proof/passbook.png)，等[标题](ui/proof/band_title.png)与两声轻响。胜利未交印、未署名和已署名档的恢复另见[战斗流程](../tests/integration/test_battle_flow.gd)和[存档测试](../tests/integration/test_saves.gd)。

## 测绘师的暗格

`--survey-ruin` 在左盘转两次后向西，打开[石板近景](ui/proof/ruin_plate.png)，选菱形钉。交印后鹰嘴分规仍由莱恩佩戴，护目镜在包内。普通路线不碰暗格，断言未开格且没有分规。错选、退出和署名后折返见[验收路线](acceptance.md)。

## 复现

在项目根目录运行。截图写到各自新建的临时目录，游戏记录使用独立的 `user://walk_*` 目录。

```bash
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn -- --skip-prelude --meadow --survey-ruin --reload --retry
godot --headless --fixed-fps 60 res://tests/integration/prologue.tscn -- --quick --skip-prelude --meadow --survey-ruin --reload --retry
```

各参数可独立使用。`--quick` 跳过阅读等待和截图，保留战斗、必要演出和操作。确认退出码为 0、日志有 `END` 且无错误。
