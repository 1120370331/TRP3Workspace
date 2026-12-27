# TRP3 道具工坊

用自然语言描述你想做的道具，让 AI 写 Lua、生成可导入 **Total RP 3: Extended** 的短码，并在你需要时提交到 GitHub。也可以直接[挑一个成品试用](examples/README.md)。

## 让 AI 做第一件道具

1. 安装 Node.js 22 或 24。下载仓库 ZIP 并解压，或运行 `git clone https://github.com/1120370331/TRP3Workspace.git`。打算把作品推到自己 GitHub 的话，先 Fork，再克隆自己的仓库。
2. 在能看到本文件和 `package.json` 的目录启动 Codex 或 Claude Code。其他 AI 编程工具可先让它读 [AGENTS.md](AGENTS.md) 和 [道具技能](.agents/skills/trp3-item/SKILL.md)。
3. 把下面的角色名和服务器换成自己的，直接发给 AI。

> 做一件叫「旅人的签筒」的 TRP3 道具，作者是小星-金色平原。右键从六条旅途签文里抽一条，只显示给我，不能连续抽中同一条。记住这件道具的抽签次数。生成导入串，验证后告诉我怎么试。

AI 会在 [items/](items/README.md) 创建独立目录。可以对照[签筒源码](examples/lucky-draw/main.lua)，或直接试用[示例导入串](examples/lucky-draw/dist/item.t3e.txt)。要修改自己的作品，可以接着说「给刚做的签筒加一条稀有签，保留旧道具和计数」。想同步时再说「把这件道具的源码和导入串推到我的 Fork 的 main 分支」。

**导入游戏**　复制 `dist/item.t3e.txt` 里以 `!` 开头的整行，到 TRP3 完整数据库导入，添加到 TRP3 背包后右键使用。上述例子可以连续抽三次，检查计数递增且相邻签文不同。只运行自己审阅并信任的脚本。窗口和游戏模式还会使用短宏访问 WoW API。

## 也可以自己构建

在仓库根目录运行以下命令，可得到一个会记录使用次数的道具。编辑 `items/counter/main.lua` 和 `item.json` 后再次构建即可。

```sh
npm ci
npm run new -- counter "旅途计数器" "小星-金色平原"
npm run build -- items/counter
npm run verify -- items/counter
```

| 想做什么 | 新建命令最后一个参数 | 参考 |
| --- | --- | --- |
| 文字提示、抽签、骰子、计数 | `script`，可省略 | [普通道具与变量](items/README.md) |
| 自定义面板、特效、模型 | `ui` | [风暴施法器](examples/spell-toolbar/README.md) |
| 有输入、场景或存档的小游戏 | `game` | [奥术魔方](examples/arcane-cube/README.md) · [开发指南](docs/ITEM-GAME-DEVELOPER-GUIDE.md) |

游戏首次构建在命令末尾加 `--update-lock`。打包只需要 Node.js，无需安装额外的游戏引擎插件。离线验证检查 Lua 语法、结构和导入串回读，实际显示、操作、存档或交易还需进游戏确认。

## 代码和范例在哪里

| 目录 | 用途 |
| --- | --- |
| [items/](items/README.md) | 新建作品的工作区，每件道具一个目录 |
| [examples/](examples/README.md) | 已有道具、小游戏、测试台和独立脚本，附源码及可用导入串 |
| [framework/](framework/) | 通用代码，包括 [ItemGame](framework/item-game/README.md)、[Octopus](framework/octopus/Octopus.lua) 和 [Ovo](framework/ovo/ovo.lua) |
| [tools/](tools/) | [新建](tools/new-item.mjs)、[构建和验证](tools/build.mjs)、编解码及开发辅助工具 |
| [docs/](docs/ARCHITECTURE.md) · [tests/](tests/) | 架构、API、[打包规格](docs/TRP3-EXTENDED-LUA-PACKAGING.md)、自动化测试 |
| [addons/](addons/) · [references/](references/) | 独立 WoW 插件和上游参考源码，普通创作无需下载子模块 |

## 维护与测试

- `npm run test:quick` 仅用 Node.js，覆盖新建、更新、导入串和战役。
- `npm run build -- examples/arcane-cube` 重建一个范例。`npm run build:all` 扫描 `examples/` 和 `items/` 下带清单的项目。`npm run verify -- --all` 只核对现有产物和游戏依赖锁。
- 维护引擎时，从 Git 克隆的工作区运行 `git submodule update --init --recursive`，然后在 Windows 执行 `powershell -NoProfile -File tools/setup-tests.ps1` 和 `npm test`。完整测试使用 Python、Lua 5.1 和模拟 WoW 环境。

## 许可

本项目原创代码和范例采用 [MIT](LICENSE)。上游子模块、[RPBox 研究资料](docs/research/rpbox/README.md)、第三方素材及另有许可的组件沿用各自条款。Blender 扩展的许可见 [blender_manifest.toml](tools/wow-housing/wow_housing/blender_manifest.toml)。
