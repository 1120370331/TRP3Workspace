local I={}
function I.bind(ctx,s,controls,a,display)
    local function number(id,label,value,min,max,integer)
        return {id=id,label=label,value=value,kind="number",min=min,max=max,integer=integer}
    end
    local function open(title,fields,apply,hint,modelID,extra)
        controls.finish(false);ctx.ui.surface().blurInputs()
        local function check(fn)
            return function(values)
                if modelID and (not s.selectedModel() or s.selected~=modelID)then return false,"选择的对象已改变，请重新打开参数。"end
                return fn(values)
            end
        end
        ctx.ui.forms.open({title=title,fields=fields,hint=hint,onApply=check(apply),onExtra=extra and check(extra),extraLabel="恢复原装"})
    end
    local function selected()return s.selectedModel()end
    local function edit(fn)return display.changed(s.updateSelected(fn))end
    a.title=function()open("场景标题",{{id="name",label="标题",value=s.document.title,maxLength=120}},function(v)return display.changed(s.edit(function(d)d.title=v.name end))end)end
    a.rename=function()local m=selected();if m then open("对象名称",{{id="name",label="名称",value=m.name,maxLength=80}},function(v)return edit(function(o)o.name=v.name end)end,nil,m.id)end end
    a.transform=function()
        local m=selected();if not m then return end
        local p,r=m.position,m.rotation;local deg=180/math.pi
        open("精确变换",{number("x","位置 X",p.x,-1000,1000),number("y","位置 Y",p.y,-1000,1000),number("z","位置 Z",p.z,-1000,1000),
            number("rx","旋转 X（度）",r.x*deg,-360,360),number("ry","旋转 Y（度）",r.y*deg,-360,360),number("rz","旋转 Z（度）",r.z*deg,-360,360),number("scale","等比缩放",m.scale,.01,100)},
            function(v)return edit(function(o)o.position={x=v.x,y=v.y,z=v.z};o.rotation={x=v.rx/deg,y=v.ry/deg,z=v.rz/deg};o.scale=v.scale end)end,"Tab 切换输入框；Enter 应用。",m.id)
    end
    a.transformValue=function(mode,axis,raw)
        local value=tonumber(raw)
        if not value or value~=value or math.abs(value)==math.huge then return false,"请输入有效数值"end
        local low,high=mode=="move" and -1000 or mode=="rotate" and -360 or .01,mode=="move" and 1000 or mode=="rotate" and 360 or 100
        if value<low or value>high then s.message="输入范围："..low.." ～ "..high;display.draw(false);return false,s.message end
        return edit(function(m)
            if mode=="move"then m.position[axis]=value elseif mode=="rotate"then m.rotation[axis]=value*math.pi/180 else m.scale=value end
        end)
    end
    a.value=function(axis,raw)return a.transformValue(s.tool,axis,raw)end
    a.frame=function(raw)
        local frame=tonumber(raw)
        if not frame or frame~=frame or frame<0 or frame>1440 then return false,"帧范围为 0–1440（24 帧/秒）"end
        controls.finish(false);return edit(function(m)m.poseTime=frame/24 end)
    end
    a.stepFrame=function(delta)local m=selected();if m then return a.frame(math.max(0,math.min(1440,math.floor(m.poseTime*24+.5)+delta)))end end
    a.editFocus=function()controls.finish(false);ctx.ui.forms.close();s.message="输入数值后 Enter 应用，Esc 放弃；其他参数和视口保持可见。";display.draw(false)end
    a.pose=function()
        local m=selected();if not m then return end
        open("动画与定格",{number("animation","动画 ID",m.animation,0,2000,true),number("time","定格时间（秒）",m.poseTime,0,60)},
            function(v)return edit(function(o)o.animation=v.animation;o.poseTime=v.time end)end,nil,m.id)
    end
    a.equipment=function()
        local m=selected();if not m then return end
        local old=m.equipment[1] or {slot=1,appearanceID=0,secondaryAppearanceID=0,illusionID=0}
        open("编辑装备部位",{number("slot","装备槽位（1–19）",old.slot,1,19,true),number("appearance","物品外观 ID",old.appearanceID,0,2147483647,true),
            number("secondary","副外观 ID",old.secondaryAppearanceID or 0,0,2147483647,true),number("illusion","附魔外观 ID",old.illusionID or 0,0,2147483647,true)},
            function(v)return edit(function(o)
                local found
                for i,e in ipairs(o.equipment)do if e.slot==v.slot then found=i;break end end
                o.equipment[found or (#o.equipment+1)]={slot=v.slot,appearanceID=v.appearance,secondaryAppearanceID=v.secondary,illusionID=v.illusion}
            end)end,"1头 / 3肩 / 5胸 / 16主手。外观 ID 为 ItemModifiedAppearanceID；0 脱下。",m.id,
            function(v)return edit(function(o)for i=#o.equipment,1,-1 do if o.equipment[i].slot==v.slot then table.remove(o.equipment,i)end end end)end)
    end
    a.camera=function()
        local c=s.workingCamera;local deg=180/math.pi
        open("工作摄像机",{number("x","位置 X",c.x,-9999,9999),number("y","位置 Y",c.y,-9999,9999),number("z","位置 Z",c.z,-9999,9999),
            number("yaw","偏航（度）",c.yaw*deg,-360,360),number("pitch","俯仰（度）",c.pitch*deg,-360,360),number("roll","滚转（度）",c.roll*deg,-360,360),number("fov","视野角（度）",c.fov*deg,.15*deg,1.8*deg)},
            function(v)
                local doc=s.snapshot();doc.camera={x=v.x,y=v.y,z=v.z,yaw=v.yaw/deg,pitch=v.pitch/deg,roll=v.roll/deg,fov=v.fov/deg}
                local valid,why=ctx.modelScene.validate(doc);if not valid then return false,why end
                s.workingCamera=valid.camera;s.cameraView=false
                local radius=math.max(.15,ctx.modelScene.math.length(ctx.modelScene.math.sub(s.orbitTarget,s.workingCamera)))
                local cp=math.cos(valid.camera.pitch)
                s.orbitTarget={x=math.max(-9999,math.min(9999,v.x+math.cos(valid.camera.yaw)*cp*radius)),y=math.max(-9999,math.min(9999,v.y+math.sin(valid.camera.yaw)*cp*radius)),z=math.max(-9999,math.min(9999,v.z+math.sin(valid.camera.pitch)*radius))}
                ctx.save.request("camera");display.render();return true
            end,"调整后可点击“设为主摄像机”用于截图。")
    end
    a.background=function()
        local b=s.document.background
        open("背景",{number("r","红 R",b.color[1],0,1),number("g","绿 G",b.color[2],0,1),number("b","蓝 B",b.color[3],0,1),number("texture","贴图 FileDataID",b.fileID,0,2147483647,true)},
            function(v)return display.changed(s.edit(function(d)d.background={color={v.r,v.g,v.b},fileID=v.texture}end))end,"贴图 ID 为 0 使用纯色，颜色通道范围 0–1。")
    end
    a.filter=function()
        local f=s.document.filter
        open("滤镜与曝光",{number("r","色调 R",f.tint[1],0,1),number("g","色调 G",f.tint[2],0,1),number("b","色调 B",f.tint[3],0,1),number("exposure","曝光",f.exposure,0,2),number("desaturation","去色",f.desaturation,0,1)},
            function(v)return display.changed(s.edit(function(d)d.filter={tint={v.r,v.g,v.b},exposure=v.exposure,desaturation=v.desaturation}end))end)
    end
    a.dimensions=function()open("截图尺寸",{number("width","宽（逻辑像素）",s.document.width,240,1600,true),number("height","高（逻辑像素）",s.document.height,180,1000,true)},
        function(v)return display.changed(s.edit(function(d)d.width=v.width;d.height=v.height end))end)end
end
return I
