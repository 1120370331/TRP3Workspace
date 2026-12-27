# Nameplate Model Clone

**0.1.0 · 独立插件实验版**。这个版本只做一件事：验证“把可见 NPC 的模型复制到它的姓名板上，让客户端负责屏幕位置”是否可行。

它不是最终效果，也不承诺像素级重合。当前实现把每个可见 NPC 的 `PlayerModel` 作为姓名板的子控件，再提供尺寸、偏移、缩放、朝向和动画参数供实机标定。另有 `follow` 对照模式尝试用 `GetCenter()` 跟随；姓名板是受限帧，正式服通常不允许这样读坐标，因此它预期不可用，只用于确认限制。

## 为什么先用 PlayerModel

`PlayerModel:SetUnit(unit)` 和 `ModelSceneActor:SetModelByUnit(unit)` 在正式服都受同一条限制：单位身份必须是可读取的（`RequiresDeclassifiedUnitIdentity`）。先用 `PlayerModel` 是为了把变量降到最少：

- 它自带取景相机，不需要自己写 ModelScene 的相机和投影；
- 它本身就是一个 Frame，可以直接验证“姓名板子控件是否跟随、是否被裁剪、是否被保护帧拒绝”；
- 如果 `SetUnit("nameplateN")` 在开放世界可行，后续再换 `ModelScene` 只影响渲染载体，不影响挂载结论。

如果第一步就失败，`/nmc test` 会明确区分是 `PlayerModel` 不可用、`SetUnit` 被拒绝，还是姓名板父级被拒绝。

## 安装

把整个 `NameplateModelClone` 文件夹放进：

```text
World of Warcraft\_retail_\Interface\AddOns\NameplateModelClone\
```

确认 `NameplateModelClone.toc` 与 `Core.lua` 在同一层。启动游戏，在插件列表中启用“Nameplate Model Clone”；如果客户端提示过期，按你的客户端版本修改 `.toc` 的 `## Interface`（当前写的是 12.1.5 的 `120105`）。

插件默认不启用（避免一安装就把模型画到所有 NPC 上）。进入开放世界后输入 `/nmc` 打开面板，或：

```text
/nmc on
```

姓名板必须处于显示状态（默认快捷键 `V`，或界面设置里开启敌方/友方姓名板）。没有姓名板的 NPC、建筑、地形和树木不会被发现。

## 快速测试顺序

1. **先验证模型复制**：选中一个 NPC，输入 `/nmc test`。会弹出一个 380×560 的测试框，用当前目标加载 `PlayerModel`。如果这里就是黑框/空框，先不要看姓名板，问题在 `SetUnit` 或模型接口。
2. **再验证挂载**：关闭测试框，输入 `/nmc on`。默认“上方悬浮”模式，每个可见 NPC 名字上方会出现一个模型副本。
3. **切到覆盖模式**：`/nmc mode body`。模型框从姓名板顶部向下覆盖 NPC 身体；用 `/nmc offset 0 -20`、`/nmc size 160 240`、`/nmc scale 0.8` 逐步标定。
4. **确认坐标限制**：`/nmc mode follow`。模型不再挂到姓名板，而是每 0.1 秒读 `plate:GetCenter()` 放到屏幕上。姓名板是受限帧，`GetCenter()` 通常直接不可用；模型会被隐藏。这个模式用于确认“不能靠读姓名板屏幕坐标绕过挂载”，不是可用的回退。
5. **看状态**：`/nmc status`。会列出姓名板数量、克隆数量、错误数、API 可用性、最近错误和是否检测到姓名板裁剪子控件。

## 模式

| 模式 | 父级 | 锚点 | 用途 |
| --- | --- | --- | --- |
| `above` | NPC 姓名板 | `BOTTOM` 对姓名板 `TOP` | 最稳妥地观察“跟随”是否成立；模型在名字上方 |
| `body` | NPC 姓名板 | `TOP` 对姓名板 `TOP` | 实验性覆盖：框向下延伸，尝试盖住 NPC 身体 |
| `follow` | `UIParent` | 每 0.1 秒从 `GetCenter()` 更新 | 对照模式；姓名板是受限帧，正式服预期无法读取坐标 |

切换模式会应用该模式的默认尺寸和偏移；之后再改 `size`/`offset` 会保留你的值。切换模式会重建克隆。

## 命令

```text
/nmc                      打开/关闭面板
/nmc on | off             开关
/nmc scan                 立即重建并扫描
/nmc status               状态与 API 诊断
/nmc test [显示ID]        用当前目标或指定 DisplayID 打开测试模型；再执行一次关闭
/nmc mode above|body|follow
/nmc size <宽> <高>
/nmc offset <x> <y>
/nmc scale <倍率>         模型缩放，0.1–5
/nmc alpha <0–1>          模型透明度
/nmc yaw <角度>           模型朝向，-360–360
/nmc anim <动画ID>        默认 0（待机）
/nmc pause on|off         暂停/继续动画
/nmc cam <距离> <缩放>    相机距离与 SetCamDistanceScale
/nmc max <1–40>           同时存在的克隆上限，默认 12
/nmc players on|off       是否也复制玩家（默认否）
/nmc dead on|off          是否复制死亡单位（默认否）
/nmc combat on|off        是否在战斗中创建（默认否）
/nmc instances on|off     是否在副本内创建（默认否）
/nmc dump                 列出当前克隆
/nmc plates               列出姓名板 token、可见/裁剪/资格
/nmc reset                恢复默认
```

所有设置写入 `NameplateModelCloneDB`，正常退出或 `/reload` 时由客户端保存。

## 当前实现边界

- **只发现带姓名板的单位。** 没有姓名板的 NPC、建筑、地形、树木无法通过 `C_NamePlate.GetNamePlates()` 发现；这不是“扫描已加载模型”。
- **先关闭姓名板替换插件。** Plater、ElvUI 等可能用自己的姓名板帧；`C_NamePlate.GetNamePlates()` 返回的帧不一定就是屏幕上显示的那一个。先用默认姓名板测试，再考虑兼容层。
- **单位身份可能不可读。** `SetUnit` / `SetModelByUnit` 带 `RequiresDeclassifiedUnitIdentity` 前置条件；战斗中、副本或受限场景可能返回失败或秘密值。本插件在战斗/副本默认不创建，失败会计入 `errors`，不会反复刷屏。
- **姓名板是保护帧。** 在姓名板上 `SetParent`/`SetPoint` 可能被拒绝或产生污染（taint）。当前只在脱战、非副本时尝试；失败后会尝试 `follow` 对照，但姓名板上的 `GetCenter()` 通常被禁止，不能把它当成可靠回退。测试时建议先关闭战斗相关插件，观察是否出现动作被阻止。
- **子控件可能被裁剪。** 如果姓名板 `DoesClipChildren()` 为真，模型只显示姓名板矩形内的部分；`status` 的“裁剪子控件”会显示“是”。`follow` 不能解决这个问题（姓名板坐标读取本身也受限），只能记录并换挂载思路。
- **不是像素级替换。** 模型大小、朝向、动画和 NPC 实际状态没有通用读取方式；`body` 模式只能靠人工调参近似。NPC 转身、跑动或播放攻击动画时，副本的朝向/动画不会自动同步。
- **不能复制建筑和地形。** 插件 API 不提供它们的模型与变换；任何“重建整个可见世界”的目标都超出纯插件范围。
- **模型开销。** 每个克隆是一个 `PlayerModel` 渲染目标。默认上限 12；姓名板很多时建议先降到 6–8 观察帧率。
- **没有在真实客户端验收。** 本仓库只能检查 Lua 语法和逻辑；模型是否显示、姓名板子控件是否被裁剪、是否污染保护帧，必须在运行中的客户端确认。

## 自动检查

`tests/mock.lua` 用 Lua 5.1 的宿主替身跑扫描、队列、克隆、`above`/`body`/`follow`、命令和 probe。它不是客户端证据，但能在本地抓住状态机错误：

```powershell
lua addons/NameplateModelClone/tests/mock.lua
```

工作区环境已用 Lua 5.1 跑通，输出 `MOCK OK`。真实客户端仍需按下面的记录表验收。

## 建议的实机记录

每次测试记录：

```text
客户端版本 / 插件版本 / 地图 / 是否副本 / 是否战斗
姓名板数量 / 克隆数量 / errors / 最近错误
模式（above/body/follow） / size / offset / scale / cam
测试目标 /nmc test 是否成功
是否出现 “action blocked” 或 taint 提示
截图：姓名板 + 模型 + 测试框
```

如果 `/nmc test` 成功但姓名板不显示，先看 `status` 的“裁剪子控件”和错误；`follow` 不是可靠回退，因为姓名板 `GetCenter()` 在正式服通常被禁止。如果 `follow` 意外能显示，说明该客户端/环境下坐标读取未被限制，可以把它作为临时对照，但仍需实测挂载方案。如果测试框和挂载都失败，问题在模型身份/接口，不在挂载；如果目标测试成功、姓名板克隆全部失败，可能是 `SetUnit` 不接受该姓名板 token 或父级受保护，下一步需要试 ModelScene/DisplayID 路线。

## 文件

```text
NameplateModelClone.toc   插件清单
Core.lua                  扫描、克隆、配置、面板、诊断
README.md                 本文件
```

设计记录和 API 依据见仓库的 [NAMEPLATE-MODEL-CLONE.md](../../docs/NAMEPLATE-MODEL-CLONE.md)。
