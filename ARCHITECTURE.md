# 项目结构与约束

## v0.6.5.1 普通版

- `core/anchor.gd` 在行动日志完成或快测触发后设锚。只读 `state.anchor` 整份替换，普通历史共享引用。锚点不含自身、历史、地形或区域归档。返回时复制动态局面，取用同区静态数据与当前调参，再写入返回类型和扣率并清历史。确认强化调用 `Anchor.commit(run)`。
- `hunt.gd` 的 gross、quote、pay 分别计算原额、预览折减与实际到账。阶段统计 return_used 标记实际发生返回的阶段，结算段 retry 为 manual、death 或空串。gold、xp 为实得，gold_cut、xp_cut 为扣减。换图成功后再结算并随战绩归档。
- `ui/anchor_ui.gd` 绘制 HUD、死亡与确认界面。特殊返回裁掉场景录制的废弃分支。接管不创建缺失的锚点，也不允许返回到接管前。旧版场景继续兼容格式 1。

## v0.6.5 普通版

- core/orders.gd 提供双职责分配、路口评分、限距可达性和参猎攻击席。tactics.gd 负责普通感知、通知和名额，formation.gd 只执行当前分工。paths.gd 在预编译通行边上优先沿距离递减方向试走，受阻分级放宽搜索，完整 BFS 兜底。预览在一次性副本上模拟等待。
- hunt.gd 保留顶层 active 兼容 Lab，stage 0/1/2 对应 gather、pack、rage。resolve 在行动后采样并按存活推进。hunt.metrics 保存每轮各阶段与余波，directions 是行动后未被怪占用的可通行方向数分布，不扣红格。boxed 为至少三面邻怪。world.gd 换区成功后结算，summary.hunt_phases 随战绩归档。怪物新增状态均为标量或格坐标，动态统计和刺激窗口随历史独立复制。
- settings.gd 登记参数，profiles.gd 只在读取旧档副本时补缺。ui/hunt_panel.gd 提供 F2 子页。scenes.gd 保留格式 1 的 923 旧核心指纹与迁移分支。Lab 保留 active 汇总，新增分段记录与报告。

## v0.6.4.1 场景库

- game/scenes.gd 用 Zstd 压缩的 Godot Variant 保存 .stm，禁用对象反序列化。格式 1 含初态、静态地形、节点差量、来源、版本、核心指纹、Lab 同格式路线与强化下标。未保存嵌套历史。更改不兼容状态结构时提升 FORMAT，并保留对应旧版。内置 game/scenarios/923.stm 独立于数据库和生成器。
- ui/scenario_panel.gd 暂存原 Run，切换独立实验 Run，屏蔽存档、跨区和预设入口。改墙重新检查连通性、邻接、路径与巡逻区。静态图层如原主路仍是原生成标注。
- lab/archives.py 与 archive_trial.gd 只在首次导出旧回放时重建初态，复用 ai_probe 核对逐步记录。固定模拟由 trial.gd 直接取模板起点，复用原策略、检查、报告和数据库。

## 普通版 v0.6.4 · 全新战术

- core/tactics.gd 按一次有效行动依次感知、通知、分配追击和攻击名额、安排职责及行动顺序。core/formation.gd 只用可见信息和旧位置规划，复用通行、射线与寻路。预警和碰撞仍由 pursuit.gd 结算。狂猎参与者走原有分支，进入和退出通过 hunt.gd 重置战术记忆。旧版行为由 tactics 开关切回 engagement.gd。
- 记忆、保护、冷却、排队、职责、移动目标等均为怪物标量或向量，随原快照复制。行动内移动占用与让位记录不跨步。ui/brain.gd 管理战术调试，overlay.gd 画目标、路径和记忆。参数在 balance.cfg 的 combat 段。旧档仅内存补缺，编号 -2 / -1 为 v0.6.3 / v0.6.2 只读默认，0 为本版默认。

## 普通版 v0.6.3 · 短兵相接

- core/engagement.gd 统一处理普通怪追击、攻击名额、退让和统计。pursuit.gd 在玩家行动后、怪物移动前统一分配，再按原顺序逐只结算。hunt.gd 负责参与者豁免与收尾。名额和计时为怪物标量字段，快照沿用 history.gd。state.stats 是全局累计，state.peaks 分普通与狂猎，切区深拷贝到 records 后重置。
- balance.cfg 中 combat 段加入协同参数，close_combat、close_map 保存 03 相对默认的差异。改默认时复核 Store.comparison 的基准。profiles.gd 只在内存为旧档补齐新增字段。内部编号 -1 为上一版默认，0 为当前默认，1～3 不变，4 起按原编号连续扩容。ui/presets.gd 只绘制可见的 10 行，读上一版时使用对应 .bak，载入不会改写命名档。

## game/ v0.6.2 · 重开与预设

- core/profiles.gd 管理只读默认值与旧档、校验和新局创建。运行时属性扣除 growth.taken 对应的加成得到开局属性。实际刷新上限覆盖在 state.cap_overrides 中参与快照，population.gd 在布怪前应用。
- ui/presets.gd 管理下次重开的参数、地图草稿、种子模式、输入框和预设确认。main.gd 统一 R、结束再来、快测入口。手工图与随机图共用重开逻辑。配置不存地图实体和回溯历史。
- user://presets_062 下各档独立，1 自动、2 切换前备份、4～9 为六个手动档。0 和 3 为只读来源。先写临时文件，再读回校验，旧有效文件轮换为 .bak。存档测试使用独立测试目录。

## game/ v0.6.0 普通版

当前实现以下述为准。Run 初始化先提供手工图，普通入口调用 campaign 进入随机图。旧图和测试入口仍可单独调用。工程继续使用 Godot 4.6.3 和 GDScript。

1. core/world_config.gd 读取 balance.cfg 的 world 段，限定参数范围，管理主题池和独立的 user://world_060.cfg。core/world.gd 确定出生点、阶段、设施、下一图种子和出口。core/random.gd 的 fresh 仅在新局或主动换种子时取时钟值。地形与布置使用本图局部序列，战斗与升级各自的随机进度独立保存。
2. core/terrain.gd 在封闭外圈内散布格边墙、短掩体、环路、窄道和死路模块，再开广场、支路及多条通向出口的主路。按连通块开桥。主路和模块可相交，生成倾向和最终墙率、实际环路数分别记录。
3. core/survey.gd 检查尺寸、外墙、起点空间、全部通路、设施、资源和怪物安全距离。在 run.can_cross 判定的图上用广度优先搜索计算路径。独立环路数为边数减节点数加一，四向全通计为开放格，连续双出口格链用于近似窄道长度。软指标只给提示。失败记录种子和原因，按顺序换种子最多重试 20 次，最后使用封闭外圈的开放场地，换图彻底失败保留原状态和历史。
4. core/population.gd 根据可达面积、候选格和安全距离放置怪物与资源。商店按纵向行距放置。优先在风险区布守卫，紫晶倾向出口、死路与风险区，红心按高度分带，蓝豆优先富集区和普通路。core/paths.gd 将合法邻接压成整数表，每次行动用临时占位表同步怪物移动，追击共用忽略占位的到玩家距离下界，绕行受阻时放宽搜索再回退至完全搜索。保留原有方向优先级。
5. core/history.gd 快照共享只读 map、edges、board、已完成记录和巡逻区域。锁定格、怪物状态、可拾取物、统计、随机进度和其他可变数据独立保存。引入可破坏墙时须先拆分动态数据并重新生成通行表。换图只带走成长和统计，每图按 baseline 取差，past 累计此前狂猎数据。新场地成功生成后才提交切换。
6. ui/camera.gd 负责地图坐标变换、缩放、跟随和拖动，arena.gd 绘制地板和格边，world_ui.gd 处理地图标记、交互和战绩，atlas.gd 管理参数草稿、传送、图层及报告。main.gd 在出口过场锁定输入，暗场中仅调用一次 travel。动画与检测报告均不推进游戏时间。

## game/ v0.5.0 普通版（历史与手工图）

- 本节覆盖下方旧版实现描述。普通版不读取 shared/。core/settings.gd 载入 balance.cfg，约束数值并保存至 user://combat_050.cfg。启动只读项目默认，手动载入时缺少新版文件则按顺序只读兼容 user://combat_043.cfg、user://combat_04.cfg，REPLACED 仅指定 04 旧版需要更新的参数，其他缺项使用默认值。core/run.gd 只在重开时应用整份预设。配置中 blind 和 length 独立，界面换算最近与最远格。地图从 ruins.txt 读取 30×21，v 为紫晶，墙线 61×43，ui/arena.gd 每格 30 像素，全图可见。
- core/navigation.gd 统一地格距离、连通区、视线与寻路。core/pursuit.gd 的 create 创建每只怪的巡逻表和初始行动进度，advance 只随有效行动执行，依次观察、处理原锁定或准备攻击、移动和搜索计时。run.act 与 attack、wait_turn 统一走 clock.submit，can_act 按种类验证后只记一次历史。run.resolve 在 move 分支处理碰撞、进格回能及拾取，在 attack 分支扣能并调用 weapon.fire，wait 直接进入怪物阶段。player.energy、move_dir、attack_dir、dir 与日志随 state 回溯。Q 合并四个方向的 weapon.cells 并标记各格目标。core/forward.gd 的 rays 由玩家、怪物、预览共用。锁定格直接存入敌人字典，释放时不重算。
- run.resolve 将出发格传给 Pursuit.advance，预测时传当前格。若已进格，move 对指向玩家落脚格的移动让位，wait 留 1。若玩家没移动，检查格边、移动时机和本步接触编号，允许贴身撞击优先于新锁定。原锁定独立处理。collision 事件记录发起者与方向，hit 的 source 区分普攻和碰撞，显示不驱动战斗。
- core/damage.gd 生成 state.coins，core/growth.gd 进格先加 state.gold 再收豆。怪物全部字段、规则和资源置于 state，history 深复制。巡逻选点与奖励独立使用 random.gd。预览走副本，不改游戏随机种子。
- ui/lab.gd 处理调试页、角色选择和参数存取，ui/overlay.gd 在输入后刷新范围，绘制只读取。选中用 id 查找，禁止在回溯后复用旧怪物引用。game/tests/play.gd 回放两条完整模式路线和一条固定清场路线。

### 狂猎与刷新

- 仍由 clock.submit 验证和记历史。run.resolve 处理玩家输入、更新最高行与参与者、原有追击、成长、入界怪物、按旧阶段补怪、最后切换阶段和检查目标。阵亡步停止补怪，不发存活奖。stats 记录成功移动、攻击、空挥、等待和实际受到的伤害。击杀、行动和金币复用原计数。
- core/hunt.gd 管 state.hunt 的 phase、left、value、highest、轮次、击杀和奖励。enter 是阶段切换入口，按新旧刷新规则决定是否重计。enlist 和 release 改参与标志、目标与移动进度，保留已有 locked 和 warning。navigation.visible 与 pursuit 按 wild 标记取实际视野、充能、预警及移速。damage.hit 依据死亡时标记累计击杀。普通与狂猎共用战斗代码。
- core/spawning.gd 从玩家格广度优先搜索。按父格计算路径距离，每格最多入队一次。candidates 只读，供 F2 图层与实际补怪共用。batch 将候选按遮挡和最后移动方向分组，用 random.gd 无放回抽取，不改资源层。刷新策略由阶段及开关推导，spawn_left、rng、next_id 和怪物 dynamic 标志均在快照中。调试近身生成标为 test。
- 目标达成标记 complete 进历史，实际行动触发一次统计弹窗，可继续或回溯。调试参数与切换阶段清历史，单独保存预设不推进世界。预览只在输入后计算，_process 不执行游戏动作。

## 格边墙 · 三个独立工程

- 每个工程的 core/edges.gd 从 *.walls.txt 读取边，尺寸为 (2×宽+1) × (2×高+1)。横纵交点用 +，中心用 .，横边用 -，竖边用 |，空格为开口。A、B 依次合并 shared/ 下的 zone3、zone2、zone1，接缝校验后只保留一次。state.edges 随快照恢复。
- walkable 只检查格子在图内。相邻格 a、b 通过 run.can_cross(a,b) 查询公共边，文件坐标为 a+b+Vector2i.ONE。无边数据的微型单元测试地图仅封闭外圈。寻路扩展与实际移动都要查边，防止绕行距离较短的敌人直接穿墙。
- forward.cells 同时供攻击和 Q 使用，宽攻击先判断侧向通路。arena 在地面和危险色层之上绘制墙线，跨区箭头只标实际缺口。A 的追猎者独立判断追击方向，不走普通寻路。

## Demo B 的潮汐

- demo_b/ 从 A 独立派生，使用 StarMossDemoB 数据目录。两版读取同一 shared/，仅 B 读取 demo_b/tide.cfg。AI、地图激活、首次奖励、武器和随机数沿用 A 的普通战斗行为。B 不含 A 专属危险事件。
- core/tide.gd 封装阶梯式潮汐。create 读取每区四组参数。tick 每次只推进一个有效行动，begin 同步阶段剩余和下行倒计时，finish 累计轮次。forecast 取相同目标标记待淹没区域，danger 按完成数封顶为 4。今后如需其他潮汐类型，可替换该模块的阶段推进函数。
- core/regions.gd 保管分区与落脚伤害。state.regions[i].tide 保存参数、轮次、阶段、倒计时、当前及目标水位、完成数。各区的 active、steps 与全局 highest、paused_tides 同属快照。由行号和区域水位推导淹没状态，豆子数据始终保留到实际拾取时。
- run.resolve 在进格时以当时水位判断拾取，处理战斗后只对出发区调用 advance，再由 expose 判断最终格和终点。ui/arena.gd 的脉冲只重绘预警，绘制和帧时间不改变游戏状态。测试入口见 TESTING.md。

## 纵向对照试验

- 纵向工程基于 v0.3.0 时期的战斗规则。demo_a/ 是单独复制并修改的 Godot 工程，使用独立的 StarMossDemoA 数据目录。程序从工程同级 shared/ 读取固定地图、基础数值、普通敌人和资源放置，A、B 共同使用。仅 A 读取 demo_a/danger.cfg。当前按源码运行，导出时需要额外处理工程外 shared/ 路径。
- demo_a/core/regions.gd 由上至下读取 zone3、zone2、zone1。内部区域编号为 0～2，按高度反向映射。state.regions 保存激活标记、普通敌人出生点与初始数值、累计步数、当地危险、雾高和进度、开关、追猎者状态。怪物记录自身区域、碰撞伤害、初始生命、行动间隔、类型和剩余等待。历史深复制包含这些数据以及 current、highest、won、goal 和奖励随机状态。
- run.resolve 先记出发区，碰撞后成功入格时激活目标区、发首次奖励、吃豆并攻击。同区行动再执行敌人阶段。Regions.advance 只推进出发区，Regions.expose 按最终位置扣血和判定终点。最后结算经验。新增配置键按 fog_ 和 hunter_ 区分，不能覆盖普通攻击 interval。伤害保留小数，A 的毒雾以 0.5 点为单位向上取整。
- ui/main.gd 的 refresh 从玩家行号推导 13 行窗口，限制在 0～62。arena.gd 绘制相同窗口的地图与雾，HUD 独立。回溯不缓存区域对象，按恢复后的 state 重画。

Godot 4.6.3，GDScript，兼容渲染模式，Windows 本地开发。不依赖第三方插件、网络服务或 C# 编译。工程根为 game/，文档和原策划资料留在工程外。

## v0.3.0 历史实现 · 一步如何结算

1. main.tscn 挂载 ui/main.gd，收到有效按键后调用 run.act。按键重复事件被过滤。
2. core/clock.gd 负责接受行动、判断有效性、记历史并发起结算。以后切换时间制时替换时钟驱动。core/run.gd 负责建局、行动顺序、查格、回溯、结束与调试入口。
3. core/damage.gd 是伤害结算入口。core/forward.gd 实现初始武器的 on_move 和 cells。替换武器不改移动。若后续职业需要监听其他行动事件，再扩充接口。
4. core/pursuit.gd 从玩家格广度优先寻路。每个需要追击的阶段共用一张距离表，按敌人顺序检查占位。core/random.gd 是唯一玩法随机入口。
5. 结算结束后界面读取 state 和 events。动画使用上一位置和经过的显示时间，不反向修改局面。ui/arena.gd 绘制地图，pixels.gd 存原创点阵，hud.gd 管信息与按钮，audio.gd 合成短音。视口 1280×800，等比缩放。

## 回溯边界

- run.state 是局内结果的唯一数据源，包括地图、规则副本、玩家、敌人数组、等待计数、下一个编号、随机数状态、击杀、步数、结束标记、无敌和行动记录。仅放值类型、数组和字典，禁放会共享可变引用的 Node、Resource 或自定义对象。
- core/history.gd 在有效行动前用 duplicate(true) 深复制，超限移除最早帧，回溯弹出末帧替换整个 state。历史容器本身必须在快照之外。当前地图规模小，先使用完整快照。
- 角色对象引用不可跨回溯缓存。地图回溯后重新绘制。显示开关、声音、动画和特效事件不进历史。预测在临时副本上执行追击并恢复原状态和事件，不消费真实随机数。
- core/growth.gd 管理成长。ruins.txt 的 o（普通豆）和 h（生命豆）解析至 state.beans，地形仍视为空地。成功进格触发 collect，生命立即结算。敌人阶段结束后 settle 汇总本行动的 bean 与 kill 事件，统一给经验。预测不调用 settle。
- state.growth 包含 level、xp、needed、pending、rolls 和 taken。奖励抽取与追击分别使用 growth.rolls.rng 和 state.rng，共用 random.gd 算法。升级时固定三个不同属性的键并加入 pending。UI 的 selected 仅表示临时高亮，确认前不修改局面。
- run.claim 检查资格、从队首取一份、结算后清空历史。不推进时间，保留其他奖励。未来购买成功后也调用 Anchor.commit(run) 同步锚点。不在升级、预览或失败交易时清空。
- balance.cfg 的 [growth] 节配置经验、回血、门槛和强化增量。F2 加经验直接调用 grant，不计步、不清历史，下次回溯至更早的行动前快照时同时撤销调试经验。
- 静态表来自 balance.cfg，边界在 run.gd 的 BOUNDS，偶数宽度向上修成奇数。ruins.txt 用 . 表示地、P 表示出生点、E 表示敌人。当前界面和装饰按 21×15 布置，调整尺寸须同步改界面。
- 导出 Windows 版本时需要安装与引擎匹配的模板，并在导出过滤器明确包含 *.cfg、*.txt。当前按源工程运行。
