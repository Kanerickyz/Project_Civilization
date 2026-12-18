# 架构概览

Godot 4.6 · GL Compatibility · 竖屏 UI（393×852 逻辑点；expand 下横屏仍可拉伸）。

当前代码即 **扑克翻牌闯关最小可玩**（见 GAME_VISION）。旧 AOE/据点自走棋已拆除。

## 当前系统

- **入口**：`scenes/main/main_menu.tscn` → `match.tscn`；通关进下一关
- **闯关**：`RunSession` autoload（关卡下标、种子）
- **对局**：`FlipMatch`（三轮、九点、爆牌/停牌、通关判定）
- **牌组**：`PokerDeck` + `PokerCard`；计分 `BlackjackScore`
- **表现**：`CardSlotView` 翻牌缩放；`MatchScreen` 顶栏/舞台/底栏
- **设置**：`GameSettings` autoload 持久化音量/全屏

## 目录

| 路径 | 职责 |
|------|------|
| `scripts/game/` | 牌、牌组、计分、关卡目录、FlipMatch |
| `scripts/ui/` | 主菜单、对局 HUD、卡牌格、UiTheme |
| `scripts/autoload/` | GameSettings、RunSession |
| `scripts/core/` | 加载烟测 |
| `scenes/main/` | 主菜单、对局场景 |
| `assets/fonts/` | 中文 UI 字体 |
| `tools/` | Godot 安装与验收脚本 |

## 表现与逻辑

- 对局用全屏 `Control`；卡牌为程序绘制 Panel/Label。
- 逻辑在 `FlipMatch`，绘制与输入在 `MatchScreen` / `CardSlotView`。
- 关卡进度在 `RunSession`，场景重载时按 `level_index` 开新一关。

## 扩展约定

新增系统时先写 Feature，再落代码。正式数值优先 `resources/*.tres`。不要预搭未立项管理器。
