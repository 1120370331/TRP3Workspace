return function(ctx,modules)
    local stage,ui,s,controls;local a={};local nextStatus,nextDraw,nextLog=0,0,10;local lastStatus,drawPending
    local function clone(v)if type(v)~="table"then return v end;local out={};for k,n in pairs(v)do out[k]=clone(n)end;return out end
    local function notify(message)if s then s.message=message end;ctx.ui.notify(message,ctx.snapshots.isViewer)end
    local function fit(w,h,v)
        local ratio=math.min(v.w/w,v.h/h);return {x=v.x+(v.w-w*ratio)/2,y=v.y+(v.h-h*ratio)/2,w=w*ratio,h=h*ratio}
    end
    local function layout()
        local d=s.preview and s.shot or s.document
        if s.preview then stage.setViewport({x=0,y=0,w=d.width,h=d.height});return end
        local w,h=ctx.ui.window.canvasSize()
        if s.canvasW~=w or s.canvasH~=h then s.canvasW,s.canvasH=w,h;ctx.ui.resizeCanvas(w,h)end
        s.layout=modules.ui.layout(w,h,nil,s.focusView,s)
        s.pageSize=s.layout.rows;s.reconcile()
        s.framing=s.cameraView and fit(d.width,d.height,s.layout.viewport) or nil
        stage.setViewport(s.framing or s.layout.viewport)
    end
    local function draw(immediate)
        if immediate==false then drawPending=true;return end
        if s and s.menu~="incoming"then s.pendingScene=nil end
        if s and s.menu~="add"then s.dragAsset=nil end
        if ui then ui.draw(s,a);drawPending=false end
    end
    local function render()
        ctx.ui.forms.close()
        ctx.ui.window.setActive(not s.preview)
        local d={};for k,v in pairs(s.preview and s.shot or s.document)do d[k]=v end
        if not s.preview then d.camera=s.workingCamera end
        if s.preview then
            s.canvasW=nil
            ctx.ui.resizeCanvas(d.width,d.height+40)
        end
        layout()
        stage.setInteractive(not s.preview)
        local ok,why=stage.setDocument(d);if not ok then notify(why)end
        if controls then controls.visibility()end
        draw()
    end
    local function changed(ok,err)
        if ok then ctx.save.request("studio_edit");render()else notify(err or "没有可执行的操作");draw()end
        return ok,err
    end
    local function workspace()
        ctx.ui.forms.close();ctx.ui.surface().blurInputs();controls.finish(false);s.catalogMenu=false;layout();draw()
    end
    a.menu=function(menu)s.menu=s.menu~=menu and menu or nil;workspace()end
    a.closeMenu=function()s.menu=nil;draw()end
    a.closePanel=function()s.menu=nil;workspace()end
    a.workspace=function(id)s.workspace=id;s.menu=nil;s.properties=id=="animation" and "pose" or id=="rendering" and "output" or "object";s.focusView=false;workspace()end
    a.toolbar=function()s.showTools=s.showTools==false;workspace()end
    a.sidebar=function()s.sidebar=not s.sidebar;workspace()end
    a.focusView=function()s.focusView=not s.focusView;workspace()end
    a.search=function(value)
        local ok,why=s.search(value);draw();return ok,why
    end
    a.category=function(id)s.category=id;s.catalogMenu=false;s.search(s.query or "");draw()end
    a.catalogMenu=function()s.catalogMenu=not s.catalogMenu;draw()end
    a.catalogPage=function(delta)s.catalogPage=math.max(1,math.min(math.max(1,math.ceil(#s.results/5)),s.catalogPage+delta));draw()end
    a.import=function(r,drop)
        controls.finish(false)
        local position={x=0,y=0,z=0}
        if #s.document.models>0 then position={x=math.max(-999,math.min(999,s.orbitTarget.x)),y=math.max(-999,math.min(999,s.orbitTarget.y+3)),z=0}end
        local ok,why=s.add({kind=r.kind,id=r.id},r.name,nil,{position=drop or position,scale=r.scale or 1})
        if ok then
            controls.exitLocal();s.focusAfterImport=not drop and s.selected or nil;s.menu=nil
            if drop then s.message="已放置 "..r.name.." · G 移动，R 旋转，S 缩放"end
        end
        changed(ok,why)
    end
    a.self=function()
        controls.finish(false)
        local result,err=stage.capturePlayer()
        if not result then notify(err);draw();return end
        local ok,why=s.add(result.source,"自身模型",result.equipment)
        if ok then controls.exitLocal();s.menu=nil end;changed(ok,why)
        if not ok then return end
        s.focusAfterImport=s.selected
        notify("已保存自身显示 ID 与装备。面部、发型及变身不支持完整离线还原，请检查画面。");draw()
    end
    a.select=function(id)s.menu=nil;ctx.ui.forms.close();controls.finish(false);s.select(id,false);ctx.perf.note("studio.select",{id=id,source="list"});controls.guides();draw()end
    a.page=function(n)s.page=math.max(1,math.min(math.max(1,math.ceil(#s.objectList()/s.pageSize)),s.page+n));draw()end
    a.objectSearch=function(query)s.objectQuery=query;s.page=1;draw();return true end
    a.properties=function(tab)s.menu=nil;ctx.ui.forms.close();ctx.ui.surface().blurInputs();controls.finish(false);s.properties=tab;draw()end
    a.hide=function(id)ctx.ui.forms.close();controls.hide(id)end
    a.showAll=function()ctx.ui.forms.close();controls.showAll()end
    a.localView=function()ctx.ui.forms.close();controls.localView()end
    a.axis=function(axis)controls.axis(axis)end
    a.tool=function(mode)s.menu=nil;ctx.ui.forms.close();controls.tool(mode,false)end
    a.navigation=function(mode)s.menu=nil;ctx.ui.forms.close();controls.navigation(mode)end
    a.focus=function()controls.finish(true);controls.focus(false)end
    a.view=function(kind)controls.view(kind);render()end
    a.grid=function()s.grid=not s.grid;controls.guides();draw()end
    a.snap=function()s.snap=not s.snap;draw()end
    a.nudge=function(axis,direction)controls.nudge(axis,direction)end
    a.undo=function()controls.finish(false);a.blueprintResetProgress();changed(s.undo(false))end
    a.redo=function()controls.finish(false);a.blueprintResetProgress();changed(s.undo(true))end
    a.duplicate=function()controls.finish(false);local ok,why=s.duplicate();if ok then controls.exitLocal()end;changed(ok,why)end
    a.delete=function()controls.finish(false);changed(s.remove())end
    a.mainCamera=function()changed(s.edit(function(d)d.camera=clone(s.workingCamera)end));notify("已将当前视角设为主摄像机；截图使用此镜头。");draw()end
    a.save=function()local ok,why=ctx.save.flush("studio_manual");notify(ok and "项目已保存" or "保存失败："..tostring(why));draw()end
    a.capture=function()
        controls.finish(true);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
        local status=stage.status()
        if status.pending>0 or #status.errors>0 then notify("模型尚未就绪，请等待加载或移除有问题的对象。");draw();return end
        s.capture();s.preview=true;ctx.input.release();ctx.save.request("capture");render()
    end
    a.back=function()s.preview=false;ctx.session.resume();ctx.input.acquire();render()end
    a.export=function()
        if not s.shot or s.exported then return end
        local status=stage.status();if status.pending>0 or #status.errors>0 then notify("预览尚未就绪，暂不能导出");draw();return end
        local result=ctx.snapshots.publish("photo",s.shot,s.shotOperation)
        if result.status=="complete"then s.exported=true;s.exportBytes=result.storage and result.storage.payloadBytes;notify("独立三维截图已放入 TRP3 背包，可直接交易。")
        else notify(result.reason or result.status);s.preview=false;render()end
        draw()
    end
    a.trade=function()local ok,why=ctx.trade.open();ctx.session.resume();notify(ok and "请将截图道具拖入 TRP3 交易窗口" or tostring(why));draw()end
    a.log=function(button)
        controls.finish(false);ctx.ui.forms.close()
        if button~="RightButton"then ctx.perf.note("studio.diagnostic",stage.diagnostics());ctx.perf.saveLog()end
        ctx.ui.showLog(button=="RightButton")
    end
    return {
        onStart=function()
            stage=ctx.modelScene.create()
            ctx.perf.note("studio.open",{viewer=ctx.snapshots.isViewer})
            if ctx.snapshots.isViewer then
                local d,why=ctx.snapshots.read();assert(d,why)
                ctx.ui.title(d.title.." · 三维截图")
                ctx.ui.resizeCanvas(d.width,d.height);stage.setViewport({x=0,y=0,w=d.width,h=d.height})
                stage.setInteractive(false);assert(stage.setDocument(d));return
            end
            s=modules.editor.new(ctx);ui=modules.ui.new(ctx);controls=modules.viewport.new(ctx,stage,s,draw,layout)
            ctx.ui.window.enable(ctx.save.data.window)
            local display={changed=changed,draw=draw,render=render}
            modules.inspector.bind(ctx,s,controls,a,display)
            modules.blueprints.bind(ctx,s,controls,a,display)
            modules.transfer.bind(ctx,stage,s,controls,a,display)
            modules.library.bind(ctx,stage,s,controls,a,display)
            modules.photography.bind(ctx,stage,s,controls,a,display)
            stage.onPointer(function(event)if event.phase=="down" and s.menu then s.menu=nil;draw()end;controls.pointer(event)end);render();ctx.input.acquire()
        end,
        onFixedUpdate=function(dt,input)
            if controls then
                local ctrl=ctx.input.readKey("CTRL") or ctx.input.readKey("LCTRL") or ctx.input.readKey("RCTRL")
                if not ctrl then controls.key(input.pressed)end
                if not s.preview then
                    if input.pressed.workspaceFocus and ctrl then a.focusView()end
                    if input.pressed.toolbar then a.toolbar()end
                    if input.pressed.sidebar then a.sidebar()end
                    if input.pressed.scale and ctrl then a.save()end
                    if input.pressed.axisZ and ctrl then
                        if ctx.input.readKey("SHIFT") or ctx.input.readKey("LSHIFT") or ctx.input.readKey("RSHIFT")then a.redo()else a.undo()end
                    end
                    if input.pressed.render then a.capture()end
                    if input.pressed.hide then
                        if ctx.input.readKey("ALT") or ctx.input.readKey("LALT") or ctx.input.readKey("RALT")then a.showAll()
                        elseif s.selected and stage.isVisible(s.selected)then a.hide()end
                    end
                    if input.pressed.localView then a.localView()end
                    if not ctrl then controls.stepCamera(dt,input.held or {})end
                end
            end
        end,
        onFrame=function()
            if s and not s.preview then
                local w,h=ctx.ui.window.canvasSize()
                if s.canvasW~=w or s.canvasH~=h then
                    stage.cancelPointer();ctx.ui.forms.close();ctx.ui.surface().blurInputs();layout();draw()
                end
            end
            if drawPending and ctx.clock.now()>=nextDraw then nextDraw=ctx.clock.now()+.08;draw()end
            if s and s.focusAfterImport then
                local actor=stage.actors[s.focusAfterImport]
                if actor and actor.ready then s.focusAfterImport=nil;controls.focus(false)end
            end
            if a.blueprintUpdate then a.blueprintUpdate()end
            if ctx.clock.now()>=nextLog and not (controls and controls.active())then
                nextLog=ctx.clock.now()+10
                ctx.perf.note("studio.diagnostic",stage.diagnostics());ctx.perf.saveLog()
            end
            if ctx.clock.now()<nextStatus then return end;nextStatus=ctx.clock.now()+.5
            local status=stage.status();local label=table.concat(status.errors,"; ")
            if label=="" and status.pending>0 then label="正在载入模型："..status.pending end
            if label~=lastStatus then
                if label~=""then notify(label)elseif lastStatus and lastStatus~=""then notify("模型已就绪")end
                lastStatus=label;draw()
            end
        end,
        onSave=function()if not s then return {}end;local state=s.save();state.window=ctx.ui.window.state();state.blueprintCode=s.blueprint and s.blueprint.code;return state end,
        onPause=function()if controls then controls.finish(false)end end,
        onStop=function(reason)
            if a.releaseLibrary then a.releaseLibrary()end
            ctx.perf.note("studio.close",{reason=reason,scene=stage and stage.diagnostics()})
        end,
        onCloseRequested=function(reason)
            if reason=="escape" and ctx.ui.forms.isOpen()then ctx.ui.forms.close();return end
            if s and s.navigation=="fly" and not s.preview and reason=="escape"then controls.navigation("fly");return end
            if controls and controls.active() and reason=="escape"then controls.finish(false);return end
            if s and s.preview and reason=="escape"then a.back();return end
            if s and reason=="escape" and s.menu then a.closePanel();return end
            if s and reason=="escape" and s.focusView then a.focusView();return end
            if s and reason=="escape" and s.sidebar then a.sidebar();return end
            if ctx.snapshots.isViewer then ctx.session.stop(reason,{save=false});return end
            local ok,why=ctx.save.flush("studio_close")
            if ok then ctx.session.stop(reason,{save=false})else notify("保存失败，窗口已保留："..tostring(why));draw()end
        end,
    }
end
