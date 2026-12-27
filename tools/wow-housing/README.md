# 家宅设计 0.8.0 · Blender 与魔兽正式服

N 侧栏「摄影工坊」现可提取建筑、WMO 与自建网格的三角面和贴图引用，支持[静潮礼拜堂 · 19 机位](../../examples/blender-studio/examples/Stilltide.studio.json)。[双向布景与文件交换教程](../../examples/blender-studio/README.md)包含模型 ID 绑定、机位、背景、剪贴板及大场景中转。可直接打开[三机位茶室示例](../../examples/blender-studio/examples/teahouse.studio.json)，或下载[扩展、道具与中转插件合集](dist/TRP3-Studio-0.13.0-test.zip)。

**[海贤教团 · 静潮礼拜堂 · 正式服住宅施工](designs/tide-housing/README.md)**　[住宅布局](designs/tide-housing/layout.json)　[家具清单](designs/tide-housing/decor.csv)

仓库保留布局、脚本和清单。大型设计预览、住宅复刻包和含客户端资源的 Blender 工程留在本地，使用扩展直接读取布局 JSON 即可。

配套插件已内置这套住宅。输入 `/wplan chapel`，按入口、主殿、侧室、左右楼梯间和二楼房间的顺序施工。只有点击对应的部件按钮才会向游戏请求更改当前选中的地板、墙或天花板。房型与每件家具由玩家确认落位。新版 Blender 扩展在装有正式服客户端并启用本机模型时，可从此复刻包读取 12.1.5 房间组件。其他未指定组件的方案仍使用近似地面。

[Blender 扩展](dist/wow_housing-0.8.0.zip)　[游戏内指引](dist/WoWHousingGuide-0.5.3.zip)　[预览截图](dist/Blender.png)　[示例复刻图](dist/TeaRoom.html)　[可回读的茶室方案](dist/TeaRoom.wowplan.zip)

[打开双层家宅复刻图](dist/Townhouse.html)　[双层家宅设计包](dist/Townhouse.wowplan.zip)

[打开整宅收集清单](dist/Townhouse.html#collection)　[查看清单示例（模拟库存）](dist/Collection.png)

[查看收集导航与同商人合并示例](dist/Navigation.png)

![房间与家具清单联动](dist/Guide.png)

## 三分钟试用

1. 在 Windows x64 的 Blender 打开「编辑 → 偏好设置 → 获取扩展」，从右上角菜单选择「从磁盘安装」，选 `wow_housing-0.8.0.zip`，启用 WoW Housing Planner。实测 Blender 5.3.1。
2. 在 3D 视图按 **N → 家宅**。保留「使用本机魔兽模型」，检查目录是否指向包含 `Data` 和 `.build.info` 的 World of Warcraft 根目录。首次打开本地索引需要几秒。插件按需访问本机文件，无需联网或运行 WoW。
3. 点击「示例茶室」。它会打开独立场景，含 12 种、34 件家具。按 **Home** 让全部物体入画。在实体视图中选择「视图颜色 → 纹理」查看贴图。材质预览也可用。实际截图另开了阴影与空腔，关闭了叠加层。
4. 自己搭建时，选择房型或基础中型地块，再点「新建设计」。用 Shift + 右键移动游标，点「在游标处添加房间」扩建。选择目标房间，输入中文、英文、风格、家具 ID 或物品 ID，点家具右侧的 **＋** 添加。默认放在房间中心，可切换至游标位置。切换目录版本或模型来源后点「更新场景模型」。
5. 用 **G / R / S** 移动、旋转、等比缩放，**Shift+D** 复制，**X** 删除。移动或绕 Z 旋转房间会带动其家具。要跨房间移动，选中家具、改目标房间、点「转入目标房间」。所选家具支持网格对齐、原点落地、摆放顺序和分槽染色计划。相同顺序按物体名排序。导出会拒绝缺失房间、镜像、非等比缩放和剪切。
6. 在「预算与备料」填写或同步游戏里的上限。0 表示未设。保存自己的 .blend 工程以保留完整编辑状态。用「导出复刻包」生成带图纸的 ZIP，默认渲染各房间及家具缩略图。取消勾选「渲染家具缩略图和房间预览」可仅导出平面图与数据。渲染使用单独的 WHP 渲染槽，分享包内只有渲染图片和设计数据，不含原始模型。

![Blender 中的本机模型预览](dist/Blender.png)

## 多楼层与整宅容量

展开 **N → 家宅 → 楼层与通道**，点击「打开双层示例」。从一楼茶室经东廊进入回旋梯，楼梯通往二楼书房。切换楼层只改变可见性，导出与预算仍包含所有楼层。示例共 63 件家具，估算室内用量 165 点，房间用量 14 点，未预设账号上限。

1. 选择入口和目标房间。未指定入口时，优先采用入口房型，否则用第一间室内房。设定房型、楼层、方向，点「扩建并相连」，新房间会贴住目标房间外包边界。已有房间可用「另一端 → 连接已有房间」。走廊按独立房间计算。
2. 同层连接记为门洞。跨层时设置相邻层号，至少一端须为楼梯间房型。木制楼梯装饰自身不会创建楼层连接。参考层高默认 7 个设计单位，可调整。移动楼层时家具跟随房间。旧方案没有层号的房间默认归入 1F，原坐标保持不变。
3. 从入口检查可达性。系统根据近似房间轮廓寻找共用墙边，并检查同层高差、上下楼方向。连接失效或超预算时允许导出草案并提示。重复、自连、跳层、缺端点的连接要先修正。门洞参考点取共用墙边中点。游戏的门槽、通行碰撞、实际楼梯走向与等级解锁仍需进游戏确认。
4. 在自己的家宅中输入 **/wplan**，点「读取家宅上限」，按 Ctrl+C。在 Blender 的「预算与备料」点「粘贴家宅上限 WHB1」。读取不全时保留原设置。根据[装饰接口](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingDecorUIDocumentation.lua)与[布局接口](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingLayoutUIDocumentation.lua)，整宅分别核对室内装饰、室外装饰、房间三项最大预算。模型按目录基础成本估算，未计入宠物预算或设计以外的现存家具。
5. 复刻包附带 `房间.csv`、`通道连接.csv`、`整宅预算.csv`。负数余额表示超支。家宅上限读取已通过 Lua 接口替身验证，未连接真实角色测试。

## 收集清单和 ADT

1. 打开复刻图右上角的「收集清单」，在「已收集」列直接输入数量，或点 ＋ / −。例如整宅需要 5 把椅子，输入 3 后立即显示「还缺 2 件」。也可以点房间家具卡片上的「填写已收集数量」，两处按家具 ID 共用整宅进度。卡片左上角的 × 数字只表示当前房间的需求。
   - 勾选可一次收齐该款。实际拥有量可以超过需求，多出的件数不抵扣其他家具。
   - 空白表示待核对，按 0 估算缺口。填写 0 表示确认没有。清单顶部显示整宅还缺多少，数量按各款分别计算。「确认缺件」只显示已填写且数量不够的家具。「下载 CSV」导出当前筛选结果。
2. 收集进度与摆放勾选相互独立。数量修改、ADT 对照按设计保存在本机浏览器。文件路径、浏览器或设计变化后可能无法恢复，请留意保存提示。蓝图 ZIP 与原始 CSV 不会被网页回写。
3. 如果已有 ADT 计划，在游戏输入 `/adtexport clipboard`，复制结果到网页「导入 ADT / 库存」，核对匹配数后选「仅作对照」。`/adtexport placed` 可对照已摆放数量。临时板和已摆放数量都不能直接证明有可用库存。若确实要用它们更新已备数量，须单独确认。网页只读取清单，忽略随 ADT 导出码附带的设置和历史。
4. 要读取实际可用量，先用下方的 WHP1 指引在 `/wplan` 里读取整宅，再点「核对并复制库存」。将 WHI1 码粘贴到同一网页入口，只更新已匹配的种类，其他品种不变。
5. 点「导出到 ADT」，选择当前筛选或整宅、缺件或原始需求。未核对项目默认按全量列入，可取消。若已载入临时板对照，默认导出每种还缺数量扣除板内已有计划的差额。复制后在游戏输入 `/adtimport` 粘贴预览。「合并」会累加同款数量，「替换」会清空原临时板。再次补差前请重新读取当前临时板。

## 收集品导航

安装 [WoWHousingGuide 0.5.3](dist/WoWHousingGuide-0.5.3.zip) 后输入 `/wplan nav`。导航列表独立于摆放步骤，无需进入家宅编辑模式。选定来源后，点「导航本件」才开始游戏内追踪。

- **已用 ADT**　点「读 ADT 临时板」直接读取当前列表快照。临时板数量是计划数，和储藏可用量分别显示。点「下一项并导航」按临时板顺序切换。临时板变化后重新读取即可，不会写回 ADT。
- **已用摆放指引**　点「读当前蓝图」复用最近读取的 WHP1，合并同款。点「下一缺件并导航」跳过可用量已满足的家具，库存未知时保留该项供你核对。若 WHP1 只包含一个房间，则只统计该房间。
- **从网页出发**　打开[整宅收集清单](dist/Townhouse.html#collection)，按单件点「导航」，或点顶部「收集导航」按当前筛选或整宅生成 WHN1。已齐的家具自动排除，待核对项目可选。点击「复制导航码」，粘贴到游戏的 `/wplan nav` 面板并读取。复刻包也有导出时的 `WHN1-收集导航.txt`，全部备齐时不会生成。导航码同时保存需求总数和网页缺口，游戏按总数与实时库存计算还缺多少。

**地图和箭头**　优先使用[游戏收藏追踪](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContentTrackingDocumentation.lua)。有有效坐标时，点「打开地图」查看目标。若已安装 TomTom，可勾选箭头，导航点会随区域变更重新查询。关闭面板仍保留路线，用 `/wplan stop` 或「停止导航」结束本次追踪。插件仅移除自己开始的追踪和创建的临时箭头，既有收藏追踪保留。游戏不支持追踪、数量达到上限或暂时无坐标时，查看面板中的获取说明。

**按商人购买**　若配置的本机客户端有 Home Bound，导出时默认从其静态 `db.lua` 匹配家具 ID、物品 ID 及商人坐标，不执行第三方脚本。可在导出时取消。网页按商人合并并支持按地区筛选。点击「复制 TomTom」后把单行 `/tway` 命令粘贴进游戏聊天框执行，无需导入整个清单。此命令生成的路标由 TomTom 管理。未匹配到商人时仍可使用游戏内收藏追踪。示例 13 种家具中，9 种有商人坐标记录，未核实其阵营、货币、任务与等级门槛。

测试覆盖浏览器筛选、单件与整宅导航、真实 TomTom 4.3.4 命令解析和添加路标函数。地图服务、库存与追踪事件使用 Lua 5.1 替身，未在已登录的角色上验证。

## 从蓝图连续拿取

安装 [WoWHousingGuide 0.5.3](dist/WoWHousingGuide-0.5.3.zip)，解压后应有 `_retail_/Interface/AddOns/WoWHousingGuide/WoWHousingGuide.toc`。首次安装后重启客户端。只用 ADT 收集清单时无需此插件。

1. 在网页点「游戏摆放」，选当前房间或整宅。可以跳过网页已经勾选的摆放步骤。进入自己的家宅，打开基础装饰模式，输入 `/wplan`，粘贴 WHP1 码并点「读取」。重新读取会把游戏内指引重置到第一步。
2. 先以「拿取本件」校准原点和朝向。俯视小图按本房间家具位置绘制，金点标记本件，旁边的点表示局部 X 轴。它没有读取玩家的实际世界坐标。
3. 点「连续拿取」，将手上家具移到目标位置并点击放下。每次核对到对应的新放置成功事件后，插件准备下一件，同房间内可自动切换品种。请松开 Ctrl，避免触发 ADT 同款连放。可选的相对转向按基础模式单轴旋转，使用前关闭 ADT 自动旋转。位置、缩放、倾斜和染色仍需手动核对。没有合适的已染色库存时可拿原色，不自动消耗染料。
4. 换房、缺货、预算不足、离开基础模式、关闭面板或无法核对时会停下。按「暂停」停止后续拿取，如仍拿着家具可按 Esc 取消。进度保存在游戏插件中，网页不会同步收到放置事件。

[基础模式接口](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingBasicModeUIDocumentation.lua) 提供拿取指定库存变体和相对旋转功能，没有提交 Blender 绝对位置的参数。连续拿取使用 WHP1 的逐件顺序和房间信息，独立于 ADT 临时板，不会自动扣减其中的数量。已用本机 ADT 260420.1 的真实解析、合并、导出代码做离线往返测试。家宅操作只在 Lua 5.1 接口替身上验证，仍需真实客户端确认。

## 如何照图复刻

解压设计包，双击 `复刻图.html`。点右侧家具卡片高亮同款家具，点卡片右上角放大并选择具体摆放位置。点立体预览中的家具可反查清单。立体预览为 Blender 渲染的固定视角，可平移缩放。切到「摆放步骤」按件勾选。切到「楼层图」点房间或跨层楼梯跳转。进度只在本页保留。俯视、正视的轮廓来自包围盒投影，家具以房间地面中心为原点，使用局部 XYZ 和 XYZ 欧拉角。实机请先用一张桌子等尺寸已知的家具对齐基准和朝向。

- `家具清单.csv` 按家具记录 ID 汇总需求、物品 ID、预算、可用量和缺件数。库存未知时保留「未知」。`摆放步骤.csv` 每件一行，`染色方案.csv` 统计染色槽使用次数，不能直接当作染料消耗量。
- 「在新场景打开复刻包」接受原 ZIP 或其中的 `plan.json`。包含房间、位置、角度、倍率、顺序、染色计划和预算上限。重新打开会从本机解析模型，不会导入库存或自备网格绑定。
- 也可以在 Blender 直接复制「游戏指引」，或使用复刻包内的 WHP1 文本。它们包含完整的原始步骤。
- 动工前在游戏内打开家宅目录，点「核对并复制库存」，待文本选中按 Ctrl+C。在 Blender 点「粘贴库存 WHI1」，再导出即可得到缺件数。库存快照覆盖上一次结果，只查询本方案用到的种类。可用量为储藏加待领取，合并不同染色变体，不包含已摆放数量。查询失败按未知处理。
- 如果已有 AdvancedDecorationTools，可直接复制「ADT 临时板清单」到 **/adtimport**，优先使用「合并」保留原临时板。此接口只传种类和数量。
- 「复制摄影工坊完整场景」配合工坊「文件 → 粘贴 Blender 场景」使用。「复制旧版实验布局」与复刻包内的 TRP3-layout.json 对应「文件 → 导入实验布局」。旧版实验布局仅支持可用的 M2、最多 2,048 件、单轴坐标 ±1,000、实际倍率 0.01 到 100。遇到 WMO 等不支持项时，主复刻包保留全部家具并写明预览失败原因。此预览只在摄影工坊内显示。

[原生蓝图 API](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingBlueprintUIDocumentation.lua) 的导出基于游戏内实际房屋，导入只接受分享码。[公开内容结构](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingBlueprintConstantsDocumentation.lua) 未提供每件家具的变换。这里的 ZIP、WHP1、ADT 和摄影工坊 JSON 都无法在原生家宅的蓝图框内粘贴生效。完成摆放后，可在游戏内使用原生导出生成分享码。

## 模型与目录边界

- 默认匹配 12.1.5.70961。按本机正式服数据检查 2,406 条常规记录，2,353 条 M2、21 条 WMO 解析成功，另有 [32 条读取失败](dist/unavailable-12.1.5.csv)。2,951 个静态贴图引用通过小尺寸解码。检查记录可解析性，未逐个对照游戏截图。不同版本和下载完整度可能改变结果。关闭「仅 12.1.5」可查看 12.1.7.71423 的 2,561 条常规记录。另有 164 条具名的待核实记录，不能保证游戏里可取得。
- 模型来自本机客户端的文件 ID。读取 M2 首级 SKIN 或 WMO 分组、顶点、法线、UV 和基础 BLP 贴图，应用目录初始旋转和比例。同 ID 家具复用网格。默认贴图长边最多 1,024，可在扩展偏好里调至 2,048 或降低内存占用。游戏专用光照、多通道混合、发光片、粒子、动画及实时染色不完整。客户端模式下染色只记录方案。房间是基于外包尺寸的近似参考地面，示例中的木地砖和墙面砖为真实家具。
- 缺文件时客户端模式明确报错。可手动切换草稿简模，或选中自备普通网格后点目录条目的「绑定当前自备网格」。自备网格优先于客户端模型，使用其局部坐标，绑定前自行确认变换和原点。绑定源对象不计入清单。
- 家宅设计扩展 ZIP 和家宅施工复刻包不含原生模型文件或贴图。摄影工坊合集另附静态布景的简化网格与贴图 ID。Blender .blend 工程会保存场景网格和贴图，分享设计时使用复刻包。游戏配套插件通过[目录接口](https://raw.githubusercontent.com/Gethe/wow-ui-source/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/HousingCatalogUIDocumentation.lua)查询库存，在你主动启动后准备放置预览，每件由你点击确认。

## 来源和复测

[Wago DB2 目录](https://wago.tools/db2/HouseDecor) 的 HouseDecor、DecorSubcategory、DecorXDecorSubcategory、DataTagInfo、DataTagXHouseDecorRecord、DecorDyeSlot、DyeColor、HouseRoom、RoomWmoData、UiMap 提供目录快照。生成器过滤明确标为 DNT、废弃或自动占位的记录，按 0x80 将额外具名记录分开。目录记录数量不等于当前可获取家具数量。

Windows x64 读取库由 [CascLib 52f2edc](https://github.com/ladislav-zezula/CascLib/tree/52f2edcfad3bf8ba5d88154ae6a1b79348fbe779) 编译，附 [MIT 许可](wow_housing/CascLib-LICENSE.txt)。在其源码目录使用 `cmake -S . -B x64 -G "Visual Studio 17 2022" -A x64 -DCASC_UNICODE=ON -DCMAKE_DISABLE_FIND_PACKAGE_ZLIB=TRUE` 和 `cmake --build x64 --config Release`。将生成的 `x64/Release/CascLib.dll` 放入扩展目录。格式参考 [M2](https://wowdev.wiki/M2)、[WMO](https://wowdev.wiki/WMO)、[BLP](https://wowdev.wiki/BLP) 和 [wow.export](https://github.com/Kruithne/wow.export)。

从仓库根目录执行以下命令。目录重建需要联网，客户端检查需要 NumPy 及本地游戏，Lua 测试使用仓库的 Lupa 环境。最后一项需先在独立配置里安装并启用扩展。

```powershell
python tools/wow-housing/catalog.py .test-output/house-ref
python tools/wow-housing/test_guide.py
python tools/wow-housing/check_local.py 'D:\Game Center\Blizzard\World of Warcraft' .test-output/house-ref/unavailable.csv
$blender = 'D:\Game Center\Steam\steamapps\common\Blender\blender.exe'
& $blender --background --factory-startup --python-exit-code 1 --python tools/wow-housing/test_blender.py
& $blender --background --factory-startup --command extension build --source-dir tools/wow-housing/wow_housing --output-dir tools/wow-housing/dist
& $blender --background --factory-startup --command extension validate tools/wow-housing/dist/wow_housing-0.8.0.zip
& $blender --background --factory-startup --python-exit-code 1 --python tools/wow-housing/test_studio.py
& $blender --background --factory-startup --python-exit-code 1 --python tools/wow-housing/test_studio.py -- --client
node tools/build-item-game.mjs examples/blender-studio/item.json --frozen-lockfile
python tools/wow-housing/package_studio.py
& $blender --background --python-exit-code 1 --python tools/wow-housing/test_installed.py
```
