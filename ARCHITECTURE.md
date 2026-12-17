# 项目结构与约束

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

- game/ 是 v0.3.0 基础版。demo_a/ 是单独复制并修改的 Godot 工程，使用独立的 StarMossDemoA 数据目录。程序从工程同级 shared/ 读取固定地图、基础数值、普通敌人和资源放置，A、B 共同使用。仅 A 读取 demo_a/danger.cfg。当前按源码运行，导出时需要额外处理工程外 shared/ 路径。
- demo_a/core/regions.gd 由上至下读取 zone3、zone2、zone1。内部区域编号为 0～2，按高度反向映射。state.regions 保存激活标记、普通敌人出生点与初始数值、累计步数、当地危险、雾高和进度、开关、追猎者状态。怪物记录自身区域、碰撞伤害、初始生命、行动间隔、类型和剩余等待。历史深复制包含这些数据以及 current、highest、won、goal 和奖励随机状态。
- run.resolve 先记出发区，碰撞后成功入格时激活目标区、发首次奖励、吃豆并攻击。同区行动再执行敌人阶段。Regions.advance 只推进出发区，Regions.expose 按最终位置扣血和判定终点。最后结算经验。新增配置键按 fog_ 和 hunter_ 区分，不能覆盖普通攻击 interval。伤害保留小数，A 的毒雾以 0.5 点为单位向上取整。
- ui/main.gd 的 refresh 从玩家行号推导 13 行窗口，限制在 0～62。arena.gd 绘制相同窗口的地图与雾，HUD 独立。回溯不缓存区域对象，按恢复后的 state 重画。

Godot 4.6.3，GDScript，兼容渲染模式，Windows 本地开发。不依赖第三方插件、网络服务或 C# 编译。工程根为 game/，文档和原策划资料留在工程外。

## 一步如何结算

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
- run.claim 检查资格、从队首取一份、结算后清空历史。不推进时间，保留其他奖励。未来购买成功后也调用 history.clear()。不在升级、预览或失败交易时清空。
- balance.cfg 的 [growth] 节配置经验、回血、门槛和强化增量。F2 加经验直接调用 grant，不计步、不清历史，下次回溯至更早的行动前快照时同时撤销调试经验。
- 静态表来自 balance.cfg，边界在 run.gd 的 BOUNDS，偶数宽度向上修成奇数。ruins.txt 用 . 表示地、P 表示出生点、E 表示敌人。当前界面和装饰按 21×15 布置，调整尺寸须同步改界面。
- 导出 Windows 版本时需要安装与引擎匹配的模板，并在导出过滤器明确包含 *.cfg、*.txt。当前按源工程运行。
