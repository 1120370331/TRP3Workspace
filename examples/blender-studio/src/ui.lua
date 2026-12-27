-- Blender Layout: Topbar, 3D Viewport, Outliner, Properties and Timeline.
local UI={}
function UI.layout(w,h,_,focus,s)
    local right=focus and 0 or math.max(220,math.min(300,math.floor(w*.20)))
    local timeline=focus and 0 or (s and s.workspace=="animation" and 110 or 56)
    local split=math.max(132,math.min(230,math.floor(h*.34)))
    return {w=w,h=h,dock=right,x=w-right,split=split,rows=math.max(1,math.floor((split-84)/20)),timeline=timeline,viewport={x=0,y=48,w=w-right,h=h-68-timeline}}
end
function UI.new(ctx)
    local surface=ctx.ui.surface();local self={}
    local c={bg={.145,.145,.145,1},header={.115,.115,.115,1},panel={.19,.19,.19,1},field={.275,.275,.275,1},ink={.85,.85,.85,1},muted={.58,.58,.58,1},blue={.19,.36,.58,1},orange={1,.52,.12,1},edge={.065,.065,.065,1}}
    local z=2
    local function rect(id,x,y,w,h,color,layer)surface.draw(id,{kind="rect",x=x,y=y,w=w,h=h,color=color,layer=layer or z})end
    local function text(id,t,x,y,w,h,size,color)surface.draw(id,{kind="text",text=t,x=x,y=y,w=w,h=h,size=size or 12,color=color or c.ink,align="LEFT",layer=z})end
    local function button(id,t,x,y,w,fn,active,enabled,tip,height,color,align)
        return surface.draw(id,{kind="button",text=t,x=x,y=y,w=w,h=height or 22,size=12,color=active and c.blue or color or c.header,textColor=c.ink,align=align,onClick=fn,enabled=enabled~=false,tooltip=tip,layer=z})
    end
    local function edit(id,value,x,y,w,commit,focus,binding,enabled,placeholder,height)
        surface.draw(id,{kind="edit",value=value,placeholder=placeholder,x=x,y=y,w=w,h=height or 22,size=12,color=c.field,onCommit=commit,onFocus=focus,binding=binding,enabled=enabled~=false,maxLength=100,layer=z})
    end
    -- Small, code-native line icons; no font-dependent emoji or external textures.
    local function icon(id,kind,x,y,color)
        local shapes={move={{12,2,12,22},{2,12,22,12},{12,2,8,6},{12,2,16,6},{22,12,18,8},{22,12,18,16},{2,12,6,8},{2,12,6,16},{12,22,8,18},{12,22,16,18}},
            rotate={{5,7,10,3},{10,3,18,5},{18,5,21,12},{21,12,17,19},{17,19,9,21},{9,21,4,16},{5,7,5,2},{5,7,10,7}},
            scale={{4,15,4,21},{4,21,10,21},{10,21,10,15},{10,15,4,15},{8,16,21,3},{14,3,21,3},{21,3,21,10}},
            orbit={{3,12,9,5},{9,5,17,6},{17,6,22,13},{22,13,15,20},{15,20,7,18},{7,18,3,12},{12,3,12,21}},
            pan={{6,11,6,20},{6,20,17,21},{17,21,21,14},{21,14,20,8},{16,13,16,3},{12,12,12,2},{8,12,8,5}},
            dolly={{3,3,15,3},{15,3,18,9},{18,9,14,15},{14,15,5,15},{5,15,2,9},{2,9,3,3},{15,15,22,22},{5,9,14,9},{10,5,10,13}},
            camera={{3,7,16,7},{16,7,16,19},{16,19,3,19},{3,19,3,7},{16,10,22,6},{22,6,22,20},{22,20,16,16}},
            object={{4,5,19,5},{19,5,19,20},{19,20,4,20},{4,20,4,5},{1,2,7,2},{1,2,1,8},{16,23,22,23},{22,23,22,17}},
            world={{3,12,7,4},{7,4,17,4},{17,4,22,12},{22,12,17,21},{17,21,7,21},{7,21,3,12},{3,12,22,12},{12,3,12,21}},
            output={{4,2,19,2},{19,2,19,22},{19,22,4,22},{4,22,4,2},{8,7,16,7},{8,12,16,12},{8,17,16,17}}}
        for i,line in ipairs(shapes[kind] or shapes.object)do
            local dx,dy=line[3]-line[1],line[4]-line[2];local count=math.max(math.abs(dx),math.abs(dy))
            for j=0,count,2 do rect(id.."_"..i.."_"..j,x+line[1]+dx*j/count,y+line[2]+dy*j/count,2,2,color or c.ink)end
        end
    end
    local function iconButton(id,kind,x,y,fn,active,tip)
        button(id,"",x,y,30,fn,active,true,tip,30,c.panel);icon(id.."_icon",kind,x+3,y+3)
    end
    local function transforms(s,a,x,y,w,prefix,compact)
        local m=s.selectedModel();local row=compact and 18 or 22;local group=compact and 17 or 22
        text(prefix.."transform_title","v  变换",x,y,w,22,12);y=y+24
        for _,mode in ipairs({"move","rotate","scale"})do
            text(prefix.."label_"..mode,mode=="move" and "位置" or mode=="rotate" and "旋转" or "缩放（等比）",x+4,y,w-8,group,11,c.muted);y=y+group
            for i,axis in ipairs(mode=="scale" and {"x"} or {"x","y","z"})do
                local v=m and (mode=="move" and m.position[axis] or mode=="rotate" and m.rotation[axis]*180/math.pi or m.scale) or (mode=="scale" and 1 or 0)
                text(prefix..mode..axis,mode=="scale" and "XYZ" or axis:upper(),x+9,y,29,row,11,c.muted)
                local id=prefix..(mode=="move" and "axis_value_" or mode=="rotate" and "rotation_value_" or "scale_value_")..axis
                edit(id,string.format("%.3f",v),x+42,y,w-48,function(raw)return a.transformValue(mode,axis,raw)end,a.editFocus,tostring(s.selected)..":"..mode,m~=nil,nil,row-1)
                y=y+row
            end
            y=y+4
        end
        return y
    end
    local widgets={button=button,text=text,edit=edit}
    local lastImage
    function widgets.image(id,file,x,y,w,h)
        local textures=ctx.content.assets.textures
        if lastImage then textures[lastImage]=nil end
        lastImage="studio_preview_"..file;textures[lastImage]={kind="fileID",id=file}
        surface.draw(id,{kind="texture",asset=lastImage,x=x,y=y,w=w,h=h,layer=z})
    end
    function self.draw(s,a)
        surface.begin();z=2
        if s.preview then
            local w,h=s.shot.width,s.shot.height;rect("preview_bar",0,h,w,40,c.header)
            button("return","返回编辑",8,h+8,85,a.back);button("export","导出截图道具",100,h+8,120,a.export,false,not s.exported)
            surface.finish();return
        end
        local l=s.layout;local w,h,v=l.w,l.h,l.viewport;local m=s.selectedModel();local right=l.x
        rect("workspace_bg",0,0,w,h,c.bg,0);rect("topbar",0,0,w,24,c.header)
        if s.thirds and s.cameraView and s.framing then
            local f=s.framing;local ink={1,1,1,.42}
            for i=1,2 do
                rect("thirds_x"..i,f.x+i*f.w/3,f.y,1,f.h,ink,1)
                rect("thirds_y"..i,f.x,f.y+i*f.h/3,f.w,1,ink,1)
            end
        end
        for i,t in ipairs({{"file","文件"},{"edit","编辑"},{"render","渲染"},{"window","窗口"},{"help","帮助"}})do
            button("menu_"..t[1],t[2],4+(i-1)*44,0,42,function()a.menu(t[1])end,s.menu==t[1],true,nil,24)
        end
        for i,t in ipairs({{"layout","布局"},{"animation","动画"},{"rendering","渲染"}})do
            button("workspace_"..t[1],t[2],238+(i-1)*60,0,58,function()a.workspace(t[1])end,s.workspace==t[1],true,nil,24)
        end
        button("menu_cameras","机位",426,0,54,function()a.menu("cameras")end,s.menu=="cameras",true,"管理备用机位与主摄像机",24)
        button("menu_gallery","背景库",482,0,64,a.gallery,s.menu=="gallery",true,"搜索与试看片场背景",24)
        text("scene_title",s.document.title,math.max(556,w-300),0,math.min(260,w-556),24,11,c.muted)
        rect("view_header",0,24,right,24,c.header)
        icon("mode_icon","object",2,24);text("object_mode","物体模式",32,24,82,24,12)
        for i,t in ipairs({{"view","视图"},{"select","选择"},{"add","添加"},{"object","物体"}})do
            button("menu_"..t[1],t[2],118+(i-1)*42,24,40,function()a.menu(t[1])end,s.menu==t[1],true,nil,24)
        end
        text("orientation","全局",300,24,42,24,11,c.muted)
        button("snap","吸附",346,26,42,a.snap,s.snap,true,"变换吸附 / Ctrl",20)
        button("grid","网格",392,26,42,a.grid,s.grid,true,"显示地面网格",20)
        button("focus_view",s.focusView and "还原" or "□",right-42,26,36,a.focusView,s.focusView,true,"最大化区域 / Ctrl+Space",20)
        text("viewport_heading",s.navigation=="fly" and "漫游 · WASD / QE" or s.localID and "用户透视（局部）" or s.cameraView and "摄像机透视" or "用户透视",52,57,220,20,12)
        text("active_object",m and ("(1) 场景集合 | "..m.name) or "场景集合",52,78,280,20,11)
        local generation=s.blueprint and s.blueprint.generation
        if generation and not generation.done then text("generation_progress",generation.message,52,102,math.max(200,right-100),24,13)end
        if s.showTools~=false then
            for i,t in ipairs({{"move","移动 G"},{"rotate","旋转 R"},{"scale","缩放 S"}})do
                iconButton("tool_"..t[1],t[1],8,104+(i-1)*36,function()a.tool(t[1])end,s.tool==t[1] and s.navigation=="object",t[2])
            end
        end
        if v.h>190 then
            for i,t in ipairs({{"dolly","推近 / 拉远"},{"pan","平移视角"},{"orbit","环绕视角"}})do
                iconButton("nav_"..t[1],t[1],right-38,143+(i-1)*34,function()a.navigation(t[1])end,s.navigation==t[1],t[2])
            end
            if v.h>230 then iconButton("nav_fly","camera",right-38,245,function()a.navigation("fly")end,s.navigation=="fly","漫游 WASD（Shift+F）")end
        end
        if l.dock>0 then
            rect("outliner",right,24,l.dock,l.split-24,c.header);rect("right_border",right-2,24,2,h-44,c.edge)
            icon("outliner_type","output",right+3,24)
            edit("object_search",s.objectQuery,right+35,27,l.dock-43,a.objectSearch,a.editFocus,nil,true,"搜索",20)
            text("collection","v  场景集合 ("..#s.document.models..")",right+9,50,l.dock-18,20,12)
            local objects=s.objectList();local first=(s.page-1)*s.pageSize+1
            for row=1,s.pageSize do
                local o=objects[first+row-1]
                if o then
                    local id=o.id;local hidden=s.hidden[id] or (s.localID and s.localID~=id)
                    local ry=72+(row-1)*20
                    button("object_"..row,"       "..o.name,right+8,ry,l.dock-42,function()a.select(id)end,s.selected==id,true,o.name,20,c.header,"LEFT")
                    rect("object_icon_"..row,right+19,ry+6,7,7,c.orange)
                    button("visibility_"..row,hidden and "−" or "○",w-30,72+(row-1)*20,24,function()a.hide(id)end,false,true,hidden and "显示对象" or "隐藏对象",20)
                end
            end
            local pages=math.max(1,math.ceil(#objects/s.pageSize));local py=l.split-22
            button("prev","‹",right+8,py,24,function()a.page(-1)end,false,s.page>1,nil,20)
            text("object_page",s.page.." / "..pages,right+40,py,80,20,11,c.muted)
            button("next","›",w-32,py,24,function()a.page(1)end,false,s.page<pages,nil,20)
            local y=l.split+2
            rect("properties",right,y,l.dock,h-20-y,c.panel);rect("properties_header",right,y,l.dock,24,c.header)
            text("properties_context",s.properties=="object" and (m and m.name or "物体") or s.properties=="world" and "世界环境" or s.properties=="pose" and "动画定格" or "输出属性",right+38,y,l.dock-44,24,12)
            for i,t in ipairs({{"output","output","输出属性"},{"world","world","世界属性"},{"object","object","物体属性"},{"pose","camera","动画与装备"}})do
                iconButton("properties_"..t[1],t[2],right+2,y+30+(i-1)*33,function()a.properties(t[1])end,s.properties==t[1],t[3])
            end
            local x,pw,top=right+38,l.dock-44,y+30
            if s.properties=="object"then transforms(s,a,x,top,pw,"",h<560)
            elseif s.properties=="world"then
                text("world_section","v  世界环境",x,top,pw,24)
                button("background","背景颜色 / 贴图",x,top+32,pw,a.background,false,true,nil,26,c.field)
                button("filter","滤镜 / 曝光",x,top+64,pw,a.filter,false,true,nil,26,c.field)
                button("world_gallery","浏览摄影背景",x,top+96,pw,a.gallery,false,true,nil,26,c.field)
                local g=s.document.geometry
                if g then button("world_meshes","布景网格 ("..#g.instances..")",x,top+126,pw,function()a.menu("meshes")end,false,true,nil,24,c.field)end
            elseif s.properties=="pose"then
                text("pose_section","v  模型动画",x,top,pw,24)
                button("pose","动画与定格时间",x,top+32,pw,a.pose,false,m~=nil,nil,26,c.field)
                button("equipment","NPC / 角色装备",x,top+64,pw,a.equipment,false,m~=nil,nil,26,c.field)
            else
                text("output_section","v  格式",x,top,pw,24)
                text("output_size",s.document.width.." × "..s.document.height,x+5,top+26,pw-10,22,12,c.muted)
                for i,t in ipairs({{"dimensions","截图尺寸",a.dimensions},{"camera","摄像机位置 / 焦距",a.camera},{"main_camera","设为主摄像机",a.mainCamera},{"recall","回到主镜头",a.recall}})do button(t[1],t[2],x,top+54+(i-1)*30,pw,t[3],false,true,nil,25,c.field)end
            end
        end
        if l.timeline>0 then
            local y=h-20-l.timeline;local frame=math.floor((m and m.poseTime or 0)*24+.5);local first=math.min(1200,math.floor(frame/240)*240)
            rect("timeline",0,y,right,l.timeline,c.panel);rect("timeline_header",0,y,right,24,c.header)
            text("timeline_type","时间轴",8,y,85,24,12)
            button("pose_shortcut","定格 / 24fps",100,y,100,a.pose,false,m~=nil,"编辑模型动画与定格时间",24)
            button("frame_prev","‹",right/2-42,y,24,function()a.stepFrame(-1)end,false,m~=nil,"上一帧",24)
            edit("frame_current",frame,right/2-14,y+2,60,a.frame,a.editFocus,tostring(s.selected),m~=nil,nil,20)
            button("frame_next","›",right/2+50,y,24,function()a.stepFrame(1)end,false,m~=nil,"下一帧",24)
            local step=(right-16)/11
            for i=0,10 do
                local value=first+i*24;local tx=8+i*step
                button("frame_tick_"..i,tostring(value),tx,y+26,step-2,function()a.frame(value)end,frame==value,m~=nil,"设置定格帧",18,c.panel)
                rect("time_grid_"..i,tx,y+46,1,math.max(1,l.timeline-46),c.header)
            end
        end
        rect("status_bg",0,h-20,w,20,c.header);text("status",s.message,8,h-20,w-16,20,10,c.muted)
        if s.sidebar then
            local sx=right-220;button("sidebar_block","",sx,48,220,function()end,false,true,nil,math.min(340,v.h),c.panel);z=3
            text("sidebar_tab","条目",sx+8,52,180,22,12);button("close_sidebar","×",right-28,52,22,a.sidebar,false,true,nil,20)
            transforms(s,a,sx+8,78,204,"sidebar_",true);z=2
        end
        if s.menu then
            z=4
            if s.menu=="gallery" or s.menu=="cameras" or s.menu=="incoming" or s.menu=="meshes"then
                local incoming=s.menu=="incoming"
                local bw=s.menu=="gallery" and 476 or 422
                local bh=incoming and 164 or 300
                local x,y=math.max(4,math.min(416,w-bw-6)),28
                z=3;button("studio_popup","",x,y,bw,function()end,false,true,nil,bh,c.bg);z=4
                if s.menu=="gallery"then a.galleryPanel(widgets,x+12,y+12)
                elseif s.menu=="cameras"then a.cameraPanel(widgets,x+12,y+12)
                elseif s.menu=="meshes"then a.meshPanel(widgets,x+12,y+12)
                else
                    local data=s.pendingScene;local d=data.scene
                    text("incoming_title",d.title,x+12,y+8,390,26,14)
                    text("incoming_count",#d.models.." 模型 · "..(d.geometry and #d.geometry.instances or 0).." 布景 · "..#data.cameras.." 备用机位 · "..d.width.." × "..d.height,x+12,y+36,398,22)
                    text("incoming_help","替换会更新模型、镜头、背景、滤镜与尺寸。可一次撤销。",x+12,y+60,398,44,12,c.muted)
                    button("incoming_replace","替换整个场景",x+12,y+116,138,function()a.applyScene(false)end,true)
                    button("incoming_append",d.geometry and "追加模型与布景" or "仅追加模型",x+156,y+116,142,function()a.applyScene(true)end,false,#d.models>0 or d.geometry~=nil)
                    button("incoming_cancel","取消",x+304,y+116,106,a.closePanel)
                end
            elseif s.menu=="add"then
                local x,y=192,50;local blueprint=s.assetTab=="blueprint";local bw,bh=blueprint and 440 or 278,blueprint and math.min(480,h-60) or 340
                z=3;button("asset_popup","",x,y,bw,function()end,false,true,nil,bh,c.bg);z=4
                button("asset_tab_catalog","模型库",x+12,y+4,120,function()a.assetTab("catalog")end,not blueprint,true,nil,24)
                button("asset_tab_blueprint","家宅蓝图",x+144,y+4,122,function()a.assetTab("blueprint")end,blueprint,true,nil,24)
                if blueprint then a.blueprintDraw(widgets,x,y,bw,bh)else
                local mine=s.category=="mine"
                edit("search",s.query or "",x+12,y+32,254,a.search,a.editFocus,nil,true,mine and "搜索我的资产 · 名称或 ID" or "名称 / display ID / file ID")
                local name="全部模型";for _,r in ipairs(ctx.content.modelCategories)do if r.id==s.category then name=r.name end end
                button("category",(mine and "切换分类" or name).." ▾",x+12,y+61,120,a.catalogMenu,s.catalogMenu,true,nil,24,c.field)
                button("asset_mine","我的资产 ("..#s.assets..")",x+138,y+61,128,function()if mine then a.category("all")else a.mine()end end,mine,true,nil,24,c.field)
                for i=1,5 do
                    local r=s.results[((s.catalogPage or 1)-1)*5+i]
                    if r then
                        local ry=y+91+(i-1)*27
                        local node
                        node=button("result_"..i,r.name,x+12,ry,mine and 157 or 194,function()
                            if not node.dragged then a.import(r)end
                        end,false,true,r.kind.." "..r.id.." · 拖到视口放置，点击直接添加",25,c.panel)
                        a.assetButton(node,r)
                        button("store_"..i,mine and "改名" or "收藏",x+(mine and 173 or 210),ry,mine and 44 or 56,function()a.storeAsset(r)end,false,true,nil,25)
                        if mine then button("forget_"..i,"移除",x+221,ry,45,function()a.forgetAsset(r)end,false,true,"仅从资产库移除",25)end
                    end
                end
                if #s.results==0 then text("empty_library",mine and "在模型库搜索并收藏，或收藏选中模型。" or "可输入 file 198115 或 display 28449",x+16,y+100,242,66,12,c.muted)end
                button("catalog_prev","上一组",x+12,y+232,120,function()a.catalogPage(-1)end,false,(s.catalogPage or 1)>1)
                button("catalog_next","下一组",x+144,y+232,122,function()a.catalogPage(1)end,false,(s.catalogPage or 1)*5<#s.results)
                button("self","导入自身模型",x+12,y+266,120,a.self)
                button("store_selected","收藏选中模型",x+138,y+266,128,a.storeSelected,false,m~=nil)
                button("close_panel","关闭",x+12,y+302,254,a.closePanel)
                if s.catalogMenu then
                    z=5;rect("category_menu_bg",x+10,y+89,258,#ctx.content.modelCategories*26+6,c.bg)
                    for i,r in ipairs(ctx.content.modelCategories)do button("category_option_"..r.id,r.name,x+12,y+92+(i-1)*26,254,function()a.category(r.id)end,s.category==r.id,true,nil,24)end
                end
                end
            else
                local menus={file={{"save","保存项目",a.save},{"paste_scene","粘贴 Blender 场景",a.pasteScene},{"copy_scene","复制场景到 Blender",a.copyScene},
                    {"read_scene","从插件收件箱导入",a.readScene},{"write_scene","导出到插件发件箱",a.writeScene},
                    {"import_layout","导入实验布局",a.importLayout},{"title","重命名",a.title},{"trade","交易",a.trade}},edit={{"undo","撤销",a.undo},{"redo","重做",a.redo}},
                    render={{"capture","截图 / 预览",a.capture},{"dimensions_menu","截图尺寸",a.dimensions}},window={{"maximize","最大化区域",a.focusView},{"toolbar","工具栏 T",a.toolbar},{"sidebar","侧栏 N",a.sidebar}},
                    help={{"diagnostic","诊断日志",a.log}},view={{"walk_view","漫游 WASD（Shift+F）",function()a.navigation("fly")end},{"view_perspective","透视",function()a.view("perspective")end},{"view_front","前视 1",function()a.view("front")end},{"view_right","右视 3",function()a.view("right")end},{"view_top","顶视 7",function()a.view("top")end},{"focus","聚焦 F",a.focus},{"local_view",s.localID and "退出独立查看 /" or "独立查看 /",a.localView},{"recall_menu","回到主镜头",a.recall}},
                    select={{"show_all","显示全部",a.showAll},{"hide","隐藏选中 H",function()a.hide()end}},object={{"transform","精确变换",a.transform},{"rename_object","对象名称",a.rename},{"duplicate","复制对象",a.duplicate},{"delete","删除对象",a.delete},{"equipment_menu","NPC / 角色装备",a.equipment},{"pose_menu","动画与定格时间",a.pose}}}
                local entries=menus[s.menu] or {};local xs={file=4,edit=48,render=92,window=136,help=180,view=118,select=160,object=244}
                local x,y=xs[s.menu] or 4,(s.menu=="view" or s.menu=="select" or s.menu=="object") and 48 or 24
                rect("menu_bg",x,y,202,#entries*27+8,c.bg)
                for i,t in ipairs(entries)do
                    local enabled=(s.menu~="object" and t[1]~="hide") or m~=nil
                    if t[1]=="undo"then enabled=#s.undoStack>0 elseif t[1]=="redo"then enabled=#s.redoStack>0 end
                    button(t[1],t[2],x+4,y+4+(i-1)*27,194,function(mouse)a.closeMenu();t[3](mouse)end,false,enabled,nil,25,c.bg)
                end
            end
        end
        surface.finish()
    end
    return self
end
return UI
