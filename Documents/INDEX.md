# 据点自走棋 — 文档索引

> 帝国循环 · 回合制自走棋 · PvE 据点 · Godot 4.6 · **竖屏俯视平面战场**（皇室战争式；过渡沙盘仍为斜 45°）

玩法方向以 [GAME_VISION.md](./GAME_VISION.md) 为准。已经写进代码的规则以 Features 里标明「已实现」的为准，并与代码对照。**未实现条目不得当作可玩功能。**

## 快速导航

| 文档 | 说明 |
|------|------|
| [ARCHITECTURE.md](./ARCHITECTURE.md) | 当前工程状态、目录、系统划分 |
| [DEVELOPMENT_WORKFLOW.md](./DEVELOPMENT_WORKFLOW.md) | Agent 职责、纵切片、L0–L5、轻量/完全验收 |
| [GAME_VISION.md](./GAME_VISION.md) | 这是什么游戏、边界、当前做到哪 |
| [Features/PVE_AUTOCHESS_LOOP.md](./Features/PVE_AUTOCHESS_LOOP.md) | **原型已落地** · 经营→部署→自动战（最小） |
| [Features/PVE_BUILDINGS_RESOURCES.md](./Features/PVE_BUILDINGS_RESOURCES.md) | **原型已落地** · 金+木、金矿、箭塔 |
| [Features/PVE_OUTPOSTS.md](./Features/PVE_OUTPOSTS.md) | **原型部分落地** · 2 据点 + 简单波次 |
| [Features/TURN_CLOCK.md](./Features/TURN_CLOCK.md) | **回合钟**（过渡沙盘 · 已实现） |
| [Features/GRID_BOARD.md](./Features/GRID_BOARD.md) | **过渡沙盘**方格盘 · 2D 斜 45°（非 PvE 方向） |
| [Features/LAKE_FOREST.md](./Features/LAKE_FOREST.md) | **湖泊 / 树林** · 成簇开局 · 湖清燃 · 林挡攻 |
| [Features/UNITS.md](./Features/UNITS.md) | **战术单位** · 移动距离 / 对手移力池 · 触发被动 |
| [Features/ATTACK_KNOCKBACK.md](./Features/ATTACK_KNOCKBACK.md) | **近战击退** · 邻格/射程1 · 受阻×1.2 · 碰撞+1 · 远程不推 |
| [Features/KNIGHT_CHARGE.md](./Features/KNIGHT_CHARGE.md) | **盾卫冲撞** · 方向最多 3 格 · 路径伤+撞开 · 撞墙自伤 3 |
| [Features/COMBAT.md](./Features/COMBAT.md) | **普攻 / 胜负 / 对手 AI**（过渡） |
| [Features/WOLF_CAVALRY_INTENT.md](./Features/WOLF_CAVALRY_INTENT.md) | **狼骑兵意图状态机** · 移动攻击/血|加 · 意图角标 |
| [Features/ENEMY_CONFIGS.md](./Features/ENEMY_CONFIGS.md) | **敌人配置池**（过渡）· 非据点波次 |
| [Features/CARD_ACTIONS.md](./Features/CARD_ACTIONS.md) | **卡牌行动层**（过渡）· 移/攻卡 · STS 抽弃 |
| [Features/BURN_STATUS.md](./Features/BURN_STATUS.md) | **燃烧状态** · 爆爆燃爆 / 死亡点燃 |
| [Features/DEPLOYMENT.md](./Features/DEPLOYMENT.md) | **部署** · 过渡左半盘已实现；新方向未实现 |
| [Features/ASSASSIN_STEALTH.md](./Features/ASSASSIN_STEALTH.md) | **刺客** · 瞬移 · 隐身被动/主动 |

## 仓库里有什么

```
据点自走棋/
├── Documents/
├── scenes/main/main_menu.tscn    # 主菜单
├── scenes/main/sandbox.tscn      # 过渡沙盘（旧战术对战仍可跑）
├── scripts/core/turn_clock.gd    # 回合钟
├── scripts/cards/                # 卡牌行动层（过渡）
├── scripts/map/                  # 方格盘视图与配置
├── resources/map/board_config.tres
├── scripts/autoload/game_settings.gd
├── tools/install_godot.sh
├── tools/run_light_verify.sh
└── tools/run_verify_runners.sh
```

## 推荐 `res://` 结构

| 路径 | 职责 | 状态 |
|------|------|------|
| `scenes/main/main_menu.tscn` | 主菜单，进入沙盘或退出 | **已有** |
| `scenes/main/sandbox.tscn` | 过渡沙盘：方格盘、回合 HUD、底栏手牌 | **已有** |
| `scripts/core/turn_clock.gd` | 玩家/对手交替，回合数 | **已有（过渡）** |
| `scripts/cards/` | 行动卡、三库、抽弃 | **已有（过渡）** |
| `scripts/autoload/game_settings.gd` | 音量与全屏设置存档 | **已有** |
| `scripts/ui/main_menu.gd` | 主菜单 | **已有** |
| `scripts/ui/sandbox.gd` | 沙盘界面（接入棋盘与手牌） | **已有** |
| `scripts/map/` | 方格盘 2D 视图、`BoardConfig` | **已有** |
| `resources/map/board_config.tres` | 盘尺寸、格距、镜头 | **已有** |
| `assets/fonts/` | 中文 UI 字体 | **已有** |
| 经营 / 据点 / 波次 / 自动战 | 新循环系统 | **未做** |

## 引擎配置摘要

| 项 | 值 |
|----|-----|
| 引擎 | Godot **4.6**（安装脚本固定 4.6.3） |
| 项目名 | 见 `project.godot` `application/config/name` |
| 版本 | 见 `project.godot` `application/config/version` |
| 特性标签 | `4.6`, `GL Compatibility` |
| 渲染器 | `gl_compatibility` |
| 窗口 | 393×852（iPhone 14 Pro 竖屏逻辑点），桌面覆盖 786×1704；`canvas_items` + `expand`；handheld 竖屏 |
| Web | `export_presets.cfg` 单线程 Web；GitHub Pages：`.github/workflows/deploy-pages.yml` |

## 当前里程碑（代码 / 文档对齐）

| 模块 | 状态 | 说明 |
|------|------|------|
| 愿景转向文档 | 已合入 | |
| 主菜单/沙盘占位文案 | 已合入 | |
| **最小 PvE 原型** | 当前 | 平面俯视 + 金木/建筑/部署/自动战/据点 |
| 过渡：回合钟 / 方格盘 / 卡牌战 | 仍可玩 | 备份 `backup/pre-pve-autochess-20261207` |
| 时代 / 更多建筑与资源 | 未实现 | |
| 部署完整 UI / 建筑部署 | 未实现 | |
| 据点分化 + 波次表资源 | 未实现 | |
| 自动战完整表现 | 未实现 | |

## 还原旧主轴

战术战棋完整状态备份在远程分支 `backup/pre-pve-autochess-20261207`（对齐转向前的 `main`）。
