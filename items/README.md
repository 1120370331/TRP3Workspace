# 我的道具

在仓库根目录用 `npm run new` 新建。一个目录只放一件作品。现有项目请看[范例索引](../examples/README.md)，给 AI 的操作步骤见[道具技能](../.agents/skills/trp3-item/SKILL.md)。

```sh
npm run new -- counter "旅途计数器" "小星-金色平原" script
npm run build -- items/counter
npm run verify -- items/counter
```

用自己的角色名和服务器替换命令中的示例作者。目录已存在时新建命令会停止。要更新作品，直接编辑原目录，保留 `rootId`、`publisher` 和 `createdAt`。发布新版前提高 `objectVersion`，同步版本名和保存时间。

| 文件 | 作用 |
| --- | --- |
| `item.json` | 身份、显示文字、图标、目标 TRP3E 版本和入口 |
| `main.lua` | 原生脚本或窗口的入口 |
| `game.lua`、`content.json` | 游戏模式的玩法和配置 |
| `src/` | 可选模块，路径写进清单的 `modules` |
| `dist/item.t3e.txt` | 可导入游戏的单行短码，包含脚本 |
| `dist/build-report.json` | 身份、大小、权限和离线检查结果 |

### 普通脚本

`script` 模式只需要一份 Lua 5.1 脚本体。TRP3 每次使用道具时执行一次，提供 `args`、`effect`、`getVar` 和 `setVar`。物品变量用 `"o"`，读取时得到字符串，尚未设置时得到 `"nil"`。例如在 [旅人的签筒](../examples/lucky-draw/main.lua) 中，每件道具分别记住上一签。下面是次数读写的最小示例。

```lua
local n = (tonumber(getVar(args, "o", "uses")) or 0) + 1
setVar(args, "o", "uses", n)
effect("text", args, "使用次数 " .. n, 1)
```

### 窗口和游戏

将新建命令末尾的 `script` 改成 `ui` 或 `game`。窗口模板使用 `function(M, G)` 安装入口，游戏模板使用 `function(ctx, modules)` 返回生命周期回调。两种模式都需要审阅短宏与脚本。游戏首次构建用 `npm run build -- items/<slug> --update-lock`，将生成的 `item-game.lock.json` 和源码一起保存。详见[包管理](../docs/ITEM-GAME-PACKAGES.md)。

### 分享

确认 `verify` 通过，打开 `dist/item.t3e.txt`，复制整行到 TRP3 完整数据库导入，再从背包试用。新作默认保留源码、导入串和报告，其他构建诊断文件由 Git 忽略。公开前检查作者信息和文件内容。需要同步到 GitHub 时告诉 AI 目标仓库与分支。
