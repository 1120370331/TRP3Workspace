local G=args._G
if type(G)~="table"then effect("text",args,"[风暴施法器] 未获得 GUI 能力：请从 TRP3 背包右键使用道具，并在安全提示里允许本道具的脚本与短宏。",1)return end
local M={}
M.ROOT="261120Cast01"
M.BUILD="c920382a831c31d7f53fb12034189f8928538397d217dc1f99bbf1889464553b"
M.state=G.TRP3_Item_261120Cast01
if type(M.state)~="table"then M.state={}G.TRP3_Item_261120Cast01=M.state end
do local install=(function()
return function(M,G)
local sin,cos,sqrt,pi=math.sin,math.cos,math.sqrt,math.pi
local max,min=math.max,math.min
local scene={}
M.scene=scene
function scene.isSecret(value)
return G.issecretvalue and G.issecretvalue(value)
end
function scene.finite(value)
return not scene.isSecret(value)and type(value)=="number"and value==value and math.abs(value)<math.huge
end
function scene.read(reader,...)
if type(reader)~="function"then return end
local ok,a,b,c,d=G.pcall(reader,...)
if ok and not(scene.isSecret(a)or scene.isSecret(b)or scene.isSecret(c)or scene.isSecret(d))then
return a,b,c,d
end
end
local read,finite=scene.read,scene.finite
function scene.zoom()
local zoom=read(G.GetCameraZoom)
if finite(zoom)and zoom>=0 then return zoom end
end
function scene.environment()
local zoom=scene.zoom()
local hour,minute=read(G.GetGameTime)
local worldLight=read(G.IsOutdoors)~=false and finite(hour)and finite(minute)
local daylight,warm,lightX,lightY=0.62,0,-0.65,-0.4
if worldLight then
local angle=(hour+minute/60-12)*pi/12
local elevation=cos(angle)
daylight=max(0,min(1,(elevation+0.14)/0.65))
warm=max(0,1-math.abs(elevation-0.1)*3)*0.18
lightX,lightY=sin(angle),-0.48
end
return{
zoom=zoom or 14,
ambient=0.52+0.18*daylight,
lightX=lightX,
lightY=lightY,
glowR=min(1,0.82+0.18*daylight+warm),
glowG=0.88+0.1*daylight,
glowB=1-warm,
}
end
function scene.targetDistance()
local squared,checked=read(G.UnitDistanceSquared,"target")
if checked==true and finite(squared)and squared>=0 then return sqrt(squared)end
end
function scene.waypoint(root)
local map,track,nav=G.C_Map,G.C_SuperTrack,G.C_Navigation
if not(map and track and nav and read(track.IsSuperTrackingUserWaypoint)==true)then return end
if read(nav.HasValidScreenPosition)~=true or read(nav.WasClampedToScreen)~=false then return end
local wp=read(map.GetUserWaypoint)
local region=read(nav.GetFrame)
if not(wp and finite(wp.uiMapID)and region)then return end
local position=wp.position
if scene.isSecret(position)or not position then return end
local mx,my=read(position.GetXY,position)
local x,y=read(region.GetCenter,region)
local rootScale=root:GetEffectiveScale()
local scale=read(region.GetEffectiveScale,region)or rootScale
local width,height=root:GetWidth(),root:GetHeight()
local left,bottom=root:GetLeft(),root:GetBottom()
if not(finite(mx)and finite(my)and finite(x)and finite(y)and finite(scale)and scale>0
and left and bottom and width>0 and height>0 and rootScale>0)then return end
scale=scale/rootScale
local u,v=(x*scale-left)/width,(y*scale-bottom)/height
if u<0 or u>1 or v<0 or v>1 then return end
local state=read(nav.GetTargetState)
local states=G.Enum and G.Enum.NavigationState
if states and state~=nil and(state==states.Invalid or state==states.Disabled)then return end
local distance=read(nav.GetDistance)
return{
map=wp.uiMapID,x=mx,y=my,u=u,v=v,position=position,
distance=finite(distance)and distance>=0 and distance or nil,
occluded=states and state==states.Occluded,
}
end
function scene.view(environment,v,distance,hud,occluded,cameraDepth,sinPitch)
local zoomScale=hud and 1 or 26/(12+environment.zoom)
local distanceScale=distance and 24/(11+distance)or(1.14-0.45*v)
local scale=cameraDepth and max(0.28,min(1.6,28/(8+cameraDepth)))
or(hud and 1 or max(0.38,min(1.48,zoomScale*distanceScale)))
local tilt=sinPitch and min(0.85,sinPitch)or(0.55-0.32*v)
return{
scale=scale,depth=290/sqrt(scale),sinTilt=tilt,cosTilt=sqrt(1-tilt*tilt),
environment=environment,visibility=occluded and 0.21 or 1,
}
end
function scene.project(view,x,y,z)
local forward=y*view.cosTilt-z*view.sinTilt
local scale=view.scale*view.depth/max(view.depth*0.32,view.depth+forward)
return x*scale,(y*view.sinTilt+z*view.cosTilt)*scale,scale
end
end
end)();if type(install)~="function"then G.error("module context must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local cos,sin,pi=math.cos,math.sin,math.pi
local max,min=math.max,math.min
local tau=2*pi
local sparkTexture="Interface\\Cooldown\\star4"
local project=M.scene.project
M.spells={
{name="风暴漩涡",kind="选点施法",icon="spell_nature_cyclone",color={0.42,0.87,1},duration=3.2},
{name="奥术印记",kind="对象施法",icon="spell_arcane_arcanetorrent",color={0.79,0.65,1},duration=2.4},
{name="晨曦光环",kind="范围施法",icon="spell_holy_holyprotection",color={1,0.79,0.39},duration=3.8},
}
local function canvas(parent,color)
local frame=G.CreateFrame("Frame",nil,parent)
frame:SetSize(1,1)
frame:Hide()
return{frame=frame,color=color,lines={},sparks={},lineCount=0,sparkCount=0}
end
local function stroke(c,x1,y1,x2,y2,width,alpha)
local index=c.lineCount+1
c.lineCount=index
local line=c.lines[index]
if not line then
line=c.frame:CreateLine(nil,"ARTWORK")
line:SetColorTexture(unpack(c.color))
c.lines[index]=line
end
line:SetStartPoint("CENTER",c.frame,x1,y1)
line:SetEndPoint("CENTER",c.frame,x2,y2)
line:SetThickness(width)
line:SetAlpha(alpha)
line:Show()
end
local function ring(c,rx,ry,angle,segments,coverage,width,alpha)
local step=tau/segments
for i=0,segments-1 do
local a=angle+i*step
local b=a+step*coverage
stroke(c,rx*cos(a),ry*sin(a),rx*cos(b),ry*sin(b),width,alpha)
end
end
local function spark(c,x,y,size,alpha)
local index=c.sparkCount+1
c.sparkCount=index
local texture=c.sparks[index]
if not texture then
texture=c.frame:CreateTexture(nil,"OVERLAY")
texture:SetTexture(sparkTexture)
texture:SetBlendMode("ADD")
texture:SetVertexColor(unpack(c.color))
c.sparks[index]=texture
end
texture:ClearAllPoints()
texture:SetPoint("CENTER",c.frame,"CENTER",x,y)
texture:SetSize(size,size)
texture:SetAlpha(alpha)
texture:Show()
end
local function lit(view,nx,ny)
local env=view.environment
local diffuse=max(0,nx*env.lightX+ny*env.lightY)
local facing=0.78-0.22*ny
return min(1,(env.ambient+0.56*diffuse)*facing)
end
local function groundRing(c,view,radius,angle,segments,coverage,width,alpha)
local step=tau/segments
for i=0,segments-1 do
local a=angle+i*step
local b=a+step*coverage
local nx,ny=cos(a),sin(a)
local x1,y1,scale=project(view,radius*nx,radius*ny,0)
local x2,y2=project(view,radius*cos(b),radius*sin(b),0)
stroke(c,x1,y1,x2,y2,max(0.8,width*scale),alpha*lit(view,nx,ny))
end
end
local function worldSpark(c,view,x,y,z,size,alpha)
local sx,sy,scale=project(view,x,y,z)
spark(c,sx,sy,size*scale,alpha)
end
local function softTexture(c,blur,blend,sublevel)
local texture=c[blur]
if not texture then
texture=c.frame:CreateTexture(nil,"BACKGROUND",nil,sublevel)
texture:SetTexture(sparkTexture)
texture:SetBlendMode(blend)
c[blur]=texture
end
return texture
end
local function groundLight(c,view,size,intensity)
local env=view.environment
local x,y,scale=project(view,-env.lightX*size*0.22,-env.lightY*size*0.22,0)
local shadow=softTexture(c,"shadow","BLEND",-1)
shadow:ClearAllPoints()
shadow:SetPoint("CENTER",c.frame,"CENTER",x,y)
shadow:SetSize(size*1.42*scale,size*1.42*scale*view.sinTilt)
shadow:SetVertexColor(0.025,0.025,0.045)
shadow:SetAlpha(intensity*0.36)
local glow=softTexture(c,"glow","ADD",0)
glow:SetPoint("CENTER",c.frame,"CENTER",0,0)
glow:SetSize(size*view.scale,size*view.scale*view.sinTilt)
glow:SetVertexColor(c.color[1]*env.glowR,c.color[2]*env.glowG,c.color[3]*env.glowB)
glow:SetAlpha(intensity*0.55)
end
local function storm(c,age,progress,view)
local growth=min(1,age*4)
groundLight(c,view,146+30*progress,0.68+0.17*sin(age*10))
groundRing(c,view,51+36*progress,age*1.2,28,0.84,2,0.95)
for arm=0,2 do
local phase=arm*tau/3+7*age
local x1,y1=project(view,18*cos(phase),18*sin(phase),0)
for i=1,16 do
local height=i/16
local radius=18+49*height
local angle=phase-9*height
local nx,ny=cos(angle),sin(angle)
local x2,y2,scale=project(view,radius*nx,radius*ny,height*110*growth)
stroke(c,x1,y1,x2,y2,max(0.85,(1.2+1.8*height)*scale),lit(view,nx,ny))
x1,y1=x2,y2
end
end
for i=1,13 do
local height=(i/13+age*0.89)%1
local angle=i*2.4+age*7
local radius=24+55*height
local nx,ny=cos(angle),sin(angle)
worldSpark(c,view,radius*nx,radius*ny,height*111*growth,14,(1-height)*lit(view,nx,ny))
end
worldSpark(c,view,0,0,14,56,0.56+0.15*sin(age*14))
end
local function seal(c,age,progress,view)
local radius=(35+14*progress)*view.scale
ring(c,radius,radius,age*1.1,24,0.78,2,0.83)
ring(c,radius*0.58,radius*0.58,pi/2-age,4,1,2,0.74)
for i=0,3 do
local angle=i*pi/2+age*1.1
local x,y=cos(angle),sin(angle)
stroke(c,radius*x,radius*y,(radius+7)*x,(radius+7)*y,2,0.95)
spark(c,radius*x,radius*y,20*view.scale,0.45+lit(view,x,-y)*0.5)
end
spark(c,0,0,(32+42*max(0,1-age*3))*view.scale,0.65)
end
local function aura(c,age,_,view)
groundLight(c,view,205,0.57+0.13*sin(age*5))
for i=0,2 do
local phase=age*0.68-i*0.34
if phase>0 then
phase=phase%1
local radius=26+139*phase
groundRing(c,view,radius,i*pi/24,24,0.92,1.5+2*(1-phase),sin(pi*phase))
end
end
for i=1,12 do
local phase=(i/12+age*0.6)%1
local angle=i*2.4+age*0.38
local radius=36+phase*108
local nx,ny=cos(angle),sin(angle)
worldSpark(c,view,radius*nx,radius*ny,25*phase,17,sin(pi*phase)*lit(view,nx,ny))
end
worldSpark(c,view,0,0,6,46,0.34+0.16*sin(age*6))
end
local drawSpell={storm,seal,aura}
function M.newEffects(parent)
local casts={}
local effects={}
function effects.prepare(index)
local c=casts[index]
if not c then
c=canvas(parent,M.spells[index].color)
casts[index]=c
end
return c.frame
end
local function draw(index,c,view)
local duration=M.spells[index].duration
local oldLines,oldSparks=c.lineCount,c.sparkCount
c.lineCount,c.sparkCount=0,0
c.frame:SetAlpha(min(1,c.age*9+0.25,(duration-c.age)/0.56)*view.visibility)
drawSpell[index](c,c.age,c.age/duration,view)
for i=c.lineCount+1,oldLines do c.lines[i]:Hide()end
for i=c.sparkCount+1,oldSparks do c.sparks[i]:Hide()end
end
local function update(index,c,viewFor)
local view=viewFor(index,c.frame)
if view then
draw(index,c,view)
c.frame:Show()
else
c.frame:Hide()
end
end
function effects.start(index,viewFor)
local c=casts[index]
c.age=0
update(index,c,viewFor)
end
function effects.stop(index)
local c=casts[index]
if c then
c.age=nil
c.frame:Hide()
c.frame:ClearAllPoints()
end
end
function effects.activeFrame(index)
local c=casts[index]
return c and c.age and c.frame
end
function effects.step(elapsed,render,viewFor)
local active=false
for index,c in pairs(casts)do
if c.age then
c.age=c.age+elapsed
if c.age>=M.spells[index].duration then
effects.stop(index)
else
active=true
if render then update(index,c,viewFor)end
end
end
end
return active
end
return effects
end
function M.createReticle(parent)
local c=canvas(parent,M.spells[1].color)
ring(c,55,24,0,24,0.67,1.6,0.85)
stroke(c,-8,0,8,0,1.5,1)
stroke(c,0,-6,0,6,1.5,1)
for side=-1,1,2 do
stroke(c,side*46,0,side*61,0,2,1)
stroke(c,0,side*18,0,side*29,2,1)
end
return c.frame
end
end
end)();if type(install)~="function"then G.error("module effects must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local sin,cos,sqrt=math.sin,math.cos,math.sqrt
local asin,atan2,pi=math.asin,math.atan2,math.pi
local abs,max=math.abs,math.max
local scene=M.scene
local ground={}
M.ground=ground
local pivotHeight=1.65
local defaultPitch=0.36
local halfVerticalFOV=math.tan(pi/8)
local maxPlacementDistance=65
local function wrap(angle)
return(angle+pi)%(2*pi)-pi
end
local function markerWorld(nav)
local map=G.C_Map
if not nav or nav.occluded or not map or type(map.GetWorldPosFromMapPos)~="function"then return end
local id,pos=scene.read(map.GetWorldPosFromMapPos,nav.map,nav.position)
if not scene.finite(id)or not pos then return end
local n,w=scene.read(pos.GetXY,pos)
if scene.finite(n)and scene.finite(w)then return id,n,w end
end
local function calibrate(camera,nav,markerN,markerW)
local dn,dw=markerN-camera.n,markerW-camera.w
local horizontalSquared=dn*dn+dw*dw
if horizontalSquared<8*8 or horizontalSquared>100*100 then return end
local rx=(2*nav.u-1)*camera.halfWidth
local ry=(2*nav.v-1)*camera.halfHeight
local raySquared=1+rx*rx+ry*ry
local dz=-pivotHeight
local zoom=camera.zoom
local disc=zoom*zoom-raySquared*(zoom*zoom-horizontalSquared-dz*dz)
if disc<0 then return end
local bearing=atan2(dw,dn)
local spread=sqrt(disc)
local bestError,bestYaw,bestPitch=math.huge
for sign=-1,1,2 do
local t=(zoom+sign*spread)/raySquared
if t>1 then
local f,up=t-zoom,t*ry
local r=sqrt(f*f+up*up)
if r>abs(dz)then
local zAngle=asin(dz/r)
for side=1,2 do
local rollFreeAngle=side==1 and zAngle or pi-zAngle
local pitch=wrap(atan2(up,f)-rollFreeAngle)
if pitch>-1.15 and pitch<1.45 then
local ahead=f*cos(pitch)+up*sin(pitch)
local yaw=wrap(bearing+atan2(t*rx,ahead))
local error=abs(wrap(yaw-camera.yaw))+0.65*abs(pitch-camera.pitch)
if error<bestError then bestError,bestYaw,bestPitch=error,yaw,pitch end
end
end
end
end
end
return bestYaw,bestPitch
end
function ground.camera(root,previous,navigation)
local n,w,z,map=scene.read(G.UnitPosition,"player")
local facing=scene.read(G.GetPlayerFacing)
local zoom=scene.zoom()
local width,height=root:GetWidth(),root:GetHeight()
if not(scene.finite(n)and scene.finite(w)and scene.finite(z)and scene.finite(map)
and scene.finite(facing)and zoom and width>0 and height>0)then return end
local matching=previous and previous.map==map and previous or nil
local camera={
n=n,w=w,z=z,map=map,zoom=zoom,
halfWidth=halfVerticalFOV*width/height,halfHeight=halfVerticalFOV,
yaw=facing+(matching and matching.offset or 0),pitch=matching and matching.pitch or defaultPitch,
}
local id,markerN,markerW=markerWorld(navigation)
if id==map then
local yaw,pitch=calibrate(camera,navigation,markerN,markerW)
if yaw then camera.yaw,camera.pitch=yaw,pitch end
end
camera.offset=wrap(camera.yaw-facing)
camera.fn,camera.fw=cos(camera.yaw),sin(camera.yaw)
camera.cp,camera.sp=cos(camera.pitch),sin(camera.pitch)
return camera
end
function ground.pick(camera,u,v)
if not camera then return end
local rx=(2*u-1)*camera.halfWidth
local ry=(2*v-1)*camera.halfHeight
local down=camera.sp-ry*camera.cp
local height=pivotHeight+camera.zoom*camera.sp
if down<=0.001 or height<=0.1 then return end
local depth=height/down
local ahead=(depth-camera.zoom)*camera.cp+depth*ry*camera.sp
local right=depth*rx
if ahead*ahead+right*right>maxPlacementDistance*maxPlacementDistance then return end
return{
n=camera.n+ahead*camera.fn+right*camera.fw,
w=camera.w+ahead*camera.fw-right*camera.fn,
z=camera.z,map=camera.map,
}
end
function ground.project(camera,point)
if not camera or camera.map~=point.map then return end
local dn,dw,dz=point.n-camera.n,point.w-camera.w,point.z-camera.z-pivotHeight
local ahead=dn*camera.fn+dw*camera.fw
local right=dn*camera.fw-dw*camera.fn
local depth=ahead*camera.cp-dz*camera.sp+camera.zoom
if depth<=0.2 then return end
local u=0.5+right/(2*depth*camera.halfWidth)
local v=0.5+(ahead*camera.sp+dz*camera.cp)/(2*depth*camera.halfHeight)
if u<0 or u>1 or v<0 or v>1 then return end
return u,v,depth,max(0.12,camera.sp)
end
end
end)();if type(install)~="function"then G.error("module ground must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local function fill(frame,layer,r,g,b,a)
local texture=frame:CreateTexture(nil,layer)
texture:SetAllPoints(frame)
texture:SetColorTexture(r,g,b,a)
return texture
end
local function caption(frame,font,point,x,y,text)
local label=frame:CreateFontString(nil,"OVERLAY",font)
label:SetPoint(point,frame,point,x,y)
label:SetText(text)
return label
end
function M.createToolbar(root,cast)
local panel=G.CreateFrame("Frame",nil,root)
panel:Hide()
panel:SetSize(376,124)
panel:SetPoint("BOTTOM",root,"BOTTOM",0,176)
panel:SetFrameStrata("DIALOG")
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart",panel.StartMoving)
panel:SetScript("OnDragStop",panel.StopMovingOrSizing)
fill(panel,"BACKGROUND",0.28,0.37,0.44,1)
local inside=fill(panel,"BORDER",0.057,0.078,0.11,0.98)
inside:ClearAllPoints()
inside:SetPoint("TOPLEFT",panel,"TOPLEFT",1,-1)
inside:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-1,1)
local title=caption(panel,"GameFontNormalLarge","TOPLEFT",14,-11,"施法工具栏")
title:SetTextColor(0.87,0.94,0.99)
local close=G.CreateFrame("Button",nil,panel)
close:SetSize(25,25)
close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-8,-5)
close:RegisterForClicks("LeftButtonUp")
local closeLabel=caption(close,"GameFontNormalLarge","CENTER",0,0,"×")
closeLabel:SetTextColor(0.65,0.74,0.81)
close:SetScript("OnEnter",function()closeLabel:SetTextColor(1,1,1)end)
close:SetScript("OnLeave",function()closeLabel:SetTextColor(0.65,0.74,0.81)end)
close:SetScript("OnClick",function()panel:Hide()end)
local status=caption(panel,"GameFontHighlightSmall","BOTTOMLEFT",14,12,"选择要施放的特效")
local coordinates=caption(panel,"GameFontHighlightSmall","BOTTOMRIGHT",-14,12,"")
coordinates:SetTextColor(unpack(M.spells[1].color))
local buttons={}
local active
for index,spell in ipairs(M.spells)do
local button=G.CreateFrame("Button",nil,panel)
button:SetSize(112,48)
button:SetPoint("TOPLEFT",panel,"TOPLEFT",14+(index-1)*118,-39)
button:RegisterForClicks("LeftButtonUp")
local background=fill(button,"BACKGROUND",0.10,0.14,0.19,1)
local bar=button:CreateTexture(nil,"OVERLAY")
bar:SetHeight(2)
bar:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",0,0)
bar:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",0,0)
bar:SetColorTexture(unpack(spell.color))
local icon=button:CreateTexture(nil,"ARTWORK")
icon:SetSize(28,28)
icon:SetPoint("LEFT",button,"LEFT",8,0)
icon:SetTexture("Interface\\Icons\\"..spell.icon)
icon:SetTexCoord(0.07,0.93,0.07,0.93)
caption(button,"GameFontHighlight","TOPLEFT",43,-9,spell.name)
local kind=caption(button,"GameFontHighlightSmall","BOTTOMLEFT",43,8,spell.kind)
kind:SetTextColor(unpack(spell.color))
local function paint()
local selected=active==index
local highlighted=selected or button:IsMouseOver()
local r,g,b=unpack(spell.color)
background:SetColorTexture(0.085+r*(highlighted and 0.17 or 0.035),
0.115+g*(highlighted and 0.17 or 0.035),0.16+b*(highlighted and 0.17 or 0.035),1)
bar:SetAlpha(selected and 1 or(highlighted and 0.74 or 0.4))
end
button:SetScript("OnEnter",paint)
button:SetScript("OnLeave",paint)
button:SetScript("OnClick",function()cast(index)end)
buttons[index]=paint
paint()
end
return{
frame=panel,
setStatus=function(text,color)
status:SetText(text)
status:SetTextColor(unpack(color or{0.69,0.77,0.84}))
end,
setCoordinates=function(text)coordinates:SetText(text)end,
select=function(index)
active=index
for _,paint in ipairs(buttons)do paint()end
end,
}
end
end
end)();if type(install)~="function"then G.error("module toolbar must return a function")end;install(M,G)end
do local install=(function()
return function(M,G)
local pickerName="TRP3SpellToolbarPointPicker"
local readyText="选择要施放的特效"
local aimText="左键落点 · 右键或 Esc 取消"
local snapText="已吸附导航点 · 左键确认"
local warning={1,0.67,0.51}
local scene=M.scene
local ground=M.ground
local isSecret=scene.isSecret
local function isVisible(frame)
if isSecret(frame)or not frame then return false end
local ok,visible=G.pcall(frame.IsVisible,frame)
return ok and not isSecret(visible)and visible==true
end
local function nameplate(unit)
local api=G.C_NamePlate
if not api then return end
local ok,plate=G.pcall(api.GetNamePlateForUnit,unit)
if ok and isVisible(plate)then return plate end
end
local function targetPortrait()
local target=G.TargetFrame
if not isVisible(target)then return end
local container=target.TargetFrameContainer
local portrait=(container and container.Portrait)or G.TargetFramePortrait
return isVisible(portrait)and portrait or target
end
local function cursorPosition(root)
local x,y=G.GetCursorPosition()
local scale,width,height=root:GetEffectiveScale(),root:GetWidth(),root:GetHeight()
local left,bottom=root:GetLeft(),root:GetBottom()
if not left or not bottom or scale<=0 or width<=0 or height<=0 then return end
local u=(x/scale-left)/width
local v=(y/scale-bottom)/height
if u>=0 and u<=1 and v>=0 and v<=1 then return u,v end
end
local function placeAt(frame,root,u,v)
frame:ClearAllPoints()
frame:SetPoint("CENTER",root,"BOTTOMLEFT",u*root:GetWidth(),v*root:GetHeight())
end
local function aimPoint(root,u,v,nav)
if nav then
local dx=(nav.u-u)*root:GetWidth()
local dy=(nav.v-v)*root:GetHeight()
if dx*dx+dy*dy<=36*36 then
return nav.u,nav.v,nav
end
end
return u,v
end
local function coordinates(u,v,nav)
if nav then
local mapPosition=string.format("地图 %.1f, %.1f",nav.x*100,nav.y*100)
return nav.distance and(mapPosition..string.format(" · %.0f 码",nav.distance))or mapPosition
end
return string.format("X %.1f%%   Y %.1f%%",u*100,(1-v)*100)
end
local function createUI()
local root=G.UIParent
local layer=G.CreateFrame("Frame",nil,root)
layer:SetAllPoints(root)
layer:SetFrameStrata("HIGH")
local effects=M.newEffects(layer)
local picker=G[pickerName]
if not picker then
picker=G.CreateFrame("Button",pickerName,root)
picker:Hide()
picker:SetAllPoints(root)
picker:SetFrameStrata("HIGH")
picker:SetFrameLevel(layer:GetFrameLevel()+5)
picker:EnableMouse(true)
picker:RegisterForClicks("LeftButtonUp","RightButtonUp")
table.insert(G.UISpecialFrames,pickerName)
end
local reticle=M.createReticle(picker)
local toolbar
local point,pointLabel
local aimSample,aimElapsed,wasSnapped=nil,0,false
local anchors={}
local renderElapsed,anchorElapsed=0,0
local environment,targetDistance
local function updateAnchor(index,frame)
local plate=nameplate(index==2 and"target"or"player")
local fallback=index==2 and targetPortrait()or(index==3 and root or nil)
local previous=anchors[index]
if previous and previous.plate==plate and previous.fallback==fallback then return previous.mode end
frame:ClearAllPoints()
local mode
if plate and G.pcall(frame.SetPoint,frame,"CENTER",plate,"CENTER")then
mode="plate"
elseif fallback then
frame:ClearAllPoints()
if G.pcall(frame.SetPoint,frame,"CENTER",fallback,"CENTER")then mode="fallback"end
end
anchors[index]={plate=plate,fallback=fallback,mode=mode}
return mode
end
local function viewFor(index,frame)
if index==1 then
if point.waypoint then
local nav=scene.waypoint(root)
local wp=point.waypoint
if not nav or nav.map~=wp.map or nav.x~=wp.x or nav.y~=wp.y then return end
placeAt(frame,root,nav.u,nav.v)
return scene.view(environment,nav.v,nav.distance,false,nav.occluded)
elseif point.world then
local camera=ground.camera(root,point.camera,scene.waypoint(root))
if not camera or camera.map~=point.world.map then return end
point.camera=camera
local u,v,depth,tilt=ground.project(camera,point.world)
if not u then return end
placeAt(frame,root,u,v)
return scene.view(environment,v,nil,false,false,depth,tilt)
end
return scene.view(environment,point.v)
elseif index==2 then
local onPortrait=anchors[2].mode=="fallback"
return scene.view(environment,0.46,targetDistance,onPortrait)
end
return scene.view(environment,0.33)
end
local function onUpdate(_,elapsed)
renderElapsed,anchorElapsed=renderElapsed+elapsed,anchorElapsed+elapsed
if anchorElapsed>=0.12 then
anchorElapsed=0
environment=scene.environment()
targetDistance=effects.activeFrame(2)and scene.targetDistance()
for index=2,3 do
local frame=effects.activeFrame(index)
if frame and not updateAnchor(index,frame)then effects.stop(index)end
end
end
local render=renderElapsed>=1/40
if render then renderElapsed=0 end
if not effects.step(elapsed,render,viewFor)then layer:SetScript("OnUpdate",nil)end
end
local function play(index)
environment=scene.environment()
if index==2 then targetDistance=scene.targetDistance()end
effects.start(index,viewFor)
layer:SetScript("OnUpdate",onUpdate)
end
local function cast(index)
if index==1 then
if picker:IsShown()then
picker:Hide()
else
toolbar.select(1)
toolbar.setStatus(aimText,M.spells[1].color)
aimSample,aimElapsed,wasSnapped=nil,0.05,false
picker:Show()
end
return
end
picker:Hide()
toolbar.setCoordinates("")
if index==2 then
local exists=G.UnitExists("target")
if isSecret(exists)or not exists then
toolbar.setStatus("请先选中一个可见的游戏内单位",warning)
return
end
end
local frame=effects.prepare(index)
anchors[index]=nil
local mode=updateAnchor(index,frame)
if not mode then
effects.stop(index)
toolbar.setStatus("当前画面无法显示此特效",warning)
return
end
play(index)
local message=M.spells[index].name.."已施放"
if mode=="fallback"then
message=message..(index==2 and" · 显示于目标框体"or" · 显示于画面中央")
end
toolbar.setStatus(message,M.spells[index].color)
end
toolbar=M.createToolbar(root,cast)
picker:SetScript("OnUpdate",function(_,elapsed)
aimElapsed=aimElapsed+elapsed
local u,v=cursorPosition(root)
if not u or toolbar.frame:IsMouseOver()then
reticle:Hide()
if pointLabel then
toolbar.setCoordinates("")
pointLabel=nil
end
return
end
if aimElapsed>=0.05 then
aimSample,aimElapsed=scene.waypoint(root),0
end
local nav
u,v,nav=aimPoint(root,u,v,aimSample)
local snapped=nav~=nil
if snapped~=wasSnapped then
toolbar.setStatus(snapped and snapText or aimText,M.spells[1].color)
wasSnapped=snapped
end
placeAt(reticle,root,u,v)
reticle:Show()
local label=coordinates(u,v,nav)
if label~=pointLabel then
pointLabel=label
toolbar.setCoordinates(label)
end
end)
picker:SetScript("OnHide",function()
reticle:Hide()
pointLabel=nil
toolbar.select(nil)
toolbar.setCoordinates("")
toolbar.setStatus(readyText)
end)
picker:SetScript("OnClick",function(_,button)
if button=="RightButton"then picker:Hide()return end
local u,v=cursorPosition(root)
if button~="LeftButton"or not u or toolbar.frame:IsMouseOver()then return end
local navigation=scene.waypoint(root)
local nav
u,v,nav=aimPoint(root,u,v,navigation)
picker:Hide()
point={u=u,v=v,waypoint=nav}
if not nav then
point.camera=ground.camera(root,nil,navigation)
point.world=ground.pick(point.camera,u,v)
end
local frame=effects.prepare(1)
placeAt(frame,root,u,v)
play(1)
local location=nav and"导航点"or(point.world and"地面估算"or"屏幕落点")
toolbar.setStatus("风暴漩涡已施放 · "..location,M.spells[1].color)
toolbar.setCoordinates(coordinates(u,v,nav))
end)
local function clear()
picker:Hide()
point=nil
for index=1,#M.spells do effects.stop(index)end
anchors={}
layer:SetScript("OnUpdate",nil)
toolbar.setStatus(readyText)
toolbar.setCoordinates("")
end
toolbar.frame:SetScript("OnHide",function(self)
self:StopMovingOrSizing()
clear()
end)
layer:SetScript("OnSizeChanged",function()
local frame=effects.activeFrame(1)
if frame and point and not point.waypoint and not point.world then placeAt(frame,root,point.u,point.v)end
end)
layer:RegisterEvent("PLAYER_TARGET_CHANGED")
layer:RegisterEvent("PLAYER_LEAVING_WORLD")
layer:SetScript("OnEvent",function(_,event)
if event=="PLAYER_TARGET_CHANGED"then
if effects.activeFrame(2)then
effects.stop(2)
anchors[2]=nil
end
else
toolbar.frame:Hide()
end
end)
return{
build=M.BUILD,
open=function()toolbar.frame:Show()end,
close=function()
toolbar.frame:Hide()
layer:UnregisterAllEvents()
layer:SetScript("OnSizeChanged",nil)
layer:Hide()
end,
}
end
function M.boot()
if M.state.ui and M.state.ui.build~=M.BUILD then
M.state.ui.close()
M.state.ui=nil
end
M.state.ui=M.state.ui or createUI()
M.state.ui.open()
end
end
end)();if type(install)~="function"then G.error("entry must return a function")end;install(M,G)end
local ok,err=G.pcall(M.boot,args)
if not ok then effect("text",args,"[风暴施法器] 启动失败："..G.tostring(err),1)end