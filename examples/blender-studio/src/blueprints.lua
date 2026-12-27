-- Blueprint queries populate an ephemeral library, never the native house.
local B={}
function B.bind(ctx,s,controls,a,display)
    local service=ctx.housingBlueprints
    local saved=ctx.save.data.blueprintCode
    local b={code=type(saved)=="string" and #saved<=128 and saved or "",page=1,onlyModels=true,byQuantity=true,state=service.snapshot()};s.blueprint=b
    local stage=ctx.modelScene.create();local nextProgress=0
    service.onChange(function(state)b.state=state;b.page=1;b.notice=nil;if state.phase=="ready"then b.onlyModels=true end;display.draw(false)end)
    a.assetTab=function(tab)ctx.ui.forms.close();s.catalogMenu=false;s.assetTab=tab;display.draw()end
    a.blueprintQuery=function()
        controls.finish(false);ctx.ui.surface().blurInputs()
        ctx.ui.forms.open({title="读取家宅蓝图",fields={{id="code",label="蓝图分享码",value=b.code,maxLength=128}},
            hint="只读取清单，不会修改原生家宅；当前接口不提供摆放坐标。",
            onApply=function(v)
                local ok,why=service.request(v.code)
                if ok then b.code=v.code;s.menu="add";s.assetTab="blueprint";ctx.save.request("blueprint_code");display.draw(false)end
                return ok,why
            end})
    end
    a.blueprintCancel=function()service.cancel();display.draw()end
    a.importLayout=function()
        if b.generation and not b.generation.done then s.message="请等待当前模型加载完成。";display.draw();return end
        controls.finish(false);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
        ctx.ui.prompt("导入实验布局：粘贴提取工具生成的 layout.json（不是分享码）","",function(text)
            local parsed,data=ctx.data.tryDecode(text,1048576)
            if not parsed or type(data)~="table" or data.format~="trp3-housing-layout/1" or data.completeHouse~=false
                or (data.evidenceKind~="synthetic-fixture" and data.evidenceKind~="unverified-capture")then
                s.message="布局数据格式无效，未改变场景。请粘贴提取工具生成的完整 layout.json。";display.draw();return
            end
            local ok,why,ids,count=s.importLayout(data.scene)
            if not ok then s.message="布局未导入："..tostring(why);display.draw();return end
            controls.exitLocal();s.menu=nil;s.focusAfterImport=nil
            local label=data.evidenceKind=="synthetic-fixture" and "模拟布局" or "提取布局（待实机核对）"
            b.generation={ids=ids,total=count,ready=0,failed=0,pending=count,layoutLabel=label,message="正在加载"..label.."：0 / "..count}
            s.message=b.generation.message;b.notice=nil;nextProgress=0;display.changed(true)
        end)
    end
    local function entries()
        local list={};for _,row in ipairs(b.state.entries or {})do if not b.onlyModels or row.source then list[#list+1]=row end end
        return list
    end
    a.blueprintPage=function(delta,rows)b.page=math.max(1,math.min(math.max(1,math.ceil(#entries()/rows)),b.page+delta));display.draw()end
    a.blueprintFilter=function(value)b.onlyModels=value;b.page=1;display.draw()end
    a.blueprintQuantity=function()b.byQuantity=not b.byQuantity;b.notice=nil;display.draw()end
    local function plannedCount()
        local total=0;for _,row in ipairs(b.state.entries or {})do if row.source then total=total+(b.byQuantity and row.quantity or 1)end end;return total
    end
    a.blueprintAdd=function(row)
        if b.state.phase~="ready" or not row.source then return end
        if #s.document.models>=ctx.modelScene.maxModels then b.notice="场景已满（"..ctx.modelScene.maxModels.." 个模型），请先删除不需要的物体。";display.draw();return end
        a.import({kind=row.source.kind,id=row.source.id,name=row.name})
    end
    a.blueprintArrange=function()
        if b.state.phase~="ready"then return end
        if b.generation and not b.generation.done then b.notice="上一批物体仍在加载，请等待完成。";display.draw();return end
        controls.finish(false)
        local total=plannedCount();local remaining=ctx.modelScene.maxModels-#s.document.models
        if total>remaining then b.notice="需要 "..total.." 个位置，场景仅剩 "..remaining.." 个；可切换为每种 1 个或逐件添加。";display.draw();return end
        local models={};for _,row in ipairs(b.state.entries)do if row.source then for _=1,(b.byQuantity and row.quantity or 1)do models[#models+1]=row end end end
        local ok,why,ids=s.addBatch(models,s.orbitTarget)
        if ok then
            controls.exitLocal();s.menu=nil;s.focusAfterImport=nil
            b.generation={ids=ids,total=#models,ready=0,failed=0,pending=#models,message="正在陈列模型（非家宅布局）：0 / "..#models}
            s.message=b.generation.message;b.notice=nil;nextProgress=0;display.changed(true)
        else
            b.notice=tostring(why):find("scene size limit",1,true) and "场景数据过大，请减少已有物体或逐件添加。" or tostring(why)
            s.message=b.notice;display.draw()
        end
    end
    a.blueprintResetProgress=function()b.generation=nil;b.notice=nil end
    a.blueprintUpdate=function()
        local g=b.generation;if not g or g.done or ctx.clock.now()<nextProgress then return end;nextProgress=ctx.clock.now()+.1
        local ready,failed,pending,removed=0,0,0,0
        for id in pairs(g.ids)do
            local actor=stage.actors[id]
            if not actor then removed=removed+1 elseif actor.error then failed=failed+1 elseif actor.ready then ready=ready+1 else pending=pending+1 end
        end
        local message=(g.layoutLabel and ("正在加载"..g.layoutLabel.."：") or "正在陈列模型（非家宅布局）：")..ready.." / "..g.total
        if pending==0 then
            g.done=true
            message=removed==g.total and "这批陈列已撤销或移除。" or ("模型陈列完成："..ready.." 个就绪"..(failed>0 and ("，"..failed.." 个加载失败") or "").."；未重建家宅，可撤销。")
            if g.layoutLabel then message=g.layoutLabel.."："..ready.." 个就绪，"..failed.." 个失败；按数据坐标导入，可撤销。"end
            if ready>0 then controls.focus(true,g.ids)end
        end
        g.ready,g.failed,g.pending=ready,failed,pending
        if message~=g.message then g.message=message;b.notice=message;s.message=message;display.draw(false)end
    end
    a.blueprintDraw=function(ui,x,y,w,h)
        local state=b.state;local busy=state.phase=="requesting" or state.phase=="resolving"
        local list=entries();local rows=math.max(1,math.floor((h-180)/44));local pages=math.max(1,math.ceil(#list/rows));b.page=math.min(b.page,pages)
        ui.button("blueprint_query",b.code=="" and "输入分享码" or "重新读取",x+w-116,y+36,104,a.blueprintQuery,false,not busy,nil,24)
        ui.text("blueprint_summary",state.phase=="ready" and ("装饰 "..state.decorQuantity.." 件 · 可预览 "..state.previewable.." 种") or "家宅蓝图清单",x+12,y+36,w-138,24,12)
        local status=state.phase=="ready" and (b.notice or "无法重建家宅：清单缺少每件物体的位置、旋转、缩放及房间连接。下方仅可陈列模型。") or state.message
        ui.text("blueprint_status",status,x+12,y+66,w-24,38,11)
        if busy then ui.button("blueprint_cancel","取消查询",x+w-116,y+h-34,104,a.blueprintCancel,false,true,nil,24)
        elseif state.phase=="ready"then
            ui.button("blueprint_all","全部条目",x+12,y+106,84,function()a.blueprintFilter(false)end,not b.onlyModels,true,nil,22)
            ui.button("blueprint_models","可预览模型",x+104,y+106,94,function()a.blueprintFilter(true)end,b.onlyModels,true,nil,22)
            ui.button("blueprint_arrange","仅陈列模型 ("..plannedCount()..")",x+w-218,y+106,206,a.blueprintArrange,false,state.previewable>0,"按网格陈列模型，不使用家宅坐标，不会重建家宅",24)
            for i=1,rows do
                local row=list[(b.page-1)*rows+i]
                if row then
                    local ry=y+134+(i-1)*44
                    ui.text("blueprint_name_"..i,row.name,x+12,ry,w-172,20,12)
                    ui.text("blueprint_quantity_"..i,"×"..row.quantity,x+w-154,ry,54,20,12)
                    ui.text("blueprint_info_"..i,row.kindName.." #"..row.recordID..(row.source and (row.missing>0 and (" · 需求缺 "..row.missing) or " · 可预览") or (" · "..row.reason)),x+12,ry+20,w-24,18,10)
                    ui.button("blueprint_add_"..i,"添加 1 个",x+w-94,ry,82,function()a.blueprintAdd(row)end,false,row.source~=nil,nil,22)
                end
            end
            ui.button("blueprint_prev","‹",x+12,y+h-34,24,function()a.blueprintPage(-1,rows)end,false,b.page>1,nil,24)
            ui.text("blueprint_page",b.page.." / "..pages,x+44,y+h-34,64,24,11)
            ui.button("blueprint_next","›",x+110,y+h-34,24,function()a.blueprintPage(1,rows)end,false,b.page<pages,nil,24)
            ui.button("blueprint_quantity",b.byQuantity and "数量：按蓝图" or "数量：每种 1 个",x+150,y+h-34,174,a.blueprintQuantity,b.byQuantity,true,"切换生成数量；只添加可预览条目",24)
            ui.button("blueprint_close","返回场景",x+w-108,y+h-34,96,a.closePanel,false,true,nil,24)
        end
    end
end
return B
