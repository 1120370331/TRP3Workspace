# 家宅布局离线提取实验

当前状态：**模拟记录到工坊的导入链路可测试，真实家宅尚未提取。** 用户没有现成 `.pkt/.bin` 或 WPP 解析文本；项目和下载目录也未发现对应记录。没有读取游戏进程、注入客户端或调用原生家宅写入接口。蓝图分享码不能作为本工具的输入。

## 实验范围与依据

以 [WowPacketParser 提交 1a72288ca3fab3363b99965d5e9782b99cd6803b](https://github.com/TrinityCore/WowPacketParser/tree/1a72288ca3fab3363b99965d5e9782b99cd6803b) 为字段依据，未复制其解析实现。当前适配器保守限定为 12.1.0、build 69214–70339 的文本格式；这个范围不是客户端兼容性实测结论。

- [UpdateHandler.cs](https://github.com/TrinityCore/WowPacketParser/blob/1a72288ca3fab3363b99965d5e9782b99cd6803b/WowPacketParserModule.V12_0_0_65390/Parsers/UpdateHandler.cs) 的创建记录带对象 GUID、父级 GUID、PositionLocalSpace、RotationLocalSpace、ScaleLocalSpace、AttachmentFlags、RoomGUID。
- [UpdateFieldsHandler1210.cs](https://github.com/TrinityCore/WowPacketParser/blob/1a72288ca3fab3363b99965d5e9782b99cd6803b/WowPacketParserModule.V12_0_0_65390/Parsers/UpdateFieldsHandler1210.cs) 读取 FileDataID、IsWMO、家具 GUID 和房间关联等字段。直接使用 FileDataID，不把家具目录 ID 猜成模型文件 ID。
- [Packet.cs](https://github.com/TrinityCore/WowPacketParser/blob/1a72288ca3fab3363b99965d5e9782b99cd6803b/WowPacketParser/Misc/Packet.cs) 和 Extensions.cs 定义输出路径 `[对象索引] (嵌套字段) 属性: 值`；Quaternion.cs 的输出顺序为 X/Y/Z/W。

这些证据证明存在可解析字段，并不证明当前客户端的完整房屋记录已经能取得。WPP 的基类接口有空实现，不能仅凭函数名判定支持；本实验依据的是具体 12.1.0 生成读取器。

## 运行小样

```powershell
python tools/extract-housing-layout.py tests/fixtures/housing/synthetic-parent-chain.wpp.txt --client-build 69214 --evidence-kind synthetic-fixture --output-dir .test-output/housing-layout-example
```

输出目录必须为空，防止误把旧的成功结果当作本次结果。得到 `report.json`；只有字段和依赖都完整才生成 `layout.json`。失败退出码为 2，不输出部分场景。

在摄影工坊 0.11.0 中打开“文件 → 导入实验布局”，粘贴整个 `layout.json`，应用。也可直接使用已生成的[模拟布局小样](../examples/blender-studio/examples/synthetic-layout.json)。保留现有物体，按文件坐标追加，不排成网格、不逐件归零、不自动缩放。一次撤销可移除这批物体；正常保存和照片导出仍可使用。提示区将模拟数据与未核对的提取数据分开标明。

提供的小样明确标记为 **SYNTHETIC FIXTURE**，包含三件静态模型：父对象绕 Z 轴旋转 90°、缩放 2 倍，子对象及孙对象分别具有局部位置和缩放。预期世界位置为 `(10,20,3)`、`(10,24,5)`、`(8,24,5)`，预期世界缩放为 `2`、`1`、`0.75`。这是计算与导入测试，不是用户家宅。

## 接入真实记录

工具只接受 WPP 已解析的 UTF-8 文本，最大 64 MiB；需要普通数字输出（DebugReads=false、小数点格式），不能使用带十六进制调试后缀或小数逗号的输出。不直接解析二进制、解密流量或从分享码请求场景。上游 WPP 当前要求 .NET 10；本机只发现 .NET 8 SDK，本实验未运行 WPP 二进制程序。要验证真实记录，需要先取得与实际客户端 build 对应的采集结果及可解析的文本。

实际样例应覆盖一个已知的小区域：模型 FileDataID、对象创建、所有父级变换、位置/四元数/缩放，并记录客户端 build、已知摆放尺寸及方向。先用几件家具做视觉和数值校准，之后才讨论整宅覆盖。只收到移动/摆放请求不能证明未移动家具已被采集。

```powershell
python tools/extract-housing-layout.py <WPP解析文本路径> --client-build <实际build> --output-dir <新的输出目录>
```

如坐标超出工坊范围，可显式提供 `--origin X Y Z`，只对所有物体减去同一个原点，不改变相互距离。四元数按父子顺序合成，再转为工坊的 `Rz(yaw) Ry(pitch) Rx(roll)`；游戏模型原点、轴方向、附着标志的实机校准仍未完成。

## 拒绝条件和限制

- 缺少位置、旋转、缩放、模型文件 ID 或父对象：拒绝，不能补零或网格排列。
- 环形/超过 64 层的父子关系、非有限值、错误四元数、冲突变换、混合地图、WPP 解析错误：拒绝。
- 创建记录之后出现尚不支持的增量更新：拒绝相关场景，避免导出旧位置。已销毁对象剔除；出视野不等于删除。
- 当前只尝试 AttachmentFlags=0 的静态 M2；WMO、房间结构网格、染色、灯光、宠物和非零附着标志尚不支持。没有宣称完整房屋或房间连接已重建。
- 每份输出强制 `completeHouse=false`，报告强制 `liveVerified=false`。`candidate` 只表示能进入校准环节；不能把它当成真实家宅提取成功。

验证：`npm run test:housing-extraction` 和 `npm run test:blender`。后者包含生成导入包通过上游 TRP3 编译器启动、粘贴提取小样、检查原生演员参数、保存、撤销/重做和照片数据的路径；渲染与资源使用显式 WoW API 替身，不提供 GPU/客户端视觉证据。
