# 道具工坊的目录和构建流程

新建作品从 [AI 技能](../.agents/skills/trp3-item/SKILL.md) 或 [items](../items/README.md) 开始。已有成品、独立 Lua 脚本和实验分列在[范例索引](../examples/README.md)。各个项目互不导入，游戏客户端只读取最终的道具定义。

## 从清单到导入串

| 入口 | 负责的内容 |
| --- | --- |
| [new-item.mjs](../tools/new-item.mjs) | 新建 `items/<slug>/`，生成唯一根 ID、时间、作者、脚本模板和游戏配置 |
| [build.mjs](../tools/build.mjs) | 读取指定项目的 `item.json`，按 `content` 字段选择构建器，检测同目录的 `campaign.json` |
| [build-trp3-item.mjs](../tools/build-trp3-item.mjs) | 普通物品。原生脚本直接进工作流，窗口模式安装模块并调用 `M.boot` |
| [build-item-game.mjs](../tools/build-item-game.mjs) | 游戏物品。按[包清单](../framework/item-game/packages.json)合并 Lua 引擎、入口、游戏模块、配置和内部对象 |
| [build-trp3-campaign.mjs](../tools/build-trp3-campaign.mjs) | 单独生成战役导入串，目前支持滤镜范例的 TTFL 信号 |
| [tools/lib](../tools/lib/) | 路径约束、Lua 编译、权限元数据、短宏、Ace 序列化与压缩回读 |

构建过程只把 Lua 作为文本编译检查。物品的 `dist/item.t3e.txt` 以 `!` 开头，`item.decoded.json` 提供可读结构，`build-report.json` 记录具体输入、权限和校验。详细规则见[打包规格](TRP3-EXTENDED-LUA-PACKAGING.md)。

## 运行时与边界

- [ItemGame](../framework/item-game/README.md) 管理窗口、输入、生命周期、存档及可选功能。游戏逻辑通过 `ctx` 调用它，参考[游戏开发](ITEM-GAME-DEVELOPER-GUIDE.md)、[包管理](ITEM-GAME-PACKAGES.md)、[3D](ITEM-GAME-3D.md)、[维护](ITEM-GAME-MAINTENANCE.md)和[排错](ITEM-GAME-FAQ.md)。
- [Octopus](../framework/octopus/Octopus.lua) 提供 Lua 工具、菜单和事件能力，另有 [API 文档](API.docx)。[Ovo](../framework/ovo/ovo.lua) 渲染文档中的 RGB 数据。记录员内嵌自己的 Octopus 版本。
- TRP3 原生 Lua 环境不提供 `args._G`。窗口和游戏模式先由本物品的短宏临时提供访问能力，延时 0.1 秒后启动 Lua，用完或两秒超时后恢复。只对已审阅、可信的内容允许相应权限。
- [addons](../addons/) 放独立 WoW 插件，[Blender 扩展](../tools/wow-housing/README.md) 是可选的家宅和场景工具。二者不参与普通道具构建。
- [上游源码](../references/) 用 Git 子模块固定版本，另有[只读解码样本](../references/decoded/abyss-aquarium/README.md)和 [RPBox 研究快照](research/rpbox/README.md)。研究中的全局脚本包装会改变后续物品的权限边界，不能直接当成普通项目入口。

## 修改与验证

只改一件作品时在该目录修改源码，构建并验证这个项目。通用能力归入 `framework/` 或 `tools/`，同步对应文档与测试。运行 `npm run test:quick` 可以在不下载上游源码时验证创作流程。完整测试及依赖见[根目录说明](../README.md)。
