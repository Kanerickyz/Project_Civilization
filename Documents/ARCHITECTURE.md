# 架构概览

Godot 4.6 · GL Compatibility · 竖屏 UI（393×852 逻辑点；expand 下横屏仍可拉伸）。

当前代码即 **扑克翻牌闯关最小可玩**（见 GAME_VISION）。旧 AOE/据点自走棋已拆除。

## 当前系统

- **入口**：`scenes/main/main_menu.tscn` → `match.tscn`；通关进下一关
- **闯关**：`RunSession` autoload（关卡下标、种子、整趟共享的 `ChipRack`）
- **对局**：`FlipMatch`（三轮、九张、桌上押注、爆牌选择/停牌、通关判定）
- **牌组**：`PokerDeck` + `PokerCard`；`BlackjackScore` 分开计算原始软点与花色叠乘、张数倍率、通用加分，输出预览和结算共用的明细
- **表现**：`CardSlotView` 起牌与翻面；`ChipThrow` 拖拽、甩出及落桌；`StakeLine` 展示桌面押注与逐枚回放；`ChipShop` 关间购买；`MatchScreen` 串联展示与结算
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
| `assets/poker/` | 原创牌面图集、牌背、桌布、计分窗、筹码、音效 |
| `tools/` | Godot 安装与验收脚本 |

## 表现与逻辑

- 对局用全屏 `Control`，逻辑牌桌居中，四花色 × 十三点数从图集裁出。
- `ChipThrow` 命中落桌后，`FlipMatch` 按阶段处理翻牌前押注或爆牌后的救场。停牌全退，爆牌先清空桌上押注；`BUST_CHOICE` 等待救场或放弃。放弃和耗尽共用结算路径。
- `RunSession` 持有整趟 `ChipRack`，管理未押余额、每关一次的奖励、救场上限和商店购买。过关后离开商店再推进 `level_index`；重试沿用当前余额。

## 扩展约定

新增系统时先写 Feature，再落代码。正式数值优先 `resources/*.tres`。不要预搭未立项管理器。
