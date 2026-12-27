-- Only this adapter sees the optional bridge addon's two strings. Never execute pasted data.
local T={}
local format,geometryFormat,limit="trp3-studio/1","trp3-studio/2",1179648

local function readScene(ctx,s,text)
    local ok,data=ctx.data.tryDecode(text,limit)
    if not ok or type(data)~="table" or type(data.scene)~="table" or data.scene.models==ctx.data.null
        or data.format~=(data.scene.geometry and geometryFormat or format)then
        return nil,"请使用完整的摄影工坊场景码（最大 1152 KiB）。"
    end
    local doc,why=ctx.modelScene.validate(data.scene)
    if not doc then return nil,why end
    for i in ipairs(doc.models)do
        if data.scene.models[i].equipment==ctx.data.null then return nil,"装备列表无效"end
    end
    local cameras,err=s.validateCameras(data.cameras)
    if not cameras then return nil,err end
    return {scene=doc,cameras=cameras}
end

local function exportScene(ctx,stage,s)
    local files={}
    for _,m in ipairs(s.document.models)do
        local h=stage.actors[m.id]
        if m.source.kind=="creatureDisplayID" and h and h.ready and h.actor and h.actor.GetModelFileID then
            local ok,id=G.pcall(h.actor.GetModelFileID,h.actor)
            if ok and type(id)=="number" and id>0 and id<=2147483647 then files[tostring(m.source.id)]=id end
        end
    end
    return ctx.data.encode({format=s.document.geometry and geometryFormat or format,scene=s.document,cameras=s.cameras,previewFiles=files})
end

function T.bind(ctx,stage,s,controls,a,display)
    local function notice(message)s.message=message;display.draw()end
    local function prepare()
        controls.finish(false);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
    end
    local function review(text)
        local data,why=readScene(ctx,s,text)
        if not data then notice("未导入："..tostring(why));return end
        s.pendingScene=data;s.menu="incoming";display.draw()
    end
    a.pasteScene=function()
        prepare()
        ctx.ui.prompt("粘贴完整场景码 · 确定后可选择替换场景或仅追加模型","",review)
    end
    a.readScene=function()
        prepare()
        if not G or type(G.TRP3StudioInbox)~="string" or G.TRP3StudioInbox==""then
            notice("收件箱为空。请在 Blender 写入魔兽，启用 TRP3StudioBridge 后 /reload。");return
        end
        review(G.TRP3StudioInbox)
    end
    a.applyScene=function(append)
        local data=s.pendingScene;if not data then return end
        local d=data.scene
        controls.finish(false)
        if append then
            local ok,why=s.importLayout(d,true)
            if not ok then notice("未追加："..tostring(why));return end
            controls.exitLocal()
        else
            local ok,why=s.replaceScene(d,data.cameras,controls.exitLocal)
            if not ok then notice("未替换："..tostring(why));return end
        end
        a.blueprintResetProgress()
        s.menu=nil;s.pendingScene=nil;s.focusAfterImport=nil
        s.message=(append and "已追加 " or "已载入 ")..#d.models.." 个模型"..(d.geometry and "、"..#d.geometry.instances.." 个布景网格" or "").." · Ctrl+Z 可撤销"
        display.changed(true)
    end
    local function send(disk)
        prepare()
        if disk and (not G or type(G.TRP3StudioInbox)~="string")then
            notice("请先从 Blender 安装并启用 TRP3StudioBridge。");return
        end
        local ok,text=G.pcall(exportScene,ctx,stage,s)
        if not ok or #text>limit then notice("场景过大，无法完整导出。");return end
        if disk then
            G.TRP3StudioOutbox=text
            notice("已写入发件箱 · /reload 后，在 Blender 打开 SavedVariables 中的 TRP3StudioBridge.lua")
        else
            ctx.ui.prompt("完整场景码 · Ctrl+A、Ctrl+C 复制到 Blender，Esc 返回（"..#text.." 字节）",text,function()end)
        end
    end
    a.copyScene=function()send(false)end
    a.writeScene=function()send(true)end
end
return T
