# 从旧桥到第一次署名

[验收路线](acceptance.md) · [操作与实机回放](ui_ux_spec.md) · [回放脚本](../tests/integration/prologue.gd) · [混音检查](audio.md#序章有声回放记录)

Godot 4.8 图形模式，分别以空存档启动。回放向正常游戏场景发送方向键、交互和菜单输入，按碰撞寻路。全流程覆盖黄窗惊梦、阁楼四处互动（推窗描字、苍环地图点读、《永春之祸》插画残卷、旧罗盘勘察）、客厅三处物件、麦穗镇蓝信箱遇乔、石井早饭希尔达提前入队、东北院勘察青风之印并直出东门、驿道与旧风车岭双盘放桥及守卫战、原图补绘新桥、回麦穗镇完成十二斤半借印与红烟堡急单，最后赴西境关口署名并重新打开手账读第一条风信，核对关口自动档、九张夹页、两人均为 Lv.4 且各有 4 技艺点。

下表以绿野主路为回归样本。两条支路核对操作、结算和存档恢复，复测时以各自的 `END` 行为准。

| 路线 | 存档计时 | 次晨起的对白 | 双史莱姆 | 守卫 |
| --- | ---: | ---: | ---: | --- |
| 黄窗惊梦、绕行驿道北侧 | 见回放日志 | 同主路 | 绕过 | 3 轮获胜 |
| 黄窗惊梦、绿野主路 | 见回放日志 | 107 页，2451 字符 | 2 轮 | 3 轮获胜 |
| 跳过序幕、牧场、暗格、存读档、战败重试 | 见回放日志 | 115 页，2680 字符 | 2 轮 | 防御 12 轮全灭，再战 3 轮获胜 |

计时含标题确认后的序幕，取末尾日志的 `game`，包含翻阅手账，排除存档菜单停留和读档回退掉的时间。加速渲染下的日志行首是墙钟时间。次晨起每页按每秒 7 字符加 0.45 秒、至少 1.6 秒模拟阅读，同一句下连续填格、落墨只计一页。三条路线都预先知道解法，战斗有随机性。10～15 分钟的首玩目标仍待新玩家盲测。

## 操作与恢复

- 黄窗惊梦点亮二楼黄窗后由青白强光切入阁楼；跳过路线直接落入 08:00 阁楼苏醒，三张序幕纸页仍可读。
- 阁楼完成木窗、草图、残卷与罗盘互动后下楼查看客厅三处物件，出门在蓝信箱遇乔并选答，石井早饭选答后希尔达立即入队，再赴东北院老巴叔腌菜缸直出东门。
- 加 `--avoid-slimes` 后，沿长椅下方、史莱姆北侧的通道往东走。重试时再走一次。补绘后沿同一条路往西回镇，借印后从长椅下方走到北阶出关。每次绕行都核对没有入战、战斗经验不变、双史莱姆仍在。关口自动档应有 130 G、45 战斗 EXP，两人各累计 167 EXP。若打过双史莱姆，改为 162 G、73 战斗 EXP，两人各累计 195 EXP。两条路线都可加 `--retry`，扣除 10 G 后经验不变。
- 支路从路标南下，先问托夫和莉娜，再回驿道。主线目标不动。牧场四场战斗和两个结局另有[专项测试](../tests/integration/test_chimes.gd)。
- 放桥后在右盘旁通过菜单保存至手动槽 01，走到壁画再读回。核对位置、开关、背包和手记。战败通过连续选择防御触发，镇上石井复活扣 10 G，无胜利经验，保留守车进度。步行返回遗迹过桥直接重战。
- 战后在旧图上选风车湾补绘新桥（写入 `flag_bridge_redrawn`），松手后保留旧线，返回麦穗镇触发老巴叔院子十二斤半借印与红烟堡急单（写入 `flag_prologue_seal_obtained`）。整备后北上西境关口，翻纸条、选红烟堡和井口食堂，两人署名，等标题与两声轻响。胜利未改图、未交印、未署名和已署名档的恢复另见[战斗流程](../tests/integration/test_battle_flow.gd)和[存档测试](../tests/integration/test_saves.gd)。

## 测绘师的暗格

`--survey-ruin` 在左盘转两次后向西，打开石板近景，选菱形钉。交印后鹰嘴分规仍由莱恩佩戴，护目镜在包内。普通路线不碰暗格，断言未开格且没有分规。错选、退出和署名后折返见[验收路线](acceptance.md)。

## 复现

在项目根目录运行。截图写到各自新建的临时目录，游戏记录使用独立的 `user://tests_<进程号>_<时间戳>/` 目录。结束或提前退出时清理本次测试数据。

```bash
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn -- --avoid-slimes
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn
WALK_OUT=$(mktemp -d) godot --disable-vsync --fixed-fps 60 --audio-driver Dummy res://tests/integration/prologue.tscn -- --skip-prelude --meadow --survey-ruin --reload --retry
godot --headless --fixed-fps 60 res://tests/integration/prologue.tscn -- --quick --avoid-slimes
godot --headless --fixed-fps 30 res://tests/integration/prologue.tscn -- --quick --avoid-slimes --retry
godot --headless --fixed-fps 60 res://tests/integration/prologue.tscn -- --quick --skip-prelude --meadow --survey-ruin --reload --retry
```

各参数可独立使用。`--quick` 跳过阅读等待和截图，保留战斗、必要演出和操作。图形回放用 `--disable-render-loop` 替代 `--disable-vsync` 可验证截图补绘。两帧之间没有绘制时，回放主动渲染一次再取图。写入失败会报告路径。检查退出码为 0，日志有 `rewards` 和 `END` 且无报错。
