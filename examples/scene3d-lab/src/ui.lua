-- Game-owned interface. Surface IDs and layers are stable across every screen.
local U={}
function U.new(ctx)
    local surface=ctx.ui.surface();local self={};local layer=20
    local colors={ink={.055,.061,.078,1},panel={.10,.115,.145,1},gold={.72,.55,.28,1},muted={.59,.64,.70,1},white={.93,.92,.86,1}}
    local function rect(id,x,y,w,h,color,z)surface.draw(id,{kind="rect",x=x,y=y,w=w,h=h,color=color,layer=z or layer})end
    local function text(id,value,x,y,w,h,size,color,align,z)
        surface.draw(id,{kind="text",text=value,x=x,y=y,w=w,h=h,size=size or 14,color=color or colors.white,align=align or "LEFT",layer=z or layer})
    end
    local function button(id,value,x,y,w,h,fn,enabled,selected,z)
        surface.draw(id,{kind="button",text=value,x=x,y=y,w=w,h=h,size=14,
            color=selected and {.34,.27,.13,1} or colors.panel,onClick=fn,enabled=enabled,layer=z or layer})
    end
    function self.draw(s,actions)
        surface.begin()
        rect("background",0,0,960,610,colors.ink,0)
        rect("top-rule",25,66,910,1,colors.gold)
        text("brand","斯托颂 · 试验工坊",28,10,420,20,12,colors.gold)
        text("title","海潮三维试验台",26,28,380,36,27)
        button("materials","材质与光效",422,22,123,32,actions.materials,not s.paused and not s.busy,s.materialsOpen)
        button("fireworks","粒子与烟花",551,22,123,32,actions.fireworks,not s.paused and not s.busy,s.fireworksOpen)
        button("world","箱庭漫游",680,22,123,32,actions.world,not s.paused and not s.busy,s.worldOpen)
        button("pause",s.paused and "继续" or "暂停",818,22,110,32,actions.pause,true,s.paused)
        if s.materialsOpen then
            text("purpose","模型绑定 · UV · 空间移动 · 表面光效",30,83,625,26,14,colors.muted)
        elseif s.worldOpen then
            text("purpose","地块漫游 · 近邻加载 · 改动存档",30,83,440,26,14,colors.muted)
            button("keyboard","重新接管键盘",496,80,176,32,actions.keyboard,not s.paused,s.input.mode=="capture")
        else
            text("load-label","几何负载",30,83,92,26,13,colors.muted)
            for i,n in ipairs({3,5,7})do button("load"..n,n.."³ 网格",125+(i-1)*108,80,98,32,function()actions.load(n)end,not s.busy and not s.paused,s.load==n)end
        end
        button("camera-reset","重置视角",705,80,223,32,actions.camera,not s.busy and not s.paused)
        rect("side-rule",681,125,1,415,{.28,.25,.20,1})
        if s.materialsOpen then
            local m=s.materials
            text("mat-title","海潮像素材质",704,126,225,28,20)
            for i,subject in ipairs(m.subjects)do
                button("mat-subject"..i,subject.name,705,168+(i-1)*35,223,29,function()actions.materialSelect(i)end,true,m.selected==i)
            end
            text("mat-choose","切换当前主体的点阵",705,277,225,20,12,colors.gold)
            for i,face in ipairs(m.faces)do
                button("mat-texture"..i,face.name,705+(i-1)%3*76,303+math.floor((i-1)/3)*35,68,29,function()actions.materialTexture(i)end,true,m.bound and not m.sixFaces and m.texture==i)
            end
            button("mat-six","六面组合",705,386,107,30,actions.materialSix,true,m.bound and m.sixFaces)
            button("mat-uv","UV "..(m.uvRotation*90).."°",821,386,107,30,actions.materialUV,true)
            button("mat-spin",m.spinning and "停止自转" or "主体自转",705,427,107,30,actions.materialSpin,true,m.spinning)
            button("mat-group","整组转45°",821,427,107,30,actions.materialGroup,true)
            button("mat-motion",({"空间运动：关闭","空间运动：模型","空间运动：镜头"})[m.motion+1],705,466,223,27,actions.materialMotion,true,m.motion>0)
            button("mat-effects",m.effectsEnabled and "光效：开启" or "光效：关闭",705,501,107,27,actions.materialEffects,true,m.effectsEnabled)
            button("mat-clear","解除材质",821,501,107,27,actions.materialClear,true)
            text("mat-bytes",string.format("24×24 · 12色 · 内嵌 %.2f KB",m.encodedBytes/1024),30,118,625,20,12,colors.gold)
            text("mat-count","面片 "..m.stats.scene3DDraws.."    原生Frame "..(m.stats.scene3DNativeFrames or 0).."    视锥剔除 "..(m.stats.scene3DCulledNodes or 0),30,510,625,22,12,colors.muted)
            for i,label in ipairs(m.labels)do
                text("mat-label"..i,label.name,label.x-70,label.y+8,140,23,12,label.selected and colors.gold or colors.muted,"CENTER")
            end
        elseif s.worldOpen then
            local w=s.world;local stats=w.stats;local enabled=w.ready and not s.paused
            text("world-title","潮汐箱庭",705,126,223,28,20)
            local input=s.input
            local inputNote=s.paused and "键盘已暂停" or input.mode=="capture" and
                ("键盘已接管"..(input.lastKey and (" · "..input.lastKey.."/"..(input.source=="event" and "事件" or "轮询")) or "")) or
                (input.reason=="text_focus" and "结束文字输入后自动接管" or "键盘未接管，请点上方按钮")
            text("world-note",inputNote,705,161,223,22,11,colors.muted)
            button("world-forward","向前",782,198,70,30,function()actions.worldMove(0,1)end,enabled)
            button("world-left","向左",705,237,70,30,function()actions.worldMove(-1,0)end,enabled)
            button("world-back","向后",782,237,70,30,function()actions.worldMove(0,-1)end,enabled)
            button("world-right","向右",859,237,70,30,function()actions.worldMove(1,0)end,enabled)
            button("world-interact","点亮晶石",705,283,223,32,actions.worldInteract,enabled and w.canInteract)
            button("world-mark","标记脚下",705,328,107,30,actions.worldMark,enabled)
            button("world-reset","还原此区",821,328,107,30,actions.worldReset,enabled)
            button("world-remote","远处遗迹",705,373,107,30,function()actions.worldTravel(true)end,not s.paused)
            button("world-home","返回营地",821,373,107,30,function()actions.worldTravel(false)end,not s.paused)
            text("world-position",string.format("坐标 %.1f / %.1f",w.position.x,w.position.z),705,417,223,22,12,colors.gold)
            text("world-chunk","当前地块 "..w.chunkX..", "..w.chunkZ,705,440,223,22,12,colors.muted)
            text("world-resident","驻留 "..(stats.world3DChunks or 0).." / 25 · 待载 "..(stats.world3DPending or 0),705,463,223,22,12,colors.muted)
            text("world-objects","对象 "..w.scene.scene3DNodes.." · 查询候选 "..(w.scene.scene3DQueryCandidates or 0),705,486,223,22,12,colors.muted)
            text("world-edits","改动 "..(stats.world3DEdits or 0).." / 64 · 失败 "..(stats.world3DFailed or 0),705,509,223,22,12,colors.muted)
            text("world-map","地图 1280 × 1280 · 只加载附近地块",30,118,625,20,12,colors.gold)
            text("world-count","每帧最多处理2块 · 已载入 "..(stats.world3DLoaded or 0).." · 已卸载 "..(stats.world3DUnloaded or 0),30,510,625,22,12,colors.muted)
        else
            local f=s.fireworks;local stats=f.stats;local enabled=not f.testing and not s.paused
            text("fx-title","三维烟花试验台",704,126,225,28,20)
            local kinds={{"peony","星辉礼花"},{"ring","奥术星环"},{"willow","鎏金垂柳"},{"fountain","翡翠喷泉"},{"crackle","连环爆裂"}}
            for i,k in ipairs(kinds)do button("fx-kind-"..k[1],k[2],705+(i-1)%2*116,168+math.floor((i-1)/2)*36,107,30,function()actions.fireworkKind(k[1])end,enabled,f.selected==k[1])end
            for i,name in ipairs({"低密度","标准","高密度"})do button("fx-level"..i,name,705+(i-1)*76,283,68,30,function()actions.fireworkIntensity(i)end,enabled,f.intensity==i)end
            button("fx-preview","单式燃放",705,328,107,34,actions.fireworkPreview,enabled)
            button("fx-show","五式齐放",821,328,107,34,actions.fireworkShow,enabled)
            button("fx-benchmark","四阶段对照 · "..f.totalSeconds.."秒",705,375,223,36,actions.fireworkBenchmark,enabled and not s.busy,true)
            button("fx-stop","停止 / 清场",705,422,107,30,actions.fireworkStop,not s.paused)
            button("fx-log","导出日志",821,422,107,30,actions.fireworkLog,true)
            text("fx-count","粒子 "..stats.particles3D.." / "..stats.particles3DCapacity.."    峰值 "..stats.particles3DPeak,705,464,225,22,12,colors.gold)
            text("fx-budget","发射器 "..stats.emitters3D.."    丢弃 "..(stats.particles3DDropped+stats.particles3DRenderDropped),705,488,225,22,12,colors.muted)
            text("fx-batches","原生Frame "..(s.nativeFrames or 0),705,511,225,20,12,colors.muted)
            local frame=f.metrics.frameMs;local update=f.metrics.particles3DStepMs;local project=f.metrics.particles3DProjectMs;local draw=f.metrics.particles3DDrawMs
            local function ms(m,key)return m and m[key] and string.format("%.2f",m[key]) or "—"end
            text("fx-timing","宿主 FPS "..tostring(math.floor(f.perf.hostFPS or 0)).."    帧 P95 "..ms(frame,"p95").." ms",30,481,625,20,12,colors.gold)
            text("fx-timing-detail","粒子均值 ms  更新 "..ms(update,"mean").." / 投影 "..ms(project,"mean").." / 绘制 "..ms(draw,"mean"),30,504,625,22,11,colors.muted)
            text("fx-environment",f.perf.hostKind=="mock" and "模拟宿主 · 不代表 WoW 性能" or "WoW 客户端 · 帧耗时含宿主负载",30,118,625,20,12,colors.muted)
            button("fx-quality",f.testing and "对照：固定画质" or (f.adaptive and "自动控量：开" or "自动控量：关"),537,117,135,22,actions.fireworkQuality,enabled,f.adaptive and not f.testing)
            text("fx-quality-stats",string.format("绘制额度 %.0f%% · 覆盖 %.2f 屏",(stats.particles3DQualityScale or 1)*100,stats.particles3DScreenArea or 0),30,525,625,12,10,colors.muted)
        end
        text("status",s.message or (s.worldOpen and s.world.message or s.materialsOpen and s.materials.message or s.fireworks.message),30,540,900,26,14,colors.white)
        text("hint",s.worldOpen and "WASD 移动 · E 点亮 · M 标记 · 右键转镜头 · Esc 暂停" or "右键拖动观察 · 滚轮缩放 · 左键选择材质主体",30,572,760,20,12,colors.muted)
        if s.paused then
            rect("modal-shade",0,0,960,610,{.025,.03,.04,.93},25)
            text("modal-title","试验已暂停",275,242,410,42,26,colors.white,"CENTER",25)
            button("resume","继续试验",365,334,230,38,actions.pause,true,true,25)
        end
        surface.finish()
    end
    return self
end
return U
