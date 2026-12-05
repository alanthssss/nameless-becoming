# Honey 与早期游戏原型

**Honey · 当前 Mac Demo 0.33.4。** 从庭院为蜂巢备第一罐蜜。在池岸采蓝蜜、振翅取鳞，回蜜铺交售，再选一项改变下一趟飞法的成长。开到紫花地后，入口能先采一朵紫花，深处的画眉能给羽毛。学到双簇可以回池岸陶罐旁一次采两朵。备粮后回庭院亲手封罐，还能继续飞。[首作范围](docs/design/swarm-flight-gdd.md#lean-nectar-first-game) · [当前试玩重点](docs/design/solar-term-campaign-production-spec.md#production-now) · [首罐实机与 Mac 包](docs/production/region-greybox-receipt.md#first-jar-0334)

**池岸河狸 · 首关一簇蓝花的 Mac 试玩（0.1.0）。** 河狸叼着柳枝游到蓝花边。飞近枝梢，侧身让过柳枝，看到提示按 Q，松动的木片直接入包。也可绕去另一朵蓝花按住 E 采蜜。打开映像即能练这一簇。[试玩包与实测](docs/production/region-greybox-receipt.md#pond-beaver-trial)

**林缘追栗 · 后续区域的独立试玩（Mac 0.1.2）。** 从侧前方拦住花栗鼠，按 Q 振翅命中，掉下的橡果会自动入包。首关正式 Demo 从池岸采蜜开始。[试玩包与操作](docs/production/region-greybox-receipt.md#chipmunk-run)

**香蒲浅湾 · 河蚌取珠（前次单点试玩）。** 在访达打开 0.1.1 磁盘映像，双击「香蒲浅湾」。侧飞让过水线，趁河蚌张开，朝蚌肉边露出的珍珠振翅。[试玩包与操作](docs/production/region-greybox-receipt.md#pond-pearl-trial)

**2026-11-23 · 采集花园 0.31.0。** 池岸与紫花地已按庭院画风重绘，可从原本的庭院灯球出发。池岸沿水光与芦穗找到材料湾，紫花地穿过树根拱口取树脂。[两版同机位实机对照](docs/production/evidence/collection-fields-031/comparison.jpg) · [Mac 试玩与验证](docs/production/region-greybox-receipt.md#painted-fields-031)。

**2026-11-23 · 池岸采售 0.30.0。** 从庭院飞入池岸材料湾，采蜜取材后返铺交付。本机试玩与两尺寸原生画面见[同版回执](docs/production/region-greybox-receipt.md#pond-feedback-20261123)。

**2026-11-23 · TileMapLayer 池岸自然化试做。** 独立一段缓弯主岸与纤维短岔，弱化格边并保持现有手绘配色/角色，可直接运行 `scripts/play_pond_tilemap.command`。[试做范围、证据与限制](docs/production/region-greybox-receipt.md#pond-shore-natural-20261123)；这是地图制作实验，正式两区/经济/用户存档保持，是否推广待实际效果判断。

**2026-11-07 · Demo 0.26采蜜与振翅动作验证中。** 本批落实稳定采蜜、方向单目标振翅及按住重复，明确既有成长效果；最终试玩包、原生观察和冷续验证尚在进行。[范围与验收回执](docs/production/nectar-demo-026-actions-receipt.md) · [唯一Now](docs/design/solar-term-campaign-production-spec.md#production-now)。未定地图／物种不在本批范围内，当前不代表候选已交付或用户接受。

**历史：2026-11-04 · Demo 0.24可玩候选已构建。** 采蜜进度与动作、动态花源和18秒再生、主动振翅材料成长、36→50→70体力、少字浮卡及焦点蜂舞转场已接入。[本轮回执](docs/production/nectar-demo-024-feedback-receipt.md) · [证据摘要](docs/production/nectar-demo-024-evidence.json) · [Now](docs/design/solar-term-campaign-production-spec.md#production-now)。最终本地产物位于`/Users/alanthssss/LocalGames/nectar-demo-0.24.0`；保留PVZ美术与蜜铺造型。技术/限定AI检查通过不代替用户试玩接受；PR #310 / #309负责最终CI、合并与清理，随后产品/成本评议沿#211。

**历史：Demo 0.23候选已构建。** 保留蜜铺整体、只修新增蜜罐；三点庭院、灯球返回、单花单份、温和生物与集中HUD已实现。[十条反馈](docs/design/nectar-steam-demo.md#2026-11-04-十条试玩反馈修订sd-v11) · [构建回执](docs/production/nectar-demo-023-feedback-receipt.md) · [Now](docs/design/solar-term-campaign-production-spec.md#production-now)。本批集成沿PR #305 / M3 #301–304，用户产品与成本评议沿#211，尚不代表用户接受。

**2026-11-03 · macOS Steam Demo制作。** 按Alan新决定推进[蜂舞、生活区与发布规格](docs/design/nectar-steam-demo.md)，GDD§13.9 / M3 #288–298；唯一执行状态见[Now](docs/design/solar-term-campaign-production-spec.md#production-now)。0.21为历史基线，本轮未验证项目不会被写成已发布。

**2026-11-03 · 采蜜小店0.21场景迭代。** [地区与遭遇设计](docs/design/nectar-regions-mvp.md)已实现独立庭院、两片野外、收购/成长/出发功能点与有限蚊群；[构建与验证回执](prototypes/swarm-flight/review-evidence/2026-11-03/nectar-regions-mvp/README.md)记录0.21候选。GDD§13.8 / M3 #281–286，最终集成与下一检查点沿[唯一Now](docs/design/solar-term-campaign-production-spec.md#production-now)。以下为历史候选记录。

**2026-11-02 · 采蜜小店0.19候选已构建。** 现有蜜蜂、花园与故事已组成采集→售卖→12项成长→两处花地/近道→储粮完成的循环。[玩法与范围](docs/design/swarm-flight-gdd.md#nectar-harvest-mvp) · [构建与验证回执](prototypes/swarm-flight/review-evidence/2026-11-02/nectar-mvp/README.md) · [唯一Now](docs/design/solar-term-campaign-production-spec.md#production-now)。旧0.18与旧档保留；新版等待Alan整包试玩判断。

**2026-11-01 · 池岸归途0.18.0候选收口快照。** Alan对0.17.0“元素堆在一起、没有设计和节奏”判0分，整体产品评审失败。授权重编已形成冻结运行版本`75b6bda6142a36e4daa973c5f38d29e8c7f3e4b0`：从池边出发、选路穿雨、帮助邻居到回巢，完整主线已取得同版技术验证及独立AI无攻略探索证据，可选行动另按实际验证范围记录。最终包已完成双入口启动、保存、退出、冷续与存档隔离复验，可交整体产品判断；PR #263的集成收口由主任务完成，远端状态以原Issue回读为准。候选不等于Alan接受或MVP已修好。[本轮设计与证据边界](docs/design/swarm-flight-gdd.md#pond-journey-finish-plan) · [试玩与保存说明](prototypes/swarm-flight/README.md)。

**2026-11-01 飞行战役范围快照。** 当时目标为24关；新池岸归途使用独立存档，原0.17包、旧档与获认可长关保留。独立AI探索已完成结尾，但不是真人试玩或趣味验收；历史82个源用途、7组组合的限定门禁也不能代签新版整段产品质量。累计成本、可靠剩余与完整内容产能仍未知，200＋40小时控制和10月29日检查点不重置，自动化暂停。动态下一动作只看[唯一Now](docs/design/solar-term-campaign-production-spec.md#production-now)，产品/成本判断见[成熟度评估](docs/GAME_MATURITY_AND_PRODUCTION_ASSESSMENT.md)，目标与结果以[GitHub里程碑](https://github.com/alanthssss/nameless-becoming/milestones)为准。以下“最新/当前”仅指各自历史日期。

**2026-10-26 最新可玩：07→08样板0.14.0。** 两个07中后段改为借风开叶门及低廊中的再运用，保持路线长度和08顺畅节奏；旧16关仍保留。完整包位于`outputs/swarm-flight/2026-10-26-seven-action-development/试玩包/`，双击`开始试玩.command`。[本批决定与待验证项 SF-R40](docs/design/swarm-flight-game-20261020.md#seven-action-development-20261026) · [当前试玩说明](prototypes/swarm-flight/README.md)。以下旧版记录保留历史语境。

**2026-10-23 当前：飞行版《雨来之前》0.9.3为现有四季16关可玩包，正在按成品预期规划更充实的关内内容与整作节奏。** Alan认可核心基本成型，指出每关过短、体量不足，最终明确不固定十倍。设计工作蓝图为四季20关／有效主线约6～8小时，关内形成连续冒险并允许可靠中断；数值待长关与连续试玩校准，不是已实现或对外商品承诺。[内容与节奏 SF-R32](docs/design/swarm-flight-game-20261020.md#finished-journey-content-20261023) · [现有试玩说明](prototypes/swarm-flight/README.md) · [唯一执行状态 Now](docs/design/solar-term-campaign-production-spec.md#011-2026-09-09-核心循环实验与矩阵细化)。

**范围与制作责任：** 0.9.3保留补给纠正、冬季材质与统一美术，证据见outputs/swarm-flight/2026-10-23-winter-plants/build-receipt.json。本轮只交设计与生产交接。扩容不重置200＋40小时控制、历史投入和旧问题；原Beta／RC／有条件发售日期须按新范围重估，10月29日仍作为样板／范围／产能检查点。[商业范围更新](docs/design/commercial-product-requirements.md#finished-journey-scope)。

**旧飞行战役定位。** 一款以蜜蜂生态、四季邻里劳动和二十四节气为背景的温暖单机 2D 飞行动作冒险；轻剧情与轻环境解谜负责情境，路线、时机、载荷和协作负责主要游玩。不做攻击击杀或硬核战斗 ARPG。目前处于**商业游戏制作中**，不是可售卖成品。

**2026-08-31 评审更正：** 轻松、轻量不等于内容少或总时长短。撤回“与原规模冲突”及默认十二段／3～5 小时建议；原 360 事件／72 状态／18～24 小时制作目标和既有验证门禁继续有效，不代表内容已完成或成本已验证。主动操作、自动劳动与故事按共享事件讨论组合，不强制按类型二选一。具体依据、成本取样、Demo 与购买验证见[商业成品要求第 0 节](docs/design/commercial-product-requirements.md#0-2026-08-31--轻量故事与商业范围重新收束)；下方实现记录保留各自时点。

后续游戏工作评审入口：[Alan 雨水试玩经验 R01–R13](docs/design/commercial-product-requirements.md#rain-playtest-review)，覆盖可读性、真实任务机会、资源语义、互助回应及验证入口；按适用项复核，不将修改完成等同玩家认可。

- [Honey 通用界面 Mac 试玩与实机回执](docs/production/region-greybox-receipt.md#general-menu-review-447) · [定稿图册](docs/production/evidence/field-notes-447/menu-study/Honey-通用界面审阅.pdf)。标题和暂停共用菜单，野外操作签随当前按键、采集目标和回庭方向变化。
- [池岸与紫花地制作回执](docs/production/region-greybox-receipt.md)：无天气采集地图、资源生命周期、0.29两区循环，以及11月11日庭院虚实／陈列辅色／可点击提示／HUD画风修订的原生证据。

## 本轮整体试玩：雨水 · 把路走熟

2026-10-19，按 Alan“先把能从头玩到尾的完整雨水章节做出来”的决定，当前方向评审请使用 **`scripts/play_rain_route.command`**。这是同一工程中的十五日完整章：独自认路 → 选择建台、改善路线与帮助邻居 → 带五位伙伴真实到过花田并一起回巢 → 可自由移动的收尾。保留每日收工和晨间继续，不把局部细节逐项交给 Alan 审批。

此脚本使用独立 `user://rain_chapter_review_v1.json`，首次从第 1 天开场；之后从上次收工后的清晨继续。旧雨水、春季、全年与 Campaign 存档均保留。Godot 4.6.2；WASD／方向键或点地面飞行，空格交互，Shift 慢飞，R 重开今日，Esc 暂停。完成后可选择重玩十五天。

开发者已按两种建台位置走通十五日规则、检查真实场景中的每日推进与结尾，并验证退出／恢复；这说明可以整体玩，不代表新的方向已经获 Alan 或独立玩家认可。实现与证据见[NB-CHAPTER-01](docs/design/solar-term-campaign-production-spec.md#rain-chapter-implementation-20261019)。

## 全年开发入口：四季线条版，立春到大寒

2026-09-10，按 Alan 最新授权，在同一线条世界接通 **24 节气 × 三候 × 五天，共 360 天**。双击 `scripts/play_year.command`（Godot 4.6.2）。首次读取已有春季进度，随后单独保存到 `year_route_v1.json`；原春季、雨水与 Campaign 存档保留。春夏秋在路上行动，冬季进入蜡脾与蜜房之间。

夏季新增取水／顺风向扇风，秋季新增沿草沟推果／接种入土，冬季新增清扫、补缝、递储蜜和逐只暖伙伴。采集、带队、修路等熟悉动作继续复用，移动花头、宽叶、漂移种子、分散伙伴提供可见变化。每候收工有短演出，季末有邻居相聚；空格或点击跳过、C 回看最近一幕、Esc 暂停。其它操作沿用春季。

[逐日玩法比较矩阵](docs/design/year-play-matrix.md)从运行日历生成；`python3 scripts/audit_year_content.py --check` 检查同步，`bash scripts/test_godot.sh` 检查规则与真实场景，`bash scripts/profile_year.sh` 做原生性能采样和截图。证据是开发者自测，尚无本轮 Alan 全年复测、独立玩家验证或真人总时长；当前独立入口未替换商业标题与正式导出，不代表成品质量已经验收。

谷雨季末新增 24 秒专属插画过场“最后一张花牌”。双击 `scripts/play_year_film.command` 可独立观看，不改存档；分镜、资产和最终生成提示词见[过场美术记录](docs/design/guyu-film-art.md)。这次只替换谷雨季末一段。

## 春季专项验证入口：立春到谷雨

2026-09-10，按 Alan“先把春天做了”的决定，将已认可的雨水飞行、线条画风与轻量互动扩成 **六节气 × 三候 × 五天，共九十天**。双击 `scripts/play_spring.command`（Godot 4.6.2），窗口标题含“春天”；首次从立春第一天开始，收工保存至下一天清晨，十五天结束后进入下一节气。操作沿用 WASD／方向键／点击飞行、空格互动、Shift 慢飞、R 重开今日、Esc 暂停。

立春认识近路与两种采集，雨水沿用完整十五日雨路，惊蛰围绕花口小虫与传粉，春分加入横风和分处接货，清明整理北路与形状路牌，谷雨追接风中花牌、修支点再带全队走通。世界成果跨日、跨新章节保留；每次会合是玩家加五位伙伴。春季独立存档 `user://spring_route_v1.json`，不会覆盖原雨水文件或正式 Campaign。

这是已实现、可连续操作的新春季入口，尚未替换普通商业标题／正式导出入口，也不等于九十天内容厚度、谷雨完整邻居高潮或商业品质已验收。规则自测与实际场景遍历见[制作规格中的本轮记录](docs/design/solar-term-campaign-production-spec.md#2026-09-10-春季九十日连续制作)。候选包不自动上传，当前直接验证本地游戏。 六蜂现采用错落随行与停下舒展的队形；采集回巢可触发短蜂舞，巢边有已知花源时按 Q 可再分享，移动即可离开。队形与地图方向表达为美术转译，蜂舞依据见[蜂学来源登记第 12 节](docs/design/ecology-and-apiculture-source-register.md#12-2026-09-10-蜂舞与六蜂队形的事实边界)。

## 雨水专项验证入口：把雨路跑通

2026-09-09，Alan 授权探索转型、细化内容矩阵并按需调整美术。首个独立实验将核心循环做成“选载荷和路线 → 飞行运输与补救 → 交货改善路线 → 换风带队”。原 Campaign 保留。

macOS 可双击 `scripts/play_rain_route.command`；其它环境设置 `GODOT_BIN` 后用 Bash 运行同一脚本，需要 Godot 4.6.2。操作：WASD／方向键或点地面飞行，空格取粉／交货，Shift 慢飞接应，R 重开今日，Esc 暂停。每日做完工作回巢收工，再选择睡一晚；收工自动保存至下一天清晨，再次打开从该天继续。该段可单独启动，正式 Campaign 导出边界保持。

[核心规则、30 项细节矩阵与当前执行状态](docs/design/solar-term-campaign-production-spec.md#011-2026-09-09-核心循环实验与矩阵细化)。旧单屏版本被 Alan 否定后，已改为 3600×2100 连续地图、跟随镜头、线条平涂场景、完整蜜蜂朝向、区域降雨与叶下遮蔽。两条路线、水面自由飞越、载荷与建台使用真实规则；叶棚在蜂上方透明显示避雨，队伍总计六只（主角加五伙伴）；Alan 实玩后反馈“有点感觉了”，当前获得初步方向认可；开发者测试与这条反馈不代表完整产品验收。雨水现按 **三候 × 五天，共十五个游戏日** 推进，每天有可操作的工作：认路、建台、授粉、过叶尖滴水、清沟、叶台歇脚、撑叶护送和带队等。世界成果跨日保留，记事在当日实际完成后记录原雨水事件编号；这是原矩阵在新地图上的玩法转译，未宣称逐项复刻全部旧细节。独立日历存档与正式 Campaign 隔离，后者的章节入口尚未替换。10 月 19 日起上述脚本切到新的章节评审存档；旧 `rain_route_calendar_v1.json` 保留。

## 旧 Campaign：仍供商业标题与正式导出使用

此原型曾使用「一会儿巢里见 · See You at the Hive」作为实现品牌。

以下记录属于旧 Campaign 路径，其中“30 条／其余 330 条”不描述上方新四季 360 日的实现数量。新路线尚未接入商业标题与正式导出，下面的旧测试和试玩状态也不代表新版验收。当前评估见[成熟度与生产重量评估](docs/GAME_MATURITY_AND_PRODUCTION_ASSESSMENT.md)。

- `[实现事实]` 普通商业标题的新旅程／继续入口现已进入独立 `campaign.tscn`。正式目录从立春到大寒恰好 **24 关**，每季 6 关；第 6／12／18／24 关是三阶段高潮关，共 20 个常规关与 4 个高潮关，第 24 关返巢后直接交棒，不生成第 25 关。
- `[实现事实]` Campaign 使用独立目录、路由和 schema v3 状态，不扩写旧 `JourneyState` 或复活旧 `Main`。只允许顺序完成的严格前缀推进；关卡、尝试令牌、目标与真实返程全部验证后才 exact-once 写入奖励、纪事和世界痕迹；已完成关可重飞并记录最好成绩，但不会重复发放奖励。15 事件章节只在完整完成第一候或第二候后保存检查点，分别从第 6／11 项恢复，不把任意半项进度伪装成可恢复状态。
- `[实现事实]` 合法 schema v2 Campaign 存档最多保留未改写的立春前缀，并把旧完成 ID、完成数、储备与完成标记收进有界只读 `legacy_campaign_progress`；原档已完成立春时从雨水继续，零进度档仍从立春开始。合法旧短 Journey 只迁移设置与 `legacy_journey_completed` 纪念标记。两种迁移都不虚报 30／360 事件完成或补发奖励；矛盾、乱序、未来版本和损坏状态继续 fail-closed。
- `[实现事实]` 24 关共用横纵各约三屏的 3600 × 2000 大地图运行时，每季按 `map_variant 0—5` 提供 6 种路线／天气拓扑。目录覆盖授粉、采集、观察、震翼请路、搬运、修补、送种、转壳、续暖、固定与三阶段高潮组合 11 类多步工作；采到的蜜只有亲自抵达主巢接货线后才计入目标。
- `[实现事实]` 主巢是可见的 24 关关卡板、接货线与唯一结算点；出巢会卸载主巢并装入花田 `PackedScene`，返巢会先切回主巢再提交结算，区域宿主始终只保留一个活动场景。四张现有商业邻居状态图——蚊庄主、油葫芦、普通完整身体的画眉邻居和大熊——已经分别进入四个高潮关。
- `[开发者自测候选]` 当前扩产切片保留 24 关目录，并为雨水与谷雨各接入三候 × 5 条事件矩阵；固定右侧大任务栏已改成紧凑可收起 HUD，飞行体力统一为 100 点，主动急闪、时机／载荷／协作等动作进入运行时。谷雨、大暑、霜降与大寒现各有 1 张只在对应高潮首通后展示的结果插画，结果音频按季节结果编排。这 30 条只是首批生产切片，不代表其余 330 条、四场正式大型事件玩法或全年内容完成。
- `[开发者自测]` 当前系统合同候选已通过 Node **66／66**、Godot **24／24 组**完整回归、ESLint 与商业 Web 导出闭包；新增回归直接覆盖 24 关、30 条首批事件、负载／恢复／急转、候档／重玩和目标／动作一致性。它们是开发者自动验证，不是 clean CI、平台候选包或真人验收。
- `[Alan 实机反馈]` 扩产前短 Journey 与 v2 24 关 Campaign 均已实际走通：结构完整、惬意休闲，但通关明显过快，右栏、体力、剧情和峰值不足。Alan 尚未试玩本轮 P0／30 事件切片，旧反馈不能写成本轮验收。
- `[边界]` 当前地图运行时、任务物、邻居状态图、UI、音乐和音效仍是商业制作候选；其余 330 条事件、四场正式大型事件的完整玩法与演出、蜂巢储存／育幼／清扫／保温等完整可玩链、完整动画、人工清稿、终稿混音、手柄重映射／断开重连、完整无障碍矩阵、平台性能和正式商店物料尚未制作或过关。四张首通结果图均为运行候选，状态仍是 `AUTH-PENDING`／`ALAN-PENDING`／`PLAYER-PENDING`／`MKT-NO`，不代表“哇塞”体验或可售门禁通过。Alan 尚未试玩本轮扩产候选，独立外部玩家有效样本仍为 **0**；18～24 小时正式主线目标没有真人全轮数据。

24 关的唯一制作规格见 [`docs/design/solar-term-campaign-production-spec.md`](docs/design/solar-term-campaign-production-spec.md)；整个产品的商业成品清单见 [`docs/design/commercial-product-requirements.md`](docs/design/commercial-product-requirements.md)；21 张运行候选 PNG 的逐文件来源、用途、切片、授权缺口与审批状态见 [`docs/design/art-source-register.md`](docs/design/art-source-register.md)。被否决的旧角色图已从仓库和导出物移除，不作为“退役素材”继续保留。

## 历史私有部署（非当前产品试玩）

[https://hivebound-seasons.alanthssss.chatgpt.site](https://hivebound-seasons.alanthssss.chatgpt.site)

该地址是需要获授权 ChatGPT 账号访问的旧项目私有部署，只保留历史查验用途，**不是《一会儿巢里见》的当前在线试玩**。`a58358c3ac90d6edac8a654777beb378d978b688` 只是上一轮 B01 工具记录的历史源码身份，下文 `57aefc4` 也只指最近一次已校验的 macOS／Windows 历史 artifact；不能据此声称线上内容与当前 24 关 Campaign 或下一份候选包同源。

## 旧 24 节点候选基线：Godot MVP 0.9.5-rc.2

以下内容记录仍在源码中承担规则回归的旧 `Main` 和既有构建证据，不是《一会儿巢里见》已经采纳的对外剧情、命名或完整产品结构；当前产品事实以上方“二十四节气 Campaign”和商业成品清单为准，正式导出必须把旧入口与测试资源挡在包外。

最近已校验的桌面 artifact 来自 PR #87 的完整 `main` 提交 `57aefc4933db88968777b11ea1d1679c6374842a`。macOS／Windows 包由 GitHub run [`32867365895`](https://github.com/alanthssss/nameless-becoming/actions/runs/32867365895) 构建并通过最终包检查；但该包早于 PR #90 的启动 fail-closed／ready receipt 与 PR #91 的短表修订，不能继续作为下一轮 B01 入口。它只保留历史证据价值，标题／暂停层显示：

```text
v0.9.5-rc.2 · 57aefc49
```

不应出现 `+dirty`。标准包没有秋季直达入口，秋季双轨仍须在完整流程中验证音效遮蔽、循环疲劳和实机混音；Windows 真机也尚未完成。Alan 已分别允许 PR #63 的玩法整改方向、PR #65 的 HUD／饮蜜按钮方向和 PR #76 的秋季双轨替换进入主线，但这些都不是完整玩法、原生触摸、整套音乐、设备或发行验收。未参与开发的外部玩家证据仍为 **0**。

当前维护 Web、macOS universal、Windows x86_64 三个发行端，均由同一个 `godot/` 工程导出。玩家直接控制蜜蜂在花田中飞行：

- **搜**：寻找花蜜、隐藏花和当组机制目标；
- **驱**：用震翼惊退可惊退敌害；蜂针不是普通攻击；
- **撤**：在体力耗尽前回到左侧唯一主蜂巢，站稳卸蜜后才计入“归巢蜜”；
- **循环**：沿 24 个节气数据节点推进，普通目标 10～15、基础携带上限 8，需要多次归巢；
- **四组行为**：开放花授粉、实体袭扰、野外留种、三暖点路线；
- **失律者**：蚊、油葫芦、画眉、熊分别通过吸取、落地、寻迹真声和闪避撞暖花暴露，再完成 3 次调律；
- **音乐**：春夏秋冬各 1 首探索和 1 首 Boss 变奏，共 8 个独立 WAV。

当前结构不是早期“四个压缩关卡”，也不是已废止的 `4 × 3` 大关方案。首局总时长只记录，不使用 15～25 或 32～42 分钟作为通过条件。

### 操作

| 操作 | 键盘 | 触摸／指针 |
| --- | --- | --- |
| 移动 | WASD / 方向键（持续飞行自动振翅加速） | 点击花田移动 |
| 情境动作 | 空格 / 回车（采蜜、惊退、寻迹或机制交互） | 情境按钮 |
| 投蜜诱饵 | 松开情境键后长按（需携蜜） | 情境按钮 |
| 急转闪避 | 锁线后同方向快速连按两次 | 双击要急转的一侧花田 |
| 饮蜜续力 | E（需携蜜，每节点最多 2 次） | 条件式 HUD 按钮；只在游玩中、携蜜大于 0、体力未满、次数未用尽且当前教学允许时出现；Boss 阶段不提供 |
| 归巢 | Q（自动飞回主巢） | 归巢按钮 |
| 暂停 | Esc | 顶部暂停入口 |

## 旧基线设计事实

### 完成条件

普通节点从开局常驻显示所有会阻止结算的条件：归巢蜜、当前机制，以及首节点的老师傅要求。最后一项已列条件完成后必须立即结算；未显示的隐藏门禁不得阻止推进。

### 四组季节行为

| 组 | 玩家实际做什么 |
| --- | --- |
| 春／授粉 | 从已开放花药取粉，蜂身出现松散散粉，再送到同一可见花型的开放柱头；柱头结籽，花蜜不变 |
| 夏／袭扰 | 第一次真实卸蜜触发有翅劫掠者；它们移动、偷蜜、持赃，玩家逐只惊退并让花蜜落回花田 |
| 秋／留种 | 最后一滴前自动停采；松手后决定采尽或留种，真实归巢使种核成熟 |
| 冬／暖点 | 寒区降低体温和速度；用携蜜依次点亮 3 个蜂蜡暖点，逐段开放远花路线 |

### 老师傅教学

首节点和三组首次机制采用“示范 → 模仿 → 无提示实践”。示范不改变真实世界；模仿和实践只由真实结果推进。急转必须在锁线后从旧位置附近侧移出真实危险通道，敌害穿过旧位置且蜂在线外才算成功。

## 8 轨音乐盲听

PR #64（`b03811c4`）已实现固定 A–H 匿名顺序、本地填写／JSON 导出页和与听众端分离的开发者答案。在最新 `origin/main` 上执行：

```bash
npm run audio:review
```

默认输出位于 `outputs/music-blind-review/`。给听者的唯一入口是 `listener/index.html`；`reviewer/` 含季节、探索／遭遇角色和正确配对，必须在听者导出结果前与其隔离。工具、WAV 哈希与匿名映射已自动校验。Alan 的逐轨评论曾触发 PR #70 D/G 定向 A/B；两组均为 `tie`、“都不好”和 `neither`，因此该 PR 已关闭且不合并。Draft PR #74 随后选出探索 K 与遭遇 T/Z 方向；PR #76 将其发展为全长候选，并以组内相同响度再次匿名比较。Alan 在探索组选择 Y、遭遇组选择 M，揭盲后两者均为正式候选，因此秋季双轨创作者替换门禁通过。当前文件、生成器、Journey 路由和听者界面统一使用 `incident`／“遭遇”；历史 A/B v1 JSON 的 `boss_choice`、`boss_note` 仅作为序列化兼容别名保留。其余六轨不因本轮重写；四组配对、长期耐循环和实机混音仍未完成，不能把整套音乐标记为全面通过。完整证据与哈希见 [`docs/PLAYTEST.md`](docs/PLAYTEST.md)。

如需重建这次答案隔离、组内等响度的秋季最终 A/B，使用仓库外绝对输出路径；命令需要完整 Git 历史和 FFmpeg：

```bash
npm run audio:autumn-final-ab -- --output /absolute/path/outside/repository
```

## 首轮试玩证据包

给陌生玩家的首节点 A 包由本地生成器固定版本、提交号和安装包哈希，并将参与者页面与内部分析模板隔离：

```bash
npm run playtest:prepare -- \
  --task A \
  --tester-relation external_player \
  --candidate-commit <游戏内显示的提交号> \
  --candidate-clean \
  --artifact-sha256 <安装包 SHA-256>
```

默认输出位于 `outputs/playtest-evidence/<随机会话号>/`，每位参与者单独生成一包。只把 `participant/` 文件夹交给玩家；A／B 使用同一版 6 字段短表，只收 4 个短原话和 2 个结束选择。`coordinator/observer.html` 留给测试协调者，隔离记录环境、试玩前游戏外解释、时间线、机制接触，以及急转延迟复测的机会和结果。B01 仍执行“2.8 秒老师傅因果示范 → 有界引导模仿 → 无提示实践 → 180 秒 active 花间路线 → 一次无字同配置复测”。旧会话 `NB-20260825-6412D7BA` 已关闭：第一次为交接失败；第二次在 `57aefc4` 旧构建中因启动命令遗漏 user-argument 分隔符而进入 `Main`，同会话 JSON 只归档为 Alan Main 局部自测。PR #90 已在当前主线加入错放 ticket fail-closed、启动器自动分隔与精确 ready receipt；PR #91 已修订歧义问题。下一轮必须从最新 clean `main` 重建 artifact、创建全新 session／ticket，并由 `npm run playtest:launch` 取得精确回执后才交给玩家。音乐继续独立使用 `npm run audio:review`；外部玩家样本仍为 0。完整记录、JSON SHA-256 与边界见 [`docs/PLAYTEST.md`](docs/PLAYTEST.md)。

## 视觉方向

`[实现事实]` 当前商业路径接入 21 张 ImageGen 候选 PNG：四季地表、主／小蜂巢、巢内门槛、玩家／老师傅／工蜂、花、四位邻居、独立听声种壳、季节工作物，以及谷雨／大暑／霜降／大寒四张高潮首通结果图；旧油葫芦和旧画眉候选因风格／身体设定不符已从代码、仓库与导出物完全移除，并由新的油葫芦修理状态、普通完整身体的画眉、独立种壳状态和季节工作物图集替换。路线、部分任务物、特效和 UI 仍有程序化绘制。纸雕、毛毡／布书、贴纸拼贴、像素滤镜、照片转绘、脏灰恐怖和过曝高饱和都不是当前全局方向。

`[专家启发式]` 这批图能作为统一母版的首轮运行候选，但完整线条／透视／材质／色值规范、人工清稿、逐图生成记录、可编辑源和运行尺寸审查仍缺。四张首通结果图只证明结果画面已接入，不能替代四场正式大型事件的完整玩法，也不能证明“哇塞”或可售。`[需 Alan 确认]` 所有候选仍为 `AUTH-PENDING`／`ALAN-PENDING`／`PLAYER-PENDING`／`MKT-NO`，没有任何一套获商业终稿或营销批准；`[需独立玩家验证]` 主体、状态、蜂巢功能和路线可读性尚无样本。逐文件审计见 [`docs/design/art-source-register.md`](docs/design/art-source-register.md)，强制门槛见 [`docs/design/commercial-product-requirements.md`](docs/design/commercial-product-requirements.md)。

`[实现事实]` `marketing/` 另有一张无文字 ImageGen 概念主视觉、一个中英文字标、8 个 Steam 尺寸候选和 6 张带哈希的 1280 × 720 Godot developer capture。主视觉不是玩法画面，截图清单标记 `store_ready: false`；它们都未获 Alan 终稿／发布批准，不能写成商店素材已完成。边界见 [`marketing/README.md`](marketing/README.md)。

## 开发

正式单机版需要 Godot 4.6.2 或更高版本：

```bash
godot --path godot --editor
npm run test:godot
```

`npm run test:godot` 会生成构建来源、准备导入缓存并执行当前登记的 24 组完整 Godot 回归，其中包括 24 关目录、30 事件矩阵运行时、跨章节体力／负载／任务语义合同、Campaign HUD、严格前缀／exact-once／重玩／v2 迁移，以及原有标题、存档、场景、玩法、输入、音频和旧隔离基线。每组都必须在独立日志中报告 `TEST PASSED`；当前开发候选为 **24／24 通过**。自动回归只证明实现时序与判定成立，不证明玩家已经理解、喜欢或愿意购买。

Web 端由 Godot 导出后，通过 Node.js 站点外壳承载：

```bash
npm install
npm run dev
npm run build
npm run test
```

自动 CI 统一由 **Quality gates** 接收 PR 与 `main` push，并根据 `scripts/classify_ci_changes.sh` 选择 Web、旧 Godot、导出或三个独立原型；普通说明文档只做轻量检查，被测试读取的 README／美术材料运行快速 Node 合同检查。CI 入口／分类器／总门禁改动、未知路径、缺失历史、手动完整运行和 merge queue 请求会扩大验证；不会把 CI 自身改动直接跳过。总门禁只接受已选任务成功和明确未选任务跳过。PR 新版本可取消旧检查，主线不同提交各自完成，防止后续文档提交取消尚未完成的代码验证。讨论图、验收截图与简谱走轻量检查；区域脚本及仅由区域使用的原稿、纹理与音乐走区域回归。具体触发条件和审查重点见[按改动选择检查](docs/CI_PERFORMANCE_2026-11-01.md#review-scope)。多个 PR 同步主线时，可按[测试输入与上次成功凭证](docs/CI_PERFORMANCE_2026-11-01.md#main-sync-reuse)复用独立原型、Web、主 Godot 和干净 Web 导出的验证结果。

桌面候选包可在 GitHub 的 **Actions → Desktop client builds → Run workflow** 手动生成。`release_tag` 必须与 `package.json` 版本一致；流水线校验 Godot 编辑器与模板、运行测试、导出 macOS／Windows 并附带 SHA-256。默认只生成保留期有限的 artifacts，只有明确选择 `publish_prerelease` 才创建预发布版本。

主要实现位于：

- `godot/commercial_title.tscn` 与 `godot/scripts/ui/commercial_title.gd`：当前普通启动标题、梦卡、继续／新旅程、设置和许可入口；
- `godot/campaign.tscn`、`godot/world/journey/campaign_*.tscn` 与 `godot/scripts/world/journey_campaign_*.gd`：当前普通启动使用的 24 关 Campaign、3600 × 2000 花田、主巢关卡板、真实场景切换、任务运行时、高潮关、失败／重试和返巢结算；
- `godot/data/journey_levels.json` 与 `godot/scripts/world/journey_level_catalog.gd`：24 关唯一机器可读目录、20／4 数量、6／12／18／24 高潮落点、6 种季内拓扑、11 类工作和节气纪事一一对齐合同；
- `godot/scripts/world/journey_campaign_state.gd`、`godot/scripts/system/commercial_persistence.gd` 与 `godot/scripts/ui/commercial_system_menu.gd`：独立 schema v3 Campaign 状态、整候边界检查点、严格前缀、exact-once、重玩无重复奖励、schema v2／旧 Journey 安全迁移、原子备份、暂停、设置、制作人员和许可；
- `godot/scripts/world/journey_audio_director.gd`、`godot/scripts/sound_feedback.gd` 与 `godot/assets/audio/commercial/`：8 条现有音乐 WAV 的 Journey 路由，以及 14 条项目自有确定性合成动作音效、2 条环境循环、Music／SFX 总线、Web 播放和暂停／失焦门控；这些音频是可重建的运行候选，不是已通过 Alan 与真实设备终混的发行终稿；
- `godot/data/journey_solar_term_chronicles.json`：当前产品旅程唯一的 24 节气纪事内容源，每条对应具体物候、小事件、行为和返巢解锁落点；
- `godot/assets/art/commercial/`：21 张进入运行闭包的 ImageGen 源候选 PNG，其中 4 张为四季高潮首通结果图；被否决的旧候选不在仓库或导出物中；现有候选仍不等于授权、美术定稿、正式大型事件完成或可售；
- `godot/scripts/main.gd`：旧 `Main` 的 24 节点状态流、敌害和归巢结算，仅保留源码回归，不是普通启动或正式导出入口；
- `godot/data/seasons.json`：旧 `main.tscn` 规则回归基线的 24 节点、玩法组、敌害、色彩和目标，不再定义当前产品旅程剧情；
- `godot/data/bosses.json`、`godot/scripts/boss_encounter_director.gd`、`godot/scripts/music_director.gd`、`godot/scripts/tutorial/` 与其余旧机制：只承担旧基线回归；
- `godot/bootstrap.tscn`、`godot/scripts/playtest/` 与 `godot/data/playtest_slices.json`：历史 B01 固定切片与证据工具的源码；正式导出门禁必须排除这些资源；
- `scripts/prepare_audio_blind_review.mjs`：生成 A–H 匿名盲听包和独立答案；
- `scripts/prepare_playtest_evidence.mjs`：生成首节点匿名试玩证据包和隔离分析模板；B 流程只能从 actual artifact、manifest 和精确提交 catalog 推导 ticket，每次有效运行必须使用全新 session；
- `godot/scripts/ui/production_hud.gd`：当前状态、完成条件和动作卡；
- `app/page.tsx`：Godot Web 版启动外壳。

## 文档事实源与边界

按用途读取，避免把历史方案误当当前决定：

- [从《无名：成蜂》到 Honey：文学设定与可玩内容](docs/design/story-and-playable-content.md)整理了梦中成蜂、四季邻居与师徒交棒，也列出了 Honey 0.32.7 的两区玩法和旧原型中仍能玩到的桥段。
- [采蜜小店抽象成长树MVP定稿与扩展方向](docs/design/nectar-growth-tree-mvp.md)：NH-GT-v1，9个付费显示节点/12次升级、前置与阶段收束、界面/旧档兼容及分步扩展；设计定稿待实施，0.19候选保持原规则。
- [Swarm Flight CI 耗时分析与并行验证](docs/CI_PERFORMANCE_2026-11-01.md)：实际步骤耗时、按改动选择测试组的规则与远端验证入口。
- [完整GDD元素总目录](docs/design/swarm-flight-element-catalog.md)：全作需求来源、元素族、必要状态与GitHub覆盖；族级起点不等于资产完成。
- [《雨来之前》开发范式：稳定元素，再组合完整体验](docs/design/swarm-flight-production-paradigm.md)：**后续制作执行入口**；P0–P5阶段、G0–G5门禁、元素规范、十分钟工作段与交接，实际进度只见原Now。

- [合成与消除一局对照小样](docs/design/merge-match-samples-20261020.md)：简单规则、完整终局、测试证据与试玩判据。
- [《雨来之前》完整游戏GDD v1.1](docs/design/swarm-flight-gdd.md)：当前飞行版完整设计入口，覆盖核心规则、剧情、音画、UI、保存、制作与验证；正文旧20关表待按24关目标重排，最新生产原则见开发范式。
- [《雨来之前》世界元素参考与玩法转译](docs/design/swarm-flight-world-elements.md)：原色卡与24个物候点、常态生物与四位Boss、蜂舞PDF来源和信息链、8种风花形式；配套GDD的具体规格。
- [《雨来之前》玩法、内容规模与节奏策划](docs/design/swarm-flight-game-20261020.md)：玩法与试玩判据；[所有新建／修改关卡执行的LV01–10范式与检查项](docs/design/swarm-flight-game-20261020.md#level-flow-checklist)。
- [《雨来之前》五本设计书的具体设计与实施候选](docs/design/swarm-flight-design-opportunities-20261026.md)：21项按需选用的关卡、动作、反馈、美术与剧本方案，含来源、适用条件、实施和验证；两份展开规格，均未实施。
- [《花间一着》游戏方案与完整短章](docs/design/flower-step-game-20261019.md)：本轮玩法选择、实际规则、完整短章和正式游戏候选结构。

- [`docs/design/original-requirements-recovery-20261019.md`](docs/design/original-requirements-recovery-20261019.md)：**本轮需求证据底稿与重做依据**，记录 5–7 月创作原对话、后续开发反馈、历史归档与未决项；不另设执行队列，当前行动仍只见制作规格 §0.11 Now。

1. [`docs/design/commercial-product-requirements.md`](docs/design/commercial-product-requirements.md)：**当前唯一商业成品要求与最终验收清单**，覆盖命名、剧情、玩法、美术、商业化、证据和发行退出门禁；
2. [`docs/design/solar-term-campaign-production-spec.md`](docs/design/solar-term-campaign-production-spec.md)：**24 节气三候正式战役、schema v3 进度与旧 v2 迁移边界的单一制作规格**，定义 360 项内容目标、连续剧情、四场大型事件、推进／重玩、存档迁移和完成契约；
3. [`docs/design/narrative-framework.md`](docs/design/narrative-framework.md)：**当前四季剧情、角色、词汇、语气和结尾的作者版基线及实现对照**；其中旧关卡数量／落点服从正式战役规格；
4. [`docs/design/art-source-register.md`](docs/design/art-source-register.md)：**当前 21 张运行候选 PNG 与概念主视觉的来源、用途、切片、哈希、授权缺口和审批状态**；
5. [`docs/design/ecology-and-apiculture-source-register.md`](docs/design/ecology-and-apiculture-source-register.md)：**蜂群生态与养蜂资料的逐页事实、现代复核状态、游戏转译与禁止误用登记**；用户提供的完整扫描本不进入仓库；
6. [`marketing/README.md`](marketing/README.md)：开发者实机截图、生成式概念主视觉、文字标与商店尺寸候选的证据边界；全部仍未获发布批准；
7. [`docs/analysis/07-competitive-analysis.md`](docs/analysis/07-competitive-analysis.md)：20 款独立及相邻游戏的历史市场快照、待验证设计假设，以及保留的《小丑牌》轻量参照附录；市场与方法判断只算专家启发式；
8. [`docs/design/book-inspired-core-rhythm-directions.md`](docs/design/book-inspired-core-rhythm-directions.md)：结合两本游戏设计书与 Alan 偏好的《黑神话：悟空》《空洞骑士》《塞尔达传说》《宝可梦》《超级马里奥》，提出“接路”核心假设、雨水／谷雨低成本原型和真人扩产门禁；当前只算专家启发式；
9. [`docs/RELEASE_CHECKLIST.md`](docs/RELEASE_CHECKLIST.md) 与 [`docs/BUILD_MANIFEST.md`](docs/BUILD_MANIFEST.md)：当前发布门禁与构建事实；
10. [`docs/PLAYTEST.md`](docs/PLAYTEST.md)：人工与外部玩家记录模板／记录；
11. [`docs/PLAYER_FEEDBACK_ACTION_PLAN_2026-08-24.md`](docs/PLAYER_FEEDBACK_ACTION_PLAN_2026-08-24.md)：整改、证据等级、执行矩阵和外测标准的历史执行主记录；
12. [`docs/MVP_SPEC.md`](docs/MVP_SPEC.md)：旧 MVP 候选范围与验收口径，不等于商业成品范围；
13. [`docs/DESIGN_CONSENSUS.md`](docs/DESIGN_CONSENSUS.md)：稳定设计共识与历史差距，其中冲突内容服从商业成品清单；
14. [`docs/PROJECT_LOG.md`](docs/PROJECT_LOG.md)：**历史记录**，有意保留当时成立、后来被推翻的四关、旧 Boss、旧四季和旧时长描述；
15. [`docs/DEMO_TO_PLAYTEST_PLAN.md`](docs/DEMO_TO_PLAYTEST_PLAN.md)：**已废止的历史结构方案**，仅用于追溯，不得执行；
16. [`docs/COLOR_SYSTEM.md`](docs/COLOR_SYSTEM.md)：二十四节气色彩语言；
17. [`docs/COLLABORATION_PROTOCOL.md`](docs/COLLABORATION_PROTOCOL.md)：Alan 与 Codex 的职责边界、Collaboration 协作要求、决策与行动收口、单一执行视图及风险分级验证；
18. [`docs/PROCESS_EFFICIENCY_REVIEW_2026-08-28.md`](docs/PROCESS_EFFICIENCY_REVIEW_2026-08-28.md)：当前需求拆分、优先级、PR、文档与 CI 的效率审计快照；
19. [`docs/STEAM_NEXT_FEST_2026_PLAN.md`](docs/STEAM_NEXT_FEST_2026_PLAN.md)：Steam 新品节报名与运营事项；
20. [`docs/GAME_MATURITY_AND_PRODUCTION_ASSESSMENT.md`](docs/GAME_MATURITY_AND_PRODUCTION_ASSESSMENT.md)：**当前项目成熟度与生产评估（2026-11-01）**，核对组织效率、24关发布依赖、完整内容产能与条件式时间情景；此前日历劳动/Campaign判断保留为历史，唯一执行动作仍见Now；
21. [`docs/design/ART_IMPLEMENTATION_STANDARD.md`](docs/design/ART_IMPLEMENTATION_STANDARD.md)：美术生产规范；其中已被否决的旧风格方向不得覆盖商业成品清单；
22. [`docs/design/LAUNCH_ART_PRODUCTION_PLAN.md`](docs/design/LAUNCH_ART_PRODUCTION_PLAN.md)：历史上线美术证据与生产门禁；
23. [`docs/design/world-traversal-foundation.md`](docs/design/world-traversal-foundation.md)：春季大地图、巢门／花田切换、小蜂房边界、产品展示名和首条往返路线的实现记录。
24. [`docs/ART_REVIEW_HANDOFF.md`](docs/ART_REVIEW_HANDOFF.md)：**美术专家游戏＋原图评审包**、版本／哈希清单、反馈模板，以及桌面构建后的自动受限分享流程；Mac 专家首选独立的 `MacArtReview-*`（本地 `npm run art:package:mac`），通用双平台包使用 `npm run art:build`／`npm run art:package`。

25. [`docs/GAME_NAME_REVIEW_2026-09-02.md`](docs/GAME_NAME_REVIEW_2026-09-02.md)：200 个 IGF／indiePlay 优秀独立游戏标题样本的结构分析、五组新产品名、评分、公开同名初筛与选定后的迁移边界；当前推荐《花开正忙 · Bloom in Full Swing》，等待 Alan 五选一。

## 当前验证问题

1. `[需独立玩家验证]` 陌生玩家能否不经口头提示完成立春至谷雨，区分花粉／花蜜、野外拾取／主巢接货，并读懂谷雨三阶段高潮？
2. `[需独立玩家验证]` 每季六种拓扑和 11 类工作是否真实改变路线、时机、搬运、损失或资源选择，而不是同一张图换坐标、换文字？
3. `[需独立玩家验证]` 玩家能否从动作与物件辨认蚊庄主、油葫芦、画眉邻居和大熊的习惯与帮助关系，并理解他们是需要搭把手的普通邻居？
4. `[需独立玩家验证]` 主巢 24 关板、接货、纪事和逐关痕迹是否形成“回家／共同体”，还是仍像关卡选择与结算页；完成后去向是否清楚？
5. `[需独立玩家验证]` schema v3 单存档、整候检查点恢复、旧 v2／旧 Journey 迁移、失败重试、重飞不重复奖励、继续／新旅程确认和无障碍设置是否符合玩家预期？
6. `[需 Alan 确认]` 当前名称、语气、四季视觉、角色、蜂巢、UI、8 轨音乐与 16 条动作／环境音频候选是否可进入定稿；哪些候选必须重做？
7. `[开发者自测]` clean macOS／Windows／Web 候选包能否从商业标题全程走到结局，并通过存档升级、强退、性能、音频和包内容审计？
8. `[需独立玩家验证]` 24 关完整首轮中有多少是有判断的行动，多少是无决策往返、说明阅读或重复固定；18～24 小时目标是否真实成立并支持 Demo 边界与未来售价？

当前仍是封闭开发构建。实现事实、自动化和资产哈希都不能替代 Alan 最终批准、真实设备 QA 与独立外部玩家证据。

### Steam Demo 深化资料（SD-v1）

- [Honey 正式版技能树 · 四园蜜宴，五章与三条通关买序](docs/design/honey-four-gardens.md) · [可逐档追溯前置的技能图](docs/design/honey-four-gardens-atlas.html)
- [Honey 技能树文字初稿 · 按《龟龟潜海记》逐枝对照](docs/design/honey-shelldiver-skill-tree-v1.md) · [六向成长路线图](docs/design/honey-skill-progression-v1.svg) · [两作对照与首次备粮条件图](docs/design/honey-shelldiver-skill-tree-v1.svg)
- [Honey 完整游戏成长 v2](docs/design/honey-growth-tree-v2.md) · [全树购买样机](docs/design/honey-growth-atlas-v2.html) · [池岸花湾动作对比](docs/design/honey-flower-bay-v2.html)
- [Honey 成长手册 v1 设计稿 · 树形、14 档价格与三条封罐路线](docs/design/honey-growth-tree-v1.md)，附[六边形总图](docs/design/honey-growth-tree-hex.svg)和[材料与成长对照](docs/design/honey-material-growth-map.md)。
- [《龟龟潜海记》技能树与 Honey 0.32 对照](docs/research/shelldiver-skill-tree-study.md)（正式版位置图与购买证据、GX 逐级价表、池岸同预算路线实验）。
- [Shelldiver 系统研究与数值对照](docs/research/shelldiver-systems-deep-dive.md)（来源/推导/未知分列）。
- [Shelldiver 完整实机研究：覆盖与续接记录](docs/research/shelldiver-fullplay-checkpoint.md)（10%额度检查点暂停、未完成；已保存[86张实机图证清单](docs/research/shelldiver-S11-captures.json)，含[地图/美术/交互研究方法与媒体归档](docs/research/shelldiver-fullplay-checkpoint.md#study-method)、实际时码和缺口）。
- [Shelldiver 11月5日增量报告](docs/research/shelldiver-increment-2026-11-05.md)（第三趟购买、跨趟库存、400/500/700/800/1000米局部地图、经营便利和终局；新增61张图证，设计采用待Alan评议）。
- [Shelldiver Windows 实机验证方案](docs/research/shelldiver-windows-verification.md)（待执行：先完成视频研究，再做设备能力探测、存档保护与控制实验）。
- [采蜜 Demo 环境支撑与地貌审计](docs/research/nectar-environment-grounding-review.md)（0.24 结构证据与三地改法；尚未实施，待视频研究归纳后落实改善）。
- [Honey Steam Demo 发行准备与中英商店材料](docs/release/nectar-demo-steam-macos.md)（Windows x64 首发，macOS 签名与公证独立跟进）。
- [美术评审手册可编辑源](docs/art/nectar-demo-art-review.json)与[构建脚本](tools/build_nectar_art_manual.py)。这是0.22历史手册，含本轮已调整的四点庭院；0.23变化见下方回执，尚未获专业评审。

- [0.27地图与手绘界面回执](docs/production/nectar-demo-027-map-style-receipt.md)
- [0.26采蜜与振翅动作回执](docs/production/nectar-demo-026-actions-receipt.md)：本批授权范围、验收及成本覆盖；实施验证中。
- [0.24动作与材料修订回执](docs/production/nectar-demo-024-feedback-receipt.md)：本轮机制、原生动态与交付证据。
- [庭院蜂房与伪俯视花田：退回及返工](docs/production/nectar-environment-grounding-receipt.md)：4150整体美术退回；按最新“斜俯视地面＋侧视物件”提议接入庭院蜂房与采集区，沿#313/PR315 Draft实机验证，尚未获整体接受。
- [0.23反馈修订与验证回执](docs/production/nectar-demo-023-feedback-receipt.md)：十条反馈、v4兼容、原生与导出验证、证据及成本边界；[独立复核](docs/production/nectar-demo-023-independent-review.md)与[哈希摘要](docs/production/nectar-demo-023-evidence.json)。
- [0.22历史构建回执](docs/production/nectar-demo-022-build-receipt.md)：PR #300已合并，双入口与旧档隔离已验证；本轮变更见0.23回执。

- [池岸与紫花地：无天气地图与资源生成设计](docs/design/pond-violet-map-resource-design.md)
- [采蜜 Demo 0.25：研究应用与试玩回执](docs/production/nectar-demo-025-build-receipt.md)
