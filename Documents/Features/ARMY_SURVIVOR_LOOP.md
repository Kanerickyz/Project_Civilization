# 军队幸存者循环（已实现 · 本切片）

> **已实现**。类吸血鬼幸存者节奏，重点是**军队构筑**（非个人幸存者）。

## 目标体验

玩家带一支军队守主城：击杀刷怪敌军赚金币，立刻把金币花在招兵上，撑过越来越密的刷怪。

## 规则（本切片）

| 项 | 行为 |
|----|------|
| 入口 | 主菜单「开始征战」→ `scenes/main/match.tscn`（不经节点图） |
| 开局 | 城镇中心 + 3 矛兵；起始金 50 |
| 刷怪 | 战斗中连续从地图上方刷入；间隔随时间缩短；编制随难度演进 |
| 掉落 | 击杀敌军机动单位得金（按兵种） |
| 招募 | 征战中花金招矛/弓/甲/骑/弩；人口上限 36；单位出现在主城附近 |
| 失败 | 主城被毁；结算显示存活秒数与击杀数 |
| 表现 | 竖屏 393×852；Supercell UI；复用 AOE 兵种与打击感 |

## 入口与逻辑

- UI：`scripts/ui/main_menu.gd`、`scripts/ui/match_screen.gd`
- 状态：`MatchState.survivor_mode` / `BattleGoal.SURVIVE`
- 刷怪与掉金：`AutoCombat.process_battle` → `_tick_survivor_spawns` / `_collect_survivor_kills`
- 招兵：`MatchController.try_recruit_survivor`

## 验收

- 轻量：`bash tools/run_light_verify.sh`
- 效果：开始征战 → 连续刷怪 → 击杀金增加 → 可花金招兵；主城毁见结算
