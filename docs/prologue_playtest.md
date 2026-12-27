# 从旧桥到第一次署名

[验收路线](acceptance.md) · [操作与实机回放](ui_ux_spec.md) · [回放脚本](../tests/integration/prologue.gd) · [混音检查](audio.md#序章有声回放记录)

Godot 4.8 图形模式，分别以空存档启动。回放向正常游戏场景发送方向键、交互和菜单输入，按碰撞寻路。三趟都从阁楼独自查罗盘、收退信，到井边碰面、送早饭、回井边答应拦车，最后在关口标题演出后确认，重新打开手账读第一条风信，核对关口自动档、九张夹页、两人均为 Lv.4 且各有 4 技艺点。

下表以新录的绿野主路为计时样本。两条支路核对操作、结算和存档恢复，复测时以各自的 `END` 行为准。

| 路线 | 存档计时 | 次晨起的对白 | 双史莱姆 | 守卫 |
| --- | ---: | ---: | ---: | --- |
| 童年领路、流星之夜、沿驿道北侧绕行 | 见回放日志 | 同主路 | 绕过 | 3 轮获胜 |
| 童年领路、流星之夜、绿野主路 | 643.00 秒 | 91 页，2203 字符 | 2 轮 | 3 轮获胜 |
| 跳过序幕、牧场、暗格、存读档、战败重试 | 见回放日志 | 额外包含牧场和重试 | 2 轮 | 防御 12 轮全灭，再战 3 轮获胜 |

计时含标题确认后的序幕，取末尾日志的 `game`，包含翻阅手账，排除存档菜单停留和读档回退掉的时间。加速渲染下的日志行首是墙钟时间。次晨起每页按每秒 7 字符加 0.45 秒、至少 1.6 秒模拟阅读，同一句下连续填格、落墨只计一页。三条路线都预先知道解法，战斗有随机性。10～15 分钟的首玩目标仍待新玩家盲测。

## 操作与恢复

- 童年回头找父亲，接上油纸后向上、向右描线，追到门口涂黄窗。跳过路线从阁楼听见信箱盖响开始，苏醒后三张序幕纸页仍可读。
- 加 `--avoid-slimes` 后，从路标旁贴着北侧麦田走，绕过两只史莱姆再去界碑。关口自动档应有 130 G、45 战斗 EXP，两人各累计 167 EXP。若打过双史莱姆，改为 162 G、73 战斗 EXP，两人各累计 195 EXP。两条路线都可加 `--retry`，扣除 10 G 后经验不变。
- 支路从路标南下，先问托夫和莉娜，再回驿道。主线目标不动。牧场四场战斗和两个结局另有[专项测试](../tests/integration/test_chimes.gd)。
- 放桥后在右盘旁通过菜单保存至手动槽 01，走到壁画再读回。核对位置、开关、背包和手记。战败通过连续选择防御触发，镇上石井复活扣 10 G，无胜利经验，保留守车进度。步行返回遗迹过桥直接重战。
- 战后在旧图上选风车湾，松手后保留旧线。交印后北上，翻纸条、选红烟堡和井口食堂，两人署名，等标题与两声轻响。胜利未交印、未署名和已署名档的恢复另见[战斗流程](../tests/integration/test_battle_flow.gd)和[存档测试](../tests/integration/test_saves.gd)。

## 测绘师的暗格

`--survey-ruin` 在左盘转两次后向西，打开石板近景，选菱形钉。交印后鹰嘴分规仍由莱恩佩戴，护目镜在包内。普通路线不碰暗格，断言未开格且没有分规。错选、退出和署名后折返见[验收路线](acceptance.md)。

## 复现

在项目根目录运行。截图写到各自新建的临时目录，游戏记录使用独立的 `user://tests_<进程号>_<时间戳>/` 目录。结束或提前退出时清理本次测试数据。

```bash
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn -- --avoid-slimes
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn -- --skip-prelude --meadow --survey-ruin --reload --retry
godot --headless --fixed-fps 60 res://tests/integration/prologue.tscn -- --quick --skip-prelude --meadow --survey-ruin --reload --retry
```

各参数可独立使用。`--quick` 跳过阅读等待和截图，保留战斗、必要演出和操作。图形回放用 `--disable-render-loop` 替代 `--disable-vsync` 可验证截图补绘。两帧之间没有绘制时，回放主动渲染一次再取图。写入失败会报告路径。检查退出码为 0，日志有 `rewards` 和 `END` 且无报错。
