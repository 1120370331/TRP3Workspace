# 虚空触手滤镜（Tentacle Filter）

一个 Total RP 3: Extended 道具：给**指定的那名玩家**的屏幕打开「虚空触手」滤镜。默认使用游戏内**真实触手模型**（`ModelScene` 里的 8fx/8bl 触手），时长可设为“直到关闭”。用于剧本里“某种东西盯上了你”的瞬间，也可以自己开着玩。

- 根 ID：`0905170116Tnt1`
- 作品版本：`1.2.0`（对象版本 3）
- 配套剧本：`0905170116Whsp1`《低语之下》（1.0.0）
- 目标宿主：TRP3 Extended build 1061（本机实际 1062，接口已按 1062 核对）
- 作者：斯提芬丶九二-金色平原

## 观感从哪里来

原版触手来自**默许宝石**（Gem of Acquiescence）玩具：斯托颂水下解密、输入 5 段解密对话后被传送取得的那个玩具。它的触手是客户端 `SpellVisualScreenEffect`（DB2 视觉包）渲染的，**没有任何插件可调用的接口**——`PlaySpellVisualKit` 只存在于角色创建界面（`C_CharacterCreation.*`），`Model:SetSpellVisualKit` 只作用于模型预览，都不会产生全屏触手。

所以本道具改为直接渲染**客户端里的真实触手模型**：

- 一个全屏 `ModelScene`，相机放在屏幕中心，四周摆 1–6 个 `ModelScene` actor，模型 ID 取自客户端模型清单（`WeakAurasModelPaths` 里的 fileDataID）。- 每个 actor 用 `SetModelByFileID` 加载，按包围盒自动缩放，并按“最长轴朝向屏幕中心”自动旋转；位置、大小、额外旋转都可以在游戏里调。
- 模型没加载出来（客户端不支持 `ModelScene`、模型 ID 失效、几何一直没就绪）时，自动回退到自绘触手（`src/filter.lua`），控制台里也会说明。

模型包（`/ttfl pack <n>` 或面板“模型组”）：

| # | 名称 | 模型（wow-listfile 路径） |
| --- | --- | --- |
| 1 | N'Zoth 巨触手 | `spells/8fx_nzothmental_largetentacles`（3197070） |
| 2 | 虚空之握 | `8fx_herald_crushinggrasp_voidtentacle_single`（2972530）、`_tri`（2972526） |
| 3 | 库尔提拉斯血肉触手 | `8hu_kultiras_tentacle_meat01/02/03`（2005304 / 2005308 / 2005319） |
| 4 | 黑帝国触手 | `8bl_nzoth_tentacle01`（3189616）、`8bl_cultist_tentacle01_giant`（2981916）、`03_giant`（2997792） |
| 5 | 恩佐斯触须 | `creature/nzothwormtentacle`（3071318）、`spells/cfx_priest_voidform_tentacle`（1689811） |
| 6 | 上古之神触手 | `creature/corruptedtentacle`（531316）、`creature/tentacle`（402659）、`yoggsarontentaclethin_vine`（463997） |

这些是客户端真实模型，**具体哪个最像原版玩具要在游戏里看**；面板“模型组”或 `/ttfl pack` 可以逐个换。第 1 组是单个环状模型，会忽略“触手”数量；其余组按数量摆 2–6 个。

**定位方式（1.2.0 修正）**：不再按猜出来的 yaw/pitch/roll 旋转模型，也不再把坐标除以 scale。运行时先读 `ModelScene:GetCameraForward/Right/Up` 得到真实相机基向量，再把 upright 触手摆到视野下方/左右两侧（`DISTANCE = 9`，位置为世界单位），让模型按原生“向上生长”的方向探进画面；`spin` 现在是绕视线旋转整套摆位，`size` 改模型尺寸。第 1 组环状模型直接放在相机原点、`scale = 2`，让相机处在触手环内部。

微调：`/ttfl size <0.5-2.5>` 改大小，`/ttfl spin <度数>` 转摆位；如果某组模型仍然位置不对，换一组（不同模型的原点/朝向并不统一）。

![自绘兜底模式示意](preview.png)

> 上图是 `tools/preview-tentacle-filter.py` 生成的**自绘兜底模式**近似示意图，不是游戏内截图；真实模型模式无法离线渲染预览，以客户端为准。

## 安装

1. 打开 [`dist/item.t3e.txt`](dist/item.t3e.txt)，复制**完整内容**（以 `!` 开头的一行）。
2. 游戏内 TRP3 → 完整数据库 → 导入，粘贴。
3. 导入只登记定义：从完整数据库把「虚空触手滤镜」**添加到背包**，再右键使用。
4. 首次使用会按宿主提示审阅低安全脚本和短宏（`script` + `secure_macro`）。宏只匹配本根物品、用一次即恢复、2 秒超时；道具不会长期保留全局注入。

## 使用

右键使用道具打开控制台。控制台可拖动，Esc 或右上角 X 关闭（滤镜本身不会被 Esc 关掉）。

| 操作 | 说明 |
| --- | --- |
| 本机开启 / 停止 | 只影响自己的屏幕，用于预览或自娱 |
| 对目标开启 / 停止 | 先选中一名玩家，再点击；对方必须是“待命”状态 |
| 强度 | 弱 / 中 / 强（模型模式下调光照与透明度；自绘模式下调层数与采样） |
| 时长 | 10 / 30 / 60 秒，或 **直到关闭**（默认）；关闭方式：本机/对目标停止、`/ttfl off` |
| 触手 | 2–6 根；模型模式 = actor 数量，自绘模式 = 缎带数量 |
| 显示 | 真实模型 / 自绘 |
| 模型组 | 1–6 组候选模型，实时换模型 |
| 使用说明 | 打开道具内置文档 |
| 重置参数 | 恢复默认：真实模型 · 中 · 直到关闭 · 4 根 · 第 1 组 |

聊天命令：

```text
/ttfl                   打开或关闭控制台
/ttfl on | off          本机开启 / 停止
/ttfl send | stop       对当前目标开启 / 停止
/ttfl mode model|drawn  显示模式：真实模型 / 自绘
/ttfl pack <1-6>        切换模型组（不带参数则循环）
/ttfl size <0.5-2.5>    模型大小倍数
/ttfl spin <-180..180>  模型额外朝向（度）
/ttfl kit <id>          原版视觉 Kit ID（0 = 不尝试）
/ttfl original on|off   自绘模式下是否优先尝试原版视觉
/ttfl reset             重置参数
/ttfl status            查看接收、参数、显示与状态
```

## 远程触发：为什么需要“待命”

TRP3 的脚本只在**执行者本机**运行，插件无法远程执行代码。所以“让指定目标的屏幕出现触手”需要对方客户端上有监听器：

1. 目标玩家在**本次登录内**使用过一次本道具。使用时会安装两个监听：
   - TRP3 原生信号：`TRP3_SIGNAL`，ID 为 `TTFL`；
   - 直连通道：子系统前缀 `TTFL`，用于即时回执与更可靠的点对点投递。
2. `/reload`、重登后监听消失，需要再次使用道具（面板会显示“已待命 / 未待命”）。
3. 发送端选中目标点“对目标开启”后会等 2.5 秒回执：收到提示“目标已响应”，没收到提示“对方可能未待命或不在插件消息范围内”。

安全细节：远程开启有 1.5 秒节流（防刷屏），**关闭永远立即生效**；收到信号时会在聊天里显示来源，随时可以 `/ttfl off`。

## 配套剧本《低语之下》

仓库同时构建了一个三幕 TRP3 战役（CA 对象），文件是 [`dist/campaign.t3e.txt`](dist/campaign.t3e.txt)。它不嵌道具，而是用 `signal_send` 在步骤开始时发 `TTFL` 信号——主持人推进步骤即可开关目标玩家屏幕上的滤镜。

导入与开演：

1. 先导入道具串 [`dist/item.t3e.txt`](dist/item.t3e.txt)，把「虚空触手滤镜」加到背包。
2. 再导入剧本串 [`dist/campaign.t3e.txt`](dist/campaign.t3e.txt)；它是一个独立战役对象，安全等级 3（无低安全提示）。
3. 目标玩家使用一次道具，确认面板显示“已待命”。
4. 主持人打开 TRP3 任务/战役日志，开始《低语之下》，**选中目标玩家**后进入“第二幕 · 低语降临”——步骤脚本会向他发送 `v1 on i=2 d=0 n=4 k=0 m=1 g=1`。
5. 进入“第三幕 · 低语退去”，发送 `v1 off` 关闭。

注意：步骤脚本在**主持人客户端**执行，`signal_send` 发给主持人当前选中的目标；没选中玩家就不会发送。目标没待命时滤镜不会出现。

## 自己接剧本（战役 / 任务 / 步骤）

TRP3 战役的“发送信号”效果可以直接复用同一套协议：

- ID：`TTFL`
- 值：`v1 on i=2 d=0 n=4 k=0 m=1 g=1`（开启，直到关闭）或 `v1 off`（关闭）

这样不需要本道具的直连回执通道，走原生 `TRP3_SIGNAL` 即可；对方同样需要先“待命”。也可以在战役的 `TRP3_SIGNAL` 游戏事件里加条件（`event.1 == "TTFL"`），把信号转成自己的流程或提示。

## 协议与参数

`v1 <on|off> i=<1-3> d=<0|1-120> n=<2-6> k=<0-9999999> m=<0|1> g=<1-6>`

| 字段 | 含义 | 范围 |
| --- | --- | --- |
| `i` | 强度：模型模式调光照/透明度，自绘模式调层数与密度 | 1–3 |
| `d` | 持续时间，秒；**0 = 直到关闭** | 0–120 |
| `n` | 触手数量（模型 actor / 自绘缎带） | 2–6 |
| `k` | 原版视觉 Kit ID，0 = 不尝试 | 0+ |
| `m` | 显示模式：1 = 真实模型，0 = 自绘 | 0–1 |
| `g` | 模型组 1–6（仅 m=1 时生效） | 1–6 |

参数会写入物品变量 `TTFL_CFG`（跟随道具实例，交易时一起走）；远程开启会把对方当前参数同步成信号里的值。

## 渲染与性能预算

**真实模型模式（默认）**

- 一个全屏 `ModelScene`（`FULLSCREEN_DIALOG`，frame level 90），相机在屏幕中心；运行时读 `GetCameraForward/Right/Up` 作为摆位基向量。
- 1–6 个 `ModelScene` actor：`SetModelByFileID` 加载；按 `GetActiveBoundingBox` 的最长边自动缩放；**位置是世界单位（不再除以 scale）**，upright 触手摆在视野下方/左右两侧，依赖模型原生“向上生长”进入画面，不做 yaw/pitch/roll 旋转。
- 环状组（第 1 组）：actor 放在相机原点、`scale = 2`，相机处于触手环内部。
- 加载是异步的：每 0.2 秒轮询 `IsLoaded`，4 秒未就绪判定失败；单个 slot 失败不影响其它 slot，全部失败时回退自绘。

**自绘兜底模式**

- root：`FULLSCREEN_DIALOG`、`SetFrameLevel(100)`、`EnableMouse(false)`、整帧 alpha 淡入淡出（0.9 秒进 / 1.4 秒出）。
- 每根触手：独立 Frame；内部线段为镜像渐变 quad，`SetRotation` 沿切线摆正。
- quad 上限 560：默认（中 / 4 根）约 445 个纹理对象，强 / 6 根约 520 个；只有强度或数量变化才重建。
- 重建会隐藏旧触手并把 Frame 从父级摘除（`SetParent(nil)`），星尘纹理复用。

**两者共用**

- 控制台放在同级 strata 的更高 frame level（500），确保滤镜盖住世界时仍能操作面板。
- 分辨率或窗口尺寸变化后，自绘模式下一次开启会按新尺寸重建。

## 构建与测试

```powershell
npm run build:tentacle                  # 构建道具 + 配套剧本
npm run test:tentacle                   # Lua mock 行为测试 + 剧本构建测试
node --test tests/generic-item.test.mjs # 道具构建/回读/幂等测试
node tools/build-trp3-item.mjs examples/tentacle-filter/item.json --verify-only
node tools/build-trp3-campaign.mjs examples/tentacle-filter/campaign.json --verify-only
python tools/preview-tentacle-filter.py --out examples/tentacle-filter/preview.png [--backdrop scene.jpg]
```

产物：

| 文件 | 用途 |
| --- | --- |
| [`dist/item.t3e.txt`](dist/item.t3e.txt) | 道具短导入串 |
| [`dist/campaign.t3e.txt`](dist/campaign.t3e.txt) | 配套剧本短导入串 |
| [`dist/item.decoded.json`](dist/item.decoded.json) | 道具回读结构 |
| [`dist/campaign.decoded.json`](dist/campaign.decoded.json) | 剧本回读结构 |
| [`dist/build-report.json`](dist/build-report.json) / [`dist/campaign-report.json`](dist/campaign-report.json) | 哈希、体积、安全检查与工具链 |
| [`dist/item.generated.lua`](dist/item.generated.lua) | 最终嵌入 `wf_bootstrap` 的 Lua（release 精简） |
| [`dist/bootstrap-macro.txt`](dist/bootstrap-macro.txt) | 252 字节短宏（上限 255） |

Lua 源码在 `main.lua` 与 `src/`：`util`（配置/协议/聊天）、`scene`（真实模型 ModelScene）、`filter`（自绘兜底）、`protocol`（信号与直连通道）、`panel`（控制台）。普通道具的构建器是 `tools/build-trp3-item.mjs`，剧本构建器是 `tools/build-trp3-campaign.mjs`，都复用同一套编码与校验。

## 游戏内验收（尚未完成）

离线测试只能证明 Lua 5.1 控制流、协议解析、参数钳制、ModelScene 调用顺序、回退逻辑与剧本结构，不能替代真机：

1. 导入道具 → 数据库加入背包 → 右键，控制台正常出现。
2. 本机开启/停止；Esc 关闭面板后再打开；拖动与位置记忆。
3. **定位**：触手应出现在屏幕下方/左右边缘并向上探入；若某一组位置仍不对，换组或用 `size`/`spin` 调。第 1 组应是环绕画面的触手环。
4. **ModelScene 是否透明**：开启后游戏画面应仍然可见；若整屏变黑/变蓝，请把“显示”切到自绘并回报。
5. 逐个试 6 组模型，确认哪组最像原版玩具。
6. “直到关闭”时长：开启后放置几分钟仍在；点停止/`/ttfl off` 立即关闭。
7. 双客户端：A 待命，B 选中 A 发送 → A 屏幕出现、B 收到回执；未待命时的提示。
8. `/reload` 后监听失效与重新待命的提示。
9. **配套剧本**：导入 `campaign.t3e.txt`，在任务日志开始《低语之下》，选中玩家后进入第二幕应自动开启滤镜，第三幕关闭；确认步骤切换方式（任务日志按钮或 `goToStep`）。
10. 与 ElvUI、WeakAuras、Narcissus 等常驻 UI 的共存与帧率影响。

## 已知限制

- 真实模型的 ID 来自客户端模型清单，是“候选集合”，不是原版玩具的私有视觉；哪个最像需要在游戏里挑。
- 不同模型的原点/朝向不统一：本版只保证“摆位在世界坐标下正确”，不强行旋转模型；个别组可能需要换组或用 `spin` 调整。
- `ModelScene` 在不同客户端/画质下可能表现不同（例如背景是否透明、模型光照）；异常时可用“显示”切回自绘。
- 配套剧本是独立对象，不内嵌道具（内嵌会改变道具 classID，导致短宏注入失效）；需要分别导入。
- 原版玩具触手依旧不可调用；自绘模式保留了 `/ttfl kit` 与 `original` 探测入口。
- 远程触发依赖对方“待命”，且受插件消息范围限制；跨阵营/跨服不保证送达。
- 纯 UI 效果：不改角色、不触发战斗、不触碰受保护接口。
- 陌生信号可能打扰你：`/ttfl off` 可立即关闭；控制台关闭不会卸载监听（下次使用会重新安装）。
