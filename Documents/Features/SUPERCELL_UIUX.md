# Supercell 系 UI/UX 与视觉原则（设计指导 · 已批准）

> **状态**：设计指导，**已批准**（2026-12-08）。不是玩法「已实现」清单；落地随 UI/美术切片推进。  
> **用途**：Godot 竖屏 · 纯 2D 俯视 · PvE 据点自走棋的界面与可读性约定。  
> **标注**：【出处】= 公开可查；【已批准】= 对本仓的明确约定。

玩法边界仍以 [GAME_VISION.md](../GAME_VISION.md) 为准；本文只约束 **怎么呈现与怎么点**，不改核心循环。

## 已批准决定

| # | 议题 | 决定 |
|---|------|------|
| 1 | 风格锚定 | **Clash Royale / Supercell UIUX 感**（卡通 CR）。单位可暂留图标，**UI/UX 必须靠拢 Supercell**。 |
| 2 | 描边 | **统一厚描边**（UI、图标底板、棋盘可读元素一并推进）。 |
| 3 | 色阶 | **黄主 / 绿次 / 蓝底 / 红通知**。 |
| 4 | 文档落点 | 仓库本文 + Project `preferences.md` 短条双写。 |
| 5 | 经营手感 | 战斗内经营控件 **触控优先**（曾参考 Hay Day 拖拽）；远征图已无经营节点。适配 **393×852** 竖屏。 |

---

## 1. 范围与可迁移性

### 参考作品

| 作品 | 与本仓的关系 | 迁移权重 |
|------|--------------|----------|
| **Clash Royale** | 竖屏、俯视、下半场操作、战场可读 | **最高** |
| **Clash of Clans** | 玩具感剪影、小屏辨识；斜视底座不照搬 | 高 |
| **Brawl Stars** | 控件多轮迭代 | 中 |
| **Hay Day** | 触控优先、状态画在世界、拖拽经营 | **高**（已批准） |
| Boom Beach 等 | 战斗可读可参考 | 低 |

### 该学 / 不该学

- **该学**：手机距离可读、拇指区主操作、浅导航、一屏一主行动、强反馈、粗剪影、厚描边、可控饱和色、经营拖拽。  
- **不该学**：Clash IP；强制 3D 预渲染；实时对战 HUD 原样塞进经营层；LiveOps 商店复杂度进当前规格。  
- **本仓约束**：393×852、中文 `DroidSansFallbackFull.ttf`、纯 2D 俯视方格、GL Compatibility、不用 Light2D。

---

## 2. 核心 UX 原则

### 2.1 短局与单手

【出处】CR：关键控件下半屏；弹层非全屏、点背景可关。  
来源：[UX in Clash Royale — Part 1](https://gornicki.me/journal/ux-in-clash-royale-part-1/)。

主 CTA（开战、进入节点、确认）贴底或下半场；避免开局连环弹窗。

### 2.2 浅导航

【出处】UI 深度通常 ≤ 一层；信息上浮。  
来源：[Part 1](https://gornicki.me/journal/ux-in-clash-royale-part-1/)；[Game Developer](https://www.gamedeveloper.com/audio/6-examples-of-ui-design-that-every-game-developer-should-study)。

经营期资源/人口/开战一屏可见；勿三级菜单。

### 2.3 主行动色阶（已批准）

【出处】黄主、绿次、蓝底、红通知。  
来源：[Part 1](https://gornicki.me/journal/ux-in-clash-royale-part-1/)、[Part 3](https://gornicki.me/journal/ux-in-clash-royale-part-3/)。

每屏一个主按钮特权；色盲并行形状/文字。

### 2.4 多种输入与反馈

【出处】拖放与点选并存；范围色、受击闪、状态 VFX。  
来源：[Part 2](https://gornicki.me/journal/ux-in-clash-royale-part-2/)。

部署：拖 / 点选+点格；自动战：hold→移动→攻击→受击→再结算。

### 2.5 状态写进世界；经营拖拽（已批准）

【出处】Hay Day：少浮动图标；外观表达状态；拖拽附带上下文。  
来源：[4Gamer · GDC 2018](https://www.4gamer.net/games/243/G024362/20180323168/)；[GDC Vault](https://gdcvault.com/browse/gdc-18/play/1024934/Design-in-Depth-at-Supercell)。

战斗内经营用触控优先的收割/放置/连续操作；393×852 下拇指可达，手指不长期挡住关键数字（需偏移或旁注展示）。

### 2.6 手感迭代

【出处】Brawl Stars 多轮原型。竖屏拇指区试玩，不只看桌面大窗。

---

## 3. 视觉风格

### 3.1 CR 卡通 UI；单位可暂留图标（已批准）

【出处】简化熟悉、小屏可辨；boxy + 简单色阶。  
来源：[PocketGamer · Cipriani](https://www.pocketgamer.biz/gdc-supercell-expanding-the-clash-of-clans-ip/)；[Adobe Substance](https://www.adobe.com/products/substance3d/magazine/supercell-helsinki-creating-stylized-content-for-clash-of-clans-and-clash-royale.html)；[ArtStation](https://supercell.artstation.com/)。

界面/按钮/面板/反馈走 Supercell 卡通可读；单位可继续用现有图标，但须统一厚描边或高对比底板。不强制预渲染 3D。

### 3.2 统一厚描边（已批准）

UI、图标、单位贴图侧统一厚描边（或等效底板），避免清晰度参差。

### 3.3 信息色与反馈

【出处】受击闪、边框告警、阵营色、状态 VFX。[Part 3](https://gornicki.me/journal/ux-in-clash-royale-part-3/)。

用 CanvasItem/着色器，**禁止 Light2D**；反馈短促可排队。

### 3.4 HUD 密度

自动战薄；经营稍密仍一主行动；节点图不堆仪表盘。

---

## 4. Do / Don't

### Do

- 393×852 验收主 CTA 与经营拖拽  
- UI 走 CR 卡通可读 + **统一厚描边**  
- **黄主 / 绿次 / 蓝底 / 红通知**  
- 浅弹层；状态画在世界里  
- 部署双输入；中文字体；无 Light2D  

### Don't

- Light2D / 斜 45° 正式战场 / Clash IP  
- 开局多弹窗、多主按钮抢戏  
- 仅靠红绿分敌我  
- LiveOps 商店复杂度进当前规格  
- 经营拖拽时手指挡住关键数值且无补偿展示  

---

## 5. 与 harness 的关系

- 短偏好：Project store `preferences.md`  
- 全文：本文；索引见 [INDEX.md](../INDEX.md)  
- `AGENTS.md` / `CONTRIBUTING.md` 仅一行指针，不把全文塞进规则根文件  

---

## 关键来源

1. https://gornicki.me/journal/ux-in-clash-royale-part-1/  
2. https://gornicki.me/journal/ux-in-clash-royale-part-2/  
3. https://gornicki.me/journal/ux-in-clash-royale-part-3/  
4. https://www.gamedeveloper.com/audio/6-examples-of-ui-design-that-every-game-developer-should-study  
5. https://www.4gamer.net/games/243/G024362/20180323168/  
6. https://gdcvault.com/browse/gdc-18/play/1024934/Design-in-Depth-at-Supercell  
7. https://www.pocketgamer.biz/gdc-supercell-expanding-the-clash-of-clans-ip/  
8. https://gdcvault.com/play/1027594/Expanding-an-IP-Clash-of  
9. https://supercell.com/en/news/supercell-game-developer-conference-2022/  
10. https://www.adobe.com/products/substance3d/magazine/supercell-helsinki-creating-stylized-content-for-clash-of-clans-and-clash-royale.html  
11. https://supercell.artstation.com/  
12. https://supercell.com/en/about-us/  

---

*批准版本：2026-12-08（Asia/Shanghai）。*
