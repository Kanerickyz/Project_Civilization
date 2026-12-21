# 架构概览

Godot 4.6 · GL Compatibility · 竖屏 UI（393×852 逻辑点；expand 下横屏仍可拉伸）。

当前代码即 **扑克翻牌闯关最小可玩**（见 GAME_VISION）。旧 AOE/据点自走棋已拆除。

## 当前系统

- **入口**：`scenes/main/main_menu.tscn` → `match.tscn`；通关进下一关
- **闯关**：`RunSession` autoload 持有一整个 `FlipMatch`，从主菜单重开才创建新牌局。
- **对局**：`FlipMatch` 处理关卡、翻牌、排序、发牌、计分入账和重试；`RoundRewards` 管理候选、已选强化和已领取节点。
- **牌组与得分**：`PokerDeck` 记录仍在册的 `PokerCard` 实体，切关和重试只重洗这些牌。`BlackjackScore` 用带符号点数判爆、正值总和计分、真实牌面判组合，输出精确小计。
- **表现**：`CardSlotView` 发牌、翻面、标记、改色印章及弹分；`ScoreReadout` 展示算式；`RewardPicker` 展示候选和真实下一手预览；`DeckView` 只接收公开牌库快照；`MatchScreen` 串联动画与交互。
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
| `assets/poker/` | 原创牌面图集、牌背、桌布、计分窗、音效 |
| `tools/` | Godot 安装与验收脚本 |

## 表现与逻辑

- 对局用全屏 `Control`，逻辑牌桌居中，四花色 × 十三点数从图集裁出。
- 发牌后即为 `PLAYING`。已解锁的排序按实体重排桌面，同时维护原翻牌顺序及正反面。`SETTLING` 锁定停牌时的明细，演示结束才入账；爆牌则直接记 0。
- `ROUND_OVER` 根据关卡结果确定有无下一手。有后续才进入 `CHOOSING_REWARD`：预览在 `SELECTING_CARD` 预先抽取九张并原样发下；附魔和撕毁在 `SELECTING_FROM_DECK` 按实体身份确认后再抽牌。无下一手则进入 `LEVEL_OVER`。
- 已领节点按关卡和轮次编号，同一趟重试不重复领取。预览标记只保留到该手结束；改色、附魔和撕毁保留至本趟结束。

## 扩展约定

新增系统时先写 Feature，再落代码。正式数值优先 `resources/*.tres`。不要预搭未立项管理器。
