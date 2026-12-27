# Mock host test

`mock.lua` 用 Lua 5.1 跑 `Core.lua` 的扫描、队列、克隆、姓名板挂载、follow 回退、命令和 probe 分支。它**不是**渲染测试，也不是客户端证据；它只证明状态机在替身 API 下能执行完。

运行（任何工作目录都可以，测试会相对自身路径找 `../Core.lua`）：

```powershell
lua addons/NameplateModelClone/tests/mock.lua
```

或：

```powershell
cd addons/NameplateModelClone/tests
lua mock.lua
```

预期输出：

```text
MOCK OK
frames=...
setUnitCalls=...
messages=...
```

替身覆盖：

- `CreateFrame` 的 `Frame`、`PlayerModel`、`Button`、`FontString` 和常用方法；
- `C_NamePlate.GetNamePlates()` / `GetNamePlateForUnit()`；
- `UnitExists` / `UnitIsUnit` / `UnitIsPlayer` / `UnitIsDeadOrGhost` / `UnitIsVisible`；
- `NAME_PLATE_UNIT_ADDED` / `NAME_PLATE_UNIT_REMOVED`、`PLAYER_LOGIN`、驱动 `OnUpdate`；
- `SetUnit` 成功/失败、玩家过滤、姓名板裁剪、`above`/`body`/`follow` 模式、战斗/副本门控、`/nmc` 命令、面板和 probe。

真实客户端仍需验证：模型是否可见、姓名板子控件是否被裁剪/保护、`SetUnit` 在开放世界的实际返回、taint 和帧率。见 [README](../README.md) 与 [设计记录](../../../docs/NAMEPLATE-MODEL-CLONE.md)。
