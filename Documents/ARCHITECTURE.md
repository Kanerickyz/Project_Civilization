# 架构概览

Godot 4.6 · GL Compatibility · 竖屏 UI（393×852 逻辑点；expand 下横屏仍可拉伸）。

愿景已转向 **PvE 据点自走棋**（见 GAME_VISION）；下列描述的是仓库**当前代码**（过渡战术沙盘），不是新循环完成态。

## 当前系统（过渡）

- **入口**：`scenes/main/main_menu.tscn` → `sandbox.tscn`
- **回合**：`TurnClock`（`scripts/core/turn_clock.gd`），UI 只调用 `end_turn()`，不自写计数
- **地图（过渡沙盘）**：2D 斜 45° 投影方格盘、Camera2D 拖拽/滚轮；开局成簇湖/林（见 Features/GRID_BOARD、LAKE_FOREST）
- **地图（PvE 原型）**：皇室战争式竖屏俯视正交方格（`scripts/pve/pve_flat_board_view.gd`）；己方半场在下、据点在上
- **卡牌行动**：玩家三库与底栏手牌（见 Features/CARD_ACTIONS）
- **开战前部署**：沙盘先进部署，确认后再抽手牌开战（见 Features/DEPLOYMENT；新方向备战席/人口未做）
- **设置**：`GameSettings` autoload 持久化音量/全屏（主菜单尚无设置 UI）
- **PvE 原型**：`scenes/main/pve_prototype.tscn` + `scripts/pve/`（平面战场、金+木、金矿/箭塔、下半场部署、短自动战、2 据点波次）
- **未接入**：时代、更多建筑、波次表 `.tres`、完整自动战表现

## 目录

| 路径 | 职责 |
|------|------|
| `scripts/core/` | 回合钟、加载烟测 |
| `scripts/cards/` | 行动卡、牌库/手牌/弃牌 |
| `scripts/ui/` | 主菜单、沙盘 HUD |
| `scripts/map/` | `BoardConfig`、`GridBoardView`（2D SubViewport + Camera2D） |
| `scripts/units/` | 单位、战斗、对手 AI |
| `resources/map/` | 棋盘 `.tres` |
| `scenes/main/` | 主菜单与沙盘场景 |
| `tools/` | Godot 安装与验收脚本 |

## 表现与逻辑

- 沙盘用 `Control` 全屏；棋盘在 `SubViewport` 内 2D 渲染，HUD 浮在上层。
- 单位为 `Sprite2D`，逻辑坐标与格点由 `TacticalBoard` / `GridBoardView` 同步。

## 扩展约定

新增系统时先写 Feature，再落代码。不要预搭未在愿景或 Feature 中立项的管理器。
