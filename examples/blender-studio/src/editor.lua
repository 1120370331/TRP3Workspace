-- Editor state is separate from immutable captures and from the native renderer.
local Editor={}
local function copy(t)if type(t)~="table"then return t end;local out={};for k,v in pairs(t)do out[k]=copy(v)end;return out end
function Editor.new(ctx)
    local saved=ctx.save.data
    local maxModels=ctx.modelScene.maxModels
    local default={schema=1,title="未命名场景",width=800,height=500,
        camera={x=-8.1,y=-6.15,z=5.55,yaw=.65,pitch=-.42,roll=0,fov=.65},
        background={color={.23,.23,.23},fileID=0},filter={tint={1,1,1},exposure=1,desaturation=0},models={}}
    local d,why=ctx.modelScene.validate(next(saved) and saved.document or default);assert(d,why)
    local self={document=d,workingCamera=copy(d.camera),selected=nil,serial=0,exportSerial=0,undoStack={},redoStack={},axis="screen",orbitTarget={x=0,y=0,z=1},message="中键环绕 · G/R/S 变换 · T 工具栏 · N 侧栏 · Ctrl+Space 最大化",page=1,pageSize=6,objectQuery="",hidden={},properties="object",workspace="layout",showTools=true,results={},preview=false}
    self.assets,self.cameras={},{}
    function self.validateCameras(rows)
        if type(rows)~="table" or rows==ctx.data.null or #rows>32 then return nil,"最多保存 32 个备用机位"end
        local out,probe={},copy(default)
        for k in pairs(rows)do if type(k)~="number" or k<1 or k>#rows then return nil,"机位列表无效"end end
        for i,row in ipairs(rows)do
            if type(row)~="table" or type(row.name)~="string" or #row.name>60 or not row.name:find("%S")then return nil,"机位名称无效"end
            probe.title,probe.camera=row.name,row.camera
            local valid,err=ctx.modelScene.validate(probe);if not valid then return nil,err end
            out[i]={name=valid.title,camera=valid.camera}
        end
        return out
    end
    if next(saved)then
        assert(saved.schema==1,"不支持的项目版本")
        assert(type(saved.serial)=="number" and saved.serial>=0 and saved.serial<1000000000 and saved.serial==math.floor(saved.serial),"invalid serial")
        assert(type(saved.exportSerial)=="number" and saved.exportSerial>=0 and saved.exportSerial<1000000000 and saved.exportSerial==math.floor(saved.exportSerial),"invalid export serial")
        self.serial,self.exportSerial=saved.serial,saved.exportSerial
        self.cameras=assert(self.validateCameras(saved.cameras or {}))
        if type(saved.assets)=="table"then
            for _,r in ipairs(saved.assets)do
                if type(r)=="table" and type(r.name)=="string" and #r.name<=80 and not r.name:find("[%z\1-\31|]")
                    and (r.kind=="fileID" or r.kind=="creatureDisplayID") and type(r.id)=="number" and r.id>0 and r.id<=2147483647 and r.id==math.floor(r.id) and #self.assets<256 then
                    self.assets[#self.assets+1]={name=r.name,kind=r.kind,id=r.id}
                end
            end
        end
        if type(saved.hidden)=="table"then for _,m in ipairs(d.models)do if saved.hidden[m.id]==true then self.hidden[m.id]=true end end end
        if saved.workingCamera then local probe=copy(d);probe.camera=saved.workingCamera;local valid,err=ctx.modelScene.validate(probe);assert(valid,err);self.workingCamera=valid.camera end
        if type(saved.orbitTarget)=="table"then
            for _,k in ipairs({"x","y","z"})do local v=saved.orbitTarget[k];assert(type(v)=="number" and v==v and math.abs(v)<=10000,"invalid orbit target");self.orbitTarget[k]=v end
        end
    end
    function self.snapshot()return copy(self.document)end
    function self.selectedModel()
        for _,m in ipairs(self.document.models)do if m.id==self.selected then return m end end
    end
    function self.objectList()
        local result={};local query=self.objectQuery:lower():match("^%s*(.-)%s*$")
        for _,m in ipairs(self.document.models)do
            if query=="" or (m.name.." "..m.id.." "..m.source.id):lower():find(query,1,true)then result[#result+1]=m end
        end
        return result
    end
    function self.select(id,reveal)
        self.selected=id
        if reveal then
            self.objectQuery=""
            for i,m in ipairs(self.document.models)do if m.id==id then self.page=math.ceil(i/self.pageSize);break end end
        end
    end
    function self.reconcile()
        local present={};for _,m in ipairs(self.document.models)do present[m.id]=true end
        if not present[self.selected]then self.selected=nil end
        for id in pairs(self.hidden)do if not present[id]then self.hidden[id]=nil end end
        self.page=math.max(1,math.min(self.page,math.ceil(#self.objectList()/self.pageSize)))
    end
    local function history(before,withView)
        local record={document=before or self.snapshot(),cameras=copy(self.cameras)}
        if withView then
            record.view={camera=copy(self.workingCamera),target=copy(self.orbitTarget),framed=self.cameraView,hidden=copy(self.hidden),selected=self.selected}
        end
        return record
    end
    function self.checkpoint(before,withView)
        self.undoStack[#self.undoStack+1]=history(before,withView);if #self.undoStack>20 then table.remove(self.undoStack,1)end;self.redoStack={}
    end
    function self.edit(fn)
        local draft=self.snapshot();fn(draft)
        local validated,err=ctx.modelScene.validate(draft);if not validated then return false,err end
        self.checkpoint();self.document=validated;self.reconcile();return true
    end
    function self.undo(redo)
        local from,to=redo and self.redoStack or self.undoStack,redo and self.undoStack or self.redoStack
        if #from==0 then return false end
        local record=table.remove(from);to[#to+1]=history(nil,record.view)
        self.document,self.cameras=record.document,record.cameras
        local v=record.view
        if v then
            self.localID,self.localReturn,self.focusAfterImport=nil,nil,nil
            self.workingCamera,self.orbitTarget,self.cameraView=v.camera,v.target,v.framed
            self.hidden,self.selected,self.objectQuery=v.hidden,v.selected,""
        end
        self.reconcile();return true
    end
    function self.lookThrough(c)
        self.workingCamera=copy(c);self.cameraView=true;self.focusAfterImport=nil
        local cp=math.cos(c.pitch)
        local function target(v,delta)return math.max(-10000,math.min(10000,v+10*delta))end
        self.orbitTarget={x=target(c.x,math.cos(c.yaw)*cp),y=target(c.y,math.sin(c.yaw)*cp),z=target(c.z,math.sin(c.pitch))}
    end
    function self.replaceScene(doc,cameras,exitLocal)
        local draft=copy(doc)
        for i,m in ipairs(draft.models)do m.id="model_"..(self.serial+i) end
        local validated,why=ctx.modelScene.validate(draft)
        if not validated then return false,why end
        exitLocal()
        self.checkpoint(nil,true)
        self.serial=self.serial+#draft.models
        self.document,self.cameras=validated,cameras
        self.hidden,self.selected,self.objectQuery,self.page={},nil,"",1
        self.lookThrough(doc.camera)
        return true
    end
    function self.add(source,name,equipment,options)
        if #self.document.models>=maxModels then return false,"最多放置 "..maxModels.." 个模型"end
        self.serial=self.serial+1;local id="model_"..self.serial
        options=options or {}
        local ok,err=self.edit(function(d)d.models[#d.models+1]={id=id,name=name,source=copy(source),equipment=copy(equipment or {}),position=copy(options.position or {x=0,y=0,z=0}),rotation={x=0,y=0,z=0},scale=options.scale or 1,animation=0,poseTime=0}end)
        if ok then self.select(id,true)end
        return ok,err
    end
    function self.duplicate()
        local m=self.selectedModel();if not m then return false,"请先选择对象"end
        if #self.document.models>=maxModels then return false,"最多放置 "..maxModels.." 个模型"end
        self.serial=self.serial+1;local clone=copy(m);clone.id="model_"..self.serial;clone.name=m.name:sub(1,65).." 副本";clone.position.y=clone.position.y+.5
        local ok,err=self.edit(function(d)d.models[#d.models+1]=clone end);if ok then self.select(clone.id,true)end;return ok,err
    end
    function self.addBatch(entries,origin)
        if #entries==0 then return false,"清单中没有可预览模型。"end
        if #entries>maxModels-#self.document.models then return false,"需要 "..#entries.." 个位置，场景仅剩 "..(maxModels-#self.document.models).." 个；请减少已有物体或逐件添加。"end
        local ids={}
        local columns=math.ceil(math.sqrt(#entries));local rows=math.ceil(#entries/columns)
        local spacing=12
        local x=math.max(-1000+(columns-1)*spacing/2,math.min(1000-(columns-1)*spacing/2,origin.x))
        local y=math.max(-1000,math.min(1000-(rows-1)*spacing,origin.y));local serial=self.serial
        local ok,why=self.edit(function(d)
            for i,entry in ipairs(entries)do
                ids["model_"..(serial+i)]=true
                d.models[#d.models+1]={id="model_"..(serial+i),name=entry.name,source=copy(entry.source),equipment={},rotation={x=0,y=0,z=0},scale=1,animation=0,poseTime=0,
                    position={x=x+((i-1)%columns-(columns-1)/2)*spacing,y=y+math.floor((i-1)/columns)*spacing,z=0}}
            end
        end)
        if ok then self.serial=serial+#entries;self.select("model_"..self.serial,true)end
        return ok,why,ok and ids or nil
    end
    function self.remove()
        local selected=self.selected;if not self.selectedModel()then return false,"请先选择对象"end
        local ok=self.edit(function(d)for i,m in ipairs(d.models)do if m.id==selected then table.remove(d.models,i);break end end end)
        self.selected=nil;return ok
    end
    function self.importLayout(value,modelsOnly)
        local imported,why=ctx.modelScene.validate(value)
        if not imported then return false,why end
        local count=#imported.models
        if count==0 and not (modelsOnly and imported.geometry)then return false,"布局中没有模型。"end
        if count>maxModels-#self.document.models then return false,"场景剩余容量不足，未导入。"end
        local serial,ids=self.serial,{}
        local ok,err=self.edit(function(d)
            if not modelsOnly and #d.models==0 then d.title=imported.title;d.camera=copy(imported.camera)end
            if modelsOnly and imported.geometry then
                local g=d.geometry or {meshes={},instances={}};d.geometry=g
                local map={}
                for i,mesh in ipairs(imported.geometry.meshes)do
                    for k,known in ipairs(g.meshes)do
                        if mesh.fileID==known.fileID and mesh.triangles==known.triangles then map[i]=k;break end
                    end
                    if not map[i]then g.meshes[#g.meshes+1]=mesh;map[i]=#g.meshes end
                end
                for _,obj in ipairs(imported.geometry.instances)do
                    obj.mesh=map[obj.mesh];g.instances[#g.instances+1]=obj
                end
            end
            for i,m in ipairs(imported.models)do
                local model=copy(m);model.id="model_"..(serial+i)
                ids[model.id]=true;d.models[#d.models+1]=model
            end
        end)
        if ok and count>0 then self.serial=serial+count;self.select("model_"..self.serial,true)end
        return ok,err,ok and ids or nil,count
    end
    function self.updateSelected(fn)
        if not self.selectedModel()then return false,"请先选择对象"end
        return self.edit(function(d)for _,m in ipairs(d.models)do if m.id==self.selected then fn(m);break end end end)
    end
    function self.search(query)
        self.results={};query=query:lower():match("^%s*(.-)%s*$");self.query=query;self.catalogPage=1;self.category=self.category or "all"
        if self.category=="mine" and (query:match("^file%s+%d+$") or query:match("^display%s+%d+$"))then self.category="all"end
        if self.category=="mine"then
            for i,r in ipairs(self.assets)do
                if (r.name.." "..r.id.." "..r.kind):lower():find(query,1,true)then
                    local entry=copy(r);entry.index=i;self.results[#self.results+1]=entry
                end
            end
            return true
        end
        local kind,id=query:match("^(%a+)%s+(%d+)$")
        if not id and query:match("^%d+$")then
            for _,entry in ipairs(ctx.content.modelCatalog)do if entry.id==tonumber(query)then self.results[#self.results+1]=copy(entry)end end
            if #self.results>0 then return true end
            kind,id="display",query
        end
        if id then
            if kind~="display" and kind~="file" then return false,"使用 display 123 或 file 123"end
            id=tonumber(id);if id<=0 or id>2147483647 then return false,"ID 必须为正整数"end
            self.results[1]={name=(kind=="file" and "文件模型 " or "显示模型 ")..id,kind=kind=="file" and "fileID" or "creatureDisplayID",id=id}
        else
            for _,entry in ipairs(ctx.content.modelCatalog)do
                local matches=self.category=="all" or entry.category==self.category
                local haystack=entry.name.." "..tostring(entry.id).." "..(entry.path or "").." "..(entry.tags or "")
                if matches and (query=="" or haystack:lower():find(query,1,true))then self.results[#self.results+1]=copy(entry)end
            end
        end
        return true
    end
    function self.capture()
        self.shot=self.snapshot();self.exportSerial=self.exportSerial+1;self.shotOperation="photo_"..self.exportSerial;self.exported=false
        return self.shot
    end
    function self.save()
        local view=self.localReturn
        return {schema=1,document=self.snapshot(),assets=copy(self.assets),cameras=copy(self.cameras),hidden=copy(self.hidden),workingCamera=copy(view and view.camera or self.workingCamera),orbitTarget=copy(view and view.target or self.orbitTarget),serial=self.serial,exportSerial=self.exportSerial}
    end
    self.search("")
    return self
end
return Editor
