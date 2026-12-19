# 架构概览

Godot 4.6 · GL Compatibility · 竖屏 UI（393×852 逻辑点；expand 下横屏仍可拉伸）。

当前代码即 **扑克翻牌闯关最小可玩**（见 GAME_VISION）。旧 AOE/据点自走棋已拆除。

## 当前系统

- **入口**：`scenes/main/main_menu.tscn` → `match.tscn`；通关进下一关
- **闯关**：`RunSession` autoload（关卡下标、种子、整趟共享的 `ChipRack` 和 `PokerDeck`）
- **对局**：`FlipMatch`（三轮、九张、桌上押注、爆牌选择/停牌、通关判定）
- **牌组**：`PokerDeck` 保留 52 个 `PokerCard` 对象，切关时重洗而不重建。`BlackjackScore` 按原始点数判爆，输出逐张牌分、花色叠乘、张数倍率、通用加分和整轮倍率明细。软 A 计点、判爆、`FlipMatch.at_bust_limit()` 与界面文案共用 `BlackjackScore.BUST_LIMIT`。
- **表现**：`CardSlotView` 起牌、翻面、改色印记与逐张弹分；`ChipThrow` 投掷与奖励入槽；`StakeLine` 依次触发筹码动画并交给 `ScoreReadout` 展示当前算式；`ChipShop` 关间购买与刷新；`DeckView` 只接收公开牌库快照；`MatchScreen` 串联展示与入账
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
- 发牌后即为 `PLAYING`，可翻牌或押注。落桌后只允许追加，按本手所有已翻牌重新计算明细；转换只允许选盖牌，选定才消耗筹码。`SETTLING` 锁定停牌时的明细，演示结束才入账并自动退回押注。爆牌先清空桌上押注；`BUST_CHOICE` 等待救场或放弃。放弃和耗尽共用结算路径。
- `FlipMatch` 分开记录本次爆牌押注和本关未退款损失。救场先扣费再退本手；放弃或无法救场才把本手押注转入本关损失。正常停牌、转换消耗及救场费不计入损失。
- `RunSession` 持有整趟 `ChipRack`，管理未押余额、每关一次的奖励、救场上限和商店购买。失败点击重试时，校验当前关、筹码盘和牌组后调用 `claim_retry()` 一次性退回损失，再重载场景；通关则清空损失，离开商店再推进 `level_index`。

## 扩展约定

新增系统时先写 Feature，再落代码。正式数值优先 `resources/*.tres`。不要预搭未立项管理器。
