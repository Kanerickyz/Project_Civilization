# 翻牌闯关 — 文档索引

> 小丑牌味扑克翻牌 · 三轮九点 · 过线通关 · Godot 4.6 · 竖屏

玩法方向与已实现范围以 [GAME_VISION.md](./GAME_VISION.md) 为准。Features 里标明「已实现」的才可当作可玩功能。

## 快速导航

| 文档 | 说明 |
|------|------|
| [ARCHITECTURE.md](./ARCHITECTURE.md) | 工程目录与系统划分 |
| [DEVELOPMENT_WORKFLOW.md](./DEVELOPMENT_WORKFLOW.md) | Agent 职责、纵切片、轻量/完全验收 |
| [GAME_VISION.md](./GAME_VISION.md) | 这是什么游戏、边界、当前做到哪 |
| [Features/POKER_FLIP_RUN.md](./Features/POKER_FLIP_RUN.md) | **已实现（最小）** · 翻牌闯关三关第一刀 |
| [Features/SUPERCELL_UIUX.md](./Features/SUPERCELL_UIUX.md) | 历史 UI 原则存档；本切片视觉改为毡面/金色主行动 |

## 仓库里有什么

```
翻牌闯关/
├── Documents/
├── scenes/main/main_menu.tscn
├── scenes/main/match.tscn          # 翻牌对局
├── scripts/game/                   # 牌组 / 计分 / 关卡状态机
├── scripts/ui/                     # 主菜单、对局、卡牌格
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
| `scenes/main/match.tscn` | 翻牌闯关对局 | **已有** |
| `scripts/game/` | Deck / Score / FlipMatch | **已有** |
| `scripts/ui/` | HUD、卡牌格、UiTheme | **已有** |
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
| 拆除旧 AOE/据点自走棋 | **本切片** | 历史见 git / 备份分支 |
| 可玩翻牌第一刀 | **本切片** | 菜单→三轮→胜负→下一关 |
| 小丑增益 / 更多关卡 | 未做 | |

## 备份分支

- `backup/pre-greenfield-pve-20261207`
- `backup/pre-pve-autochess-20261207`

## 废弃说明

旧据点自走棋 Features（经营、据点、波次、俯视战场等）已删除。需要对照历史请检出备份分支或本切片前的 main 提交。
