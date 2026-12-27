---
name: trp3-item
description: 在 TRP3 Item Workshop 中创建、修改和验证 Total RP 3 Extended 道具，包括用户口述的 TRP3、TRP3E 或 TRPC 道具、Lua 小工具、背包小游戏和短导入串。用户明确要求时，将选定作品更新到其 GitHub 仓库。
---

# 从需求到可导入的道具

从含有 `package.json` 和 `tools/new-item.mjs` 的项目根目录运行命令。用 Node.js 22 或 24，首次运行 `npm ci`。创建与打包不需要 Python、WoW 客户端或 Git 子模块。

## 定位作品

- 新建时从需求概括显示名、使用动作、反馈和应保存的状态。选择英文短名 `slug`。作者用玩家提供的真实 `角色名-服务器名`，缺失时询问，不能沿用范例作者。游戏内可用 `/run print(TRP3_API.globals.player_id)` 核对。
- 修改时先读目标目录的 `item.json`、入口和相关模块。新作放 `items/<slug>/`，只有明确修改范例才动 `examples/`。不要从 `dist/` 或 `candidates/` 复制项目。
- 同一件道具更新保留 `rootId`、`publisher`、`createdAt`，递增 `objectVersion`，更新 `releaseVersion` 和 `savedAt`（日/月/两位年 时:分:秒）。游戏还要保留 `gameId`，存档结构变更另行考虑兼容。先比对原清单或上一版报告，避免重建后丢失基准。

## 新建和实现

```sh
npm run new -- lucky-draw "旅人的签筒" "角色名-服务器名" script
```

替换示例参数。命令生成全新身份并拒绝覆盖已有目录。编辑 `item.json` 中的描述、图标、使用动作及可选 `helpText`。目标默认为 TRP3E 1061 / 2.3.5，按用户实际目标成对调整 `target`。模板只是可运行的起点，交付前写完用户要求的行为。

| 模式 | 何时用 | 入口和约束 |
| --- | --- | --- |
| `script`（默认） | 文字、随机抽取、计数、物品变量 | `main.lua` 直接写脚本体。用 `effect("text", args, text, 1)` 显示本地文字。用 `tonumber(getVar(args, "o", "count")) or 0` 读数，`setVar(args, "o", "count", n)` 保存。未设置的值是字符串 `"nil"`。无模块、短宏或 WoW 全局表。 |
| `ui` | 需要 WoW 窗口、模型或鼠标交互 | `main.lua` 及 `modules` 各返回 `function(M, G)`，模块按名称排序安装，入口最后安装并定义 `M.boot(args)`。WoW 接口取自 `G`。复用窗口，关闭时清理计时和监听。参考 [施法工具栏](../../../examples/spell-toolbar/main.lua)。 |
| `game` | 需要游戏循环、输入、场景、存档 | `game.lua` 返回工厂 `function(ctx, modules)`，工厂返回回调表。`content.json` 放配置。默认 `packages: []` 仅含 runtime。用 `npm run packages` 查包，按需启用，见[游戏指南](../../../docs/ITEM-GAME-DEVELOPER-GUIDE.md)。 |

所有源码用 UTF-8、Lua 5.1，不在运行时加载磁盘文件或调用 `require`。需要 UI 或游戏模式时，说明它们使用短宏和延时来访问 WoW API，保留宿主安全提示。不要让用户信任未审阅的脚本。普通文字功能优先选 `script`。只有明确需要配套战役时参考[滤镜和剧本](../../../examples/tentacle-filter/README.md)，当前剧本工具只支持 TTFL 信号。

## 构建和交付

```sh
npm run build -- items/lucky-draw
npm run verify -- items/lucky-draw
```

游戏首次构建或依赖有意变更时，在 **build** 命令末尾加 `--update-lock`，核对 `item-game.lock.json`。verify 会检查冻结依赖并重新编码比对现有导入串。目录含 `campaign.json` 时两个命令也处理战役。单独排错见[打包规格](../../../docs/TRP3-EXTENDED-LUA-PACKAGING.md)。

读取 `dist/build-report.json`，核对身份、版本、权限、大小和检查项。交付具体的 `dist/item.t3e.txt` 路径、使用方法和一条能观察到预期行为的实机验证步骤。导入以 `!` 开头的整行到 TRP3 完整数据库，添加到背包，右键使用。区分离线回读和游戏实测，不把模拟测试当作实机验收。

## 用户要求更新 GitHub 时

先查 `git status --short --branch`、`git remote -v` 和目标分支。下载的 ZIP 没有远端，克隆的 origin 可能是上游。确认用户指定或已明确配置的可写仓库，缺少目标时先交付本地产物并询问。仅暂存本次作品的源码、清单、说明、适用的锁文件和发布产物，检查 `git diff --cached --stat` 与内容。不要夹带其他暂存改动、私钥、日志、存档或本地配置。只向获授权的仓库和分支提交推送，禁止强推。核对远端提交后返回 GitHub 链接。
