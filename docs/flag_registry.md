# 《风信旅团》全局剧情开关注册表（Flag Registry）

> **定位**：全作所有 `flag_*` 布尔开关与阶段变量的**唯一登记处**，杜绝跨章节拼错开关名、重复占用或条件死锁。  
> **检查范围**　M3.4 已接入布尔开关登记与读写检查。
> 1. 所有在 `data/` 或 `scripts/` 中写入或读取的 `flag_*` 必须登记于本表（或后续机器可读注册表）。
> 2. 标记为 `main_gate`（主线门控）的开关，**必须同时存在至少 1 个写入点与 1 个读取点**，防止“写了没人读”或“读了永远没法置真”的软锁。

---

## 一、命名与分类规范

- **统一前缀**：`flag_<scope>_<event>`（全小写 `snake_case`）。
- **四类用途标签**：
  - `main_gate`：主线流程推进门控（必查读写闭环）。
  - `side_quest`：支线任务（如老邮差乔六封信）状态节点。
  - `world_state`：改变场景物件外观或全镇 NPC 台词的世界状态开关。
  - `telemetry`：成就/统计/彩蛋记录（允许仅写入，供二周目/图鉴统计或未来条件引用）。

---

## 二、已开放地域的开关表

### 2.1 已实装开关（当前 `data/` 与 `scripts/` 真实存在）

| Flag 名称 | 分类 | 写入点（Writer） | 读取点（Reader） | 业务含义 |
| :--- | :---: | :--- | :--- | :--- |
| `flag_prologue_wakeup_done` | `main_gate` | `dialogues.json::dlg_prologue_wakeup` | `scripts/main.gd::_wake` | 序章阁楼苏醒开场演出已播放（防切回小屋重复播放） |
| `flag_wheat_town_intro_done` | `main_gate` | `dialogues.json::dlg_wheat_town_intro` | `scripts/main.gd::_resume_room_story` | 首次踏入麦穗镇广场引导对话已播放 |
| `flag_seen_pickle_seal` | `main_gate` | `interactables.json::pickle_jar_01` (default[0]) | `rooms.json::portal_to_windbell_road` 的 `requires_flag`、罗兰离镇 | 井边希尔达入队后，两人在老巴叔院子勘察青风之印并听见东门路钟，东口放行，尚未借得青风之印 |
| `flag_talked_uncle_ba` | `world_state` | `interactables.json::npc_uncle_ba` (分支 0/1) | `dlg_road_guard` 替换罗兰战前台词 | 已任选一个话题，不要求听完两项 |
| `flag_meadow_flock` | `world_state` | `meadow_flock` 胜利结算 | `WorldMap` 与 `npc_lina` | 牧场明雷与对应回访 |
| `flag_meadow_orchard` | `world_state` | `meadow_orchard` 胜利结算 | `WorldMap` 与 `npc_mira` | 牧场明雷与对应回访 |
| `flag_meadow_mail` | `world_state` | `meadow_mail` 胜利结算 | `WorldMap` 与 `npc_finn` | 牧场明雷与对应回访 |
| `flag_meadow_nest` | `world_state` | `meadow_nest` 胜利结算 | `WorldMap` 与 `npc_tov` | 牧场明雷与对应回访 |
| `flag_meadow_lina` | `side_quest` | `npc_lina` 战后交谈 | 本人回访与 `npc_tov` | 第七声铃证词 |
| `flag_meadow_mira` | `side_quest` | `npc_mira` 战后交谈 | 本人回访与 `npc_tov` | 第七声铃证词 |
| `flag_meadow_finn` | `side_quest` | `npc_finn` 战后交谈 | 本人回访与 `npc_tov` | 第七声铃证词 |
| `flag_meadow_home` | `side_quest` | `npc_tov` 结尾选择 | `road_signpost_01` | 牧场收尾、路牌变化与队伍 100 EXP |
| `flag_meadow_high` | `side_quest` | `npc_tov` 结尾选择 | 托夫、莉娜、米拉、芬恩的回访 | 高挂铜铃 |
| `flag_meadow_low` | `side_quest` | `npc_tov` 结尾选择 | 托夫、莉娜、米拉、芬恩的回访 | 系在扶手 |
| `flag_road_slimes_defeated` | `world_state` | `windbell_slimes` 胜利结算 | `WorldMap` 明雷生成、`GameState.begin_battle` | 风铃驿道教学战已通关，撤退不写入 |
| `flag_boss_windmill_defeated` | `main_gate` | `windmill_guardian` 胜利结算 | `WorldMap` 明雷生成、`GameState.begin_battle` | 防止重复挑战和领奖，胜利后可恢复补绘新桥演出 |
| `flag_bridge_redrawn` | `main_gate` | `dialogues.json::dlg_redraw_bridge` 结束 | `rooms.json::room_wheat_town.arrival`、`dlg_west_closed`、`GameState._past_guardian` | 已在父亲原图上补绘风车湾新桥，回麦穗镇后触发老巴叔院子交印与红烟堡急单 |
| `flag_prologue_seal_obtained` | `main_gate` | `dlg_borrow_seal` 结束（回麦穗镇触发），同次获得制图师护目镜 | `pickle_jar_01` 换平底锅态、获得可装备的青风之印、西境关口放行、结束新手指引、计入交印经验并开放研习 | 正式获得「青风之印」 |
| `flag_roland_headed_to_ruin` | `main_gate` | `dlg_road_guard` 结束 | 重试战斗、驿道路标、战后首句分支 | 防重复播放，已胜利旧档不要求补写此前置 |
| `flag_ruin_wind_puzzle_solved` | `main_gate` | `room_old_windmill_ruin` 风车风道双转盘机关 | `room_old_windmill_ruin` 石桥通行、守卫准入与战败后保持开启 | 遗迹风力石桥已降下（战败不重置） |
| `flag_prologue_completed` | `main_gate` | `room_west_border_gate` 送别启程演出 | 过路簿签名页、补给箱筷子、送别防重播、全员技艺点 +1 与自动保存 | 序章完结，启程前往赤铜峡谷 |
| `flag_tale_raine_draft` | `side_quest` | `raine_desk` 人物支线 | 手记与下一幕 | 矮一截的地图 · 回麦穗镇阁楼，看看制图桌上的退件 |
| `flag_tale_raine_key` | `side_quest` | `charts_display` 人物支线 | 手记与下一幕 | 矮一截的地图 · 去北辰地图店翻翻旧镇地图 |
| `flag_tale_raine_fish` | `side_quest` | `charts_display` 人物支线 | 后续对白与手记 | 矮一截的地图 · 描下沟盖上的鱼 |
| `flag_tale_raine_ruts` | `side_quest` | `charts_display` 人物支线 | 后续对白与手记 | 矮一截的地图 · 拓下石沿上的车辙 |
| `flag_tale_raine_walk` | `side_quest` | `town_mailbox` 人物支线 | 手记与下一幕 | 矮一截的地图 · 到广场蓝信箱旁，蹲下来认路 |
| `flag_tale_raine_done` | `side_quest` | `raine_desk` 人物支线 | 手记与营火剧场 | 矮一截的地图 · 回阁楼，在制图桌上签好新图 |
| `flag_tale_hilda_wrap` | `side_quest` | `home_kettle` 人物支线 | 手记与下一幕 | 一只手的夜饭 · 去莱恩家一楼翻翻早饭篮 |
| `flag_tale_hilda_fold` | `side_quest` | `supply_display` 人物支线 | 手记与下一幕 | 一只手的夜饭 · 去四季杂货店的旅行货架挑油纸 |
| `flag_tale_hilda_tab` | `side_quest` | `supply_display` 人物支线 | 后续对白与手记 | 一只手的夜饭 · 厚纸折个能勾住的耳朵 |
| `flag_tale_hilda_seam` | `side_quest` | `supply_display` 人物支线 | 后续对白与手记 | 一只手的夜饭 · 薄纸侧面压一道撕口 |
| `flag_tale_hilda_cuff` | `side_quest` | `tailor_display` 人物支线 | 手记与下一幕 | 一只手的夜饭 · 去蓝线裁缝铺看看试衣架上的口袋 |
| `flag_tale_hilda_done` | `side_quest` | `home_kettle` 人物支线 | 手记与营火剧场 | 一只手的夜饭 · 回莱恩家一楼，把夜饭放进早饭篮 |
| `flag_ruin_hay_cleared` | `world_state` | 左风盘向东 | `ruin_badge_chest` 外观及可用性 | 干草吹散后不再遮住铜扣箱 |
| `flag_ruin_dividers_found` | `side_quest` | `ruin_survey_plate` 双线交点选对菱形钉 | 石板外观与回访 | 鹰嘴分规只发一次，独立于风盘、草堆与放桥 |
| `flag_ruin_badge_taken` | `side_quest` | 铜扣箱发放旧风车铜徽 | 铜扣箱回访 | 仅发放一次 |
| `flag_bench_day` | `side_quest` | 广场长椅白天调查 | 广场长椅白天回访 | 收下小姑娘的苹果，只触发一次 |
| `flag_bench_night` | `side_quest` | 广场长椅夜间调查 | 广场长椅夜间回访 | 收下夜信使的铁砂，只触发一次 |
| `flag_found_bed_coins` | `telemetry` | `interactables.json::raine_bed` (default[1]) | 统计 / 未来成就 | 已在莱恩床缝里找到私房铜币 `+25 G` |
| `flag_ex_bearing` | `side_quest` | `raine_compass` 任务选项 | 缺耳朵的风车 | 回阁楼查看父亲的罗盘 |
| `flag_ex_skyline` | `side_quest` | `town_windmill` 任务选项 | 缺耳朵的风车 | 到麦穗镇旧风车校准朝向 |
| `flag_ex_bearing_back` | `side_quest` | `road_stone_pillar` 任务选项 | 缺耳朵的风车 | 寻找风铃驿道倾斜的风纹界碑 |
| `flag_ex_return` | `side_quest` | `raine_window` 任务选项 | 缺耳朵的风车 | 回阁楼，在木窗边补全归途 |
| `flag_ex_supper` | `side_quest` | `inn_stove_01` 任务选项 | 第七只碗 | 去风铃驿站一楼查看大铁灶 |
| `flag_ex_banquet` | `side_quest` | `bakery_display` 任务选项 | 第七只碗 | 到金穗面包坊查看砖砌烤炉 |
| `flag_ex_rope` | `side_quest` | `town_well` 任务选项 | 第七只碗 | 到麦穗镇广场古井试提绳 |
| `flag_ex_bulwark` | `side_quest` | `forge_display` 任务选项 | 第七只碗 | 在红砧铁匠铺锻炉旁试盾 |
| `flag_compass_inspected` | `world_state` | `interactables.json::raine_compass` (勘察) | `dlg_redraw_bridge` 追加星纹联想 | 已用【勘察】发现父亲罗盘背面星纹『六风归位，星镜自明』 |
| `flag_traded_wind_pickle` | `telemetry` | `interactables.json::pickle_jar_01` (请客) | 统计 / 美食志 | 已用赤铜烤肉串向老巴叔换取清风酸萝卜干 |
| `flag_fed_cat_dough` | `world_state` | `interactables.json::cat_dough` (请客) | `cat_dough` 投喂后不再提示请客 | 已投喂橘猫“面团”烤小鱼并获赠旧铜币 |
| `flag_joe_letter_01_started` | `side_quest` | `interactables.json::npc_postman_joe` (default[0]) | `npc_mayor_barton` 交信分支、`town_mailbox` 茶杯印 | 接取老邮差乔第 1 封信（《防呆指南》书迷来信） |
| `flag_joe_letter_01_done` | `side_quest` | `interactables.json::npc_mayor_barton` (交信分支) | `npc_postman_joe`、`npc_mayor_barton` 后续对话及 `inn_display` 夹页、全员技艺点 +1 | 完成书迷来信（+35 G、暴躁稻草人见闻），回看账簿不再发奖 |
| `flag_returned_roland_kerchief` | `side_quest` | `npc_roland` 归还选项结尾的 `handover` | 罗兰回访及交付去重 | 交印后归还金线手帕，获得两串赤铜烤肉、40 G 和 30 EXP |
| `flag_ch1_arrived` | `main_gate` | dlg_shift_start | 换班房抵达 | 米娅接车 |
| `flag_ch1_boxes` | `main_gate` | canyon_boxes | 酒馆入口 | 核对七只饭盒 |
| `flag_ch1_signal` | `main_gate` | canyon_pot | 支管阀轮 | 听见换班暗号 |
| `flag_ch1_valve` | `main_gate` | canyon_valve | 矿轨入口 | 分工、开阀、领补给 |
| `flag_ch1_track` | `main_gate` | dlg_track | 旧矿轨抵达 | 白瓷面具撬岔 |
| `flag_ch1_brace` | `main_gate` | dlg_brace | 战前独白 | 认出废管 |
| `flag_ch1_giant` | `main_gate` | ember_colossus | 战后补演 | 击败蒸汽巨像 |
| `flag_ch1_seal_obtained` | `main_gate` | dlg_loan | 回访与借出单 | 借得炽风之印 |
| `flag_ch1_completed` | `main_gate` | npc_mia | 人物支线 | 井口散席 |
| `flag_ch2_arrived` | `main_gate` | dlg_frost_arrival | 白雾温泉乡抵达 | 给米娅寄信，遇见诺亚 |
| `flag_ch2_shore` | `main_gate` | frost_shepherd | 蓝门帘下的诺亚 | 牧童与莱恩辨认露草的湖岸 |
| `flag_ch2_grass` | `main_gate` | npc_noah | 温泉乡回访 | 把算草纸翻过来画出新草路 |
| `flag_tale_raine_lift` | `side_quest` | canyon_lift | 手记与后续对白 | 朝上看的街 · 去换班房擦一擦升降台的刻度盘 |
| `flag_tale_raine_toast` | `side_quest` | canyon_rolls | 手记与后续对白 | 朝上看的街 · 去铁砧酒馆翻翻焦面包架 |
| `flag_tale_raine_load` | `side_quest` | canyon_rolls | 手记与后续对白 | 朝上看的街 · 抱着早饭上车 |
| `flag_tale_raine_empty` | `side_quest` | canyon_rolls | 手记与后续对白 | 朝上看的街 · 在三层等空车 |
| `flag_tale_raine_levels` | `side_quest` | canyon_route | 手记与后续对白 | 朝上看的街 · 回换班房，在送货图桌上改图 |
| `flag_tale_hilda_twine` | `side_quest` | canyon_basket | 手记与后续对白 | 这一筐我来系 · 去铁砧酒馆看看夜岗的麦包筐 |
| `flag_tale_hilda_stove` | `side_quest` | canyon_pot | 手记与后续对白 | 这一筐我来系 · 去铁砧酒馆的汤锅旁烤麦包 |
| `flag_tale_hilda_flip` | `side_quest` | canyon_pot | 手记与后续对白 | 这一筐我来系 · 把麦包翻个面，绳头留左边 |
| `flag_tale_hilda_pair` | `side_quest` | canyon_pot | 手记与后续对白 | 这一筐我来系 · 两头都留个小环 |
| `flag_tale_hilda_supper` | `side_quest` | canyon_boxes | 手记与后续对白 | 这一筐我来系 · 把麦包挂到换班房的饭盒架上 |
| `flag_fed_cat_soot` | `world_state` | `red_canyon/interactables.json::cat_soot` (请客) | `cat_soot` 投喂后切换默认对白 | 已用香烤小鱼投喂红烟堡换班房铁灰矿猫并获赠两袋铁砂 |
| `flag_joe_letter_02_started` | `side_quest` | `greenfield/interactables.json::npc_postman_joe` (第一章完结后) | `npc_postman_joe` 与 `tavern_counter` 交信分支 | 接取老邮差乔第 2 封信（《写给铁砧酒馆老板娘的炖菜改良方》） |
| `flag_joe_letter_02_done` | `side_quest` | `red_canyon/interactables.json::tavern_counter` (交信分支) | `npc_postman_joe`、`tavern_counter` 回访及任务页结算 | 完成铁砧酒馆旧信（铁砧辣炖肉 ×2、45 G、旧炖菜方与老制图师见闻） |
| `flag_ch2_abbey` | `main_gate` | `frost_mirror/dialogues.json::dlg_abbey_arrival` | 寒钟修道院抵达与手记 | 踏入寒钟修道院饭堂 |
| `flag_ch2_rulers` | `main_gate` | `frost_mirror/interactables.json::abbey_snow_rulers` | `abbey_sealed_window` 与修道院提示 | 核对北墙十二根测雪木尺 |
| `flag_ch2_window` | `main_gate` | `frost_mirror/interactables.json::abbey_sealed_window` | `abbey_ledger_desk` 与修道院提示 | 撬开第十三扇暗窗取出原册 |
| `flag_ch2_glass_revealed` | `main_gate` | `frost_mirror/interactables.json::abbey_ledger_desk` | 冰晶回廊入口与抵达演出 | 修灶菜单覆上投影玻璃片拆穿假天书 |
| `flag_ch2_zealots` | `main_gate` | `frost_mirror/dialogues.json::dlg_corridor_intercept` | 冰晶回廊抵达与小剧场 | 冰晶回廊截停极风教团并得知塞恩善举 |
| `flag_ch2_steam_west` | `world_state` | `frost_mirror/interactables.json::ice_vent_west` | `ice_mirror_center` 与冰晶回廊提示 | 拧开西侧温泉热汽阀 |
| `flag_ch2_ice_thawed` | `main_gate` | `frost_mirror/interactables.json::ice_mirror_center` | 霜镜祭坛入口与星灵遭遇 | 借星棱镜折热汽融开北面冰门 |
| `flag_ch2_boss_intro` | `main_gate` | `frost_mirror/dialogues.json::dlg_frost_boss_intro` | `frost_sanctum_boss` 开战前置 | 霜镜祭坛寒镜星灵战前演出 |
| `flag_ch2_boss_defeated` | `main_gate` | `frost_sanctum_boss` 胜利结算 | 明雷生成与战后对质续演 | 击停寒镜星灵 |
| `flag_ch2_seal_obtained` | `main_gate` | `frost_mirror/dialogues.json::dlg_frost_august` | 霜镜音乐变奏与手记 | 取出霜风之印并直面奥古斯特 |
| `flag_party_noah_joined` | `main_gate` | `frost_mirror/dialogues.json::dlg_frost_departure` | 诺亚离摊、人物小传与营火剧场 | 诺亚正式加入风信旅团 |
| `flag_ch2_completed` | `main_gate` | `frost_mirror/dialogues.json::dlg_frost_departure` | 第二章完结、任务经验与后续启程 | 划掉奉敕登岛，整备南下佩尔拉港 |
| `flag_joe_letter_03_started` | `side_quest` | `greenfield/interactables.json::npc_postman_joe` | `abbey_refectory_desk` 交信分支 | 接取老邮差乔第 3 封信（《晴空素描》） |
| `flag_joe_letter_03_done` | `side_quest` | `frost_mirror/interactables.json::abbey_refectory_desk` | `npc_postman_joe`、修道院代收桌回访与技艺点 +1 | 完成寒钟修道院旧信（霜纹星饰、60 G、晴空素描见闻） |
| `flag_ch3_arrived` | `main_gate` | `coral_port/dialogues.json::dlg_coral_arrival` | 佩尔拉港抵达与手记 | 踏入佩尔拉港初遇菲娜与逆绷测流绳 |
| `flag_ch3_chalice_checked` | `main_gate` | `coral_port/interactables.json::halfmoon_counter` | 潮汐拍卖阁入口与抵达演出 | 半月堂鉴宝拆穿假圣杯底座报潮器 |
| `flag_ch3_auction_exposed` | `main_gate` | `coral_port/dialogues.json::dlg_coral_auction` | 灯塔入口、拍卖音乐变奏与手记 | 拍卖阁高台掀翻假圣杯，维奥拉私账担保三艘粮船 |
| `flag_ch3_beacon_turned` | `main_gate` | `coral_port/interactables.json::lighthouse_prism` | 巴博萨遭遇与灯塔提示 | 将百年灯塔光柱转向内港照亮暗礁 |
| `flag_ch3_boss_intro` | `main_gate` | `coral_port/dialogues.json::dlg_coral_boss_intro` | `coral_lighthouse_boss` 开战前置 | 灯塔迎战黄金锚·巴博萨战前演出 |
| `flag_ch3_boss_defeated` | `main_gate` | `coral_lighthouse_boss` 胜利结算 | 明雷生成与战后续演 | 击溃黄金锚·巴博萨 |
| `flag_ch3_seal_obtained` | `main_gate` | `coral_port/dialogues.json::dlg_coral_seal` | 佩尔拉港音乐变奏、手记与小剧场 | 拆回潮风之印，七分钟后三船顺潮启航 |
| `flag_party_fina_joined` | `main_gate` | `coral_port/dialogues.json::dlg_coral_departure` | 营火剧场与四人队伍 | 菲娜正式加入风信旅团 |
| `flag_ch3_completed` | `main_gate` | `coral_port/dialogues.json::dlg_coral_departure` | 第三章完结、任务经验与第四封信 | 挂上歇业木牌，整备溯流北上翠影古林 |
| `flag_fed_coral_parrot` | `world_state` | `coral_port/interactables.json::coral_parrot` (请客) | 码头鹦鹉回访对白 | 投喂盐焗杏仁酥获赠赏钱与走私线索 |
| `flag_joe_letter_04_started` | `side_quest` | `greenfield/interactables.json::npc_postman_joe` | `halfmoon_tide_mark` 交信分支 | 接取老邮差乔第 4 封信（《绝版海图估价单》） |
| `flag_joe_letter_04_done` | `side_quest` | `coral_port/interactables.json::halfmoon_tide_mark` | `halfmoon_tide_mark` 回访与技艺点 +1 | 完成半月堂旧信（珊瑚鉴宝胸针、65 G、缺尾鱼印见闻） |
| `flag_ch4_arrived` | `main_gate` | `emerald_forest/dialogues.json::dlg_forest_arrival` | 树冠村抵达与手记 | 踏入翠影古林树冠村初遇阿木与执法松鼠 |
| `flag_ch4_vents_checked` | `main_gate` | `emerald_forest/interactables.json::herbs_root_plug` | 湿气栈道入口与抵达演出 | 查验荧光草坡被堵呼吸根与干木塞 |
| `flag_ch4_saen_rescued` | `main_gate` | `emerald_forest/dialogues.json::dlg_forest_saen` | 拆塞分支与回返提示 | 湿气栈道救下塞恩并发现第三滴药水往上飘 |
| `flag_ch4_plugs_pulled` | `main_gate` | `emerald_forest/interactables.json::herbs_root_plug` | 巨树主根殿入口与手记 | 撬除亲手削下的干木塞并拼齐白沙根图 |
| `flag_ch4_airway_cleared` | `main_gate` | `emerald_forest/interactables.json::root_air_vent` | 失眠古木守卫遭遇与主根殿提示 | 疏通主根风口并安抚树冠松鼠群 |
| `flag_ch4_boss_intro` | `main_gate` | `emerald_forest/dialogues.json::dlg_forest_boss_intro` | `forest_root_boss` 开战前置 | 巨树主根殿迎战失眠古木守卫战前演出 |
| `flag_ch4_boss_defeated` | `main_gate` | `forest_root_boss` 胜利结算 | 明雷生成与战后续演 | 击停失眠古木守卫 |
| `flag_ch4_seal_obtained` | `main_gate` | `emerald_forest/dialogues.json::dlg_forest_seal` | 古林音乐变奏、手记与小剧场 | 取出森风之印，眠风巨树吐气入睡 |
| `flag_party_amu_joined` | `main_gate` | `emerald_forest/dialogues.json::dlg_forest_departure` | 营火剧场与五人以上编队 | 阿木将药杵留给学徒并正式加入风信旅团 |
| `flag_ch4_completed` | `main_gate` | `emerald_forest/dialogues.json::dlg_forest_departure` | 第四章完结、任务经验与第五封信 | 留字日晷绿洲联络址，整备南下白沙古国 |
| `flag_fed_forest_squirrel` | `world_state` | `emerald_forest/interactables.json::forest_squirrel` (请客) | 执法松鼠回访对白 | 投喂松果蜜饼获免罚松果章与赏钱 |
| `flag_joe_letter_05_started` | `side_quest` | `greenfield/interactables.json::npc_postman_joe` | `forest_south_branch` 交信分支 | 接取老邮差乔第 5 封信（《向眠风巨树借一片落叶的致歉信》） |
| `flag_joe_letter_05_done` | `side_quest` | `emerald_forest/interactables.json::forest_south_branch` | `forest_south_branch` 回访与技艺点 +1 | 完成古林旧信（安神香囊、70 G、借叶致歉信见闻） |
| `flag_ch5_arrived` | `main_gate` | `white_sand/dialogues.json::dlg_sand_arrival` | 日晷绿洲抵达与手记 | 踏入日晷绿洲初遇退隐船长卡西姆与十年前薄荷茶印 |
| `flag_ch5_library_truth` | `main_gate` | `white_sand/dialogues.json::dlg_sand_library` | 干河床入口与沉沙真相手记 | 翻出《索尔末代帝王悔过书》背面六域收成账并得知星盘锁印真相 |
| `flag_ch5_sluice_braced` | `main_gate` | `white_sand/interactables.json::riverbed_sluice_lever` | 沙海巨构体遭遇与干河床提示 | 稳住古泉闸并化解罗兰与科拉误会 |
| `flag_ch5_boss_intro` | `main_gate` | `white_sand/dialogues.json::dlg_sand_boss_intro` | `sand_riverbed_boss` 开战前置 | 干河床迎战失控沙海巨构体战前演出 |
| `flag_ch5_boss_defeated` | `main_gate` | `sand_riverbed_boss` 胜利结算 | 明雷生成与战后续演 | 停下失控的沙海巨构体 |
| `flag_ch5_seal_obtained` | `main_gate` | `white_sand/dialogues.json::dlg_sand_seal` | 白沙音乐变奏、手记与小剧场 | 科拉亲手交出沙风之印，六枚风信印尽数齐聚 |
| `flag_party_kasim_joined` | `main_gate` | `white_sand/dialogues.json::dlg_sand_departure` | 营火剧场与六人满员编队 | 卡西姆等到退潮第二格重掌舵轮，作为第六位主线伙伴入队 |
| `flag_ch5_completed` | `main_gate` | `white_sand/dialogues.json::dlg_sand_departure` | 第五章完结、任务经验、第六封信与登岛准备 | 六域联签停闸条例，整备驶入星镜海中央星岛 |
| `flag_fed_sand_fox` | `world_state` | `white_sand/interactables.json::oasis_desert_fox` (请客) | 绿洲小沙狐回访对白 | 投喂沙海烤麦饼获小沙狐刨出的赏钱 |
| `flag_joe_letter_06_started` | `side_quest` | `greenfield/interactables.json::npc_postman_joe` | `sandship_double_bench` 交信分支 | 接取老邮差乔第 6 封信（《十年前出海前的最后家书》） |
| `flag_joe_letter_06_done` | `side_quest` | `white_sand/interactables.json::sandship_double_bench` | `sandship_double_bench` 回访与技艺点 +1 | 读完父亲未寄家书（80 G、未寄家书见闻） |
| `flag_joe_all_letters_done` | `side_quest` | `autoload/game_state.gd::_write_flag` (六封集齐自动结算) | `autoload/game_state.gd` 一次性防重发 | 六封迟到旧信以任意顺序全数送达后自动结算，获赠传说饰品「苍环罗盘」 |
| `flag_ch6_arrived` | `main_gate` | `star_island/dialogues.json::dlg_star_arrival` | 星岛靠泊台抵达与手记 | 六域联合船队驶入天枢孤屿靠泊台 |
| `flag_ch6_clock_synced` | `main_gate` | `star_island/interactables.json::tower_star_clock` | `tower_gilded_plaque` 与风眼塔提示 | 莱恩、希尔达与诺亚合力校对星钟并引热泄压 |
| `flag_ch6_relay_solved` | `main_gate` | `star_island/interactables.json::tower_gilded_plaque` | 观星师值夜室入口与手记 | 菲娜撬除假金铭牌、阿木稳住风道，全员打通逆转风眼塔 |
| `flag_ch6_vigil_done` | `main_gate` | `star_island/dialogues.json::dlg_star_vigil` | 塔顶星盘入口与奥古斯特遭遇 | 观星师值夜室六只旧碗夜话并接获北境船队急讯 |
| `flag_ch6_august_intro` | `main_gate` | `star_island/dialogues.json::dlg_star_august_intro` | `star_august_boss` 开战前置 | 塔顶星盘迎战大司祭·奥古斯特第一阶段战前演出 |
| `flag_ch6_august_defeated` | `main_gate` | `star_august_boss` 胜利结算 | 明雷生成与第二阶段桥段 | 击破星象护卫并迫使奥古斯特松开暖流铜闸 |
| `flag_ch6_phase2_ready` | `main_gate` | `star_island/dialogues.json::dlg_star_phase2_bridge` | 终战指引与手记 | 五百年前死闸失控，大司南仪转入终末四季形态 |
| `flag_ch6_final_intro` | `main_gate` | `star_island/dialogues.json::dlg_star_final_intro` | `star_final_boss` 开战前置 | 终战失衡星仪·终末四季战前演出 |
| `flag_ch6_final_defeated` | `main_gate` | `star_final_boss` 胜利结算 | 明雷生成与校准续演 | 砸碎五百年前的旧指令核心 |
| `flag_compass_recalibrated` | `main_gate` | `star_island/dialogues.json::dlg_star_recalibrate` | 星岛音乐变奏、手记、剧场与邮差乔尾声回信 | 以今人新图校准星盘、留白苍环外海，六印归返六域 |
| `flag_game_cleared` | `main_gate` | `greenfield/interactables.json::npc_postman_joe` (尾声回信) | 邮差乔通关后对白、手记完结与通关提示 | 收到父亲冲破风墙的新信并裁出圆信纸寄回外海，开放全大陆自由回访 |
| `flag_recruit_mia` | `side_quest` | `red_canyon/interactables.json::npc_mia` (请客招募) | 伙伴入队统计 | 希尔达请客邀米娅加入风信旅团 |
| `flag_recruit_eve` | `side_quest` | `frost_mirror/interactables.json::npc_eve` (第二章后招募) | `npc_eve` 入队后对白 | 邀驯犬师伊芙与雪团加入风信旅团 |
| `flag_recruit_roland` | `side_quest` | `greenfield/interactables.json::npc_roland` (第二章后招募) | `npc_roland` 入队后对白 | 邀白风骑士团罗兰加入风信旅团 |
| `flag_recruit_viola` | `side_quest` | `coral_port/interactables.json::npc_viola` (第三章后招募) | `npc_viola` 入队后对白 | 邀拍卖师维奥拉加入风信旅团 |
| `flag_recruit_finn` | `side_quest` | `greenfield/interactables.json::npc_finn` (第二章后招募) | `npc_finn` 入队后对白 | 邀牧场哨兵芬恩加入风信旅团 |
| `flag_recruit_tov` | `side_quest` | `greenfield/interactables.json::npc_tov` (第二章后招募) | `npc_tov` 入队后对白 | 邀铸铃匠托夫加入风信旅团 |
| `flag_recruit_mira` | `side_quest` | `greenfield/interactables.json::npc_mira` (第二章后招募) | `npc_mira` 入队后对白 | 邀养蜂人米拉加入风信旅团 |
| `flag_recruit_saen` | `side_quest` | `white_sand/interactables.json::npc_saen` (第五章后招募) | `npc_saen` 入队后对白 | 邀摘下面具的塞恩加入风信旅团 |
| `flag_recruit_moss` | `side_quest` | `emerald_forest/interactables.json::npc_moss` (第四章后招募) | `npc_moss` 入队后对白 | 邀古林老药师苔婆婆加入风信旅团 |
| `flag_recruit_postman_joe` | `side_quest` | `greenfield/interactables.json::npc_postman_joe` (通关后招募) | `npc_postman_joe` 入队后对白 | 通关后邀老邮差乔加入风信旅团 |
| `flag_recruit_miye` | `side_quest` | `coral_port/interactables.json::npc_miye` (第三章后招募) | `npc_miye` 入队后对白 | 邀佩尔拉灯塔守夜人弥夜加入风信旅团 |

主线手记按[旅程表](../data/journey.json)记录序章八步和第一章九步。苏醒视为已走完或跳过序幕。独行时以 `morning` 暂代当前目标，收信与早餐不额外占用纸页或剧情开关。矿轨抵达、战前独白与巨像胜利既供演出和续接使用，也更新当前目标。纸页从步骤推导，没有单独的领取开关。旧档恢复时只推断必经步骤，支线和可选的世界状态不参与。

### 2.2 M4 支线记录

手帕在 `town_haystack` 第二次普通调查时获得，是否持有查背包。修灶回忆可重复查看，沿用 `inn_stove_01` 调查次数，不另设开关。

---

## 三、全作主线章节与贯穿支线预留命名段（M5 ~ M11）

第一章取得印、完结开关与第二封信均已启用，见上表。第三封信和后续章节仍按[分章草案](story_bible.md)预留。第二至第五章由当地向导协助完成首次专属行动，正式入队后开放自由使用。主线取得实测记录不依赖书籍、送信或地图探索度。

| 章节 | 队友入队开关 | 风信印回收开关 | 章节完结开关 | 邮差乔支线开关 |
| :--- | :--- | :--- | :--- | :--- |
| **第一章 · 赤铜峡谷** | —（希尔达心结） | `flag_ch1_seal_obtained` | `flag_ch1_completed` | `flag_joe_letter_02_done` |
| **第二章 · 霜镜高地** | `flag_party_noah_joined` | `flag_ch2_seal_obtained` | `flag_ch2_completed` | `flag_joe_letter_03_done` |
| **第三章 · 珊瑚商都** | `flag_party_fina_joined` | `flag_ch3_seal_obtained` | `flag_ch3_completed` | `flag_joe_letter_04_done` |
| **第四章 · 翠影古林** | `flag_party_amu_joined` | `flag_ch4_seal_obtained` | `flag_ch4_completed` | `flag_joe_letter_05_done` |
| **第五章 · 白沙古国** | `flag_party_kasim_joined` | `flag_ch5_seal_obtained` | `flag_ch5_completed` | `flag_joe_letter_06_done` |
| **终章 · 中央星岛** | —（全 6 人） | `flag_compass_recalibrated` | `flag_game_cleared` | `flag_joe_all_letters_done` |

---

### 3.1 跨章判断

本节的入队开关仅指六人主线。可选伙伴的招募、技艺点和个人事件仍在[伙伴提案](party_combat.md)阶段。不可用 NPC 已出场、已有图集或支线已完成来推断入队。

- 前一章的完结记录放行下一章。第五章出航前检查六印及全员到齐。星岛换图只改变印的保管位置，保留各章已获印记录与共鸣。
- `flag_compass_recalibrated` 开启六域尾声，山坡收到当年新信后写 `flag_game_cleared`。外海新信不使用第七个支线编号。
- `flag_joe_all_letters_done` 在六个投递完成标记全部为真且尚未发奖时写入，和「苍环罗盘」一起结算。最后交的可以是任意一封，通关后仍能补齐。

## 四、静态校验与流程测试

1. 统计写入来源，包括数据动作 `set_flag`、编队的 `clear_flag` 胜利结算与脚本写入。统计读取来源，包括 `condition.flag`、传送门 `requires_flag`、明雷生成、战斗准入、脚本调用与常量引用。
2. 已接入游戏的开关必须登记在上方五列表格中。静态检查核对写入来源，并从初始房间检验可用开关、传送门、返程与任务前置。`main_gate` 要求双向闭环。仅写入的统计与待扩展世界状态保留用途说明。规划表中的预留名不视为已实装。
3. [流程检查](../tools/validation/progression.py)将所有可能的选项和时段合并，只验证是否存在来源。不能据此推断同一趟旅程一定能达成。互斥分支、班次、实际碰撞、重复交付和读档恢复由流程测试验证。
4. 命名遵循 `^flag_[a-z0-9_]+$`。用集成测试覆盖跳过可选对白、战败重试、清除傀儡后读旧档、交印后重入，防止重复发奖和卡关。信件系统落地后再覆盖乱序补交。
