# 据点自走棋 — 文档索引

> 帝国循环 · 回合制肉鸽自走棋 · PvE 据点 · Godot 4.6 · **纯 2D 俯视方格**（非斜 45°）

玩法方向与已实现范围以 [GAME_VISION.md](./GAME_VISION.md) 为准。Features 里标明「已实现」的才可当作可玩功能。

## 快速导航

| 文档 | 说明 |
|------|------|
| [ARCHITECTURE.md](./ARCHITECTURE.md) | 工程目录与系统划分 |
| [DEVELOPMENT_WORKFLOW.md](./DEVELOPMENT_WORKFLOW.md) | Agent 职责、纵切片、轻量/完全验收 |
| [GAME_VISION.md](./GAME_VISION.md) | 这是什么游戏、边界、当前做到哪 |
| [Features/SUPERCELL_UIUX.md](./Features/SUPERCELL_UIUX.md) | **设计指导（已批准）** · Supercell/CR UIUX 与视觉原则 |
| [Features/ROGUE_RUN_NODES.md](./Features/ROGUE_RUN_NODES.md) | **已实现（最小）** · 线性关卡远征（无选关，胜后自动下一关） |
| [Features/PVE_AUTOCHESS_LOOP.md](./Features/PVE_AUTOCHESS_LOOP.md) | **已实现（最小）** · 经营→部署→自动战 |
| [Features/PVE_OUTPOSTS.md](./Features/PVE_OUTPOSTS.md) | **已实现（最小）** · 双前哨与有限敌军 |
| [Features/DEPLOYMENT.md](./Features/DEPLOYMENT.md) | **已实现（最小）** · 己方下半场放置 |
| [Features/FLAT_BOARD.md](./Features/FLAT_BOARD.md) | **已实现** · 俯视平面格 |
| [Features/ECONOMY_BUILDINGS.md](./Features/ECONOMY_BUILDINGS.md) | **已实现（最小）** · 金木、AOE4 建筑名册、矛弓甲骑车、时代 |

## 仓库里有什么

```
据点自走棋/
├── Documents/
├── scenes/main/main_menu.tscn
├── scenes/main/run_map.tscn        # 兼容跳转（无选关；直进下一关）
├── scenes/main/match.tscn          # 战斗节点对局
├── scripts/game/                   # run / match / 自动战
├── scripts/map/flat_board_view.gd  # 俯视格
├── scripts/autoload/               # GameSettings / RunSession
├── assets/fonts/                   # 中文 UI 字体
├── tools/install_godot.sh
├── tools/run_light_verify.sh
└── tools/run_verify_runners.sh
```

## 推荐 `res://` 结构

| 路径 | 职责 | 状态 |
|------|------|------|
| `scenes/main/main_menu.tscn` | 主菜单 | **已有** |
| `scenes/main/run_map.tscn` | 兼容跳转（无选关） | **已有** |
| `scenes/main/match.tscn` | 战斗节点：经营/部署/自动战 | **已有** |
| `scripts/game/` | Run / Match / AutoCombat | **已有** |
| `scripts/map/flat_board_view.gd` | 俯视棋盘绘制 | **已有** |
| `scripts/core/project_load_smoke_test*.gd` | 轻量加载烟测 | **已有** |
| `assets/fonts/` | 中文 UI 字体 | **已有** |

## 引擎配置摘要

| 项 | 值 |
|----|-----|
| 引擎 | Godot **4.6**（安装脚本固定 4.6.3） |
| 项目名 | 见 `project.godot` `application/config/name` |
| 版本 | 见 `project.godot` `application/config/version` |
| 特性标签 | `4.6`, `GL Compatibility` |
| 渲染器 | `gl_compatibility` |
| 窗口 | 393×852（iPhone 14 Pro 竖屏逻辑点），桌面覆盖 786×1704；`canvas_items` + `expand`；handheld 竖屏 |
| Web | `export_presets.cfg`；GitHub Pages：`.github/workflows/deploy-pages.yml` |

## 当前里程碑（代码 / 文档对齐）

| 模块 | 状态 | 说明 |
|------|------|------|
| 绿场拆除旧战术沙盘 | **已完成** | 旧实现见备份分支 |
| 最小可玩 PvE 循环 | **已完成** | 金木、建筑、单位、据点/波次、自动战胜负 |
| 最小可玩线性关卡远征 | **本切片** | 线性序列、无选关直进、胜后下一关、败重开、时代一层 |
| 备战席 / 更多时代 / 数值 `.tres` 化 | 未做 | |

## 备份分支

- `backup/pre-greenfield-pve-20261207`
- `backup/pre-pve-autochess-20261207`

## 废弃说明

旧战术战棋 Features（卡牌、击退、狼骑意图、斜 45° 盘等）已删除。需要对照历史请检出备份分支。
