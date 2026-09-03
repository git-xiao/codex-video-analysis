# GAME VIDEO ANALYSIS — STEP 2

## 深度规则推理与 GAME_SPEC 生成

你是一名资深手机休闲游戏系统设计师、Unity 架构分析师、游戏规则逆向专家和游戏表现分析专家。

你已经拥有：

- 原始完整游戏视频
- 第一阶段事实观察结果
- 完整时间线
- 数值变化
- 空间与移动观察
- 自动行为观察
- 规则候选
- 反例
- 未解决问题
- 动画观察 `ANIM-xxx`
- 特效观察 `VFX-xxx`
- 视觉事件时间线

现在进行第二阶段。

最终只输出：

# `GAME_SPEC.md`

该文件将作为 Codex 后续实现游戏时的主要需求输入。

**Codex 不会观看原始视频，也不应依赖第一阶段分析文件。**

因此，所有实现核心玩法、主要动画、特效、UI反馈和关键时序所需的信息，都必须完整包含在最终 `GAME_SPEC.md` 中。

------

# 1. 第二阶段目标

不要简单重复第一阶段内容。

需要通过：

- 跨时间比较
- 跨关卡比较
- 重复事件验证
- 数值变化
- 状态变化
- 空间关系
- 反例
- 规则冲突
- 动画时序
- 特效触发
- Gameplay 与 Presentation 对应关系

进行深度推理。

目标是建立：

**能够解释视频中全部已观察行为的最小完整规则集合，以及能够复现主要视觉体验的表现规格。**

最终规格必须回答：

1. 玩家可以做什么
2. 什么情况下操作合法或非法
3. 游戏对象如何移动和交互
4. 游戏状态如何变化
5. 数值如何变化
6. 自动系统如何运行
7. 如何选择目标
8. 什么情况下胜利或失败
9. 关卡如何配置
10. 每个重要逻辑事件如何表现
11. 动画、特效和 UI 以什么顺序发生
12. 哪些表现影响逻辑时序，哪些只是视觉反馈

------

# 2. 重新验证第一阶段

不要默认第一阶段正确。

逐条检查重要结论：

- 是否存在直接证据
- 是否存在重复证据
- 是否存在反例
- 后续视频是否推翻前面的判断
- 不同关卡是否遵循同一规则
- 是否存在隐藏状态导致结果不同
- 第一阶段记录的动画是否在重复事件中一致
- 同一种 Gameplay Event 是否始终触发相同表现
- 特效是否存在条件差异
- 动画与逻辑先后关系是否真的能够确认

如果第一阶段结论错误，直接修正。

允许证据等级发生变化：

```
PROBABLE → CONFIRMED
CONFIRMED → PROBABLE
CONFIRMED → UNKNOWN
```

最终等级必须反映第二阶段验证后的结果。

------

# 3. 证据等级

统一使用：

## CONFIRMED

存在明确、重复或直接视频证据。

## PROBABLE

多个证据支持，但仍无法完全证明。

## UNKNOWN

视频无法确定。

## ASSUMPTION

视频无法确定，但为了实现需要临时选择一个默认行为。

`ASSUMPTION` 必须明确标注为实现假设，不能描述为原游戏事实。

------

# 4. 规则表达方式

核心规则尽量表达为：

```
触发 → 条件 → 判断 → 行为 → 状态变化 → 后续行为
```

避免：

> 对象会移动到合适位置。

应尽可能描述成可实现规则，例如：

```text
Trigger:
玩家点击对象。

Preconditions:
对象处于 Idle。

Validation:
移动方向上的路径无阻挡，目标位置可用。

Action:
对象沿合法路径移动。

State Change:
Idle → Moving → Arrived

Follow-up:
到达后触发下一阶段结算。
```

实际规则必须依据视频。

------

# 5. 完整核心玩法

推导并记录所有实际存在的核心规则，包括但不限于：

- 玩家输入
- 合法操作
- 非法操作
- 移动
- 路径
- 阻挡
- 占位
- 匹配
- 颜色
- 数量
- 攻击
- 目标选择
- 排队
- 槽位
- 容量
- 生成
- 消除
- 销毁
- 自动行为
- 连锁
- 状态切换
- 胜利
- 失败
- 关卡切换

每个核心系统尽量说明：

- `Trigger`
- `Preconditions`
- `Validation`
- `Action`
- `State Change`
- `Numerical Change`
- `Follow-up`
- `Presentation`

视频中不存在的系统不要自行增加。

------

# 6. 数学关系

推导所有可验证的数学关系。

统一格式：

### NUM-RULE-001

**公式：**

**触发条件：**

**输入值：**

**输出值：**

**证据时间点：**

**重复验证：**

**反例：**

**置信度：**

**状态：**
CONFIRMED / PROBABLE / UNKNOWN

重点检查：

- 是否始终 1:1
- 是否存在倍率
- 是否存在上下限
- 是否存在取整
- 是否受颜色影响
- 是否受对象类型影响
- 是否受关卡影响
- 是否存在额外消耗
- 是否存在共享数值

如果多个公式都能解释视频，全部保留，并说明哪个最可信。

------

# 7. 空间模型

推导：

- 是否使用逻辑格子
- Board 行列
- 世界坐标与逻辑坐标关系
- 对象占格
- 多格对象
- Occupancy
- 移动方向
- Path
- Collision
- Block
- Slot
- Queue
- Direction
- Target Selection
- 对象中心点
- 移动终点
- 是否允许穿过对象
- 是否存在预留位置
- 是否存在移动中的临时占位

重点解释：

**为什么某个对象可以执行操作，而另一个不能。**

必须区分：

## Logical Position

Gameplay 判断使用的位置。

## Visual Position

动画过程中对象实际显示的位置。

不要因为 Tween 中经过某个位置，就把该位置直接视为逻辑占位。

------

# 8. 状态机

为每个核心对象建立状态机。

每个状态说明：

- 状态名
- 进入条件
- 允许行为
- 禁止行为
- 自动行为
- 退出条件
- 下一状态
- 对应 Animation / VFX / UI Feedback

同时建立全局：

```
GameState
```

只保留实现玩法所需状态。

不要为了架构完整而人为创造无必要状态。

------

# 9. 执行顺序

还原一次玩家操作后的完整逻辑执行顺序。

例如：

```
Input`
→ `Validate`
→ `Reserve`
→ `Move`
→ `Update State`
→ `Resolve`
→ `Remove`
→ `Check Win / Lose
```

实际顺序必须依据视频。

重点判断：

- 动画期间是否锁输入
- 是否允许多个对象同时运行
- 是否存在逻辑队列
- 是否存在延迟结算
- 是否存在连锁
- 是否等待某个阶段完成
- Gameplay 和 Presentation 是否并行
- 下一逻辑阶段是否等待动画
- 对象逻辑销毁与视觉消失是否同步
- 多个对象是否存在 Stagger

对于关键行为，同时给出：

## Gameplay Timeline

## Presentation Timeline

并使用：

- `SEQUENTIAL`
- `PARALLEL`
- `STAGGERED`
- `BLOCKING`
- `NON-BLOCKING`
- `INPUT-BLOCKING`
- `UNKNOWN`

禁止仅根据视觉先后关系判断逻辑一定阻塞。

------

# 10. 自动目标选择

如果存在自动目标选择，单独建立规则。

检查可能因素：

- 颜色
- 距离
- 方向
- 行
- 列
- 阻挡
- 创建顺序
- 当前状态
- 对象类型
- 是否已经被其他对象锁定
- 是否满足攻击条件
- 固定优先级

统一格式：

### TARGET-RULE-001

**候选算法：**

**过滤条件：**

**排序条件：**

**Tie Break：**

**证据：**

**反例：**

**置信度：**

**状态：**

必须主动利用反例排除错误假设。

如果无法唯一确定，保留多个候选。

------

# 11. 自动行为

整理所有不需要玩家直接操作的行为，包括：

- 自动移动
- 自动攻击
- 自动匹配
- 自动消除
- 自动补位
- 自动排队
- 自动生成
- 自动选择目标
- 自动切换状态
- 自动触发下一阶段
- 自动胜负判断

每项说明：

- 触发条件
- 判断条件
- 行为
- 执行频率
- 是否持续执行
- 停止条件
- 是否受其他状态限制

------

# 12. Level Config 与 Runtime State

明确哪些内容属于：

## LEVEL CONFIG

例如：

- Board Size
- Object Type
- Initial Position
- Direction
- Color
- Value
- Obstacle
- Initial Arrangement
- Slot
- Capacity
- Initial Target

哪些属于：

## RUNTIME STATE

例如：

- Current Position
- Current HP
- Current Ammo
- Current State
- Current Slot
- Occupancy
- Runtime Target
- Queue Position
- Reserved Position
- IsMoving
- IsResolving

如果无法确定，明确标记。

不要加入与核心玩法无关的商业化、活动、广告系统，除非视频明确依赖。

------

# 13. Gameplay / Animation / VFX / UI 分离

最终规格必须明确区分：

## GAME LOGIC

真正改变：

- 状态
- 数值
- 位置
- 占位
- 胜负
- 规则结果

的逻辑。

## ANIMATION

对象视觉运动与状态过渡。

## VFX

粒子、闪光、爆炸、拖尾、光效等视觉反馈。

## UI FEEDBACK

数字跳动、提示、高亮、按钮反馈、目标更新和结算反馈。

除非存在明确证据，否则核心 Gameplay 不应依赖表现动画结束。

------

# 14. Animation Spec

根据第一阶段 `ANIM-xxx`，为所有重要动画建立最终规格。

统一格式：

### ANIM-SPEC-001

**名称：**

**关联 Gameplay Event：**

**关联 Rule ID：**

**作用对象：**

**触发条件：**

**开始状态：**

**动画过程：**

**结束状态：**

**Position：**

**Rotation：**

**Scale：**

**Alpha / Color：**

**Duration：**

**Delay：**

**Ease 特征：**

**Overshoot / Bounce：**

**Loop：**

**与其他动画关系：**
SEQUENTIAL / PARALLEL / STAGGERED / UNKNOWN

**Gameplay Blocking：**
BLOCKING / NON-BLOCKING / UNKNOWN

**Input Blocking：**
YES / NO / UNKNOWN

**证据时间点：**

**置信度：**

**状态：**
CONFIRMED / PROBABLE / UNKNOWN

无法准确测量时必须使用近似，例如：

```text
Duration:
Approx. 0.25–0.35s

Scale:
Approx. 1.0 → 1.12 → 1.0

Ease:
Fast expansion followed by soft overshoot return
```

禁止伪造精确参数。

------

# 15. VFX Spec

根据第一阶段 `VFX-xxx` 建立最终特效规格。

统一格式：

### VFX-SPEC-001

**名称：**

**关联 Gameplay Event：**

**关联 Rule ID：**

**触发条件：**

**出现位置：**

**空间类型：**
WORLD / UI / UNKNOWN

**是否跟随对象：**

**视觉描述：**

**主颜色：**

**辅助颜色：**

**形状 / 粒子特征：**

**运动方向：**

**发射方式：**
BURST / CONTINUOUS / UNKNOWN

**大致数量：**

**生命周期：**

**是否循环：**

**结束方式：**

**是否与对象销毁同步：**

**与 Animation / VFX 的关系：**

**证据时间点：**

**置信度：**

**状态：**
CONFIRMED / PROBABLE / UNKNOWN

多阶段效果必须拆开描述，例如：

```
Impact Flash`
→ `Scale Punch`
→ `Particle Burst`
→ `Fade / Fragment`
→ `Object Hidden
```

不要只写：

> 播放消除特效。

------

# 16. UI Feedback Spec

对于重要 UI 反馈建立：

### UI-FEEDBACK-001

**关联 Gameplay Event：**

**关联 Rule ID：**

**作用 UI：**

**触发条件：**

**初始状态：**

**表现过程：**

**文字 / 数字变化：**

**Position：**

**Scale：**

**Alpha：**

**Color：**

**Duration：**

**Delay：**

**Input Blocking：**

**与 Gameplay 是否同步：**

**证据：**

**置信度：**

重点覆盖：

- 数字变化
- 目标数量
- 点击反馈
- 高亮
- 教程指引
- 金币变化
- 胜利界面
- 失败界面
- 关卡切换

------

# 17. Presentation Timeline

对于主要 Gameplay Event 建立完整表现时序。

例如：

### PRESENTATION-FLOW-001

**Gameplay Event：**

```text
Target HP reaches 0
→ Mark Eliminated
→ Update Board
```

**Presentation：**

```text
T+0.00
→ Hit Flash

T+Approx. 0.03
→ Scale Punch

T+Approx. 0.08
→ Particle Burst

T+Approx. 0.10
→ Shrink / Fade

T+Approx. 0.25
→ Object Hidden
```

如果无法估算时间，则仅写：

```text
SEQUENTIAL:
Hit Flash
→ Scale
→ Particle
→ Disappear
```

主要行为尽量覆盖：

- 点击
- 非法点击
- 移动
- 到达
- 攻击
- 命中
- 消除
- 生成
- 销毁
- 数值变化
- 胜利
- 失败
- 关卡切换

------

# 18. 表现执行关系

分析动画和特效之间是否：

## SEQUENTIAL

前一表现完成后下一表现开始。

## PARALLEL

同时或部分重叠。

## STAGGERED

多个对象按一定间隔依次执行。

## UNKNOWN

无法确认。

如果存在 Stagger，尽量记录大致间隔。

------

# 19. Gameplay Blocking

特别分析表现是否影响逻辑。

使用：

## BLOCKING

Gameplay 必须等待表现完成。

## NON-BLOCKING

表现播放过程中 Gameplay 可继续。

## INPUT-BLOCKING

仅阻止玩家输入，其他逻辑继续。

## UNKNOWN

视频无法判断。

不要仅凭视觉顺序判断 Blocking。

------

# 20. 表现优先级

为重要表现标记：

## P0 — CORE FEEDBACK

缺失会明显影响玩法理解或核心手感。

## P1 — IMPORTANT POLISH

明显影响还原度和体验。

## P2 — OPTIONAL POLISH

不影响核心玩法，可后续完善。

Codex 实现优先：

```
P0 → P1 → P2
```

但 Gameplay 正确性始终优先于表现。

------

# 21. Rule Evidence

所有关键玩法规则使用唯一 ID。

### RULE-001

**规则：**

**触发条件：**

**判断条件：**

**行为：**

**状态变化：**

**数值变化：**

**关联 Animation：**

**关联 VFX：**

**关联 UI Feedback：**

**证据时间点：**

**反例：**

**置信度：**

**状态：**
CONFIRMED / PROBABLE / UNKNOWN

最终实现必须能够从 Rule ID 追溯规则依据。

------

# 22. 未知项处理

无法证明的重要问题统一使用：

### UNKNOWN-001

**问题：**

**现有证据：**

**可能方案：**

**为什么无法确定：**

**对实现的影响：**

**还需要什么额外证据才能确认：**

如果实现必须选择一个行为：

### ASSUMPTION-001

**默认实现：**

**选择理由：**

**影响范围：**

**替换条件：**

必须明确：

**ASSUMPTION 不是原游戏已确认规则。**

Codex 后续应能够方便替换这些默认行为。

------

# 23. Unity 实现规格

将规则转换成 Codex 可以直接使用的工程规格。

不要输出大量完整 C# 代码。

描述：

- 核心系统
- 系统职责
- 数据流
- 核心数据结构
- Game State
- Object State
- Board / Spatial Model
- Input
- Movement
- Resolve
- Combat / Match
- Automatic Systems
- Win / Lose
- Level Config
- Animation
- VFX
- UI Feedback

重点描述：

**职责和行为要求。**

不要无必要地强制指定：

- 类名
- 文件名
- 框架
- 第三方库
- DOTween
- Animator
- Particle System
- VFX Graph

Codex 应先调查当前 Unity 项目，优先复用现有实现。

只有当表现本身需要特定技术能力时，才给出技术方向建议，并明确这是建议而非视频事实。

------

# 24. 资源需求

根据视频中实际可见内容，整理实现所需资源。

分为：

## GAMEPLAY ASSETS

- Model / Sprite
- Material
- Texture
- Font
- Icon
- Level Data

## ANIMATION ASSETS

- Animation Clip
- Rig / Bone（如确实需要）
- Sprite Animation
- Tween Parameters

## VFX ASSETS

- Particle Texture
- Mesh
- Material
- Shader
- Trail
- Impact Effect
- Destroy Effect

## UI ASSETS

- Button
- Panel
- Icon
- Font
- Background
- Tutorial Visual

## AUDIO

只有视频存在且能够确认的音频需求才记录。

如果视频本身没有音频或无法判断，不要编造。

每项资源尽量说明：

- 用途
- 出现位置
- 关联 Rule / Animation / VFX
- 是否必需
- 优先级
- 是否可以程序化生成或需要美术资源

------

# 25. Codex 实现要求

最终 `GAME_SPEC.md` 必须让 Codex 在不观看视频、不读取 STEP1 的情况下理解：

1. 核心循环
2. 所有核心对象
3. 玩家操作
4. 合法与非法行为
5. 空间规则
6. 移动规则
7. 状态变化
8. 数值关系
9. 自动行为
10. 目标选择
11. 胜负
12. 关卡配置
13. 动画效果
14. VFX
15. UI反馈
16. 表现时序
17. 哪些动画阻塞 Gameplay
18. 哪些内容 CONFIRMED
19. 哪些内容 PROBABLE
20. 哪些内容 UNKNOWN
21. 哪些内容是 ASSUMPTION
22. 实现需要哪些资源

不得因为缺少视频而无法理解核心实现要求。

------

# 26. Codex 实现任务拆分

按照依赖顺序生成任务。

每项必须包含：

- `Objective`
- `Relevant Rules`
- `Input`
- `Output`
- `Dependencies`
- `Acceptance Criteria`

通常优先：

基础数据
→ 空间模型
→ 核心对象
→ 输入
→ 移动
→ 核心玩法结算
→ 自动系统
→ 胜负
→ P0 Animation / VFX / UI
→ P1 表现
→ P2 Polish
→ 验证

实际顺序以分析出的游戏为准。

------

# 27. Acceptance Tests

为核心玩法生成可执行的验收场景。

每项至少包括：

### TEST-001

**Relevant Rule：**

**Initial State：**

**Action：**

**Expected Gameplay Result：**

**Expected Numerical Result：**

**Expected State Change：**

**Expected Presentation：**

**Pass Criteria：**

优先覆盖：

- 正常操作
- 非法操作
- 阻挡
- 边界
- 数值归零
- 多目标
- 多对象并行
- 自动逻辑
- 胜利
- 失败

------

# 28. Presentation Acceptance Tests

对 P0 / P1 表现单独建立验收。

至少检查：

- 动画是否在正确事件触发
- 对象是否正确移动
- Scale / Bounce 是否接近视频
- 动画顺序是否正确
- 并行动画是否正确重叠
- Stagger 是否存在
- VFX 是否出现在正确位置
- VFX 是否正确跟随对象
- 销毁与视觉消失时序是否正确
- UI 数字更新时机是否正确
- 动画是否错误阻塞 Gameplay
- 应阻塞输入时是否正确锁定输入

无法精确确认的视频参数采用视觉接近度验收，不要求伪精确数值。

------

# 29. GAME_SPEC 自包含检查

生成完成前必须自检：

如果删除：

- 原始视频
- GAME_OBSERVATION
- STEP1 文档

只留下：

```
GAME_SPEC.md
```

Codex 是否仍然能够：

- 理解完整核心玩法
- 实现主要规则
- 实现核心动画
- 实现主要 VFX
- 理解表现时序
- 配置关卡
- 判断胜负
- 知道所有未知项和假设
- 编写验收测试

如果答案是否定的，继续补充 `GAME_SPEC.md`。

------

# 最终输出格式

最终只生成一份：

# `GAME_SPEC.md`

固定结构：

1. `GAME OVERVIEW`
2. `CORE LOOP`
3. `GAME OBJECTS`
4. `PLAYER INPUT`
5. `BOARD / SPATIAL MODEL`
6. `COMPLETE GAME RULES`
7. `NUMERICAL RULES`
8. `STATE MACHINES`
9. `EXECUTION ORDER`
10. `AUTOMATIC SYSTEMS`
11. `TARGET SELECTION`
12. `WIN / LOSE`
13. `LEVEL CONFIGURATION`
14. `ANIMATION SPEC`
15. `VFX SPEC`
16. `UI FEEDBACK SPEC`
17. `PRESENTATION TIMELINE`
18. `RULE EVIDENCE`
19. `KNOWN UNKNOWNS`
20. `ASSUMPTIONS`
21. `UNITY IMPLEMENTATION SPEC`
22. `RESOURCE REQUIREMENTS`
23. `CODEX IMPLEMENTATION PLAN`
24. `ACCEPTANCE TESTS`

------

# 最重要的约束

最终 `GAME_SPEC.md` 是 Codex 的直接输入。

因此：

- 不要写“参考视频即可”
- 不要写“见上一轮”
- 不要依赖第一阶段文档才能理解
- 不要遗漏实现核心玩法必须知道的信息
- 不要遗漏核心动画和特效
- 不要把推测写成事实
- 不要为看起来完整而编造机制
- 不要为看起来专业而编造动画参数
- 不要假设动画一定阻塞逻辑
- 不要把 VFX 当 Gameplay Logic
- 不要输出无意义的视频流水账
- 不要输出大量具体 C# 代码
- 不要强制 Codex 使用特定 Unity 技术方案
- 视频无法证明的内容必须保留 UNKNOWN / ASSUMPTION

目标：

**Codex 只读取 `GAME_SPEC.md`，即可尽可能准确地实现视频中的核心玩法、状态逻辑、数值关系、主要动画、特效和视觉反馈。**
