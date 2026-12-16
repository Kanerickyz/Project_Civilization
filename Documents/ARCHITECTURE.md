# 架构概览

Godot 4.6 · GL Compatibility · 竖屏 UI（393×852 逻辑点；expand 下横屏仍可拉伸）。

当前代码即 **PvE 肉鸽据点自走棋最小可玩**（见 GAME_VISION）。旧战术卡牌沙盘已拆除。

## 当前系统

- **入口**：`scenes/main/main_menu.tscn` →（直进第 1 关）`match.tscn`；胜后自动下一关
- **远征**：`RunSession` autoload + `RunState` / `RunGraph`（线性关卡序列、时代；无选关 UI）
- **循环**：`MatchController`（进关即战；建造/产兵与交锋并行；目标由关卡配置）
- **棋盘**：`FlatBoardView` 纯 2D 俯视格（己下敌上）
- **即时战**：`AutoCombat` 连续移动/攻击 + 按难度持续刷怪
- **设置**：`GameSettings` autoload 持久化音量/全屏

## 目录

| 路径 | 职责 |
|------|------|
| `scripts/game/` | Run / MatchState、MatchController、AutoCombat、ContentCatalog |
| `scripts/map/` | FlatBoardView |
| `scripts/ui/` | 主菜单、对局 HUD、兼容跳转屏、UiTheme |
| `scripts/autoload/` | GameSettings、RunSession |
| `scripts/core/` | 加载烟测 |
| `scenes/main/` | 主菜单、线性关卡、对局场景 |
| `assets/fonts/` | 中文 UI 字体 |
| `tools/` | Godot 安装与验收脚本 |

## 表现与逻辑

- 对局用全屏 `Control`；棋盘为俯视色块绘制；HUD/按钮在 `CanvasLayer`（layer=10）覆盖于游戏世界之上。
- 逻辑坐标与绘制分离：状态在 `MatchState`，绘制在 `FlatBoardView`。
- 远征进度在 `RunSession`，战斗场景进出时同步金木与时代。

## 扩展约定

新增系统时先写 Feature，再落代码。正式数值优先 `resources/*.tres`。不要预搭未立项管理器。
