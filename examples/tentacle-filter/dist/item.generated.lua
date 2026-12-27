local G=args._G
if type(G)~="table"then effect("text",args,"[虚空触手滤镜] 未获得 GUI 能力：请从 TRP3 背包右键使用道具，并在安全提示里允许本道具的脚本与短宏。",1)return end
local M={}
M.ROOT="0905170116Tnt1"
M.BUILD="8abcea5d64d2fd470f2d28e7fb30db9822e72bc960624d91054123ff567f5990"
M.state=G.TRP3_TentacleFilter
if type(M.state)~="table"then M.state={}G.TRP3_TentacleFilter=M.state end
do local install=(function()
return function(M,G)
local F={}
M.filter=F
local WHITE="Interface\\Buttons\\WHITE8X8"
local SPARK="Interface\\Cooldown\\star4"
local MAX_QUADS=560
local SHAPES={
{-1.25,-0.10,-0.70,0.55,-0.30,0.70,0.20,0.32},
{0.35,1.30,0.72,0.66,0.52,0.10,0.04,-0.30},
{1.25,0.10,0.75,-0.45,0.40,-0.62,-0.10,-0.36},
{-0.25,-1.30,-0.56,-0.66,-0.30,-0.22,0.12,0.06},
{-1.20,-0.75,-0.65,-0.30,-0.10,0.28,0.30,0.05},
{1.20,0.75,0.60,0.30,0.15,-0.25,-0.24,-0.10},
}
local function state()
local root=M.state
root.filter=root.filter or{}
local f=root.filter
f.tentacles=f.tentacles or{}
f.sparkles=f.sparkles or{}
return f
end
local gradientMode
local function paint(tex,r,g,b,fromAlpha,toAlpha)
if gradientMode=="none"then
tex:SetVertexColor(r,g,b,(fromAlpha+toAlpha)*0.5)
return
end
if gradientMode=="color"then
tex:SetGradient("HORIZONTAL",G.CreateColor(r,g,b,fromAlpha),G.CreateColor(r,g,b,toAlpha))
return
end
if gradientMode=="alpha"then
tex:SetGradientAlpha("HORIZONTAL",r,g,b,fromAlpha,r,g,b,toAlpha)
return
end
local color=G.CreateColor
if color then
local ok=G.pcall(function()
tex:SetGradient("HORIZONTAL",color(r,g,b,fromAlpha),color(r,g,b,toAlpha))
end)
if ok then gradientMode="color"return end
end
local ok=G.pcall(function()
tex:SetGradientAlpha("HORIZONTAL",r,g,b,fromAlpha,r,g,b,toAlpha)
end)
if ok then gradientMode="alpha"return end
gradientMode="none"
tex:SetVertexColor(r,g,b,(fromAlpha+toAlpha)*0.5)
end
local function screenSize()
local width,height=1920,1080
local ok,measuredWidth,measuredHeight=G.pcall(function()
return G.UIParent:GetWidth(),G.UIParent:GetHeight()
end)
if ok and type(measuredWidth)=="number"and measuredWidth>200 and type(measuredHeight)=="number"and measuredHeight>200 then
width,height=measuredWidth,measuredHeight
end
return width,height
end
local function newQuad(parent,spec)
local tex=parent:CreateTexture(nil,spec.layer or"ARTWORK")
tex:SetTexture(WHITE)
tex:SetSize(spec.w,spec.h)
tex:SetPoint("CENTER",parent,"CENTER",spec.x,spec.y)
tex:SetBlendMode(spec.blend or"BLEND")
if spec.rot and spec.rot~=0 then G.pcall(tex.SetRotation,tex,spec.rot)end
paint(tex,spec.r,spec.g,spec.b,spec.a1,spec.a2)
return tex
end
local function clear(f)
for index=1,#f.tentacles do
local tentacle=f.tentacles[index]
if tentacle.frame then
tentacle.frame:Hide()
tentacle.frame:SetParent(nil)
end
end
f.tentacles={}
end
local function ensureSparkles(width,height)
local f=state()
if#f.sparkles==0 then
for spark=1,8 do
local texture=f.root:CreateTexture(nil,"OVERLAY")
texture:SetTexture(SPARK)
texture:SetBlendMode("ADD")
texture:SetVertexColor(0.78,0.36,1.00,0.24)
f.sparkles[#f.sparkles+1]=texture
end
end
for index=1,#f.sparkles do
local texture=f.sparkles[index]
local size=5+(index*7)%14
local angle=(index/#f.sparkles)*math.pi*2
local radius=math.min(width,height)*(0.30+0.06*(index%3))
texture:SetSize(size,size)
texture:ClearAllPoints()
texture:SetPoint("CENTER",f.root,"CENTER",math.cos(angle)*radius*1.5,math.sin(angle)*radius)
texture:Show()
end
end
local function ensureRoot()
local f=state()
if f.root then return f.root end
local root=G.CreateFrame("Frame",nil,G.UIParent)
G.pcall(root.SetFrameStrata,root,"FULLSCREEN_DIALOG")
G.pcall(root.SetFrameLevel,root,100)
root:SetAllPoints(G.UIParent)
root:EnableMouse(false)
root:SetAlpha(0)
root:Hide()
local tint=root:CreateTexture(nil,"BACKGROUND")
tint:SetColorTexture(0.09,0.02,0.18,0.16)
tint:SetAllPoints(root)
tint:SetBlendMode("BLEND")
f.tint=tint
f.edges={}
local width,height=screenSize()
local edges={
{"BOTTOM",width,height*0.30,0,-height*0.35,0.52},
{"TOP",width,height*0.30,0,height*0.35,0.52},
{"LEFT",height,width*0.24,-width*0.38,0,0.40},
{"RIGHT",height,width*0.24,width*0.38,0,0.40},
}
for index=1,#edges do
local edge=edges[index]
local tex=root:CreateTexture(nil,"BACKGROUND")
tex:SetTexture(WHITE)
tex:SetSize(edge[2],edge[3])
tex:SetPoint("CENTER",root,"CENTER",edge[4],edge[5])
tex:SetBlendMode("BLEND")
local vertical=(index<=2)
local ok=G.pcall(function()
if vertical then
tex:SetGradient("VERTICAL",G.CreateColor(0.20,0.02,0.36,edge[6]),G.CreateColor(0.20,0.02,0.36,0))
else
tex:SetGradient("HORIZONTAL",G.CreateColor(0.20,0.02,0.36,edge[6]),G.CreateColor(0.20,0.02,0.36,0))
end
end)
if not ok then tex:SetVertexColor(0.20,0.02,0.36,edge[6]*0.35)end
f.edges[index]=tex
end
root:SetScript("OnUpdate",function(_,elapsed)
F.update(elapsed)
end)
f.root=root
return root
end
local function radiusAt(base,t,phase,intensity)
local taper=0.10+0.90*((1-t)^0.70)
return base*taper*(0.96+0.04*math.sin(t*3.1+phase))*(0.90+0.10*intensity)
end
local function buildQuads(spec,quads)
local samples=spec.samples
local points={}
for index=1,samples do
local t=(index-1)/(samples-1)
local u=1-t
local a,b,c,d=u*u*u,3*u*u*t,3*u*t*t,t*t*t
points[index]={
x=a*spec.p0x+b*spec.p1x+c*spec.p2x+d*spec.p3x,
y=a*spec.p0y+b*spec.p1y+c*spec.p2y+d*spec.p3y,
t=t,
}
end
for index=1,samples-1 do
local here,nextPoint=points[index],points[index+1]
local dx,dy=nextPoint.x-here.x,nextPoint.y-here.y
local length=math.sqrt(dx*dx+dy*dy)
if length>0.5 then
local angle=math.atan2(dy,dx)
local nx,ny=-dy/length,dx/length
local radius=radiusAt(spec.base,(here.t+nextPoint.t)*0.5,spec.phase,spec.intensity)
local pieceLength=length+0.6
local function strip(width,r,g,b,alpha,blend,layer)
local half=width*0.5
local offset=half*0.5
quads[#quads+1]={
x=here.x+nx*offset,y=here.y+ny*offset,w=half+1,h=pieceLength,
rot=angle,r=r,g=g,b=b,a1=0,a2=alpha,blend=blend,layer=layer,
}
quads[#quads+1]={
x=here.x-nx*offset,y=here.y-ny*offset,w=half+1,h=pieceLength,
rot=angle,r=r,g=g,b=b,a1=alpha,a2=0,blend=blend,layer=layer,
}
end
strip(radius*2.0,0.26,0.06,0.50,0.68,"BLEND","BORDER")
if spec.intensity>=2 then
strip(radius*1.30,0.52,0.15,0.88,0.52,"ADD","ARTWORK")
end
strip(radius*0.60,0.90,0.34,1.00,0.42,"ADD","OVERLAY")
if spec.intensity>=3 then
strip(radius*0.16,1.00,0.60,1.00,0.30,"ADD","OVERLAY")
end
end
end
local marks={0.20,0.46,0.72}
for index=1,#marks do
local centre=math.max(1,math.min(samples-1,math.floor((samples-1)*marks[index])+1))
local sample=points[centre]
local previous=points[math.max(1,centre-1)]
if sample and previous then
local radius=radiusAt(spec.base,sample.t,spec.phase,spec.intensity)*0.90
local dx,dy=sample.x-previous.x,sample.y-previous.y
local length=math.sqrt(dx*dx+dy*dy)
if length<0.5 then dx,dy,length=1,0,1 end
local angle=math.atan2(dy,dx)+math.pi*0.5
local w,h=radius*1.50,radius*0.50
local tx,ty=-math.sin(angle),math.cos(angle)
quads[#quads+1]={
x=sample.x+tx*w*0.25,y=sample.y+ty*w*0.25,w=w*0.5+1,h=h,
rot=angle,r=0.01,g=0.00,b=0.03,a1=0,a2=0.32,blend="BLEND",layer="ARTWORK",
}
quads[#quads+1]={
x=sample.x-tx*w*0.25,y=sample.y-ty*w*0.25,w=w*0.5+1,h=h,
rot=angle,r=0.01,g=0.00,b=0.03,a1=0.32,a2=0,blend="BLEND",layer="ARTWORK",
}
end
end
end
local SHAPE_PLAN={
[2]={1,3},
[3]={1,2,3},
[4]={1,2,3,4},
[5]={1,2,3,4,5},
[6]={1,2,3,4,5,6},
}
function F.signature(config,width,height)
width,height=width or 0,height or 0
return table.concat({config.count or 4,config.intensity or 2,math.floor(width),math.floor(height)},":")
end
function F.build(config)
local f=state()
ensureRoot()
clear(f)
local width,height=screenSize()
f.width,f.height=width,height
local count=M.util.integer(config.count,4,2,6)
local intensity=M.util.integer(config.intensity,2,1,3)
local plan=SHAPE_PLAN[count]or SHAPE_PLAN[4]
local strips=intensity>=3 and 8 or(intensity>=2 and 6 or 4)
local baseSamples=10+4*intensity
local samples=math.min(baseSamples,math.max(8,math.floor(MAX_QUADS/(count*strips))))
for shape=1,count do
local raw=SHAPES[plan[shape]]
local frame=G.CreateFrame("Frame",nil,f.root)
frame:SetAllPoints(f.root)
frame:SetAlpha(1)
frame:SetScale(1)
local spec={
samples=samples,
intensity=intensity,
phase=shape*0.83,
base=math.min(width,height)*(0.165+0.014*intensity)*(0.86+0.07*(shape%3)),
p0x=raw[1]*width*0.5,p0y=raw[2]*height*0.5,
p1x=raw[3]*width*0.5,p1y=raw[4]*height*0.5,
p2x=raw[5]*width*0.5,p2y=raw[6]*height*0.5,
p3x=raw[7]*width*0.5,p3y=raw[8]*height*0.5,
}
local quads={}
buildQuads(spec,quads)
for quad=1,#quads do
newQuad(frame,quads[quad])
end
f.tentacles[#f.tentacles+1]={frame=frame,phase=spec.phase}
end
ensureSparkles(width,height)
f.built=true
f.signature=F.signature({count=count,intensity=intensity},width,height)
return count
end
function F.tryOriginal(config)
local kit=tonumber(config.kit)or 0
if kit<=0 then return false,"未设置 Kit ID"end
local api=G.PlaySpellVisualKit
if type(api)=="function"then
local ok=G.pcall(api,kit,"player")
if ok then return true,"PlaySpellVisualKit"end
end
local spell=G.C_Spell
if type(spell)=="table"and type(spell.PlaySpellVisualKit)=="function"then
local ok=G.pcall(spell.PlaySpellVisualKit,kit,"player")
if ok then return true,"C_Spell.PlaySpellVisualKit"end
end
return false,"客户端未暴露可调用的视觉包接口"
end
function F.start(config,origin)
local f=state()
ensureRoot()
local width,height=screenSize()
local signature=F.signature(config,width,height)
if not f.built or f.signature~=signature then F.build(config)end
local native,reason=false,nil
if(config.original or 0)==1 then native,reason=F.tryOriginal(config)end
f.native=native
f.nativeReason=reason
if native then
f.root:Hide()
f.active=false
f.nativeOnly=true
return true
end
f.nativeOnly=false
f.root:Show()
f.active=true
f.target=1
if(f.alpha or 0)<=0 then f.alpha=0 end
f.remaining=(config.duration or 0)>0 and config.duration or 0
f.origin=origin or"local"
f.clock=f.clock or 0
return true
end
function F.stop(immediate)
local f=state()
if not f.root then return end
f.remaining=0
f.target=0
if immediate then
f.alpha=0
f.active=false
f.root:SetAlpha(0)
f.root:Hide()
end
end
function F.isActive()
local f=state()
return f.active==true and(f.target or 0)>0
end
function F.remaining()
local f=state()
return f.remaining or 0
end
function F.nativeStatus()
local f=state()
if f.native then return"原版视觉：已调用（"..tostring(f.nativeReason).."）"end
if f.nativeReason then return"原版视觉：不可用（"..tostring(f.nativeReason).."），使用自绘滤镜"end
return"原版视觉：未尝试（自绘滤镜）"
end
function F.update(dt)
local f=state()
if not f.root then return end
if not f.active and(f.alpha or 0)<=0.001 then return end
if type(dt)~="number"or dt~=dt then dt=0 end
if dt>0.1 then dt=0.1 elseif dt<0 then dt=0 end
f.clock=(f.clock or 0)+dt
if(f.remaining or 0)>0 then
f.remaining=f.remaining-dt
if f.remaining<=0 then
f.remaining=0
f.target=0
end
end
local target=f.target or 0
local alpha=f.alpha or 0
local speed=target>alpha and 1.15 or 0.72
local step=speed*dt
local delta=target-alpha
if math.abs(delta)<=step then
alpha=target
else
alpha=alpha+(delta>0 and step or-step)
end
f.alpha=alpha
f.root:SetAlpha(alpha)
if alpha<=0.001 and target==0 then
f.active=false
f.root:Hide()
return
end
local clock=f.clock
local breath=0.86+0.14*math.sin(clock*1.6)
for index=1,#f.tentacles do
local tentacle=f.tentacles[index]
if tentacle.frame then
tentacle.frame:SetAlpha(breath*(0.78+0.22*math.sin(clock*0.9+tentacle.phase)))
tentacle.frame:SetScale(1+0.02*math.sin(clock*0.55+tentacle.phase))
end
end
for index=1,#f.sparkles do
local spark=f.sparkles[index]
if spark then spark:SetAlpha(0.55+0.45*math.sin(clock*1.4+index))end
end
end
end
end)();if type(install)~="function"then G.error("module filter must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local P={}
M.panel=P
local WIDTH,HEIGHT=348,508
local PANEL_NAME="TRP3TentacleFilterPanel"
local DURATIONS={10,30,60,0}
local INTENSITIES={"弱","中","强"}
local function state()
local root=M.state
root.panel=root.panel or{}
return root.panel
end
local function border(parent,thickness,r,g,b,a)
local top=parent:CreateTexture(nil,"BORDER")
top:SetColorTexture(r,g,b,a)
top:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
top:SetPoint("TOPRIGHT",parent,"TOPRIGHT",0,0)
top:SetHeight(thickness)
local bottom=parent:CreateTexture(nil,"BORDER")
bottom:SetColorTexture(r,g,b,a)
bottom:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",0,0)
bottom:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",0,0)
bottom:SetHeight(thickness)
local left=parent:CreateTexture(nil,"BORDER")
left:SetColorTexture(r,g,b,a)
left:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
left:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",0,0)
left:SetWidth(thickness)
local right=parent:CreateTexture(nil,"BORDER")
right:SetColorTexture(r,g,b,a)
right:SetPoint("TOPRIGHT",parent,"TOPRIGHT",0,0)
right:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",0,0)
right:SetWidth(thickness)
end
local function applyFont(line,font)
local object=G[font]or G.GameFontNormal
if object then G.pcall(line.SetFontObject,line,object)end
end
local function label(parent,text,font,x,y,width,color)
local line=parent:CreateFontString(nil,"ARTWORK")
applyFont(line,font)
line:SetJustifyH("LEFT")
if width then line:SetWidth(width)end
line:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
if color then line:SetTextColor(color[1],color[2],color[3])end
line:SetText(text)
return line
end
local function buttonFrame(parent)
local templates={"UIPanelButtonTemplate","UIPanelButtonTemplate2"}
for index=1,#templates do
local ok,frame=G.pcall(G.CreateFrame,"Button",nil,parent,templates[index])
if ok and frame then return frame,true end
end
local frame=G.CreateFrame("Button",nil,parent)
local background=frame:CreateTexture(nil,"BACKGROUND")
background:SetAllPoints(frame)
background:SetColorTexture(0.16,0.07,0.28,0.92)
local caption=frame:CreateFontString(nil,"OVERLAY")
applyFont(caption,"GameFontNormalSmall")
caption:SetPoint("CENTER",frame,"CENTER",0,0)
frame.caption=caption
return frame,false
end
local function button(parent,text,x,y,width,onClick)
local control,hasTemplate=buttonFrame(parent)
if hasTemplate then
G.pcall(control.SetText,control,text)
elseif control.caption then
control.caption:SetText(text)
end
control:SetSize(width or 152,24)
control:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
control:SetScript("OnClick",onClick)
return control
end
local function closeButton(parent)
local ok,control=G.pcall(G.CreateFrame,"Button",nil,parent,"UIPanelCloseButton")
if ok and control then
control:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-4,-4)
control:SetScript("OnClick",function()P.close()end)
return control
end
local plain=G.CreateFrame("Button",nil,parent)
plain:SetSize(20,20)
plain:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-4,-4)
local caption=plain:CreateFontString(nil,"OVERLAY")
applyFont(caption,"GameFontNormalSmall")
caption:SetPoint("CENTER",plain,"CENTER",0,0)
caption:SetText("X")
plain:SetScript("OnClick",function()P.close()end)
return plain
end
local function durationIndex(config)
for index=1,#DURATIONS do
if DURATIONS[index]==(config.duration or 0)then return index end
end
return 2
end
local function create()
local root=G.CreateFrame("Frame",PANEL_NAME,G.UIParent)
root:SetSize(WIDTH,HEIGHT)
P.skin(root)
return root
end
function P.skin(root)
root:SetFrameStrata("FULLSCREEN_DIALOG")
root:SetFrameLevel(500)
root:SetClampedToScreen(true)
root:SetMovable(true)
root:EnableMouse(true)
root:RegisterForDrag("LeftButton")
root:SetScript("OnDragStart",function(self)self:StartMoving()end)
root:SetScript("OnDragStop",function(self)
self:StopMovingOrSizing()
P.savePosition()
end)
local background=root:CreateTexture(nil,"BACKGROUND")
background:SetColorTexture(0.055,0.025,0.100,0.950)
background:SetAllPoints(root)
border(root,1,0.520,0.240,0.860,0.450)
border(root,1,0.000,0.000,0.000,0.600)
end
function P.savePosition()
local s=state()
if not s.frame then return end
local frame=s.frame
local left,top=frame:GetLeft(),frame:GetTop()
local screenWidth,screenHeight=G.UIParent:GetWidth(),G.UIParent:GetHeight()
if left and top and screenWidth and screenHeight then
local config=M.state.cfg
config.px=left+frame:GetWidth()*0.5-screenWidth*0.5
config.py=top-frame:GetHeight()*0.5-screenHeight*0.5
config.hasPos=true
if M.saveConfig then M.saveConfig()end
end
end
function P.refresh()
local s=state()
if not s.frame or not s.frame:IsShown()then return end
local config=M.state.cfg
s.receive:SetText("接收："..M.protocol.status())
local target="无"
if G.UnitExists("target")then
local name=M.util.unitLabel("target")or"未知"
target=name..(G.UnitIsPlayer("target")and"（玩家）"or"（非玩家）")
end
s.target:SetText("目标："..target)
local status
if M.display.isActive()then
local remaining=M.display.remaining()
status=remaining>0 and("运行中，剩余 "..math.floor(remaining+0.5).." 秒")or"运行中（直到关闭）"
else
status="未开启"
end
s.status:SetText("状态："..status.." · "..M.display.status())
s.intensity:SetText(INTENSITIES[config.intensity]or"中")
local duration=config.duration or 0
s.duration:SetText(duration<=0 and"直到关闭"or(tostring(duration).." 秒"))
s.count:SetText(tostring(config.count or 4))
s.mode:SetText((config.mode or 1)==1 and"真实模型"or"自绘")
local pack=M.scene and M.scene.pack(config.pack or 1)
s.pack:SetText(pack and pack.name or"—")
end
function P.change(key,direction)
local config=M.state.cfg
if key=="intensity"then
config.intensity=((config.intensity or 2)-1+direction)%3+1
elseif key=="count"then
config.count=M.util.integer((config.count or 4)+direction,4,2,6)
elseif key=="duration"then
local index=durationIndex(config)
index=(index-1+direction)%#DURATIONS+1
config.duration=DURATIONS[index]
elseif key=="mode"then
config.mode=(direction>0)and 1 or 0
elseif key=="pack"then
local count=M.scene and#M.scene.PACKS or 1
config.pack=((config.pack or 1)-1+direction)%count+1
end
if M.saveConfig then M.saveConfig()end
M.display.sync(config)
P.refresh()
end
function P.open()
if not G.UIParent then return nil end
local s=state()
if not s.frame then
s.frame=create()
local frame=s.frame
label(frame,"虚空触手滤镜","GameFontNormal",16,-12)
label(frame,"默许宝石风格 · 屏幕滤镜","GameFontNormalSmall",16,-31,nil,{0.62,0.48,0.82})
closeButton(frame)
s.receive=label(frame,"接收：未待命","GameFontNormalSmall",16,-54,318)
s.target=label(frame,"目标：无","GameFontNormalSmall",16,-72,318)
s.status=label(frame,"状态：未开启","GameFontNormalSmall",16,-90,318,{0.72,0.62,0.92})
local divider=frame:CreateTexture(nil,"ARTWORK")
divider:SetColorTexture(0.42,0.20,0.72,0.45)
divider:SetPoint("TOPLEFT",frame,"TOPLEFT",16,-110)
divider:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-16,-110)
divider:SetHeight(1)
button(frame,"本机开启",16,-126,152,function()
M.display.start(M.state.cfg,"panel")
M.util.say("已在本机开启："..M.util.describe(M.state.cfg))
P.refresh()
end)
button(frame,"本机停止",176,-126,152,function()
M.display.stop()
P.refresh()
end)
button(frame,"对目标开启",16,-158,152,function()
local ok,reason=M.protocol.send("on",M.state.cfg)
M.util.say(reason or(ok and"已发送"or"发送失败"))
P.refresh()
end)
button(frame,"对目标停止",176,-158,152,function()
local ok,reason=M.protocol.send("off",M.state.cfg)
M.util.say(reason or(ok and"已发送"or"发送失败"))
P.refresh()
end)
label(frame,"参数","GameFontNormal",16,-200,nil,{0.72,0.62,0.92})
local rows={
{key="intensity",text="强度",y=-222},
{key="duration",text="时长",y=-250},
{key="count",text="触手",y=-278},
{key="mode",text="显示",y=-306},
{key="pack",text="模型组",y=-334},
}
for index=1,#rows do
local row=rows[index]
label(frame,row.text,"GameFontNormalSmall",16,row.y+4,80,{0.80,0.74,0.94})
button(frame,"<",116,row.y,24,function()P.change(row.key,-1)end)
local value=frame:CreateFontString(nil,"ARTWORK")
applyFont(value,"GameFontNormalSmall")
value:SetPoint("TOPLEFT",frame,"TOPLEFT",150,row.y+4)
value:SetWidth(74)
value:SetJustifyH("CENTER")
button(frame,">",230,row.y,24,function()P.change(row.key,1)end)
s[row.key]=value
end
button(frame,"使用说明",16,-370,100,function()
if type(effect)=="function"then
G.pcall(effect,"document_show",M.state.args,M.ROOT.." help")
end
end)
button(frame,"重置参数",176,-370,100,function()
if M.resetConfig then M.resetConfig()end
P.refresh()
end)
label(frame,"默认使用真实触手模型；模型不加载时自动回退自绘，也可用“显示”切换。时长可选“直到关闭”。选中玩家后点“对目标开启”，对方需在本次登录内使用过本道具（已待命）。剧本可用“发送信号”：ID 填 TTFL，值填 v1 on i=2 d=0 n=4 k=0 m=1 g=1。","GameFontNormalSmall",16,-402,316,{0.62,0.58,0.72})
local tick=0
frame:SetScript("OnUpdate",function(_,elapsed)
tick=tick+(elapsed or 0)
if tick>0.25 then
tick=0
P.refresh()
M.protocol.tick()
end
end)
if G.UISpecialFrames then
local listed=false
for index=1,#G.UISpecialFrames do
if G.UISpecialFrames[index]==PANEL_NAME then listed=true end
end
if not listed then table.insert(G.UISpecialFrames,PANEL_NAME)end
end
end
local frame=s.frame
local config=M.state.cfg
frame:ClearAllPoints()
if config.hasPos then
frame:SetPoint("CENTER",G.UIParent,"CENTER",config.px or 0,config.py or 0)
else
frame:SetPoint("CENTER",G.UIParent,"CENTER",math.min(380,(G.UIParent:GetWidth()or 1200)*0.28),0)
end
frame:Show()
P.refresh()
return frame
end
function P.close()
local s=state()
if s.frame then s.frame:Hide()end
end
function P.toggle()
local s=state()
if s.frame and s.frame:IsShown()then
P.close()
else
P.open()
end
end
end
end)();if type(install)~="function"then G.error("module panel must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local P={}
M.protocol=P
local PREFIX="TTFL"
local SIGNAL="TTFL"
local MIN_INTERVAL=1.5
local function state()
local root=M.state
root.protocol=root.protocol or{}
return root.protocol
end
function P.apply(action,config,origin)
if action=="off"then
M.display.stop()
return
end
if action=="ping"then
return
end
M.display.start(config,origin)
end
function P.receive(text,sender,viaSignal)
local action,config=M.util.parsePayload(text)
if not action then return false,"bad_payload"end
local s=state()
local now=M.util.now()
if action~="off"and now-(s.lastApply or-100)<MIN_INTERVAL then return false,"rate_limited"end
s.lastApply=now
s.lastSender=sender
s.lastSignal=viaSignal
if action=="on"and M.state.cfg then
local current=M.state.cfg
current.intensity=config.intensity
current.duration=config.duration
current.count=config.count
current.kit=config.kit
current.mode=config.mode
current.pack=config.pack
end
P.apply(action,config,sender or"remote")
if M.panel and M.panel.refresh then G.pcall(M.panel.refresh)end
return true
end
function P.arm()
local s=state()
if s.armed then return true end
local signalOK=G.pcall(function()
G.TRP3_API.RegisterCallback(G.TRP3_Extended,"TRP3_SIGNAL",function(id,value,sender)
if type(id)~="string"or string.upper(id)~=SIGNAL then return end
if type(value)~="string"then return end
P.receive(value,sender or"?",true)
end)
end)
local communications=G.AddOn_TotalRP3 and G.AddOn_TotalRP3.Communications
local prefixOK=false
if communications and communications.registerSubSystemPrefix then
prefixOK=G.pcall(function()
communications.registerSubSystemPrefix(PREFIX,function(message,sender)
if type(message)~="table"then return end
if message.k=="cmd"and type(message.p)=="string"then
local applied=P.receive(message.p,sender or"?",false)
if applied and sender and sender~=M.util.playerID()and communications.sendObject then
G.pcall(communications.sendObject,PREFIX,{k="ack",p=message.p},sender)
end
elseif message.k=="ack"then
local pending=s.pending
if pending and(not pending.id or pending.id==sender)then
s.pending=nil
M.util.say("目标已响应，滤镜信号已送达。")
end
end
end)
end)
end
s.armed=signalOK or prefixOK
s.signal=signalOK
s.prefix=prefixOK
return s.armed
end
function P.status()
local s=state()
if not s.armed then return"未待命"end
local parts={}
if s.signal then parts[#parts+1]="TRP3 信号"end
if s.prefix then parts[#parts+1]="直连通道"end
return"已待命（"..table.concat(parts," + ").."，本次登录有效）"
end
function P.send(action,config)
local target="target"
local exists,isPlayer=G.UnitExists(target),G.UnitIsPlayer(target)
if not exists then return false,"请先选中一个玩家"end
if not isPlayer then return false,"目标不是玩家"end
local id
G.pcall(function()
id=G.TRP3_API.utils.str.getUnitID(target)
end)
local payload=M.util.payload(config,action)
if G.UnitIsUnit("player",target)then
P.receive(payload,id or M.util.playerID()or"self",false)
return true,"已在本机应用"
end
local delivered=false
local communications=G.AddOn_TotalRP3 and G.AddOn_TotalRP3.Communications
if communications and communications.sendObject and id then
local ok=G.pcall(communications.sendObject,PREFIX,{k="cmd",p=payload},id)
delivered=ok and true or delivered
end
local signalled=G.pcall(G.TRP3_API.extended.sendSignal,SIGNAL,payload)
if not delivered and not signalled then return false,"发送失败"end
state().pending={id=id,at=M.util.now(),action=action}
return true,"已发送，等待目标响应…"
end
function P.tick()
local s=state()
local pending=s.pending
if pending and M.util.now()-(pending.at or 0)>2.5 then
s.pending=nil
M.util.say("未收到目标回应：对方可能未待命（需在本次登录内使用过本道具），或不在插件消息范围内。")
end
end
end
end)();if type(install)~="function"then G.error("module protocol must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local S={}
M.scene=S
local FOV=1.05
local DISTANCE=9.0
local RING_SIZE=2.0
local LOAD_TIMEOUT=4.0
local PACKS={
{key="nzoth-mental",name="N'Zoth 巨触手",ring=true,models={3197070}},
{key="void-grasp",name="虚空之握",models={2972530,2972526}},
{key="kultiras",name="库尔提拉斯血肉触手",models={2005304,2005308,2005319}},
{key="blackempire",name="黑帝国触手",models={3189616,2981916,2997792}},
{key="nzoth-worm",name="恩佐斯触须",models={3071318,1689811}},
{key="oldgod",name="上古之神触手",models={531316,402659,463997}},
}
S.PACKS=PACKS
local SLOTS={
{side=-0.85,height=-0.55},
{side=0.85,height=-0.55},
{side=0.00,height=-0.95},
{side=-0.45,height=-0.95},
{side=0.45,height=-0.95},
{side=0.00,height=-0.60},
}
local function state()
local root=M.state
root.scene=root.scene or{}
local s=root.scene
s.actors=s.actors or{}
s.pool=s.pool or{}
return s
end
local function now()
return M.util.now()
end
local function screenSize()
local width,height=1920,1080
local ok,measuredWidth,measuredHeight=G.pcall(function()
return G.UIParent:GetWidth(),G.UIParent:GetHeight()
end)
if ok and type(measuredWidth)=="number"and measuredWidth>200 and type(measuredHeight)=="number"and measuredHeight>200 then
width,height=measuredWidth,measuredHeight
end
return width,height
end
function S.pack(index)
return PACKS[index]or PACKS[1]
end
function S.signature(config)
local pack=PACKS[config.pack or 1]or PACKS[1]
return table.concat({config.pack or 1,config.count or 4,pack.ring and 1 or 0},":")
end
local function ensureScene()
local s=state()
if s.root then return s.root,s.scene end
if s.unsupported then return nil end
local root=G.CreateFrame("Frame",nil,G.UIParent)
G.pcall(root.SetFrameStrata,root,"FULLSCREEN_DIALOG")
G.pcall(root.SetFrameLevel,root,90)
root:SetAllPoints(G.UIParent)
root:EnableMouse(false)
root:SetAlpha(0)
root:Hide()
local tint=root:CreateTexture(nil,"BACKGROUND")
tint:SetColorTexture(0.16,0.05,0.30,0.12)
tint:SetAllPoints(root)
s.tint=tint
local ok,scene=G.pcall(G.CreateFrame,"ModelScene",nil,root)
if not ok or not scene then
s.unsupported=true
return nil
end
scene:SetAllPoints(root)
scene:EnableMouse(false)
G.pcall(scene.SetFrameLevel,scene,91)
G.pcall(scene.SetClipsChildren,scene,true)
G.pcall(scene.SetAllowOverlappedModels,scene,true)
G.pcall(scene.ClearFog,scene)
G.pcall(scene.SetCameraPosition,scene,0,0,0)
G.pcall(scene.SetCameraOrientationByYawPitchRoll,scene,0,0,0)
G.pcall(scene.SetCameraFieldOfView,scene,FOV)
G.pcall(scene.SetCameraNearClip,scene,0.05)
G.pcall(scene.SetCameraFarClip,scene,200)
G.pcall(scene.SetLightVisible,scene,true)
G.pcall(scene.SetLightDirection,scene,-1,-0.7,-1)
G.pcall(scene.SetLightAmbientColor,scene,0.55,0.38,0.78)
G.pcall(scene.SetLightDiffuseColor,scene,0.30,0.18,0.45)
root:SetScript("OnUpdate",function(_,elapsed)
S.update(elapsed)
end)
s.root,s.scene=root,scene
return root,scene
end
local function readBox(actor)
local names={"GetActiveBoundingBox","GetMaxBoundingBox"}
for index=1,#names do
local method=names[index]
if type(actor[method])=="function"then
local ok,a1,a2,a3,a4,a5,a6=G.pcall(actor[method],actor)
local minx,miny,minz,maxx,maxy,maxz
if ok then
if type(a1)=="number"and type(a6)=="number"then
minx,miny,minz,maxx,maxy,maxz=a1,a2,a3,a4,a5,a6
elseif a1 and a2 then
local okv,x1,y1,z1,x2,y2,z2=G.pcall(function()
local function xyz(v)
if v.GetXYZ then return v:GetXYZ()end
return v.x,v.y,v.z
end
local x,y,z=xyz(a1)
local xx,yy,zz=xyz(a2)
return x,y,z,xx,yy,zz
end)
if okv then minx,miny,minz,maxx,maxy,maxz=x1,y1,z1,x2,y2,z2 end
end
end
if minx and maxx and maxx>=minx and maxy>=miny and maxz>=minz then
return{min={x=minx,y=miny,z=minz},max={x=maxx,y=maxy,z=maxz}}
end
end
end
return nil
end
local function readBasis(scene)
local function vec(name,fx,fy,fz)
if type(scene[name])=="function"then
local ok,x,y,z=G.pcall(scene[name],scene)
if ok and type(x)=="number"and type(y)=="number"and type(z)=="number"then
return{x=x,y=y,z=z}
end
end
return{x=fx,y=fy,z=fz}
end
return vec("GetCameraForward",1,0,0),
vec("GetCameraRight",0,-1,0),
vec("GetCameraUp",0,0,1)
end
function S.place(a,config)
local box=readBox(a.actor)
if not box then return false end
a.box=box
local ex=box.max.x-box.min.x
local ey=box.max.y-box.min.y
local ez=box.max.z-box.min.z
local longest=math.max(ex,ey,ez,0.001)
local st=state()
local size=M.util.clamp(config.scale or 1,0.5,2.5)
local yaw=0
if a.slot.ring then
local scale=RING_SIZE*size
G.pcall(a.actor.SetScale,a.actor,scale)
G.pcall(a.actor.SetPosition,a.actor,0,0,0)
yaw=math.rad(config.spin or 0)
G.pcall(a.actor.SetYaw,a.actor,yaw)
G.pcall(a.actor.SetPitch,a.actor,0)
G.pcall(a.actor.SetRoll,a.actor,0)
else
local halfHeight=DISTANCE*math.tan(FOV*0.5)
local aspect=(st.width or 16)/(st.height or 9)
local halfWidth=halfHeight*aspect
local spin=math.rad(config.spin or 0)
local cs,sn=math.cos(spin),math.sin(spin)
local side=a.slot.side*cs-a.slot.height*sn
local height=a.slot.side*sn+a.slot.height*cs
local offsetSide=side*halfWidth
local offsetHeight=height*halfHeight
local f,r,u=st.forward,st.right,st.up
local wx=f.x*DISTANCE+r.x*offsetSide+u.x*offsetHeight
local wy=f.y*DISTANCE+r.y*offsetSide+u.y*offsetHeight
local wz=f.z*DISTANCE+r.z*offsetSide+u.z*offsetHeight
local scale=(1.75*2*halfHeight*size)/longest
G.pcall(a.actor.SetScale,a.actor,scale)
G.pcall(a.actor.SetPosition,a.actor,wx,wy,wz)
G.pcall(a.actor.SetYaw,a.actor,0)
G.pcall(a.actor.SetPitch,a.actor,0)
G.pcall(a.actor.SetRoll,a.actor,0)
end
G.pcall(a.actor.SetAnimation,a.actor,0,0,1,0)
a.baseYaw=yaw
local intensity=M.util.integer(config.intensity,2,1,3)
a.baseAlpha=math.min(1,math.max(0.2,0.72+0.08*intensity))
G.pcall(a.actor.SetAlpha,a.actor,a.baseAlpha*0.6)
return true
end
function S.apply(config)
local s=state()
for index=1,#s.actors do
local a=s.actors[index]
if a.loaded then S.place(a,config)end
end
end
function S.build(config)
local root,scene=ensureScene()
if not root then return false,"no_scene"end
local s=state()
s.width,s.height=screenSize()
s.forward,s.right,s.up=readBasis(scene)
local pack=PACKS[config.pack or 1]or PACKS[1]
local count=M.util.integer(config.count,4,2,6)
local slots={}
if pack.ring then
slots[1]={ring=true,side=0,height=0}
else
for index=1,count do
slots[index]=SLOTS[((index-1)%#SLOTS)+1]
end
end
s.actors={}
s.ready=0
s.failed=false
s.pack=config.pack or 1
for index=1,#slots do
local slot=slots[index]
local modelID=pack.models[((index-1)%#pack.models)+1]
local actor=s.pool[index]
if not actor then
local ok,created=G.pcall(scene.CreateActor,scene,"TTFLActor"..index,"ModelSceneActorTemplate")
if ok and created then
actor=created
s.pool[index]=actor
end
end
if actor then
G.pcall(actor.SetUseCenterForOrigin,actor,false,false,false)
G.pcall(actor.SetAutoDress,actor,false)
G.pcall(actor.SetAlpha,actor,0.01)
G.pcall(actor.Show,actor)
G.pcall(actor.SetModelByFileID,actor,modelID)
s.actors[#s.actors+1]={
actor=actor,slot=slot,id=modelID,index=index,
requestedAt=now(),phase=index*0.9,loaded=false,failed=false,
}
end
end
for index=#slots+1,#s.pool do
local actor=s.pool[index]
if actor then G.pcall(actor.Hide,actor)end
end
s.built=true
s.signature=S.signature(config)
s.firstLoadAt=now()
s.poll=0
return#s.actors>0,"no_actors"
end
function S.start(config,origin)
local root=ensureScene()
if not root then return false,"no_scene"end
local s=state()
if not s.built or s.signature~=S.signature(config)then
local ok,why=S.build(config)
if not ok then return false,why end
else
for index=1,#s.actors do
local a=s.actors[index]
if a.failed then
a.failed,a.requestedAt=false,now()
G.pcall(a.actor.SetModelByFileID,a.actor,a.id)
G.pcall(a.actor.SetAlpha,a.actor,0.01)
end
end
end
s.failed=false
s.firstLoadAt=now()
s.poll=0
s.root:Show()
if s.tint then
s.tint:SetColorTexture(0.16,0.05,0.30,0.06+0.03*M.util.integer(config.intensity,2,1,3))
end
G.pcall(s.scene.SetPaused,s.scene,false,false)
s.active=true
s.target=1
if(s.alpha or 0)<=0 then s.alpha=0 end
s.remaining=(config.duration or 0)>0 and config.duration or 0
s.origin=origin or"local"
s.clock=s.clock or 0
S.apply(config)
return true
end
function S.stop(immediate)
local s=state()
if not s.root then return end
s.remaining=0
s.target=0
if immediate then
s.alpha=0
s.active=false
s.root:SetAlpha(0)
s.root:Hide()
end
end
function S.isActive()
local s=state()
return s.active==true and(s.target or 0)>0
end
function S.remaining()
local s=state()
return s.remaining or 0
end
function S.readyCount()
local s=state()
return s.ready or 0,#s.actors
end
function S.status()
local s=state()
if s.unsupported then return"模型：客户端不支持 ModelScene"end
if s.failed then return"模型：加载失败，已回退自绘"end
if not s.built then return"模型：未启动"end
local pack=S.pack(s.pack or 1)
return"模型："..pack.name.."（"..tostring(s.ready or 0).."/"..tostring(#s.actors).." 已加载）"
end
local function poll(s,config)
local allFailed=#s.actors>0
for index=1,#s.actors do
local a=s.actors[index]
if not a.loaded and not a.failed then
local ok,loaded=G.pcall(a.actor.IsLoaded,a.actor)
local ready
if ok and type(loaded)=="boolean"then
ready=loaded
else
local okID,id=G.pcall(a.actor.GetModelFileID,a.actor)
ready=okID and type(id)=="number"and id>0
end
if ready then
a.loadedAt=a.loadedAt or now()
if S.place(a,config)then
a.loaded=true
s.ready=(s.ready or 0)+1
elseif now()-a.loadedAt>1.5 then
a.failed=true
end
elseif now()-(a.requestedAt or 0)>LOAD_TIMEOUT then
a.failed=true
end
end
if not a.failed then allFailed=false end
end
if allFailed and(s.ready or 0)==0 and not s.failed then
s.failed=true
if S.onFail then G.pcall(S.onFail)end
end
end
function S.update(dt)
local s=state()
if not s.root then return end
if not s.active and(s.alpha or 0)<=0.001 then return end
if type(dt)~="number"or dt~=dt then dt=0 end
if dt>0.1 then dt=0.1 elseif dt<0 then dt=0 end
local config=M.state.cfg or{}
s.clock=(s.clock or 0)+dt
if not s.failed and(s.ready or 0)<#s.actors then
s.poll=(s.poll or 0)+dt
if s.poll>=0.2 then
s.poll=0
poll(s,config)
end
end
if(s.remaining or 0)>0 then
s.remaining=s.remaining-dt
if s.remaining<=0 then
s.remaining=0
s.target=0
end
end
local target=s.target or 0
local alpha=s.alpha or 0
local speed=target>alpha and 1.15 or 0.72
local step=speed*dt
local delta=target-alpha
if math.abs(delta)<=step then
alpha=target
else
alpha=alpha+(delta>0 and step or-step)
end
s.alpha=alpha
s.root:SetAlpha(alpha)
if alpha<=0.001 and target==0 then
s.active=false
s.root:Hide()
return
end
local clock=s.clock
local breath=0.86+0.14*math.sin(clock*1.25)
for index=1,#s.actors do
local a=s.actors[index]
if a.loaded then
G.pcall(a.actor.SetAlpha,a.actor,(a.baseAlpha or 0.9)*breath*(0.85+0.15*math.sin(clock*0.8+a.phase)))
G.pcall(a.actor.SetYaw,a.actor,(a.baseYaw or 0)+0.05*math.sin(clock*0.45+a.phase))
end
end
end
end
end)();if type(install)~="function"then G.error("module scene must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local U={}
M.util=U
local CHAT_PREFIX="|cffb14bff[触手滤镜]|r "
function U.say(message)
local text=CHAT_PREFIX..tostring(message)
local ok=G.pcall(function()
local frame=G.DEFAULT_CHAT_FRAME
if frame and frame.AddMessage then
frame:AddMessage(text)
elseif G.print then
G.print(text)
end
end)
return ok
end
function U.now()
local ok,value=G.pcall(G.GetTime)
if ok and type(value)=="number"then
return value
end
return 0
end
function U.clamp(value,low,high)
if value<low then return low end
if value>high then return high end
return value
end
function U.integer(value,fallback,low,high)
local number=tonumber(value)
if not number or number~=number then return fallback end
number=U.clamp(math.floor(number+0.5),low,high)
return number
end
function U.playerID()
local ok,value=G.pcall(function()
return G.TRP3_API.globals.player_id
end)
if ok and type(value)=="string"then return value end
return nil
end
function U.unitLabel(unit)
local ok,name=G.pcall(G.UnitName,unit)
if ok and type(name)=="string"and name~=""then return name end
return nil
end
local DEFAULT={
intensity=2,
duration=0,
count=4,
kit=0,
original=0,
mode=1,
pack=1,
scale=1,
spin=0,
px=0,
py=0,
hasPos=false,
}
function U.defaultConfig()
local config={}
for key,value in pairs(DEFAULT)do config[key]=value end
return config
end
function U.encodeConfig(config)
return table.concat({
"v1",
"i="..tostring(config.intensity or DEFAULT.intensity),
"d="..tostring(config.duration or 0),
"n="..tostring(config.count or DEFAULT.count),
"k="..tostring(config.kit or 0),
"o="..tostring(config.original or 0),
"m="..tostring(config.mode or 1),
"g="..tostring(config.pack or 1),
"s="..tostring(math.floor((config.scale or 1)*100+0.5)),
"r="..tostring(math.floor((config.spin or 0)+0.5)),
"px="..tostring(math.floor((config.px or 0)+0.5)),
"py="..tostring(math.floor((config.py or 0)+0.5)),
},";")
end
local function applyPair(config,key,value)
local number=tonumber(value)
if not number then return end
if key=="i"then
config.intensity=U.integer(number,2,1,3)
elseif key=="d"then
config.duration=(number<=0)and 0 or U.integer(number,20,1,120)
elseif key=="n"then
config.count=U.integer(number,4,2,6)
elseif key=="k"then
config.kit=U.integer(number,0,0,9999999)
elseif key=="o"then
config.original=(number==1)and 1 or 0
elseif key=="m"then
config.mode=(number==0)and 0 or 1
elseif key=="g"then
config.pack=U.integer(number,1,1,9)
elseif key=="s"then
config.scale=U.clamp(number/100,0.5,2.5)
elseif key=="r"then
config.spin=U.clamp(number,-180,180)
elseif key=="px"then
config.px=number
config.hasPos=true
elseif key=="py"then
config.py=number
config.hasPos=true
end
end
function U.decodeConfig(text,base)
local config=base or U.defaultConfig()
if type(text)~="string"then return config end
for token in string.gmatch(text,"[^;]+")do
local key,value=string.match(token,"^(%a+)=(%-?%d+)$")
if key then applyPair(config,key,value)end
end
return config
end
function U.payload(config,action)
return table.concat({
"v1 "..tostring(action),
"i="..tostring(config.intensity),
"d="..tostring(config.duration),
"n="..tostring(config.count),
"k="..tostring(config.kit),
"m="..tostring(config.mode or 1),
"g="..tostring(config.pack or 1),
}," ")
end
function U.parsePayload(text)
if type(text)~="string"then return nil end
local tokens={}
for token in string.gmatch(text,"%S+")do tokens[#tokens+1]=token end
if#tokens<1 then return nil end
if tokens[1]=="v1"then table.remove(tokens,1)end
local action=tokens[1]
if action~="on"and action~="off"and action~="ping"then return nil end
local config=U.defaultConfig()
for index=2,#tokens do
local key,value=string.match(tokens[index],"^(%a+)=(%-?%d+)$")
if key then applyPair(config,key,value)end
end
return action,config
end
function U.describe(config)
local intensity=({"弱","中","强"})[config.intensity]or"中"
local duration=(config.duration or 0)<=0 and"直到关闭"or(tostring(config.duration).." 秒")
local mode=(config.mode or 1)==1 and"真实模型"or"自绘"
return string.format("%s / 强度 %s / 时长 %s / 触手 %d",mode,intensity,duration,config.count or 4)
end
end
end)();if type(install)~="function"then G.error("module util must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local function say(message)M.util.say(message)end
M.display={}
function M.display.start(config,origin)
if(config.mode or 1)==1 and M.scene then
M.filter.stop(true)
local ok=M.scene.start(config,origin)
if ok then return true,"model"end
end
if M.scene then M.scene.stop(true)end
M.filter.start(config,origin)
return true,"drawn"
end
function M.display.stop(immediate)
if M.scene then M.scene.stop(immediate)end
M.filter.stop(immediate)
end
function M.display.isActive()
if M.scene and M.scene.isActive()then return true end
return M.filter.isActive()
end
function M.display.remaining()
if M.scene and M.scene.isActive()then return M.scene.remaining()end
return M.filter.remaining()
end
function M.display.sync(config)
if not M.display.isActive()then return end
local modelActive=M.scene and M.scene.isActive()
if(config.mode or 1)==1 then
if not modelActive then
M.filter.stop(true)
M.scene.start(config,"panel")
elseif M.state.scene and M.state.scene.signature~=M.scene.signature(config)then
M.scene.start(config,"panel")
else
M.scene.apply(config)
end
else
if modelActive then M.scene.stop(true)end
M.filter.start(config,"panel")
end
end
function M.display.status()
if(M.state.cfg.mode or 1)==1 then
return M.scene.status()
end
return"自绘"
end
function M.saveConfig()
local args=M.state.args
if not args or type(setVar)~="function"then return end
local text=M.util.encodeConfig(M.state.cfg)
if text==M.state.saved then return end
M.state.saved=text
G.pcall(setVar,args,"o","TTFL_CFG",text)
end
function M.resetConfig()
local defaults=M.util.defaultConfig()
local config=M.state.cfg
for key in pairs(config)do config[key]=nil end
for key,value in pairs(defaults)do config[key]=value end
M.saveConfig()
M.display.sync(config)
say("参数已重置："..M.util.describe(config))
end
local function loadConfig(args)
local text
if args and args.object and args.object.vars then text=args.object.vars.TTFL_CFG end
local config=M.util.defaultConfig()
if type(text)=="string"then M.util.decodeConfig(text,config)end
return config,text
end
local function status()
say("接收："..M.protocol.status())
say("参数："..M.util.describe(M.state.cfg))
say("显示："..M.display.status())
if M.display.isActive()then
local remaining=M.display.remaining()
say("本机状态：运行中"..(remaining>0 and("（剩余 "..math.floor(remaining+0.5).." 秒）")or"（直到关闭）"))
else
say("本机状态：未开启")
end
end
local function handleSlash(command)
local text=string.lower(command or"")
local word,rest=string.match(text,"^(%S*)%s*(.-)$")
local config=M.state.cfg
if word==""or word=="panel"then
M.panel.toggle()
elseif word=="on"then
M.display.start(config,"panel")
say("已开启："..M.util.describe(config))
elseif word=="off"then
M.display.stop()
say("已关闭本机滤镜。")
elseif word=="send"then
local ok,reason=M.protocol.send(rest=="off"and"off"or"on",config)
say(reason or(ok and"已发送"or"发送失败"))
elseif word=="stop"then
local ok,reason=M.protocol.send("off",config)
say(reason or(ok and"已发送"or"发送失败"))
elseif word=="mode"then
if rest=="drawn"or rest=="自绘"or rest=="0"then
config.mode=0
elseif rest=="model"or rest=="模型"or rest=="1"then
config.mode=1
else
config.mode=(config.mode or 1)==1 and 0 or 1
end
M.saveConfig()
M.display.sync(config)
say("显示模式："..((config.mode or 1)==1 and"真实模型"or"自绘"))
elseif word=="pack"then
local count=#M.scene.PACKS
local index=tonumber(rest)
if index then
config.pack=M.util.integer(index,1,1,count)
else
config.pack=((config.pack or 1)%count)+1
end
M.saveConfig()
M.display.sync(config)
say("模型组 "..tostring(config.pack).."："..M.scene.pack(config.pack).name)
elseif word=="size"then
config.scale=M.util.clamp(tonumber(rest)or 1,0.5,2.5)
M.saveConfig()
M.display.sync(config)
say(string.format("模型大小 ×%.2f",config.scale))
elseif word=="spin"then
config.spin=M.util.clamp(tonumber(rest)or 0,-180,180)
M.saveConfig()
M.display.sync(config)
say("模型额外旋转 "..tostring(math.floor(config.spin)).."°")
elseif word=="kit"then
config.kit=M.util.integer(rest,0,0,9999999)
M.saveConfig()
say("原版视觉 Kit ID = "..tostring(config.kit).."（0 表示不尝试）")
elseif word=="original"then
config.original=(rest=="on"or rest=="1")and 1 or 0
M.saveConfig()
say("原版视觉优先："..(config.original==1 and"开"or"关"))
elseif word=="reset"then
M.resetConfig()
elseif word=="status"then
status()
else
say("命令：/ttfl [面板|on|off|send|stop|mode model/drawn|pack <n>|size <x>|spin <deg>|kit <id>|original on/off|reset|status]")
end
end
local function installSlash()
if M.state.slash then return end
M.state.slash=true
G.SLASH_TRP3TENTACLEFILTER1="/ttfl"
G.SLASH_TRP3TENTACLEFILTER2="/tentaclefilter"
G.SlashCmdList=G.SlashCmdList or{}
G.SlashCmdList["TRP3TENTACLEFILTER"]=function(command)
G.pcall(handleSlash,command)
end
end
function M.teardown()
local st=M.state
if M.scene and M.scene.stop then M.scene.stop(true)end
if M.filter and M.filter.stop then M.filter.stop(true)end
if st.panel and st.panel.frame then st.panel.frame:Hide()end
if st.filter and st.filter.root then st.filter.root:Hide()end
if st.scene and st.scene.root then st.scene.root:Hide()end
st.panel,st.filter,st.scene=nil,nil,nil
end
function M.boot(args)
if type(args)~="table"then return end
local st=M.state
st.args=args
if st.build and st.build~=M.BUILD then M.teardown()end
st.build=M.BUILD
if not st.cfg then
local config,text=loadConfig(args)
st.cfg=config
st.saved=text
end
if args.classID and args.classID~=M.ROOT then
say("道具上下文不匹配（期望 "..M.ROOT.."，实际 "..tostring(args.classID).."）。")
return
end
if M.scene and not st.sceneHook then
st.sceneHook=true
M.scene.onFail=function()
M.util.say("真实模型加载失败，已回退自绘触手；可用 /ttfl pack 换一组模型。")
M.scene.stop(true)
M.filter.start(M.state.cfg,"fallback")
end
end
M.protocol.arm()
installSlash()
M.panel.open()
if not st.greeted then
st.greeted=true
say("控制台已打开。远程接收："..M.protocol.status())
say("默认使用游戏内真实触手模型（ModelScene）；模型不加载时自动回退自绘。时长可设为“直到关闭”。")
end
if not args.object then
say("当前不是背包使用上下文：请把道具添加到 TRP3 背包后右键使用。")
end
end
end
end)();if type(install)~="function"then G.error("entry must return a function")end;install(M,G)end
local ok,err=G.pcall(M.boot,args)
if not ok then effect("text",args,"[虚空触手滤镜] 启动失败："..G.tostring(err),1)end