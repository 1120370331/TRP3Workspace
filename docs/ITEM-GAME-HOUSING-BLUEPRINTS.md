# 家宅蓝图只读桥接

ItemGame 0.10.0 的可选包 `housing-blueprints` 只使用 `C_HousingBlueprint` 的格式检查、功能状态和清单查询，以及 `C_HousingCatalog.GetCatalogEntryInfoByRecordID`。没有调用原生家宅的导入、导出、删除、摆放或受限物体枚举接口。

```json
{"packages":["surface","housing-blueprints"]}
```

```lua
local blueprints=ctx.housingBlueprints
blueprints.onChange(function(state)
    -- idle / requesting / resolving / ready / failed
    -- ready entries: kind, kindName, recordID, name, quantity, missing,
    -- invalid, source={kind="fileID",id=...} OR reason
end)
local ok,why=blueprints.request(shareCode)
local state=blueprints.snapshot() -- 返回独立副本
blueprints.cancel()              -- 停止本会话等待，不改动家宅
```

`available()` 返回是否有接口且功能可用，以及失败原因；有接口不等于代码有效或服务器查询成功。`request` 使用原生格式检查，成功返回仅代表请求已发起。只接受一个活动请求，新请求不会覆盖当前请求；可先取消。已结束请求之间至少间隔 1 秒。不自动重新请求服务器。

监听 `HOUSING_BLUEPRINT_CONTENTS_RECEIVED(contentInfo)` 和 `HOUSING_BLUEPRINT_CONTENTS_FAILURE(shareCode,result)`，只处理当前分享码。等待服务端 20 秒；其他插件的蓝图查询可能取消原生的前一个请求，此时会超时提示。目录解析每 0.05 秒最多 16 次，空目录项最多查询 3 次、间隔至少 0.5 秒，解析阶段最多 45 秒。就绪、失败、取消时移除更新脚本；关闭会话时解除事件与回调。代码相同的迟到回复无法靠原生事件区分请求代次，但只会作为同一蓝图的只读清单处理。

清单最多 32 组、合计 4096 条；只复制白名单字段，拒绝畸形数组、非有限数及越界数量。`decorQuantity/missingDecor/previewable` 是装饰总数量、原生需求缺件数、可预览条目数。`budgets` 保留可用的室内/室外预算成本及上限，未知上限为空。缺件数不代表一定从未拥有该物品，也可能是不够可用；它不阻止独立 UI 预览。

蓝图内容类型 `Decor` 为 3，目录入口类型 `Decor` 为 1；两套枚举不可混用。仅接受目录返回的正整数模型 `asset`，转换成 `fileID` 来源；不把 `recordID` 或 `itemID` 猜成模型文件 ID。没有模型、目录不可用或不支持的条目保留原因。目录提供的模型仍需实际客户端完成加载验证。

目前官方公开内容结构没有家具实例的位置、旋转、缩放或完整房间连接数据。因此这里只返回清单，不声称还原原生布局，不读取或生成暴雪的空间布局数据。

工坊在“添加 → 家宅蓝图”使用本包。查询不会改动编辑场景；“添加 1 个”仅添加选中条目的一个模型；“仅陈列模型”默认按蓝图数量添加可预览物体，也可切换每种一个，按 12 单位间隔排列，整批一次撤销。读取后默认只列可预览条目，陈列按钮位于清单上方；点击后关闭弹窗，按帧加载，显示进度并自动聚焦新增模型。失败原因显示在蓝图面板内，原有物体保持不变。超过 2048 模型容量时整批拒绝，不截断。分享码只随用户本地项目保存，清单不写入项目或照片；照片只包含用户真正添加的模型。日志记录状态与数量，不记录分享码或完整返回内容。

接口依据：[蓝图接口](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingBlueprintUIDocumentation.lua)、[内容结构](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingBlueprintConstantsDocumentation.lua)、[目录结构](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingCatalogUIDocumentation.lua)、[暴雪目录预览实现](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_HousingTemplates/Blizzard_HousingCatalogEntry.lua)。

验证命令：`python tests/test_housing_blueprints.py`、`npm run test:blender`。这些执行真实 Lua 5.1，但家宅 API 与事件是显式替身，不是暴雪服务器返回。真实代码是否有效、区域兼容性和模型视觉必须在运行中的 WoW 客户端确认。

## 原布局重建：当前阻碍（2026-10-15 复核）

用户目标是在工坊中直接重建家宅，家具清单和规则陈列不满足目标。必须取得逐实例的模型映射、位置、旋转、缩放以及房间/门的连接关系；不能把缺失变换默认为零或按网格补齐后标记为重建成功。

- `HousingBlueprintContentEntry` 只有类型、recordID、名称、总数、缺件和有效性等信息，没有逐实例变换。分享码不是工坊可直接解压的场景文档。
- [`HousingDecorInstanceInfo`](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingDecorSharedDocumentation.lua) 提供家具身份、状态、染色和尺寸分类，未提供三维位置、旋转、实际缩放。
- [`C_HousingExpertMode`](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingExpertModeUIDocumentation.lua) 的悬停/选中信息也返回上述结构；增量操作接口不是变换读取接口。
- [`C_HousingLayout`](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingLayoutUIDocumentation.lua) 与布局 Pin 接口用于原生房间编辑，未提供完整家具空间数据。
- [`C_HousingDecor`](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingDecorUIDocumentation.lua) 的已摆放家具枚举标有 HasRestrictions；本项目不调用它来绕过限制。

原生 `ImportBlueprint` 可让游戏导入蓝图，但会改动真实家宅，且不把布局变换返回给本工坊；因此不能作为独立场景重建的替代实现。

0.10.1 仅纠正误导性的入口和成功提示，未解决空间数据来源，也不宣称重建功能完成。未来接入需以真实可访问的布局数据及至少一个已知位置/朝向/缩放的实机样例为前提；只有清单时保持明确的“不支持重建”结果。


2026-10-15 后续实验：新增[离线 WPP 记录提取原型](ITEM-GAME-HOUSING-EXTRACTION.md)，独立于蓝图清单查询。模拟父子变换链可导入工坊；当前没有真实记录，完整家宅重建仍未完成。
