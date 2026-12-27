-- Alternate lenses and background browsing stay outside the published photo.
local P={}
function P.bind(ctx,stage,s,controls,a,display)
    local function page(value,count,size)return math.max(1,math.min(value,math.ceil(count/size)))end
    local function framed(c)
        controls.finish(false);controls.exitLocal();s.lookThrough(c);s.menu=nil
        ctx.save.request("camera_view");display.render()
    end
    a.recall=function()framed(s.document.camera)end
    local meshPage,meshQuery=1,""
    local function meshEdit(i,op)
        local current=s.document.geometry.instances[i]
        if op=="remove"then
            display.changed(s.edit(function(d)
                local g=d.geometry
                local removed=table.remove(g.instances,i)
                if #g.instances==0 then d.geometry=nil;return end
                for _,o in ipairs(g.instances)do if o.mesh==removed.mesh then return end end
                table.remove(g.meshes,removed.mesh)
                for _,o in ipairs(g.instances)do if o.mesh>removed.mesh then o.mesh=o.mesh-1 end end
            end))
            return
        end
        local m=current.matrix
        local function field(id,label,value,min,max)
            return {id=id,label=label,value=value,kind="number",min=min,max=max}
        end
        ctx.ui.forms.open({title=current.name,hint="世界位置为绝对值。角度与缩放基于当前状态叠加。",
            fields={field("x","位置 X",m[4],-1000,1000),field("y","位置 Y",m[8],-1000,1000),
                field("z","位置 Z",m[12],-1000,1000),field("angle","绕 Z 旋转（度）",0,-360,360),
                field("factor","缩放倍率",1,.01,100)},
            onApply=function(v)
                if not s.document.geometry or s.document.geometry.instances[i]~=current then return false,"布景已变化，请重新选择"end
                local angle=v.angle*math.pi/180
                local co,si=math.cos(angle)*v.factor,math.sin(angle)*v.factor
                return display.changed(s.edit(function(d)
                    local t=d.geometry.instances[i].matrix
                    for k=1,3 do
                        t[k],t[k+4],t[k+8]=co*m[k]-si*m[k+4],si*m[k]+co*m[k+4],v.factor*m[k+8]
                    end
                    t[4],t[8],t[12]=v.x,v.y,v.z
                end))
            end})
    end
    function a.meshPanel(ui,x,y)
        local g=s.document.geometry;local rows={}
        if g then
            for i,o in ipairs(g.instances)do
                if (o.name.." "..g.meshes[o.mesh].fileID):lower():find(meshQuery,1,true)then rows[#rows+1]=i end
            end
        end
        meshPage=page(meshPage,#rows,6)
        ui.edit("mesh_query",meshQuery,x,y,310,function(q)meshQuery=q:lower();meshPage=1;display.draw();return true end,a.editFocus,nil,true,"布景名称 / FileDataID")
        ui.button("mesh_close","关闭",x+320,y,78,a.closePanel)
        ui.text("mesh_hint","静态布景按整件估算遮挡 · 变换和删除均可撤销",x,y+28,398,20,11)
        for j=1,6 do
            local i=rows[(meshPage-1)*6+j]
            if i then
                local o=g.instances[i];local ry=y+50+(j-1)*31
                ui.text("mesh_label_"..j,o.name,x,ry,252,24)
                ui.button("mesh_transform_"..j,"变换",x+258,ry,66,function()meshEdit(i)end,false,true,"文件 #"..g.meshes[o.mesh].fileID)
                ui.button("mesh_remove_"..j,"删除",x+332,ry,66,function()meshEdit(i,"remove")end)
            end
        end
        ui.button("mesh_prev","上一页",x,y+242,80,function()meshPage=meshPage-1;display.draw()end,false,meshPage>1)
        ui.text("mesh_pages",meshPage.." / "..math.max(1,math.ceil(#rows/6)).."   共 "..#rows.." 件",x+100,y+242,186,22)
        ui.button("mesh_next","下一页",x+318,y+242,80,function()meshPage=meshPage+1;display.draw()end,false,meshPage*6<#rows)
    end
    local function aim()
        controls.finish(false)
        local m=s.selectedModel()
        if not m or not stage.isVisible(m.id)then s.message="请选择可见的拍摄对象。";display.draw();return end
        local target=stage.modelBounds(m.id) or m.position
        local c=s.workingCamera;local M=ctx.modelScene.math
        local delta=M.sub(target,c)
        if M.length(delta)<.001 then s.message="相机与拍摄对象重合。";display.draw();return end
        c.yaw=M.atan2(delta.y,delta.x)
        c.pitch=M.atan2(delta.z,math.sqrt(delta.x^2+delta.y^2))
        s.orbitTarget={x=target.x,y=target.y,z=target.z}
        s.focusAfterImport=nil;s.cameraView=true;s.menu=nil
        s.message="已原地对准 "..m.name.." · 可保存机位或设为主摄像机。"
        ctx.save.request("camera_aim");display.render()
    end
    local function thirds()
        s.thirds=not s.thirds;s.cameraView=true;s.menu=nil;s.focusAfterImport=nil
        display.render()
    end
    local function saveCamera(index)
        controls.finish(false);ctx.ui.surface().blurInputs()
        local candidate=s.workingCamera
        local row=s.cameras[index]
        ctx.ui.forms.open({title=row and "更新机位" or "保存当前机位",
            fields={{id="name",label="机位名称",value=row and row.name or "机位 "..(#s.cameras+1),maxLength=60}},
            hint="保存当前工作视角和视野角，主摄像机保持不变。",
            onApply=function(v)
                local valid,why=s.validateCameras({{name=v.name,camera=candidate}})
                if not valid then return false,why end
                s.checkpoint();s.cameras[index]=valid[1];s.cameraPage=math.ceil(index/5)
                s.message="已保存机位 "..v.name;display.changed(true);return true
            end})
    end
    local function remove(i)
        s.checkpoint();table.remove(s.cameras,i);s.message="已移除备用机位，可撤销。";display.changed(true)
    end
    function a.cameraPanel(ui,x,y)
        local button,text=ui.button,ui.text
        local n=#s.cameras
        s.cameraPage=page(s.cameraPage or 1,n,5)
        text("lens_heading","机位  "..n.." / 32     ·     F12 使用主摄像机",x,y,318,24)
        button("lens_close","×",x+374,y,24,a.closePanel)
        button("lens_add","保存当前机位",x,y+30,128,function()saveCamera(n+1)end,false,n<32)
        button("lens_edit","精确调镜",x+134,y+30,98,a.camera)
        button("lens_main","当前设为主机位",x+238,y+30,160,a.mainCamera)
        button("lens_recall","主镜头  "..string.format("%.1f°",s.document.camera.fov*180/math.pi),x,y+60,128,a.recall,true)
        button("lens_thirds","三分线",x+134,y+60,98,thirds,s.thirds,true,"仅在取景时显示，不进入照片")
        button("lens_aim","原地对准选中对象",x+238,y+60,160,aim,false,s.selected~=nil)
        for j=1,5 do
            local i=(s.cameraPage-1)*5+j;local row=s.cameras[i]
            if row then
                local ry=y+60+j*30
                button("lens_view_"..j,row.name,x,ry,174,function()framed(row.camera)end,false,true,"切到此工作视角 · "..row.name)
                button("lens_use_"..j,"设主机位",x+180,ry,88,function()
                    framed(row.camera);a.mainCamera()
                end)
                button("lens_update_"..j,"更新",x+274,ry,60,function()saveCamera(i)end,false,true,"用当前工作视角覆盖此机位")
                button("lens_remove_"..j,"删除",x+340,ry,58,function()remove(i)end)
            end
        end
        if n==0 then text("lens_hint","构好图后保存机位。点击已存的名称试拍，满意后设为主机位。",x+6,y+96,388,54,12)end
        button("lens_prev","上一页",x,y+246,80,function()s.cameraPage=s.cameraPage-1;display.draw()end,false,s.cameraPage>1)
        text("lens_page",s.cameraPage.." / "..math.max(1,math.ceil(n/5)),x+94,y+246,76,22)
        button("lens_next","下一页",x+318,y+246,80,function()s.cameraPage=s.cameraPage+1;display.draw()end,false,s.cameraPage*5<n)
    end

    local gallery={query="",page=1,rows={}}
    local function search(q)
        q=q:match("^%s*(.-)%s*$"):lower()
        gallery.query=q;gallery.rows={};gallery.page=1
        for _,r in ipairs(ctx.content.backgrounds)do
            if (r[2].." "..r[3].." "..r[1]):lower():find(q,1,true)then
                gallery.rows[#gallery.rows+1]=r
            end
        end
        if #gallery.rows==0 and q:match("^%d+$") and tonumber(q)>0 and tonumber(q)<=2147483647 then
            gallery.rows[1]={tonumber(q),"自定义贴图",""}
        end
        gallery.choice=gallery.rows[1];display.draw();return true
    end
    a.gallery=function()
        controls.finish(false);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
        s.menu=s.menu=="gallery" and nil or "gallery"
        if s.menu then search(gallery.query)else display.draw()end
    end
    local function apply(id)
        s.menu=nil;s.message=id==0 and "已切换到纯色背景" or "已使用背景 #"..id
        display.changed(s.edit(function(d)d.background.fileID=id end))
    end
    function a.galleryPanel(ui,x,y)
        local n=#gallery.rows
        local function change(delta)
            gallery.page=gallery.page+delta;gallery.choice=gallery.rows[(gallery.page-1)*5+1];display.draw()
        end
        ui.edit("bg_search",gallery.query,x,y,292,search,a.editFocus,nil,true,"搜索地名、主题或贴图 ID · Enter")
        ui.button("bg_clear","全部",x+298,y,60,function()search("")end)
        ui.button("bg_close","×",x+428,y,24,a.closePanel)
        local selected=gallery.choice
        for i=1,5 do
            local row=gallery.rows[(gallery.page-1)*5+i]
            if row then
                ui.button("bg_item_"..i,row[2],x,y+30+(i-1)*32,148,function()gallery.choice=row;display.draw()end,
                    selected==row,true,row[3].."  #"..row[1],28)
            end
        end
        if selected then
            local id=selected[1]
            ui.image("bg_preview",id,x+156,y+30,296,156)
            ui.text("bg_label",selected[2].."  #"..id,x+156,y+188,296,24)
        else ui.text("bg_empty","没有匹配的贴图，可输入 FileDataID。",x+14,y+70,420,40)end
        ui.button("bg_prev","‹",x,y+192,34,function()change(-1)end,false,gallery.page>1)
        ui.text("bg_page",gallery.page.." / "..math.max(1,math.ceil(n/5)),x+48,y+192,60,22)
        ui.button("bg_next","›",x+114,y+192,34,function()change(1)end,false,gallery.page*5<n)
        ui.button("bg_color","还原纯色",x,y+226,148,function()apply(0)end)
        ui.button("bg_apply","使用这张背景",x+156,y+226,296,function()apply(selected[1])end,true,selected~=nil)
        ui.text("bg_hint","预览不改动场景 · 问号表示贴图不可用 · 照片按画幅拉伸背景",x,y+254,452,20,11)
    end
end
return P
