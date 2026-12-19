# 后续开发协作

- game/ 和 启动游戏.cmd 为普通版 v0.6.2。制作人要求普通版独立迭代，未明确安排移植前，不将普通版的新战斗、数值、地图或调试功能同步到 A、B 和 shared/。A、B 从 v0.3.0-a.1、v0.3.0-b.1 分别迭代。旧版留在 Git 标签和 releases/。修改 A 或 B 前先读对应的 DEMO_A.md 或 DEMO_B.md。工程分别为 demo_a/、demo_b/，入口为 启动Demo_A.cmd、启动Demo_B.cmd。shared/ 只放对照方案共用的地图与基准数值。A 的危险和 B 的潮汐分别由各自工程配置。共用配置变动后回测两个工程以及 tests/compare_routes.gd。

- 与制作人使用简体中文，以玩家能理解的方式说明玩法变化、试玩步骤、风险和临时设定。先读 README、GAME_DESIGN、TODO、TESTING、ARCHITECTURE 和近期 CHANGELOG。最新制作人指示优先。
- 保护 outputs/ 和 work/ 内已有策划档案。不要把原始文档、工具缓存、截图或构建包混入源码提交。不要覆盖用户改动。每个稳定阶段保留可还原版本。
- Godot 工程在 game/。规则放 core/，显示放 ui/，数值改 balance.cfg，随机图参数改 [world]，旧手工图格子改 ruins.txt，墙改 ruins.walls.txt。三版移动、追击、预览与攻击一律通过 run.can_cross 判断相邻格通行，A 的穿墙追猎者例外。仅在制作人明确安排通用移植时同步并回测三个工程。不要在动画或帧更新中结算行动。普通版只用方向键主动攻击，WASD 移动回能，空格等待。新武器通过 fire 与 cells 接入。保护旧版 combat_04.cfg 和 combat_043.cfg，combat_050.cfg 仅导入，旧地图单档使用 world_060.cfg，完整预设使用 presets_062/。R 保留当前调试参数，默认设置只读。预设测试使用隔离目录并回测 profile_scene。狂猎与刷新分别由 hunt.gd 和 spawning.gd 管理。每次改动回测 core_test、hunt_test、play 和 scene_test。随机图回测 world_test、world_scene，生成或寻路改动再跑 batch 与 perf。
- 影响结果的数据必须放在 run.state 并支持快照。board、edges、map、巡逻区和归档战绩只读共享，动态状态必须独立复制。地图随机流与战斗、升级独立。新增随机行为统一用 core/random.gd。禁止历史嵌套、预览消耗玩法随机数、按帧推进冷却。
- 每次有效行动只产生一份快照。自动升级、打开或关闭奖励面板不清历史。确认换图、确认强化、成功购买必须清历史且保留上限。不要暗改已定规则。
- 非关键未定项可临时处理，记录到 GAME_DESIGN。重大玩法分歧交由制作人决定。不要提前制作超出当前阶段的系统。
- 每次改动更新 CHANGELOG，重要阶段同步相关文档和 TESTING。交付前跑逻辑与界面回归，复核实际窗口与启动器，区分已测试结果和假设。
