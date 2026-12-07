# 据点自走棋：项目级工作规则

## 开始工作
- 用中文沟通；先读 [Documents/INDEX.md](Documents/INDEX.md)、相关设计文档和目标模块；检查 `git status`，保留用户修改。
- 设计意图来自 [Documents/GAME_VISION.md](Documents/GAME_VISION.md) 与 `Documents/Features/`。现有行为来自代码、场景与资源。发现冲突要说明，不把建议写成已完成。
- 写文档时遵守 [Documents/DEVELOPMENT_WORKFLOW.md](Documents/DEVELOPMENT_WORKFLOW.md)「养成规范」：**当前不做的默认不写进规格**。
- Godot 4.6、GDScript。默认入口 `scenes/main/main_menu.tscn`。沙盘占位是 `scenes/main/sandbox.tscn`（当前为过渡战术沙盘）。
- Cloud Agent 环境应提供 PATH 上的 `godot`（4.6.3）；可用 `GODOT_BIN` 覆盖。安装：`bash tools/install_godot.sh`。Headless 验证：`bash tools/run_light_verify.sh`，完全验收再跑 `bash tools/run_verify_runners.sh`。GUI 验收用桌面 DISPLAY（常见为 `:1`）；无声卡时引擎会回退 dummy 音频驱动，属预期。
- 用户当前请求优先于项目默认规则；只解决当前范围，不顺带重写游戏系统。
- **提出需求时先问验收方式**（见 [Documents/DEVELOPMENT_WORKFLOW.md](Documents/DEVELOPMENT_WORKFLOW.md)「验收方式」）：**轻量** = `bash tools/run_light_verify.sh` 加载通过即可，效果由用户验；**完全** = 现行 runner + 按 L 级 QA/GUI。未指定先问再做。

## 游戏约束
- 这是**帝国时代 4 核心循环的回合制自走棋化，且为 PvE**：玩家经营 → 部署 → 自动战；敌方是地图上若干据点（前哨/兵营/主城），无村民镜像运营，按波次表出兵；目标拔据点/主城。见 [Documents/GAME_VISION.md](Documents/GAME_VISION.md)。
- 部署方向：己方半场摆单位与建筑；备战席；人口限制；开战锁定；据点不部署。完整循环**尚未实现**；勿把愿景写成已可玩。
- **不是**：大地图 4X、长科技树、宗教/文化胜利、世界议会；也不是对称镜像自走棋运营。
- 仓库内现有方格盘、卡牌交锋、左半盘部署是**过渡沙盘**，仍可加载试玩，但不代表新循环已通。旧战术战棋完整状态见备份分支 `backup/pre-pve-autochess-20261207`。
- 已落地且仍可对照的过渡规则含回合钟等，见 [Documents/Features/TURN_CLOCK.md](Documents/Features/TURN_CLOCK.md) 与 INDEX 里程碑。
- 以后的数值放 `resources/` 下的 `.tres`，避免在脚本里堆正式点数。经营/波次等新数值资源尚未建立。
- 表现与逻辑分离。界面默认按 iPhone 14 Pro 竖屏逻辑点 393×852（约 19.5:9），竖屏，GL Compatibility。中文用 `assets/fonts/DroidSansFallbackFull.ttf`。

## 实现与验证
- 规范见 [CONTRIBUTING.md](CONTRIBUTING.md)。保留 `.uid` 和导入侧车，不提交 `.godot/`、`.artifacts/`、导出凭据、日志与缓存。
- 不编辑生成缓存、不批量重写场景/资源；修改共享 Resource 前判断是否需 `duplicate()`。
- **轻量验收**：`bash tools/run_light_verify.sh`；不跑全套 runner、不代做 GUI/效果验收。
- **完全验收**：按改动跑现有 `scripts/**/*_test_runner.gd`（或 `bash tools/run_verify_runners.sh`）。不删断言或屏蔽错误来使检查变绿。UI 须 GUI 证据；Headless 通过不代表视觉通过。
- 交付说明验收方式、原因、验证结果与未覆盖项；日志、退出码和证据必须一致。

## Sub-agent 流程
- 主代理负责需求、任务拆分、共享文件、集成和交付；小型串行修改由主代理完成。跨模块切片按 [Documents/DEVELOPMENT_WORKFLOW.md](Documents/DEVELOPMENT_WORKFLOW.md) 派专职角色；设计已定要落地用 `implement` skill，完整纵切片用 `vertical-slice` skill。
- Cursor 角色在 `.cursor/agents/*.md`，用 Task 委派。Customize 里看不见就不算已加载；改为手读对应 `.md` 再传合同。不能声称文件已自动加载。
- 每个纵切片自带目标等级 L0–L5。同时最多三个子代理。未触达的职业不强制到场。`project.godot`、共享场景与枚举由主代理统一修改。
- **完全验收**下：集成后 QA 按目标等级给出结论，reviewer 只读审查；阻断退回实现。L5 只修缺陷。验证用 `verify-godot`，画面用 `gui-acceptance`。**轻量验收**不派 QA/GUI，加载烟测即可。
- 切片等级不取代文档里的里程碑。里程碑描述已实现范围，L0–L5 描述当前切片质量。

## Git
- `main` 保持可验证；新工作使用 `feat/`、`fix/`、`docs/` 或 `chore/` 分支，按功能拆提交。Cloud Agent 分支名另服从当次任务给出的前缀。
- **玩家可见改动合入时须 bump** `project.godot` 的 `application/config/version`（主菜单下方显示 `v…`）；纯文档/工具链除外。细则见 [CONTRIBUTING.md](CONTRIBUTING.md)「应用版本号」。
- 不改全局身份、不强推、不重置用户修改。发布、可见性改变和版本打标按用户任务授权执行。
