# 范例与成品

想试用时点「导入串」，在 GitHub 选择 Raw，复制以 `!` 开头的整行，进 TRP3 完整数据库导入，再添加到背包。请先审阅脚本和短宏。想做新道具时在 [items/](../items/README.md) 生成自己的清单，避免导入时覆盖范例。

## 从这里学做道具

| 作品 | 可以参考的代码 | 导入 |
| --- | --- | --- |
| [旅人的签筒](lucky-draw/main.lua) | 最小原生脚本。随机抽签、跳过上一条、记录次数，不使用短宏。清单中的作者为虚构示例 | [导入串](lucky-draw/dist/item.t3e.txt) |
| [风暴施法器](spell-toolbar/README.md) | 自定义工具栏、选择落点、目标跟随、模块拆分 | [导入串](spell-toolbar/dist/item.t3e.txt) |
| [虚空触手滤镜](tentacle-filter/README.md) | 屏幕特效、配套剧本和 TTFL 信号 | [道具](tentacle-filter/dist/item.t3e.txt) · [剧本](tentacle-filter/dist/campaign.t3e.txt) |

## ItemGame 应用

| 作品 | 可以参考的代码 | 导入 |
| --- | --- | --- |
| [艾泽拉斯庭院](garden-defense/README.md) | 二维关卡、碰撞、像素画、进度保存 | [导入串](garden-defense/dist/item.t3e.txt) |
| [生物大战天灾](garden-defense-wow/README.md) | 原生模型、技能特效、音频和长期进度 | [导入串](garden-defense-wow/dist/item.t3e.txt) |
| [奥术魔方](arcane-cube/README.md) | 三维拾取、旋转、撤销、回放和存档 | [导入串](arcane-cube/dist/item.t3e.txt) |
| [三维摄影工坊](blender-studio/README.md) | ModelScene、场景编辑、机位和截图对象 | [导入串](blender-studio/dist/item.t3e.txt) |

## 测试台和独立脚本

- [性能测试台](performance-lab/README.md) · [导入串](performance-lab/dist/item.t3e.txt)　用于测量引擎负载和日志。
- [海潮三维试验台](scene3d-lab/README.md) · [导入串](scene3d-lab/dist/item.t3e.txt)　用于验证材质、粒子和三维空间。
- [卡片编辑器](card-editor/README.md) 和 [RP 记录员](rprecorder/RPRecorder.lua) 提供可粘贴的 Lua 脚本，不参与批量打包。记录员内嵌 Octopus 1.2.0，与 [独立框架 1.1.5](../framework/octopus/Octopus.lua) 分开维护。

## 读源码

先读项目的 `item.json`，沿 `entry` 和 `modules` 找到代码。游戏另有 `content.json`。共享引擎只在构建时合入。以清单和 `dist/build-report.json` 为当前版本依据，`candidates/` 是历史对照包。修改后从根目录运行以下命令。

```sh
npm run build -- examples/lucky-draw
npm run verify -- examples/lucky-draw
```
