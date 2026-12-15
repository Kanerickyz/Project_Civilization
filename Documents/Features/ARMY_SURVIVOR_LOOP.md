# 军队幸存者循环（已实现 · 本切片）

> **已实现**。类吸血鬼幸存者节奏，重点是**军队构筑**（非个人幸存者）；操控参考土豆兄弟：虚拟摇杆带动整支军团。

## 目标体验

玩家用虚拟摇杆带领一支军队在战场游走：击杀刷怪敌军赚金币，立刻把金币花在招兵上，撑过越来越密的刷怪。

## 规则（本切片）

| 项 | 行为 |
|----|------|
| 入口 | 主菜单「开始征战」→ `scenes/main/match.tscn`（不经节点图） |
| 开局 | **无主城**；3 矛兵；起始金 50 |
| 移动 | 左下虚拟摇杆（桌面 WASD）控制**军团整体**移动；松杆停走、就近开火 |
| 刷怪 | 战斗中连续从地图上方刷入；间隔随时间缩短；编制随难度演进 |
| 掉落 | 击杀敌军机动单位得金（按兵种） |
| 招募 | 征战中花金招矛/弓/甲/骑/弩；人口上限 36；单位出现在军团附近 |
| 失败 | **己方机动军队全灭**；结算显示存活秒数与击杀数 |
| 表现 | 竖屏 393×852；Supercell UI；复用 AOE 兵种与打击感 |

## 入口与逻辑

- UI：`scripts/ui/main_menu.gd`、`scripts/ui/match_screen.gd`、`scripts/ui/virtual_joystick.gd`
- 状态：`MatchState.survivor_mode` / `BattleGoal.SURVIVE` / `army_move_dir`
- 刷怪与掉金：`AutoCombat.process_battle` → `_tick_survivor_spawns` / `_collect_survivor_kills`
- 军团移动：`AutoCombat._move_survivor_army_unit`
- 招兵：`MatchController.try_recruit_survivor`

## 验收

- 轻量：`bash tools/run_light_verify.sh`
- 效果：开始征战 → 摇杆带动全军 → 连续刷怪 → 击杀金增加 → 可花金招兵；军队全灭见结算
