-- Game-owned interface. Surface IDs and layers are stable across every screen.
local U={}
function U.new(ctx,art)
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
    local function time(value)return string.format("%02d:%02d",math.floor(value/60),math.floor(value%60))end
    function self.draw(s,actions)
        surface.begin()
        rect("background",0,0,960,610,colors.ink,0)
        rect("top-rule",25,66,910,1,colors.gold)
        text("brand","斯托颂 · 奥术工坊",28,10,320,20,12,colors.gold)
        text("title","奥术魔方",26,28,340,36,27)
        text("time-label","用时",365,15,65,20,12,colors.muted)
        text("time",time(s.elapsed),365,34,90,27,22)
        text("moves-label","转动",475,15,65,20,12,colors.muted)
        text("moves",tostring(s.moves),475,34,90,27,22)
        button("pause",s.paused and "继续" or "暂停",818,22,110,32,actions.pause,true,s.paused)
        text("order-label","阶数",29,83,48,26,13,colors.muted)
        for n=2,7 do button("order"..n,n.." 阶",84+(n-2)*75,80,66,32,function()actions.order(n)end,not s.busy,n==s.n)end
        button("skin",s.skin=="tidal" and "皮肤：海潮" or "皮肤：经典",552,80,120,32,actions.skin,not s.busy and not s.paused,s.skin=="tidal")
        text("mode",s.challenge and (s.assisted and "辅助练习" or "计时挑战") or "自由练习",552,118,120,20,12,colors.gold,"RIGHT")
        rect("side-rule",681,125,1,415,{.28,.25,.20,1})
        text("control-title","转动一层",704,126,220,28,20)
        text("control-note","点选方块，再选择轴与层。",705,160,230,24,12,colors.muted)
        for i,axis in ipairs({"x","y","z"})do
            button("axis"..axis,string.upper(axis).." 轴",705+(i-1)*76,195,68,32,function()actions.axis(axis)end,not s.busy and not s.paused,s.axis==axis)
        end
        text("layer-label","第 "..s.layer.." 层  /  "..s.n.." 层",705,240,225,22,13,colors.gold)
        for i=1,s.n do button("slice"..i,tostring(i),705+(i-1)*32,270,28,30,function()actions.layer(i)end,not s.busy and not s.paused,s.layer==i)end
        button("turn-minus","−90°  反向",705,318,107,38,function()actions.turn(-1)end,not s.busy and not s.paused)
        button("turn-plus","+90°  正向",821,318,107,38,function()actions.turn(1)end,not s.busy and not s.paused)
        text("axis-note","方向以所选正轴为准",705,362,222,19,11,colors.muted)
        button("scramble","打乱 · 开始新局",705,397,223,38,actions.scramble,not s.busy and not s.paused,true)
        button("undo","撤销一步",705,447,107,32,actions.undo,s.canUndo and not s.busy and not s.paused)
        button("replay",s.replaying and "停止演示" or "回放复原",821,447,107,32,actions.replay,not s.paused and (s.replaying or not s.busy and s.hasHistory))
        button("camera-reset","重置视角",705,491,107,30,actions.camera,true)
        button("reset","还原为初始",821,491,107,30,actions.reset,not s.busy)
        text("status",s.message,30,540,900,26,14,s.won and {.45,.9,.65,1} or colors.white)
        text("hint","右键拖动观察 · 滚轮缩放 · 左键点选 / 拖动转层",30,572,650,20,12,colors.muted)
        text("keyboard","J / K 转层  ·  Z 撤销",695,572,235,20,11,colors.muted,"RIGHT")
        for i,face in ipairs({"U","D","R","L","F","B"})do
            rect("gem"..face,34+(i-1)*104,510,9,9,art.colors[face])
            text("gem-name"..face,art.names[face],48+(i-1)*104,504,86,22,10,colors.muted)
        end
        local best=s.bests[tostring(s.n)]
        text("best",best and ("本阶最佳  "..time(best.time).." / "..best.moves.." 次") or "六面各归一色，即为复原。",30,118,625,20,12,colors.muted)
        if s.paused or s.confirm then
            rect("modal-shade",0,0,960,610,{.025,.03,.04,.93},25)
            rect("modal-edge",236,191,488,218,colors.gold,25)
            rect("modal-body",238,193,484,214,colors.ink,25)
            text("modal-title",s.confirm and "开始新的魔方？" or "时间已暂停",266,219,425,34,24,colors.white,"CENTER",25)
            text("modal-note",s.confirm and "当前局面将被替换；已取得的最佳成绩保留。" or "继续后再转动。关闭窗口会保存完整局面。",267,267,426,42,14,colors.muted,"CENTER",25)
            if s.confirm then
                button("confirm-no","保留当前",287,334,169,38,actions.cancel,true,false,25)
                button("confirm-yes","开始新局",479,334,169,38,actions.confirm,true,true,25)
            else button("resume","继续解谜",365,334,230,38,actions.pause,true,true,25)end
        end
        surface.finish()
    end
    return self
end
return U
