-- A project's library stores reusable references, independent of placed instances.
local L={}
function L.bind(ctx,stage,s,controls,a,display)
    local function notice(t)s.message=t;display.draw()end
    a.mine=function()
        s.catalogMenu=false;s.category="mine";s.search("");display.draw()
    end
    a.storeAsset=function(r)
        controls.finish(false);ctx.ui.surface().blurInputs()
        local index
        for i,row in ipairs(s.assets)do if row.kind==r.kind and row.id==r.id then index=i;break end end
        if not index and #s.assets>=256 then notice("资产库已满（256 种），请先移除不用的条目。");return end
        ctx.ui.forms.open({title=index and "修改资产名称" or "加入我的资产",hint=r.kind.."  "..r.id.." · 仅收藏模型，不会向场景添加对象。",
            fields={{id="name",label="资产名称",value=index and s.assets[index].name or r.name,maxLength=80}},
            onApply=function(v)
                if not v.name:find("%S") or v.name:find("[%z\1-\31|]")then return false,"请输入有效名称"end
                s.assets[index or (#s.assets+1)]={kind=r.kind,id=r.id,name=v.name}
                ctx.save.request("asset");s.menu="add";s.assetTab="catalog";a.mine()
                s.catalogPage=math.ceil((index or #s.assets)/5);notice("已保存资产 · 拖到视口放置，点击直接添加。")
                return true
            end})
    end
    a.storeSelected=function()
        local m=s.selectedModel()
        if m then a.storeAsset({name=m.name,id=m.source.id,kind=m.source.kind})end
    end
    a.forgetAsset=function(r)
        table.remove(s.assets,r.index);ctx.save.request("asset")
        local page=s.catalogPage;s.search(s.query);a.catalogPage(page-1)
    end

    local bound={}
    local function drop(r)
        local x,y=stage.pointerPosition();local v=stage.viewport
        if not x or x<0 or y<0 or x>v.w or y>v.h then notice("已取消放置 · 请拖到三维视口。");return end
        local origin,dir=stage.ray(x,y)
        if not dir then notice("无法定位，请调整视角。");return end
        local depth=math.abs(dir.z)>.0001 and -origin.z/dir.z or -1
        if depth<=.01 or depth>2000 then
            -- Horizontal/front views fall back to the plane through the orbit target.
            local M=ctx.modelScene.math
            depth=M.dot(M.sub(s.orbitTarget,origin),stage.forward)/M.dot(dir,stage.forward)
        end
        if depth<=.01 then notice("请将目标区域转到镜头前方。");return end
        local p=ctx.modelScene.math.add(origin,dir,depth)
        if math.max(math.abs(p.x),math.abs(p.y),math.abs(p.z))>1000 then notice("落点超出场景坐标范围。");return end
        a.import(r,p)
    end
    function a.assetButton(node,r)
        local button=node.object
        if not bound[button]then
            bound[button]=true;button:RegisterForDrag("LeftButton")
            button:SetScript("OnMouseDown",function()node.dragged=false end)
            button:SetScript("OnDragStart",function()
                if not node.enabled or s.menu~="add"then return end
                node.dragged=true;s.dragAsset=node.assetRow
                notice("正在放置 "..s.dragAsset.name.." · 松开放到地面，拖出视口取消")
            end)
            button:SetScript("OnDragStop",function()
                local row=s.dragAsset;s.dragAsset=nil
                if row and s.menu=="add" and not s.preview then drop(row)end
            end)
        end
        node.assetRow=r
    end
    function a.releaseLibrary()
        for button in pairs(bound)do
            button:RegisterForDrag()
            for _,event in ipairs({"OnMouseDown","OnDragStart","OnDragStop"})do button:SetScript(event,nil)end
        end
    end
end
return L
