# World3D：有界箱庭基础

ItemGame 0.6.0提供可选`world3d`包，依赖scene3d。目标是插件窗口内的独立箱庭，不修改WoW原有地图；没有增加自定义GPU Shader权限。地图数据、当前驻留区块和角色分开管理，适合在固定绘图预算内探索较大的逻辑坐标空间。

## 接入

在item.json的packages中加入`world3d`。以下代码使用当前游戏的ctx：

```lua
local M=ctx.scene3d.math
local scene=ctx.scene3d.create()
local world=scene.createWorld({
    id="map",chunkSize=10,radius=1,keepRadius=2,maxChunks=25,
    operationsPerStep=2,maxChunkNodes=8,maxChunkFaces=96,
    maxEdits=64,maxStateBytes=256,
    bounds={minX=-64,maxX=63,minZ=-64,maxZ=63},
    loadChunk=function(x,z,change)
        return {
            {mesh=ctx.scene3d.boxMesh(1),position=M.vec(5,-.05,5),scale=M.vec(10,.1,10)},
            {mesh=ctx.scene3d.boxMesh(1),position=M.vec(2,.5,2),collider=true},
        }
    end,
    savedState=ctx.save.data.world,
})
scene.create("hero",{mesh=ctx.scene3d.boxMesh(1),position=M.vec(5,.65,5)})
```

在onFixedUpdate中更新焦点并分摊加载：

```lua
world.setFocus(scene.worldPoint("hero",M.vec()))
world.step(ctx.clock.frame())
local result,reason=world.move("hero",M.vec(input.moveX*dt*5,0,0))
-- reason == "stream_pending" 时冻结本次移动，不能越过未加载区块。
```

onSave返回`{world=world.snapshot()}`；玩家位置、镜头与其他游戏状态由游戏另行保存。scene.clear/dispose会销毁该场景的活动区块世界；也可显式调用world.dispose。一个Scene3D最多同时管理一个活动的区块世界。

## 区块契约

- 坐标以XZ平面划分，负坐标使用floor，例如x=-.1属于-1号区块。bounds使用区块整数坐标，不是模型坐标。
- loadChunk返回稠密的节点描述数组。position是区块局部坐标，管理器自动加上区块原点并拥有父子关系；不要指定parent或直接创建其他场景节点。
- 描述支持Scene3D常规网格字段，以及pixelMaterials、effect和tint。前两项需要对应的pixel-materials或surface-effects3d包，world3d不会自动带入这些美术能力。
- 区块节点是静态内容，不接受velocity。移动角色应创建在区块所有权之外；不能直接改变区块拥有的节点变换并使碰撞体跨界。跨区动态实体迁移尚未实现。
- 碰撞体必须完全位于所属区块XZ范围内，防止未加载的相邻区块隐藏一个越界碰撞体。加载时按变换后的世界包围盒验证。
- 每块限制子节点数和显示面数，根节点额外占一个节点。替换采用临时隐藏根节点构建，成功后切换；应给全局节点/面预算预留一块暂存空间。暂存对象也受Scene3D全局预算约束。
- 加载失败会回收暂存对象，保留原区块及未提交的显示更新；该块标记为未就绪。修改状态或调用retry可重试，错误摘要在stats中提供。加载工厂必须是有界的本地函数，系统不提供网络/磁盘异步资源下载。

radius为必须加载的近邻范围；keepRadius用于避免在边界来回移动时反复卸载；maxChunks限制驻留数量。优先加载距离焦点最近的缺失区块，淘汰保留范围之外或容量压力下最远的非必需区块。焦点仍在同一格时复用调度列表。

`step()`只保证每次调用的operationsPerStep额度。原生游戏应传`ctx.clock.frame()`：同一个宿主帧内，即使补跑多次固定步，也共享此额度。加载、重建、卸载各算一次操作。该限制约束作业数，不能抢占用户loadChunk函数中的任意Lua计算，所以仍需遵守工厂的节点与面预算。

## 空间查询与运动

0.6.1修复了键盘输入链路。`ctx.input.acquire()`记录接管意图；临时文字焦点或接管失败后按最多每0.25秒的频率重试，文字输入期间清空游戏按键。`release()`显式退出，不会自动抢回；暂停/恢复保留之前的接管意图。可以用`ctx.input.status()`读取mode、requested、reason、detail、lastKey、source。

捕获模式中，原生按下/松开事件拥有该键的状态；未确认的轮询false或nil不会覆盖按下。物理轮询确认过某次按下后，后续false可补齐漏发的松开事件。轮询使用`IsKeyDown(key,true)`排除游戏绑定状态，旧宿主签名不支持时回退；签名依据[WoW Input API文档](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/InputDocumentation.lua)。试验台新增“重新接管键盘”按钮及最近按键显示，用于区分未接管、未收到键和场景碰撞阻挡。

world创建时自动启用空间索引，也可以单独调用`scene.setSpatialIndex(4)`；传nil关闭。它保持原queryAABB、sweepAABB与raycast的结果和相同深度时的节点顺序，只缩小精确检查的候选集合。父节点变化、运动、移除和清场会更新索引。

每个节点最多加入64个网格单元，单次查询最多枚举512个单元；大包围盒、长查询或极大坐标使用完整候选回退，保证不遗漏，也避免浮点坐标使数值循环无法递增。无限距离射线保留完整候选路径。因此它不是所有场景都恒定时间的八叉树或BVH。

`scene.moveAndSlide(id,delta,{iterations=3,skin=.001})`按世界空间位移扫掠当前世界AABB，遇到障碍去掉向法线内的分量并继续滑动，返回delta/hits/blocked。父节点坐标转换受支持；长位移使用连续扫掠以避免越过薄墙。初始重叠不会自动推出，返回阻挡；角色出生点必须由游戏保证有效。

`world.move`额外检查整个扫掠XZ范围是否已加载且没有等待重建，否则返回nil/stream_pending。`isAreaReady(box)`和`isReadyAt(position,margin)`可用于传送前检查。就绪仅代表地图数据驻留，不等于地面可行走；此版本没有自动重力、跳跃、坡地/台阶处理、胶囊碰撞、导航网格或完整刚体。

## 地图改动

```lua
local change=world.getState(0,0) or {}
change.collected=true
local ok,reason=world.setState(0,0,change)
world.setState(0,0,nil) -- 恢复此区块的默认数据
local save=world.snapshot()
```

保存的是有限改动，不是全部程序化地图或已创建的Frame。默认最多128块、每块256字节的JSON数据；示例限制64块。返回的数据与工厂拿到的change都是副本。restore必须在设置焦点前调用，重复坐标、无效坐标、稀疏数组及超预算数据会在替换存档前拒绝。修改驻留块会排队重建；即使重建失败也保留改动数据，便于修正后重试。游戏需在用户编辑后调用ctx.save.request或flush。

## 统计、验证与边界

scene.stats会合并活动世界统计，也可直接调用world.stats：

| 字段 | 含义 |
| --- | --- |
| scene3DIndexCells / scene3DQueryCandidates | 当前索引单元数 / 最近一次查询候选数 |
| world3DChunks / world3DChunkLimit | 当前驻留区块 / 上限 |
| world3DPending / world3DFailed / world3DLastError | 未就绪区块 / 失败数 / 错误摘要 |
| world3DLoaded / world3DUnloaded | 成功加载次数（包括重建）/ 驻留卸载次数 |
| world3DOperations / world3DFrameOperations | 最近step调用作业数 / 最近帧令牌的累计作业数 |
| world3DEdits | 当前有持久改动的区块数 |

```powershell
npm run test:world3d
python tools/benchmark-world3d.py
npm run test:scene3d-lab
python tools/preview-cube.py --item scene3d-lab --port 8777
```

基准在同一400物体场景上运行600次查询，比较关闭/开启索引的候选与命中哈希；Lua计时不是WoW FPS，计时器量化也可能产生0ms分位数。永久检查覆盖与完整扫描等价、移动/父子关系更新、极大坐标回退、加载帧预算、失败回滚、边界碰撞、存档往返与滑动控制。原生TRP3沙盒检查覆盖打包启动和箱庭进入，避免只依赖普通Lua环境。

示例地图为128×128块、每块10单位，即1280×1280逻辑范围，通常驻留9块，最多25块；包含平地、岩石、晶石和标记。它验证流式箱庭基础，不表示已具备完整开放世界编辑器、复杂地形、LOD、多玩家同步或无限地图能力。仍使用CPU投影与画家排序，复杂穿插场景的遮挡和WoW实际帧率需要继续实机验收。

分区管理参考了[Godot GridMap的空间分组实现](https://github.com/godotengine/godot/blob/master/modules/gridmap/grid_map.cpp)的结构思路；实现按本仓库的Lua/Frame预算重新编写，没有引入外部渲染运行时。
