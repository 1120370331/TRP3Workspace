# TRP3 道具工坊

遇到制作、修改、打包或发布 TRP3、TRP3E、TRPC 道具的请求，先读 [.agents/skills/trp3-item/SKILL.md](.agents/skills/trp3-item/SKILL.md)，再按需求读取一个相关范例。用户只描述玩法时，直接完成源码、构建、验证和导入说明。

- 新作写入 `items/<slug>/`。已有道具先查清单，更新时保留根 ID、作者和创建时间。[examples/README.md](examples/README.md) 区分了成品、实验和独立脚本。
- 通用 Lua 能力在 `framework/`，构建器在 `tools/`。改玩法优先改作品本身。按 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) 查接口和测试入口。
- 不要手改 `dist/`，不要用历史候选包、研究快照或上游子模块作为新作源目录。默认验证当前作品，改通用代码时运行相关回归测试。
- 只有用户要求发布时才推送 GitHub，核对目标仓库、分支和提交范围。
