local G=args._G
if not G then effect("text",args,"GUI host missing; use the item from your bag.",1);return end
local assert,error=G.assert,G.error
local old=G.TRP3_ItemGame
if old and old.bundleId~="9cec614b0709f798159b0d86e1c4c059f30258c7fc507d38b5bcb77194705ef7"and old.current then old.current.stop("engine_update")end
local E=old
if not E or E.bundleId~="9cec614b0709f798159b0d86e1c4c059f30258c7fc507d38b5bcb77194705ef7"then
E={bundleId="9cec614b0709f798159b0d86e1c4c059f30258c7fc507d38b5bcb77194705ef7",packages={["particles3d"]=true,["pixel-materials"]=true,["runtime"]=true,["scene3d"]=true,["surface"]=true}}
do local install=(function()
return function(E,G)
local error,pcall,setmetatable=G.error,G.pcall,G.setmetatable
local floor,huge=math.floor,math.huge
E.VERSION,E.API_VERSION="0.12.1",1
E.util={}
function E.util.clamp(x,low,high)return math.max(low,math.min(high,x))end
function E.util.copy(value,depth)
if type(value)~="table"then return value end
if E.JSON and value==E.JSON.null then return value end
if(depth or 0)>32 then error("table depth exceeded")end
local out={}
for k,v in pairs(value)do out[k]=E.util.copy(v,(depth or 0)+1)end
return out
end
function E.util.count(t)local n=0;for _ in pairs(t or{})do n=n+1 end;return n end
function E.util.finite(n)return type(n)=="number"and n==n and n~=huge and n~=-huge end
function E.util.call(fn,...)
if type(fn)~="function"then return false,"unsupported"end
return pcall(fn,...)
end
function E.newScope()
local self={closed=false,disposers={}}
function self.add(fn)
if self.closed then pcall(fn);return fn end
self.disposers[#self.disposers+1]=fn;return fn
end
function self.dispose()
if self.closed then return end
self.closed=true
for i=#self.disposers,1,-1 do pcall(self.disposers[i])end
self.disposers={}
end
return self
end
function E.newEvents(onError)
local listeners,queue,closed={},{},false
local self={}
function self.on(name,fn)
local slot={fn=fn,live=true}
listeners[name]=listeners[name]or{}
listeners[name][#listeners[name]+1]=slot
return function()slot.live=false end
end
function self.emit(name,data)
if closed then return end
if#queue>=4096 then error("event queue budget exceeded")end
queue[#queue+1]={name,data}
end
function self.flush()
local current=queue;queue={}
for i=1,#current do
if closed then break end
local slots=listeners[current[i][1]]or{}
local limit=#slots
for j=1,limit do
if closed then break end
if slots[j].live then
local ok,err=pcall(slots[j].fn,current[i][2])
if not ok then onError(err);return end
end
end
end
end
function self.close()closed=true;queue={};listeners={}end
return self
end
local JSON={null={}};E.JSON=JSON
function JSON.tryDecode(text,maxBytes)return pcall(JSON.decode,text,maxBytes)end
local escapes={['"']='\\"',['\\']='\\\\',['\b']='\\b',['\f']='\\f',['\n']='\\n',['\r']='\\r',['\t']='\\t'}
local function quote(s)
return'"'..s:gsub('[%z\1-\31\\"]',function(c)return escapes[c]or string.format('\\u%04x',string.byte(c))end)..'"'
end
function JSON.encode(value)
local seen,nodes={},0
local function encode(v,depth)
nodes=nodes+1
if depth>32 or nodes>80000 then error("JSON structure budget exceeded")end
if v==JSON.null or v==nil then return"null"end
local kind=type(v)
if kind=="boolean"then return v and"true"or"false"end
if kind=="number"then
if not E.util.finite(v)then error("JSON non-finite number")end
return string.format("%.17g",v)
end
if kind=="string"then return quote(v)end
if kind~="table"or seen[v]then error("JSON unsupported/cyclic value")end
seen[v]=true
local array,count,max=true,0,0
for k in pairs(v)do
count=count+1
if type(k)~="number"or k<1 or k~=floor(k)then array=false else max=math.max(max,k)end
end
array=array and count>0 and max==count
local out={}
if array then
for i=1,count do out[i]=encode(v[i],depth+1)end
else
local keys={}
for k in pairs(v)do if type(k)~="string"then error("JSON object keys must be strings")end;keys[#keys+1]=k end
table.sort(keys)
for i=1,#keys do out[i]=quote(keys[i])..":"..encode(v[keys[i]],depth+1)end
end
seen[v]=nil
return(array and"["or"{")..table.concat(out,",")..(array and"]"or"}")
end
return encode(value,0)
end
local function utf8(n)
if n<128 then return string.char(n)end
if n<2048 then return string.char(192+floor(n/64),128+n%64)end
if n<65536 then return string.char(224+floor(n/4096),128+floor(n/64)%64,128+n%64)end
return string.char(240+floor(n/262144),128+floor(n/4096)%64,128+floor(n/64)%64,128+n%64)
end
function JSON.decode(text,maxBytes)
if type(text)~="string"or#text>(maxBytes or 524288)then error("JSON input budget exceeded")end
local pos,nodes=1,0
local function skip()local _,finish=text:find("^[ \t\r\n]*",pos);pos=(finish or pos-1)+1 end
local function stringValue()
pos=pos+1;local out={}
while pos<=#text do
local c=text:sub(pos,pos);pos=pos+1
if c=='"'then return table.concat(out)end
if c=="\\"then
local e=text:sub(pos,pos);pos=pos+1
local map={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
if map[e]then out[#out+1]=map[e]
elseif e=="u"then
local hex=text:sub(pos,pos+3)
if not hex:match("^%x%x%x%x$")then error("bad unicode escape")end
local n=tonumber(hex,16);pos=pos+4
if n>=55296 and n<=56319 then
local low=text:sub(pos+2,pos+5)
if text:sub(pos,pos+1)~="\\u"or not low:match("^%x%x%x%x$")then error("bad surrogate")end
local m=tonumber(low,16)
if m<56320 or m>57343 then error("bad surrogate")end
pos=pos+6;n=65536+(n-55296)*1024+m-56320
elseif n>=56320 and n<=57343 then error("unpaired surrogate")end
out[#out+1]=utf8(n)
else error("bad string escape")end
else
if string.byte(c)<32 then error("control byte in JSON string")end
out[#out+1]=c
end
end
error("unterminated string")
end
local parse
parse=function(depth)
nodes=nodes+1
if depth>32 or nodes>80000 then error("JSON structure budget exceeded")end
skip();local c=text:sub(pos,pos)
if c=='"'then return stringValue()end
if c=="{"or c=="["then
local object,result,index=c=="{",{},1
local close=object and"}"or"]";pos=pos+1;skip()
if text:sub(pos,pos)==close then pos=pos+1;return result end
while true do
local key=index
if object then
skip();if text:sub(pos,pos)~='"'then error("object key expected")end
key=stringValue();skip()
if result[key]~=nil then error("duplicate JSON key")end
if text:sub(pos,pos)~=":"then error("colon expected")end;pos=pos+1
end
result[key]=parse(depth+1);index=index+1;skip()
c=text:sub(pos,pos);pos=pos+1
if c==close then return result end
if c~=","then error("separator expected")end
end
end
for _,pair in ipairs({{"true",true},{"false",false},{"null",JSON.null}})do
if text:sub(pos,pos+#pair[1]-1)==pair[1]then pos=pos+#pair[1];return pair[2]end
end
local start=pos
if c=="-"then pos=pos+1 end
local first=text:sub(pos,pos)
if not first:match("%d")then error("value expected at "..tostring(pos))end
if first=="0"then pos=pos+1 else while text:sub(pos,pos):match("%d")do pos=pos+1 end end
if text:sub(pos,pos)=="."then
pos=pos+1
if not text:sub(pos,pos):match("%d")then error("fraction expected")end
while text:sub(pos,pos):match("%d")do pos=pos+1 end
end
if text:sub(pos,pos):match("[eE]")then
pos=pos+1
if text:sub(pos,pos):match("[+-]")then pos=pos+1 end
if not text:sub(pos,pos):match("%d")then error("exponent expected")end
while text:sub(pos,pos):match("%d")do pos=pos+1 end
end
local n=tonumber(text:sub(start,pos-1))
if not E.util.finite(n)then error("invalid JSON number")end
return n
end
local result=parse(0);skip()
if pos<=#text then error("trailing JSON data")end
return result
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local M,abs,sqrt={},math.abs,math.sqrt
E.math3d=M
function M.vec(x,y,z)return{x=x or 0,y=y or 0,z=z or 0}end
function M.add(a,b)return M.vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function M.sub(a,b)return M.vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function M.mul(a,k)return M.vec(a.x*k,a.y*k,a.z*k)end
function M.dot(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end
function M.cross(a,b)return M.vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)end
function M.length(a)return sqrt(M.dot(a,a))end
function M.unit(a)
local l=M.length(a);if l<1e-10 then return M.vec()end
return M.mul(a,1/l)
end
function M.finite(a)
return type(a)=="table"and E.util.finite(a.x)and E.util.finite(a.y)and E.util.finite(a.z)
end
function M.identity()return{1,0,0,0,0,1,0,0,0,0,1,0}end
function M.transform(p,r,s)
p=p or M.vec();r=r or M.vec();s=s or M.vec(1,1,1)
assert(M.finite(p)and M.finite(r)and M.finite(s)and s.x>0 and s.y>0 and s.z>0,"invalid 3D transform")
local cx,sx,cy,sy,cz,sz=math.cos(r.x),math.sin(r.x),math.cos(r.y),math.sin(r.y),math.cos(r.z),math.sin(r.z)
return{cz*cy*s.x,(cz*sy*sx-sz*cx)*s.y,(cz*sy*cx+sz*sx)*s.z,p.x,
sz*cy*s.x,(sz*sy*sx+cz*cx)*s.y,(sz*sy*cx-cz*sx)*s.z,p.y,
-sy*s.x,cy*sx*s.y,cy*cx*s.z,p.z}
end
function M.compose(a,b)
local o={}
for row=0,2 do
local i=row*4
for col=1,3 do o[i+col]=a[i+1]*b[col]+a[i+2]*b[4+col]+a[i+3]*b[8+col]end
o[i+4]=a[i+1]*b[4]+a[i+2]*b[8]+a[i+3]*b[12]+a[i+4]
end
return o
end
function M.point(a,p)
return M.vec(a[1]*p.x+a[2]*p.y+a[3]*p.z+a[4],a[5]*p.x+a[6]*p.y+a[7]*p.z+a[8],a[9]*p.x+a[10]*p.y+a[11]*p.z+a[12])
end
function M.vector(a,p)
return M.vec(a[1]*p.x+a[2]*p.y+a[3]*p.z,a[5]*p.x+a[6]*p.y+a[7]*p.z,a[9]*p.x+a[10]*p.y+a[11]*p.z)
end
function M.inverse(a)
local det=a[1]*(a[6]*a[11]-a[7]*a[10])-a[2]*(a[5]*a[11]-a[7]*a[9])+a[3]*(a[5]*a[10]-a[6]*a[9])
assert(abs(det)>1e-12,"singular 3D transform")
local b={(a[6]*a[11]-a[7]*a[10])/det,(a[3]*a[10]-a[2]*a[11])/det,(a[2]*a[7]-a[3]*a[6])/det,0,
(a[7]*a[9]-a[5]*a[11])/det,(a[1]*a[11]-a[3]*a[9])/det,(a[3]*a[5]-a[1]*a[7])/det,0,
(a[5]*a[10]-a[6]*a[9])/det,(a[2]*a[9]-a[1]*a[10])/det,(a[1]*a[6]-a[2]*a[5])/det,0}
b[4]=-(b[1]*a[4]+b[2]*a[8]+b[3]*a[12]);b[8]=-(b[5]*a[4]+b[6]*a[8]+b[7]*a[12]);b[12]=-(b[9]*a[4]+b[10]*a[8]+b[11]*a[12])
return b
end
function M.rotate(p,axis,angle)
local r=M.vec();r[axis]=angle;return M.vector(M.transform(nil,r),p)
end
function M.rayTriangle(origin,direction,a,b,c)
local e1,e2=M.sub(b,a),M.sub(c,a)
local h=M.cross(direction,e2);local det=M.dot(e1,h)
if abs(det)<1e-9 then return nil end
local s=M.sub(origin,a);local u=M.dot(s,h)/det
if u<-1e-8 or u>1+1e-8 then return nil end
local q=M.cross(s,e1);local v=M.dot(direction,q)/det
if v<-1e-8 or u+v>1+1e-8 then return nil end
local t=M.dot(e2,q)/det
if t>=0 then return t,u,v end
end
function M.overlap(a,b)
return a.min.x<b.max.x and a.max.x>b.min.x and a.min.y<b.max.y and a.max.y>b.min.y and a.min.z<b.max.z and a.max.z>b.min.z
end
function M.rayBox(origin,direction,box,limit)
local enter,leave,normal=0,limit or math.huge,M.vec()
for _,axis in ipairs({"x","y","z"})do
local d,p,lo,hi=direction[axis],origin[axis],box.min[axis],box.max[axis]
if abs(d)<1e-12 then if p<lo or p>hi then return nil end
else
local t1,t2=(lo-p)/d,(hi-p)/d;local sign=-1
if t1>t2 then t1,t2=t2,t1;sign=1 end
if t1>enter then enter=t1;normal=M.vec();normal[axis]=sign end
leave=math.min(leave,t2);if enter>leave then return nil end
end
end
return enter,normal
end
function M.sweepBox(box,delta,target)
if M.overlap(box,target)then return 0,M.vec()end
local enter,leave,normal=-math.huge,math.huge,M.vec()
for _,axis in ipairs({"x","y","z"})do
local d=delta[axis]
if abs(d)<1e-12 then
if box.max[axis]<=target.min[axis]or box.min[axis]>=target.max[axis]then return nil end
else
local first,last=(target.min[axis]-box.max[axis])/d,(target.max[axis]-box.min[axis])/d
local sign=-1;if first>last then first,last=last,first;sign=1 end
if first>enter then enter=first;normal=M.vec();normal[axis]=sign end
leave=math.min(leave,last)
end
end
if enter<=leave and leave>0 and enter>=0 and enter<=1 then return enter,normal end
return nil
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local M,assert=E.math3d,G.assert
local function number(v,lo,hi)return E.util.finite(v)and v>=lo and v<=hi end
local function vector(v,default)
v=v or default;assert(M.finite(v)and M.length(v)<=100000,"invalid 3D particle vector")
return M.vec(v.x,v.y,v.z)
end
local function range(v,default,lo,hi)
v=v or default;local a,b
if type(v)=="table"then a,b=v[1],v[2]else a,b=v,v end
assert(number(a,lo,hi)and number(b,lo,hi)and b>=a,"invalid 3D particle range")
return{a,b}
end
local function color(v,default)
v=v or default;for i=1,4 do assert(number(v[i],0,1),"invalid 3D particle color")end
return{unpack(v)}
end
function E.newParticles3D(scene,definitions,limits)
limits=limits or{};local capacity=limits.maxParticles3D or 512
local emitterCapacity,spawnCapacity=limits.maxEmitters3D or 16,limits.maxParticleSpawns3DPerStep or 256
assert(number(capacity,1,2048)and capacity%1==0 and number(emitterCapacity,1,64)and emitterCapacity%1==0 and
number(spawnCapacity,1,1024)and spawnCapacity%1==0,"invalid 3D particle budget")
local catalog={}
for id,def in pairs(definitions or{})do
assert(type(id)=="string"and type(def)=="table","invalid 3D particle definition")
local d={mode=def.mode or"burst",shape=def.shape or"sphere",count=def.count or 48,rate=def.rate or 30,duration=def.duration or 1,
spread=def.spread or.35,radius=def.radius or 0,drag=def.drag or 0,priority=def.priority or 0,
direction=vector(def.direction,M.vec(0,1,0)),gravity=vector(def.gravity,M.vec(0,-1,0)),
speed=range(def.speed,1,0,100),lifetime=range(def.lifetime,1,.02,15),size=range(def.size,.08,.002,2),
endSize=def.endSize or.01,startColor=color(def.startColor,{1,.8,.3,1}),endColor=color(def.endColor,{1,.2,.05,0})}
assert((d.mode=="burst"or d.mode=="continuous")and(d.shape=="sphere"or d.shape=="ring"or d.shape=="cone"),"invalid 3D emitter mode/shape")
assert(number(d.count,1,2048)and d.count%1==0 and number(d.rate,0,2048)and number(d.duration,.02,60)and
number(d.spread,0,math.pi)and number(d.radius,0,20)and number(d.drag,0,20)and number(d.endSize,0,2)and number(d.priority,-10,10),"invalid 3D emitter settings")
d.direction=M.unit(d.direction);assert(M.length(d.direction)>.9,"3D emitter direction must be nonzero")
d.right=M.unit(M.cross(d.direction,math.abs(d.direction.y)<.9 and M.vec(0,1,0)or M.vec(1,0,0)))
d.up=M.cross(d.right,d.direction);catalog[id]=d
end
local self={revision=0,closed=false,particles={},emitters={},free={}}
local used,serial,nextEmitter,peak,spawned,dropped,evicted,pooled=0,0,0,0,0,0,0,0
local visible,renderDropped,qualityDropped,screenArea,evictionScans=0,0,0,0,0
local renderPool,output,candidates,candidatePool={},{},{},{}
local priorityCounts,lowestPriority={}
local policy={minPixels=.1,maxDistance=100000,maxScreenArea=0,maxVisible=capacity,adaptive=false,targetMs=1000/60}
local qualityScale,sampleTime,sampleFrames,sampleMS,recovery=1,0,0,0,0
local function priorityChange(priority,delta)
priorityCounts[priority]=(priorityCounts[priority]or 0)+delta
if priorityCounts[priority]==0 then
priorityCounts[priority]=nil
if priority==lowestPriority then lowestPriority=nil;for p in pairs(priorityCounts)do if not lowestPriority or p<lowestPriority then lowestPriority=p end end end
elseif not lowestPriority or priority<lowestPriority then lowestPriority=priority end
end
function self.setRenderPolicy(spec)
if self.closed then return false,"particles_closed"end
spec=spec or{}
local p={minPixels=spec.minPixels or.1,maxDistance=spec.maxDistance or 100000,maxScreenArea=spec.maxScreenArea or 0,
maxVisible=spec.maxVisible or capacity,adaptive=spec.adaptive==true,targetMs=spec.targetMs or 1000/60}
assert(number(p.minPixels,.1,32)and number(p.maxDistance,.1,100000)and number(p.maxScreenArea,0,64)and
number(p.maxVisible,1,capacity)and p.maxVisible%1==0 and number(p.targetMs,8,100),"invalid particle render policy")
policy=p;qualityScale=1;sampleTime,sampleFrames,sampleMS,recovery=0,0,0,0;self.revision=self.revision+1;return true
end
function self.getRenderPolicy()return E.util.copy(policy)end
function self.observeFrame(milliseconds)
if not policy.adaptive or self.closed then return end
if#self.particles==0 or not number(milliseconds,.01,250)then sampleTime,sampleFrames,sampleMS,recovery=0,0,0,0;return end
sampleTime=sampleTime+milliseconds/1000;sampleMS=sampleMS+milliseconds;sampleFrames=sampleFrames+1
if sampleTime<1 then return end
local mean=sampleMS/sampleFrames;local nextScale=qualityScale
if mean>policy.targetMs*1.25 then nextScale=math.max(.25,qualityScale-.25);recovery=0
elseif mean<=policy.targetMs*1.05 then recovery=recovery+sampleTime
if recovery>=3 then nextScale=math.min(1,qualityScale+.25);recovery=0 end
else recovery=0 end
sampleTime,sampleFrames,sampleMS=0,0,0
if nextScale~=qualityScale then qualityScale=nextScale;self.revision=self.revision+1 end
end
local function rng(seed)
assert(seed==nil or number(seed,-1e12,1e12),"invalid particle seed")
local value=math.floor(math.abs(seed or(serial+1)*911))%2147483646+1
return function()value=value*16807%2147483647;return(value-1)/2147483646 end
end
local function sample(r,random)return r[1]+(r[2]-r[1])*random()end
local function origin(params)
local p=vector(params.position,M.vec())
if params.nodeId then
if not scene.get(params.nodeId)then return nil,"particle_owner_missing"end
p=scene.worldPoint(params.nodeId,p)
end
return p
end
local function parameters(params)
params=params or{};local p,why=origin(params);if not p then return nil,why end
local scale=params.scale or 1;assert(number(scale,.1,4),"invalid particle scale")
local multiplier=params.countScale or 1;assert(number(multiplier,.1,8),"invalid particle count scale")
return{position=p,offset=vector(params.position,M.vec()),nodeId=params.nodeId,scale=scale,countScale=multiplier,
velocity=vector(params.velocity,M.vec()),emitterVelocity=vector(params.emitterVelocity,M.vec()),
emitterAcceleration=vector(params.emitterAcceleration,M.vec()),random=rng(params.seed)}
end
local function remove(i)
local list=self.particles;priorityChange(list[i].priority,-1);self.free[#self.free+1]=list[i];list[i]=list[#list];list[#list]=nil
end
local function spawn(d,p,owner,index,total)
if used>=spawnCapacity then dropped=dropped+1;return false end
used=used+1
local slot
if#self.particles>=capacity then
if d.priority<=lowestPriority then dropped=dropped+1;return false end
local candidate
evictionScans=evictionScans+1
for i,old in ipairs(self.particles)do if old.priority==lowestPriority and
(not candidate or old.serial<self.particles[candidate].serial)then candidate=i end end
if not candidate then dropped=dropped+1;return false end
slot=self.particles[candidate];self.particles[candidate]=self.particles[#self.particles];self.particles[#self.particles]=nil
priorityChange(slot.priority,-1)
evicted=evicted+1
else slot=table.remove(self.free)end
if not slot then pooled=pooled+1;slot={poolId=pooled,renderKey="p:"..pooled}end
local random=p.random;local theta=random()*2*math.pi;local direction
if d.shape=="sphere"then
local y=random()*2-1;local rad=math.sqrt(math.max(0,1-y*y));direction=M.vec(math.cos(theta)*rad,y,math.sin(theta)*rad)
elseif d.shape=="ring"then
theta=((index-1)/math.max(1,total)+random()*.008)*2*math.pi
direction=M.add(M.mul(d.right,math.cos(theta)),M.mul(d.up,math.sin(theta)))
else
local cos=1-random()*(1-math.cos(d.spread));local sin=math.sqrt(math.max(0,1-cos*cos))
direction=M.add(M.mul(d.direction,cos),M.add(M.mul(d.right,math.cos(theta)*sin),M.mul(d.up,math.sin(theta)*sin)))
end
local speed=sample(d.speed,random)*p.scale
local position=M.add(p.position,M.mul(direction,d.radius*p.scale))
slot.x,slot.y,slot.z=position.x,position.y,position.z;slot.px,slot.py,slot.pz=position.x,position.y,position.z
slot.vx,slot.vy,slot.vz=direction.x*speed+p.velocity.x,direction.y*speed+p.velocity.y,direction.z*speed+p.velocity.z
slot.age,slot.previousAge,slot.life=0,0,sample(d.lifetime,random)
slot.size,slot.endSize=sample(d.size,random)*p.scale,d.endSize*p.scale
slot.def,slot.owner,slot.priority=d,owner,d.priority;serial=serial+1;slot.serial=serial
priorityChange(slot.priority,1)
self.particles[#self.particles+1]=slot;spawned=spawned+1;peak=math.max(peak,#self.particles);return true
end
local function spawnMany(d,p,count,owner)
local made=0
local accepted=math.min(count,math.max(0,spawnCapacity-used));dropped=dropped+count-accepted
for i=1,accepted do if spawn(d,p,owner,i,count)then made=made+1 end end
if made>0 then self.revision=self.revision+1 end;return made,count-made
end
function self.burst(id,params)
if self.closed then return nil,"particles_closed"end
local d=catalog[id];if not d or d.mode~="burst"then return nil,"unknown_particle_burst"end
local p,why=parameters(params);if not p then return nil,why end
local count=params and params.count or math.floor(d.count*p.countScale)
assert(number(count,1,2048)and count%1==0,"invalid 3D burst count")
return spawnMany(d,p,count,nil)
end
function self.start(id,params)
if self.closed then return nil,"particles_closed"end
local d=catalog[id];if not d or d.mode~="continuous"then return nil,"unknown_particle_emitter"end
if#self.emitters>=emitterCapacity then return nil,"3D_emitter_budget"end
local p,why=parameters(params);if not p then return nil,why end
local duration=params and params.duration or d.duration
assert(number(duration,.02,60),"invalid 3D emitter duration")
nextEmitter=nextEmitter+1
self.emitters[#self.emitters+1]={id=nextEmitter,def=d,params=p,age=0,accumulator=0,duration=duration,base=M.vec(p.position.x,p.position.y,p.position.z)}
return nextEmitter
end
function self.stop(id,kill)
local found=false
for i=#self.emitters,1,-1 do if self.emitters[i].id==id then table.remove(self.emitters,i);found=true end end
if kill then for i=#self.particles,1,-1 do if self.particles[i].owner==id then remove(i);found=true end end end
if found then self.revision=self.revision+1 end;return found
end
function self.clear()
for i=#self.particles,1,-1 do remove(i)end
self.emitters={};visible=0;renderDropped=0;qualityDropped=0;screenArea=0;self.revision=self.revision+1
end
function self.update(dt)
if self.closed then return end
assert(number(dt,0,.25),"invalid 3D particle timestep")
local changed=#self.particles>0
for i=#self.particles,1,-1 do
local p=self.particles[i];p.px,p.py,p.pz,p.previousAge=p.x,p.y,p.z,p.age;p.age=p.age+dt
if p.age>=p.life then remove(i)
else
local d=p.def
if d.dampingDT~=dt then d.damping=math.exp(-d.drag*dt);d.dampingDT=dt end
local damping=d.damping
p.vx=(p.vx+d.gravity.x*dt)*damping;p.vy=(p.vy+d.gravity.y*dt)*damping;p.vz=(p.vz+d.gravity.z*dt)*damping
p.x=p.x+p.vx*dt;p.y=p.y+p.vy*dt;p.z=p.z+p.vz*dt
end
end
for i=#self.emitters,1,-1 do
local e=self.emitters[i];local p=e.params;local active=math.min(dt,e.duration-e.age);e.age=e.age+active
local base=e.base
if p.nodeId then if scene.get(p.nodeId)then base=scene.worldPoint(p.nodeId,p.offset)else base=nil end end
if base then
local age=e.age;local half=.5*age*age;local v,a=p.emitterVelocity,p.emitterAcceleration
p.position.x,p.position.y,p.position.z=base.x+v.x*age+a.x*half,base.y+v.y*age+a.y*half,base.z+v.z*age+a.z*half
e.accumulator=e.accumulator+e.def.rate*p.countScale*active
local count=math.floor(e.accumulator+1e-9);e.accumulator=e.accumulator-count
if count>0 then spawnMany(e.def,p,count,e.id)end
end
if not base or e.age>=e.duration-1e-9 then table.remove(self.emitters,i)end
end
if changed then self.revision=self.revision+1 end
used=0
end
function self.renderList(alpha,budget)
alpha=E.util.clamp(alpha or 1,0,1);budget=math.max(0,math.min(capacity,budget or capacity))
local project,v=scene.projector();local n,eligible=0,0;visible=0;renderDropped=0;qualityDropped=0;screenArea=0
local limit=math.min(budget,math.max(1,math.floor(policy.maxVisible*qualityScale)))
local areaLimit=policy.maxScreenArea>0 and policy.maxScreenArea*v.w*v.h*qualityScale or math.huge
for _,p in ipairs(self.particles)do
local x,y,z,focal=project(p.px+(p.x-p.px)*alpha,p.py+(p.y-p.py)*alpha,p.pz+(p.z-p.pz)*alpha)
if x then
local age=p.previousAge+(p.age-p.previousAge)*alpha;local t=age/p.life
local half=(p.size+(p.endSize-p.size)*t)*focal/z/2
local l,r,top,bottom=math.max(v.x,x-half),math.min(v.x+v.w,x+half),math.max(v.y,y-half),math.min(v.y+v.h,y+half)
if half>.05 and r>l and bottom>top then
visible=visible+1
if half*2>=policy.minPixels and z<=policy.maxDistance then
eligible=eligible+1;local c=candidatePool[p.poolId]or{};candidatePool[p.poolId]=c;candidates[eligible]=c
c.p,c.x,c.y,c.z,c.half,c.l,c.r,c.top,c.bottom,c.t=p,x,y,z,half,l,r,top,bottom,t
else qualityDropped=qualityDropped+1 end
end
end
end
for i=#candidates,eligible+1,-1 do candidates[i]=nil end
if eligible>limit or areaLimit<math.huge then
table.sort(candidates,function(a,b)if a.p.priority==b.p.priority then return a.p.serial<b.p.serial end;return a.p.priority>b.p.priority end)
end
for _,c in ipairs(candidates)do
local area=(c.r-c.l)*(c.bottom-c.top)
if n<limit and screenArea+area<=areaLimit then
local p,x,y,z,half,l,r,top,bottom,t=c.p,c.x,c.y,c.z,c.half,c.l,c.r,c.top,c.bottom,c.t
n=n+1;screenArea=screenArea+area;local f=renderPool[p.poolId]
if not f then f={points={{},{},{},{}},color={},texCoord={},blend="ADD",texture="Interface\\Cooldown\\star4"};renderPool[p.poolId]=f end
local points=f.points;points[1].x,points[1].y=l,top;points[2].x,points[2].y=r,top
points[3].x,points[3].y=r,bottom;points[4].x,points[4].y=l,bottom
f.texCoord[1],f.texCoord[2],f.texCoord[3],f.texCoord[4]=(l-x+half)/(2*half),(r-x+half)/(2*half),(top-y+half)/(2*half),(bottom-y+half)/(2*half)
for j=1,4 do f.color[j]=p.def.startColor[j]+(p.def.endColor[j]-p.def.startColor[j])*t end
f.depth=z;f.order=p.serial;f.key=p.renderKey;output[n]=f
elseif n<budget then qualityDropped=qualityDropped+1 end
end
renderDropped=visible-n;screenArea=screenArea/(v.w*v.h)
for i=#output,n+1,-1 do output[i]=nil end
table.sort(output,function(a,b)if a.depth==b.depth then return a.order<b.order end;return a.depth>b.depth end)
return output
end
function self.stats()
return{particles3D=#self.particles,emitters3D=#self.emitters,particles3DPeak=peak,particles3DPooled=pooled,
particles3DSpawned=spawned,particles3DDropped=dropped,particles3DEvicted=evicted,particles3DVisible=visible,particles3DRenderDropped=renderDropped,particles3DCapacity=capacity,
particles3DQualityDropped=qualityDropped,particles3DQualityScale=qualityScale,particles3DScreenArea=screenArea,particles3DEvictionScans=evictionScans}
end
function self.resetStats()
peak=#self.particles;spawned=0;dropped=0;evicted=0;renderDropped=0;qualityDropped=0;evictionScans=0
end
function self.dispose()self.clear();self.closed=true end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local P,assert={},G.assert
E.pixelMaterials=P
local alphabet="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local digits={};for i=1,#alphabet do digits[alphabet:sub(i,i)]=i-1 end
function P.decode(def)
assert(type(def)=="table"and type(def.width)=="number"and def.width%1==0 and def.width>=1 and def.width<=32 and
type(def.height)=="number"and def.height%1==0 and def.height>=1 and def.height<=32,"invalid pixel texture dimensions")
assert(type(def.palette)=="table"and#def.palette>=1 and#def.palette<=32,"invalid pixel palette")
local palette={}
for i,hex in ipairs(def.palette)do
assert(type(hex)=="string"and#hex==6 and hex:match("^[0-9a-fA-F]+$"),"invalid pixel color")
palette[i]={tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,1}
end
local data=def.data;local capacity=def.width*def.height
local compact=def.codec=="rle4"
assert(def.codec==nil or def.codec=="rle4","unknown pixel codec")
assert(not compact or#palette<=16,"rle4 supports up to 16 colors")
assert(type(data)=="string"and#data<=(compact and capacity or capacity*2)and(compact or#data%2==0),"invalid pixel RLE")
local pixels={}
for i=1,#data,compact and 1 or 2 do
local value=digits[data:sub(i,i)]
local index,count
if compact then if value then index=math.floor(value/4);count=value%4 end
else index=value;count=digits[data:sub(i+1,i+1)]end
assert(index and index<#palette and count and#pixels+count+1<=capacity,"invalid pixel run")
for _=1,count+1 do pixels[#pixels+1]=index+1 end
end
assert(#pixels==capacity,"incomplete pixel texture")
local used,rectangles={},{}
for y=0,def.height-1 do for x=0,def.width-1 do
local at=y*def.width+x+1
if not used[at]then
local index=pixels[at];local w,h=1,1
while x+w<def.width and not used[at+w]and pixels[at+w]==index do w=w+1 end
while y+h<def.height do
local same=true
for dx=0,w-1 do local p=(y+h)*def.width+x+dx+1;if used[p]or pixels[p]~=index then same=false;break end end
if not same then break end;h=h+1
end
for dy=0,h-1 do for dx=0,w-1 do used[(y+dy)*def.width+x+dx+1]=true end end
rectangles[#rectangles+1]={x=x,y=y,w=w,h=h,color=palette[index],index=index}
end
end end
return{width=def.width,height=def.height,palette=palette,pixels=pixels,rectangles=rectangles,encodedBytes=#data+#palette*6}
end
local function rotate(u,v,turns)
for _=1,turns do u,v=1-v,u end;return{u=u,v=v}
end
local function clipUV(poly,a,b,sign)
local function side(p)return sign*((b.u-a.u)*(p.v-a.v)-(b.v-a.v)*(p.u-a.u))end
local out={};if#poly==0 then return out end
local p=poly[#poly];local dp=side(p)
for _,q in ipairs(poly)do
local dq=side(q)
if(dp>=-1e-10)~=(dq>=-1e-10)then
local t=dp/(dp-dq);out[#out+1]={u=p.u+(q.u-p.u)*t,v=p.v+(q.v-p.v)*t}
end
if dq>=-1e-10 then out[#out+1]=q end;p,dp=q,dq
end
return out
end
function P.bake(mesh,bindings,textures,budget)
assert(mesh and type(bindings)=="table","pixel material needs a mesh and bindings")
for key in pairs(bindings)do assert(key=="default"or(type(key)=="number"and key%1==0 and mesh.faces[key]),"unknown pixel material face")end
local output={vertices={},faces={}};local bound=0
local function append(points,source,color)
if#output.faces>=budget then return false end
local f={sourceFace=source,color=color};local base=#output.vertices
for i,p in ipairs(points)do output.vertices[#output.vertices+1]=p;f[i]=base+i end
output.faces[#output.faces+1]=f;return true
end
for fi,face in ipairs(mesh.faces)do
local binding=bindings[fi]or bindings.default
if not binding then
local points={};for _,index in ipairs(face)do points[#points+1]=mesh.vertices[index]end
if not append(points,fi,face.color or{1,1,1,1})then return nil,"pixel_face_budget"end
else
if type(binding)=="string"then binding={texture=binding}end
assert(type(binding)=="table"and textures[binding.texture],"unknown pixel texture")
local texture=textures[binding.texture];local turns=binding.rotation or 0
assert(type(turns)=="number"and turns%1==0 and turns>=0 and turns<=3,"invalid pixel UV rotation")
local uv=face.uv or(#face==4 and{{u=0,v=1},{u=1,v=1},{u=1,v=0},{u=0,v=0}}or{{u=0,v=1},{u=1,v=1},{u=.5,v=0}})
assert(#uv==#face,"pixel UV count must match face corners")
for _,p in ipairs(uv)do assert(E.util.finite(p.u)and E.util.finite(p.v)and p.u>=0 and p.u<=1 and p.v>=0 and p.v<=1,"pixel UV must be within 0..1")end
bound=bound+1
local quadFast=#face==4
if quadFast then
local du1,dv1=uv[2].u-uv[1].u,uv[2].v-uv[1].v
local du2,dv2=uv[4].u-uv[1].u,uv[4].v-uv[1].v
quadFast=(math.abs(du1)<1e-9 and math.abs(dv2)<1e-9)or(math.abs(dv1)<1e-9 and math.abs(du2)<1e-9)
local a,b,c,d=mesh.vertices[face[1]],mesh.vertices[face[2]],mesh.vertices[face[3]],mesh.vertices[face[4]]
for _,key in ipairs({"x","y","z"})do if math.abs(a[key]+c[key]-b[key]-d[key])>1e-9 then quadFast=false end end
if math.abs(uv[1].u+uv[3].u-uv[2].u-uv[4].u)>1e-9 or math.abs(uv[1].v+uv[3].v-uv[2].v-uv[4].v)>1e-9 then quadFast=false end
end
local minU,maxU,minV,maxV=1,0,1,0
for _,p in ipairs(uv)do minU=math.min(minU,p.u);maxU=math.max(maxU,p.u);minV=math.min(minV,p.v);maxV=math.max(maxV,p.v)end
for ti=2,quadFast and 2 or#face-1 do
local ci=quadFast and 4 or ti+1
local a,b,c=uv[1],uv[ti],uv[ci]
local det=(b.u-a.u)*(c.v-a.v)-(c.u-a.u)*(b.v-a.v)
assert(math.abs(det)>1e-10,"degenerate pixel UV triangle")
local va,vb,vc=mesh.vertices[face[1]],mesh.vertices[face[ti]],mesh.vertices[face[ci]]
for _,rect in ipairs(texture.rectangles)do
local l,r,t,bottom=rect.x/texture.width,(rect.x+rect.w)/texture.width,rect.y/texture.height,(rect.y+rect.h)/texture.height
local poly
if quadFast then
for _=1,turns do l,r,t,bottom=1-bottom,1-t,l,r end
l,r,t,bottom=math.max(l,minU),math.min(r,maxU),math.max(t,minV),math.min(bottom,maxV)
poly=r>l+1e-10 and bottom>t+1e-10 and{{u=l,v=t},{u=r,v=t},{u=r,v=bottom},{u=l,v=bottom}}or{}
else poly={rotate(l,t,turns),rotate(r,t,turns),rotate(r,bottom,turns),rotate(l,bottom,turns)}end
local sign=det>0 and 1 or-1
if not quadFast then poly=clipUV(poly,a,b,sign);poly=clipUV(poly,b,c,sign);poly=clipUV(poly,c,a,sign)end
local area=0
for i,p in ipairs(poly)do local q=poly[i%#poly+1];area=area+p.u*q.v-q.u*p.v end
if#poly>=3 and math.abs(area)>1e-10 then
local points={}
for _,p in ipairs(poly)do
local du,dv=p.u-a.u,p.v-a.v
local wb=(du*(c.v-a.v)-(c.u-a.u)*dv)/det
local wc=((b.u-a.u)*dv-du*(b.v-a.v))/det;local wa=1-wb-wc
points[#points+1]={x=va.x*wa+vb.x*wb+vc.x*wc,y=va.y*wa+vb.y*wb+vc.y*wc,z=va.z*wa+vb.z*wb+vc.z*wc}
end
if area*det<0 then local reversed={};for i=#points,1,-1 do reversed[#reversed+1]=points[i]end;points=reversed end
if#points<=4 then
if not append(points,fi,rect.color)then return nil,"pixel_face_budget"end
else for i=2,#points-1 do if not append({points[1],points[i],points[i+1]},fi,rect.color)then return nil,"pixel_face_budget"end end end
end
end
end
end
end
return output,bound
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local M=E.math3d
local axes={"x","y","z"}
local function copy(v)return M.vec(v.x,v.y,v.z)end
local function same(a,b)return a.x==b.x and a.y==b.y and a.z==b.z end
local function bounds(vertices)
local lo,hi=M.vec(math.huge,math.huge,math.huge),M.vec(-math.huge,-math.huge,-math.huge)
for _,v in ipairs(vertices)do for _,a in ipairs(axes)do lo[a]=math.min(lo[a],v[a]);hi[a]=math.max(hi[a],v[a])end end
return{min=lo,max=hi}
end
function E.boxMesh(size,color)
local s=(size or 1)/2
return{vertices={M.vec(-s,-s,-s),M.vec(s,-s,-s),M.vec(s,s,-s),M.vec(-s,s,-s),
M.vec(-s,-s,s),M.vec(s,-s,s),M.vec(s,s,s),M.vec(-s,s,s)},faces={
{1,4,3,2,color=color},{5,6,7,8,color=color},{1,5,8,4,color=color},
{2,3,7,6,color=color},{4,8,7,3,color=color},{1,2,6,5,color=color}}}
end
local function validateMesh(mesh)
if not mesh then return 0 end
assert(type(mesh.vertices)=="table"and#mesh.vertices>=3 and#mesh.vertices<=8192,"invalid 3D mesh vertices")
assert(type(mesh.faces)=="table"and#mesh.faces>=1 and#mesh.faces<=4096,"invalid 3D mesh faces")
for _,v in ipairs(mesh.vertices)do assert(M.finite(v)and M.length(v)<100000,"invalid 3D vertex")end
for _,f in ipairs(mesh.faces)do
assert(#f>=3 and#f<=4,"3D faces must be convex triangles or quads")
for _,i in ipairs(f)do assert(type(i)=="number"and i%1==0 and mesh.vertices[i],"invalid 3D face index")end
assert(f.surfaceGroup==nil or(type(f.surfaceGroup)=="string"and#f.surfaceGroup<=80),"invalid 3D surface group")
local c=f.color or{1,1,1,1}
for i=1,4 do assert(E.util.finite(c[i])and c[i]>=0 and c[i]<=1,"invalid 3D face color")end
end
return#mesh.faces
end
function E.newScene3D(options)
options=options or{}
local self={nodes={},order={},revision=0,shadingRevision=0,faceCount=0,closed=false,pixelTextures={}}
local maxNodes,maxFaces=options.maxNodes or 512,options.maxFaces or 4096
assert(maxNodes%1==0 and maxNodes>=1 and maxNodes<=1024 and maxFaces%1==0 and maxFaces>=1 and maxFaces<=4096,"invalid 3D budget")
local camera={position=M.vec(6,4,8),target=M.vec(),up=M.vec(0,1,0),fov=math.pi/4,near=.1,far=100}
local viewport={x=0,y=0,w=options.width or 640,h=options.height or 600}
local synced=-1;local drawCache,drawRevision={},-1
local cameraVersion,worldVersion,nextOrder=0,0,0
local transformedNodes,projectedNodes,culledNodes,paintedVertices,projectedVertices=0,0,0,0,0
local cameraCache,index,world
function self.invalidate()self.revision=self.revision+1 end
function self.invalidateShading()self.shadingRevision=self.shadingRevision+1 end
function self.get(id)return self.nodes[id]end
function self.definePixelTexture(id,definition)
if self.closed then return false,"scene_closed"end
assert(E.pixelMaterials,"pixel-materials package is required")
assert(type(id)=="string"and#id>0 and#id<=80,"invalid pixel texture ID")
if self.pixelTextures[id]then return false,"pixel_texture_exists"end
local count=0;for _ in pairs(self.pixelTextures)do count=count+1 end
if count>=32 then return false,"pixel_texture_budget"end
self.pixelTextures[id]=E.pixelMaterials.decode(definition);return true
end
function self.setPixelMaterials(id,bindings)
if self.closed then return false,"scene_closed"end
assert(E.pixelMaterials,"pixel-materials package is required")
local n=assert(self.nodes[id],"unknown 3D node");assert(n.mesh,"pixel material needs a mesh")
if bindings==nil then
self.faceCount=self.faceCount-n.faceCount+#n.mesh.faces;n.faceCount=#n.mesh.faces
n.paintMesh=nil;n.paintVertices=nil;n.pixelBindings=nil
else
local painted,why=E.pixelMaterials.bake(n.mesh,bindings,self.pixelTextures,maxFaces-self.faceCount+n.faceCount)
if not painted then return false,why end
self.faceCount=self.faceCount-n.faceCount+#painted.faces;n.faceCount=#painted.faces
n.paintMesh=painted;n.pixelBindings=E.util.copy(bindings)
end
n.poseVersion=n.poseVersion+1;self.invalidate();return true
end
function self.create(id,spec)
if self.closed then return nil,"scene_closed"end
assert(type(id)=="string"and#id>0 and#id<=100 and not self.nodes[id],"invalid or duplicate 3D node id")
assert(#self.order<maxNodes,"3D node budget exceeded")
spec=spec or{};local nfaces=validateMesh(spec.mesh)
assert(self.faceCount+nfaces<=maxFaces,"3D mesh face budget exceeded")
assert(not spec.parent or self.nodes[spec.parent],"missing 3D parent")
local n={id=id,parent=spec.parent,mesh=spec.mesh,position=copy(spec.position or M.vec()),rotation=copy(spec.rotation or M.vec()),
scale=copy(spec.scale or M.vec(1,1,1)),visible=spec.visible~=false,pickable=spec.pickable~=false,tag=spec.tag,faceCount=nfaces,
velocity=spec.velocity and copy(spec.velocity),collider=spec.collider==true,tint={1,1,1,1},poseVersion=1,tintVersion=1}
nextOrder=nextOrder+1;n.ordinal=nextOrder
M.transform(n.position,n.rotation,n.scale)
assert(not n.velocity or M.finite(n.velocity),"invalid 3D velocity")
self.nodes[id]=n;self.order[#self.order+1]=n;self.faceCount=self.faceCount+nfaces;self.invalidate();return n
end
function self.setTransform(id,spec)
if self.closed then return false end
local n=assert(self.nodes[id],"unknown 3D node")
local p,r,s=spec.position or n.position,spec.rotation or n.rotation,spec.scale or n.scale
assert(M.finite(p)and M.finite(r)and M.finite(s)and s.x>0 and s.y>0 and s.z>0,"invalid 3D transform")
if same(p,n.position)and same(r,n.rotation)and same(s,n.scale)then return true end
n.position,n.rotation,n.scale=copy(p),copy(r),copy(s)
n.poseVersion=n.poseVersion+1
self.invalidate();return true
end
function self.setParent(id,parent)
if self.closed then return false end
local n=assert(self.nodes[id],"unknown 3D node")
local p=parent and assert(self.nodes[parent],"missing 3D parent")
local depth=0
while p do assert(p~=n,"3D parent cycle");depth=depth+1;assert(depth<32,"3D hierarchy too deep");p=p.parent and self.nodes[p.parent]end
if n.parent==parent then return true end
n.parent=parent;n.poseVersion=n.poseVersion+1;self.invalidate();return true
end
function self.setVisible(id,visible)
if self.closed then return false end
local n=assert(self.nodes[id],"unknown 3D node")
if n.visible==(visible==true)then return true end
n.visible=visible==true;n.poseVersion=n.poseVersion+1;self.invalidate();return true
end
function self.setTint(id,color)
if self.closed then return false end
for i=1,4 do assert(E.util.finite(color[i])and color[i]>=0 and color[i]<=1,"invalid 3D tint")end
local n=self.nodes[id];local old=n.tint
if old[1]==color[1]and old[2]==color[2]and old[3]==color[3]and old[4]==color[4]then return true end
n.tint={unpack(color)};n.tintVersion=n.tintVersion+1;self.invalidateShading();return true
end
function self.remove(id)
if self.closed or not self.nodes[id]then return false end
local removed={[id]=true};local changed=true
while changed do changed=false;for _,n in ipairs(self.order)do if n.parent and removed[n.parent]and not removed[n.id]then removed[n.id]=true;changed=true end end end
local keep={}
for _,n in ipairs(self.order)do if removed[n.id]then
if self.effects then self.effects.set(n.id,nil)end
if index then index.remove(n.id)end
self.nodes[n.id]=nil;self.faceCount=self.faceCount-n.faceCount else keep[#keep+1]=n end end
self.order=keep;self.invalidate();return true
end
function self.clear()
if world and not world.closed then world.dispose()end
if index then index.clear()end
if self.effects then self.effects.clear()end
self.nodes={};self.order={};self.faceCount=0;self.invalidate()
end
function self.setCamera(spec)
if self.closed then return false end
local c={position=copy(spec.position or camera.position),target=copy(spec.target or camera.target),up=copy(spec.up or camera.up),
fov=spec.fov or camera.fov,near=spec.near or camera.near,far=spec.far or camera.far}
assert(M.finite(c.position)and M.finite(c.target)and M.finite(c.up),"invalid 3D camera")
assert(E.util.finite(c.fov)and c.fov>.05 and c.fov<3 and E.util.finite(c.near)and E.util.finite(c.far)and c.near>0 and c.far>c.near,"invalid 3D camera lens")
assert(M.length(M.cross(M.sub(c.target,c.position),c.up))>1e-8,"degenerate 3D camera")
if same(c.position,camera.position)and same(c.target,camera.target)and same(c.up,camera.up)and
c.fov==camera.fov and c.near==camera.near and c.far==camera.far then return true end
camera=c;cameraVersion=cameraVersion+1;self.invalidate();return true
end
function self.getCamera()return E.util.copy(camera)end
local function viewState()
if cameraCache and cameraCache.version==cameraVersion then return cameraCache end
local f=M.unit(M.sub(camera.target,camera.position));local r=M.unit(M.cross(f,camera.up));local u=M.cross(r,f)
local p=camera.position;local tan=math.tan(camera.fov/2);local aspect=viewport.w/viewport.h;local focal=viewport.h/(2*tan)
local near,far=camera.near,camera.far
local cx,cy=viewport.x+viewport.w/2,viewport.y+viewport.h/2
local planes={}
local function plane(x,y,z,offset)planes[#planes+1]={x,y,z,-x*p.x-y*p.y-z*p.z+(offset or 0)}end
plane(f.x,f.y,f.z,-near);plane(-f.x,-f.y,-f.z,far)
plane(f.x*tan*aspect+r.x,f.y*tan*aspect+r.y,f.z*tan*aspect+r.z)
plane(f.x*tan*aspect-r.x,f.y*tan*aspect-r.y,f.z*tan*aspect-r.z)
plane(f.x*tan+u.x,f.y*tan+u.y,f.z*tan+u.z);plane(f.x*tan-u.x,f.y*tan-u.y,f.z*tan-u.z)
local project=function(x,y,z)
x,y,z=x-p.x,y-p.y,z-p.z;local depth=x*f.x+y*f.y+z*f.z
if depth<near or depth>far then return nil end
return cx+(x*r.x+y*r.y+z*r.z)*focal/depth,cy-(x*u.x+y*u.y+z*u.z)*focal/depth,depth,focal
end
cameraCache={version=cameraVersion,r=r,u=u,f=f,tan=tan,aspect=aspect,focal=focal,cx=cx,cy=cy,planes=planes,project=project,
clip={function(q)return q.z-near end,function(q)return far-q.z end,
function(q)return q.z*tan*aspect+q.x end,function(q)return q.z*tan*aspect-q.x end,
function(q)return q.z*tan+q.y end,function(q)return q.z*tan-q.y end}}
return cameraCache
end
function self.projector()return viewState().project,viewport end
function self.setViewport(v)
assert(E.util.finite(v.x)and E.util.finite(v.y)and E.util.finite(v.w)and E.util.finite(v.h)and v.w>0 and v.h>0,"invalid 3D viewport")
if v.x==viewport.x and v.y==viewport.y and v.w==viewport.w and v.h==viewport.h then return end
viewport={x=v.x,y=v.y,w=v.w,h=v.h};cameraVersion=cameraVersion+1;self.invalidate()
end
function self.getViewport()return E.util.copy(viewport)end
function self.orbit(yaw,pitch,distance,target)
assert(E.util.finite(yaw)and E.util.finite(pitch)and E.util.finite(distance)and distance>0,"invalid camera orbit")
target=target or camera.target;pitch=E.util.clamp(pitch,-1.5,1.5)
self.setCamera({target=target,position=M.add(target,M.vec(math.sin(yaw)*math.cos(pitch)*distance,math.sin(pitch)*distance,math.cos(yaw)*math.cos(pitch)*distance))})
end
local function basis()
local v=viewState();return v.r,v.u,v.f
end
function self.project(point)
local x,y,z=viewState().project(point.x,point.y,point.z);return x,y,z
end
function self.screenRay(x,y)
assert(E.util.finite(x)and E.util.finite(y),"invalid 3D pointer")
local r,u,f=basis();local focal=viewport.h/(2*math.tan(camera.fov/2))
return copy(camera.position),M.unit(M.add(f,M.add(M.mul(r,(x-viewport.x-viewport.w/2)/focal),M.mul(u,-(y-viewport.y-viewport.h/2)/focal))))
end
local function sync()
if synced==self.revision then return end
transformedNodes=0
local visiting={}
local function update(n,depth)
if n.synced==self.revision then return end
assert(depth<=32 and not visiting[n.id],"invalid 3D hierarchy")
visiting[n.id]=true
local p=n.parent and assert(self.nodes[n.parent],"missing 3D parent")
if p then update(p,depth+1)end
local parentVersion=p and p.worldVersion or 0
if n.cachedPose~=n.poseVersion or n.cachedParent~=parentVersion then
local localMatrix=M.transform(n.position,n.rotation,n.scale)
n.matrix=p and M.compose(p.matrix,localMatrix)or localMatrix;n.worldVisible=n.visible and(not p or p.worldVisible)
n.vertices=n.vertices or{};local m=n.matrix
if n.mesh then
for i,v in ipairs(n.mesh.vertices)do
local w=n.vertices[i]or{};n.vertices[i]=w
w.x=m[1]*v.x+m[2]*v.y+m[3]*v.z+m[4];w.y=m[5]*v.x+m[6]*v.y+m[7]*v.z+m[8];w.z=m[9]*v.x+m[10]*v.y+m[11]*v.z+m[12]
end
n.bounds=bounds(n.vertices);n.normals=n.normals or{}
for i,face in ipairs(n.mesh.faces)do
local a,b,c=n.vertices[face[1]],n.vertices[face[2]],n.vertices[face[3]]
n.normals[i]=M.unit(M.cross(M.sub(b,a),M.sub(c,a)))
end
end
worldVersion=worldVersion+1;n.worldVersion=worldVersion;n.cachedPose=n.poseVersion;n.cachedParent=parentVersion
transformedNodes=transformedNodes+1
end
if index and n.bounds and n.indexWorld~=n.worldVersion then index.set(n);n.indexWorld=n.worldVersion end
n.synced=self.revision;visiting[n.id]=nil
end
for _,n in ipairs(self.order)do update(n,1)end;synced=self.revision
end
function self.worldPoint(id,point)sync();return M.point(assert(self.nodes[id],"unknown 3D node").matrix,point)end
function self.raycast(origin,direction,limit)
assert(M.finite(origin)and M.finite(direction)and M.length(direction)>1e-9,"invalid 3D ray")
sync();direction=M.unit(direction);local hit,best=nil,limit or math.huge
for _,n in ipairs(index and index.ray(origin,direction,best)or self.order)do
if n.worldVisible and n.pickable and n.mesh and M.rayBox(origin,direction,n.bounds,best)then
for fi,f in ipairs(n.mesh.faces)do
local a,b,c=n.vertices[f[1]],n.vertices[f[2]],n.vertices[f[3]]
local normal=M.unit(M.cross(M.sub(b,a),M.sub(c,a)))
if f.doubleSided or M.dot(normal,direction)<0 then
for i=2,#f-1 do
local t=M.rayTriangle(origin,direction,a,n.vertices[f[i]],n.vertices[f[i+1]])
if t and t<best then best=t;hit={id=n.id,tag=n.tag,face=fi,faceTag=f.tag,distance=t,normal=normal,point=M.add(origin,M.mul(direction,t))}end
end
end
end
end
end
return hit
end
function self.pick(x,y)
if x<viewport.x or x>viewport.x+viewport.w or y<viewport.y or y>viewport.y+viewport.h then return nil end
local o,d=self.screenRay(x,y);local _,_,f=basis();local k=M.dot(d,f)
local start=M.add(o,M.mul(d,camera.near/k))
local h=self.raycast(start,d,(camera.far-camera.near)/k)
if h then h.distance=h.distance+camera.near/k end;return h
end
function self.queryAABB(box)
assert(M.finite(box.min)and M.finite(box.max),"invalid 3D bounds")
sync();local out={};for _,n in ipairs(index and index.query(box)or self.order)do if n.collider and n.bounds and M.overlap(box,n.bounds)then out[#out+1]=n.id end end;return out
end
function self.sweepAABB(box,delta,ignoreId)
assert(M.finite(box.min)and M.finite(box.max)and M.finite(delta),"invalid 3D sweep")
sync();local best,hit=1,nil
for _,n in ipairs(index and index.query(E.sweptBounds3D(box,delta))or self.order)do if n.id~=ignoreId and n.collider and n.bounds then
local t,normal=M.sweepBox(box,delta,n.bounds)
if t and t<=best then best=t;hit={id=n.id,time=t,normal=normal}end
end end;return hit
end
function self.step(dt)
if self.closed then return end
assert(E.util.finite(dt)and dt>=0 and dt<=.25,"invalid 3D timestep")
local changed=false
for _,n in ipairs(self.order)do local v=n.velocity
if dt>0 and v and(v.x~=0 or v.y~=0 or v.z~=0)then
local p=n.position;p.x,p.y,p.z=p.x+v.x*dt,p.y+v.y*dt,p.z+v.z*dt;n.poseVersion=n.poseVersion+1;changed=true
end
end
if self.effects then self.effects.update(dt)end
if changed then self.invalidate()end
end
function self.setVelocity(id,velocity)
local n=assert(self.nodes[id],"unknown 3D node")
assert(velocity==nil or M.finite(velocity),"invalid 3D velocity");n.velocity=velocity and copy(velocity)
end
local function clip(poly,plane)
local out={};if#poly==0 then return out end
local a=poly[#poly];local da=plane(a)
for _,b in ipairs(poly)do
local db=plane(b)
if(da>=0)~=(db>=0)then out[#out+1]=M.add(a,M.mul(M.sub(b,a),da/(da-db)))end
if db>=0 then out[#out+1]=b end
a,da=b,db
end
return out
end
local function inFrustum(box,planes)
for _,p in ipairs(planes)do
local x=p[1]>=0 and box.max.x or box.min.x
local y=p[2]>=0 and box.max.y or box.min.y
local z=p[3]>=0 and box.max.z or box.min.z
if p[1]*x+p[2]*y+p[3]*z+p[4]<-1e-8 then return false end
end
return true
end
local light=M.unit(M.vec(-.4,.8,1));local shadeRevision=-1
local function recolor()
local fogRevision=self.effects and self.effects.fogRevision or 0
for _,n in ipairs(self.order)do if n.renderVisible and(n.drawColorsDirty or n.colorTint~=n.tintVersion or
n.colorEffect~=n.effectRevision or n.colorFog~=fogRevision)then
local coefficients={}
for _,f in ipairs(n.drawFaces)do
local index=f.sourceFace;local c=coefficients[index]
if not c then
local source=n.mesh.faces[index];local normal=n.normals[index]
local diffuse=source.unlit and 1 or(.48+.52*math.max(0,M.dot(normal,light)))
c=self.effects and self.effects.coefficients(n,index,normal,camera.position,f.depth)or{0,0,0,0,0,0,0}
c.diffuse=diffuse;coefficients[index]=c
end
for j=1,3 do
local value=E.util.clamp((f.baseColor[j]*c.diffuse+c[j])*n.tint[j],0,1)
f.color[j]=value+(c[j+4]-value)*c[4]
end
f.color[4]=f.baseColor[4]*n.tint[4];f.colorRevision=self.shadingRevision
end
n.drawColorsDirty=false;n.colorTint=n.tintVersion;n.colorEffect=n.effectRevision;n.colorFog=fogRevision
end end
shadeRevision=self.shadingRevision
end
function self.renderList()
if self.closed then return{}end
projectedNodes,paintedVertices,projectedVertices=0,0,0
if drawRevision==self.revision then if shadeRevision~=self.shadingRevision then recolor()end;return drawCache end
sync();local view=viewState();local r,u,forward=view.r,view.u,view.f;local tan,aspect=view.tan,view.aspect
local focal=view.focal;local out={};culledNodes=0
local cx,cy=view.cx,view.cy;local planes=view.clip
for _,n in ipairs(self.order)do
n.renderVisible=n.worldVisible and n.mesh and inFrustum(n.bounds,view.planes)
if n.worldVisible and n.mesh and not n.renderVisible then culledNodes=culledNodes+1 end
if n.renderVisible then
local displayMesh=n.paintMesh or n.mesh
if n.paintMesh and n.paintWorld~=n.worldVersion then
local m=n.matrix;n.paintVertices=n.paintVertices or{}
for i,v in ipairs(n.paintMesh.vertices)do
local w=n.paintVertices[i]or{};n.paintVertices[i]=w
w.x=m[1]*v.x+m[2]*v.y+m[3]*v.z+m[4];w.y=m[5]*v.x+m[6]*v.y+m[7]*v.z+m[8];w.z=m[9]*v.x+m[10]*v.y+m[11]*v.z+m[12]
end
for i=#n.paintVertices,#n.paintMesh.vertices+1,-1 do n.paintVertices[i]=nil end
n.paintWorld=n.worldVersion;paintedVertices=paintedVertices+#n.paintMesh.vertices
end
local displayVertices=n.paintMesh and n.paintVertices or n.vertices
if n.drawWorld~=n.worldVersion or n.drawCamera~=cameraVersion then
projectedNodes=projectedNodes+1;n.projected=n.projected or{};local faces={}
projectedVertices=projectedVertices+#displayVertices
local cv=n.projected;local cp=camera.position
for i,v in ipairs(displayVertices)do
local x,y,z=v.x-cp.x,v.y-cp.y,v.z-cp.z;local q=cv[i]or{};cv[i]=q
q.x=x*r.x+y*r.y+z*r.z;q.y=x*u.x+y*u.y+z*u.z;q.z=x*forward.x+y*forward.y+z*forward.z
q.inside=q.z>=camera.near and q.z<=camera.far and math.abs(q.x)<=q.z*tan*aspect and math.abs(q.y)<=q.z*tan
if q.inside then q.screen=q.screen or{};q.screen.x=cx+q.x*focal/q.z;q.screen.y=cy-q.y*focal/q.z end
end
local surfaceDepths={}
for sourceIndex,source in ipairs(n.mesh.faces)do
local group=source.surfaceGroup or(n.paintMesh and("pixel:"..sourceIndex))
if group and not surfaceDepths[group]then
local depth=0
for _,i in ipairs(source)do local v=n.vertices[i];depth=depth+(v.x-cp.x)*forward.x+(v.y-cp.y)*forward.y+(v.z-cp.z)*forward.z end
surfaceDepths[group]=depth/#source
end end
for fi,face in ipairs(displayMesh.faces)do
local source=n.mesh.faces[face.sourceFace or fi]
local surfaceGroup=source.surfaceGroup or(n.paintMesh and("pixel:"..(face.sourceFace or fi)))
local a=displayVertices[face[1]];local normal=n.normals[face.sourceFace or fi]
if source.doubleSided or normal.x*(cp.x-a.x)+normal.y*(cp.y-a.y)+normal.z*(cp.z-a.z)>1e-9 then
local inside=true;for _,i in ipairs(face)do if not cv[i].inside then inside=false;break end end
local points,depth={},0
if inside then
for _,i in ipairs(face)do points[#points+1]=cv[i].screen;depth=depth+cv[i].z end
else
local poly={};for _,i in ipairs(face)do poly[#poly+1]=cv[i]end
for _,plane in ipairs(planes)do poly=clip(poly,plane);if#poly<3 then break end end
if#poly>=3 then for _,v in ipairs(poly)do points[#points+1]={x=cx+v.x*focal/v.z,y=cy-v.y*focal/v.z};depth=depth+v.z end end
end
if#points>=3 then
faces[#faces+1]={points=points,depth=surfaceGroup and surfaceDepths[surfaceGroup]or depth/#points,
surfaceGroup=surfaceGroup,sourceFace=face.sourceFace or fi,order=n.ordinal*4096+fi,id=n.id,face=fi,key="g:"..n.id..":"..fi,
baseColor=face.color or{1,1,1,1},color={}}
end
end
end
n.drawFaces=faces;n.drawWorld=n.worldVersion;n.drawCamera=cameraVersion;n.drawColorsDirty=true
end
for _,f in ipairs(n.drawFaces)do out[#out+1]=f end
end end
table.sort(out,function(a,b)if math.abs(a.depth-b.depth)<1e-8 then return a.order<b.order end;return a.depth>b.depth end)
drawCache,drawRevision=out,self.revision;recolor();return out
end
function self.stats()local out={scene3DNodes=#self.order,scene3DFaces=self.faceCount,scene3DVisibleFaces=#drawCache,scene3DTransformedNodes=transformedNodes,
scene3DProjectedNodes=projectedNodes,scene3DCulledNodes=culledNodes,scene3DPaintedVertices=paintedVertices,scene3DProjectedVertices=projectedVertices}
if index then for k,v in pairs(index.stats())do out[k]=v end end
if world and not world.closed then for k,v in pairs(world.stats())do out[k]=v end end;return out
end
function self.dispose()self.clear();self.closed=true;drawCache={}end
if E.newSurfaceEffects3D then self.effects=E.newSurfaceEffects3D(self)end
if E.newWorld3D then
function self.setSpatialIndex(cellSize)
index=cellSize and E.newSpatialIndex3D(cellSize)or nil
for _,n in ipairs(self.order)do n.indexWorld=nil end;self.invalidate()
end
function self.moveAndSlide(id,delta,opts)return E.moveAndSlide3D(self,id,delta,opts)end
function self.createWorld(opts)
assert(not world or world.closed,"only one active streamed world per scene")
world=E.newWorld3D(self,opts);return world
end
end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
function E.newWoWScene3D(session,parent,options,cache)
options=options or{};cache=cache or{pool={}}
local width,height=session.content.viewport.width,session.content.viewport.height
local limits=session.content.limits or{}
local scene=E.newScene3D({width=width,height=height,maxNodes=limits.maxScene3DNodes or 512,maxFaces=limits.maxScene3DFaces or 4096})
if E.newParticles3D then scene.particles=E.newParticles3D(scene,session.content.particles3d,limits)end
if options.viewport then scene.setViewport(options.viewport)end
local root=cache.root
if not root then root=G.CreateFrame("Frame",nil,parent);cache.root=root end
root:ClearAllPoints();root:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0);root:SetSize(width,height)
root:SetFrameLevel(parent:GetFrameLevel()+100);root:EnableMouse(false);root:Show()
local input=cache.input
if not input then input=G.CreateFrame("Frame",nil,root);cache.input=input end
input:EnableMouse(true)
if input.EnableMouseWheel then input:EnableMouseWheel(true)end
input:SetFrameLevel(root:GetFrameLevel()+4097)
local callback,drag,lastRevision,lastScale,lastParticleRevision=nil,nil,-1,nil,-1
local lastShadingRevision=-1
local drawn,dropped,batchCount=0,0,0
local selfViewportX,selfViewportY,selfViewportW,selfViewportH
local byKey,free,commands={},{},{}
cache.frames=cache.frames or{}
local batches,freeFrames={},{}
for _,h in ipairs(cache.pool)do h.texture:Hide();h.visible=false;free[#free+1]=h end
for _,b in ipairs(cache.frames)do b.frame:Hide();b.visible=false;freeFrames[#freeFrames+1]=b end
local defaultUV={0,1,0,1}
local function point()
if not G.GetCursorPosition or not root.GetLeft or not root.GetTop then return nil end
local left,top=root:GetLeft(),root:GetTop();if not left or not top then return nil end
local x,y=G.GetCursorPosition();local scale=root:GetEffectiveScale()
return x/scale-left,top-y/scale
end
local function send(event)
if callback and not session.stopping and not session.paused and not scene.closed then session.safe("scene3d.pointer",callback,event)end
end
local function release(x,y,cancelled)
if not drag then return end
local old=drag;drag=nil
send({phase=cancelled and"cancel"or"up",x=x or old.x,y=y or old.y,button=old.button})
end
input:SetScript("OnMouseDown",function(_,button)
if session.paused or session.stopping then return end
local x,y=point();if not x then return end
drag={button=button,x=x,y=y};send({phase="down",x=x,y=y,button=button})
end)
input:SetScript("OnMouseUp",function(_,button)
if drag and drag.button==button then local x,y=point();release(x,y)end
end)
input:SetScript("OnMouseWheel",function(_,delta)
local x,y=point();if x then send({phase="wheel",x=x,y=y,delta=delta})end
end)
input:SetScript("OnHide",function()release(nil,nil,true)end)
scene.inputFrame=input;scene.cache=cache
function scene.onPointer(fn)assert(fn==nil or type(fn)=="function","invalid 3D input callback");callback=fn end
function scene.cancelPointer()drag=nil end
local function batch(key,level)
local b=batches[key]
if not b then
b=table.remove(freeFrames)
if not b then
assert(#cache.frames<4096,"3D batch frame budget exceeded")
local frame=G.CreateFrame("Frame",nil,root);frame:EnableMouse(false)
frame:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
b={frame=frame};cache.frames[#cache.frames+1]=b
end
batches[key]=b
end
b.key=key
if b.w~=width or b.h~=height then b.frame:SetSize(width,height);b.w,b.h=width,height end
if b.level~=level then b.frame:SetFrameLevel(level);b.level=level end
if not b.visible then b.frame:Show();b.visible=true end;return b
end
local function acquire(key,b)
local h=byKey[key]
if not h then
h=table.remove(free)
if not h then
local texture=root:CreateTexture(nil,"ARTWORK")
assert(texture.SetVertexOffset and texture.SetParent,"3D rendering requires movable Texture regions")
if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false);texture:SetTexelSnappingBias(0)end
texture:Hide();h={texture=texture,visible=false};cache.pool[#cache.pool+1]=h
end
byKey[key]=h
end
if h.frame~=b.frame then
h.texture:SetParent(b.frame);h.frame=b.frame;h.anchored=false;h.geometryFace=nil
end
h.batchKey=b.key;h.drawKey=key;h.level=b.level
return h
end
local function paintColor(h,color,revision)
local old=h.color
if not old or old[1]~=color[1]or old[2]~=color[2]or old[3]~=color[3]or old[4]~=color[4]then
h.texture:SetVertexColor(unpack(color));h.color=h.color or{}
for i=1,4 do h.color[i]=color[i]end
end
h.colorRevision=revision
end
local function polygon(points,color,material,key,face,b)
if drawn>=4096 then dropped=dropped+1;return end
drawn=drawn+1;local h=acquire(key,b)
if not material and h.geometryFace==face then
if h.colorRevision~=face.colorRevision then paintColor(h,color,face.colorRevision)end
if not h.visible then h.texture:Show();h.visible=true end;return
end
h.geometryFace=not material and face or nil
local a,b,c,d=points[1],points[2],points[3],points[4]or points[3]
local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
for _,p in ipairs(points)do minX=math.min(minX,p.x);minY=math.min(minY,p.y);maxX=math.max(maxX,p.x);maxY=math.max(maxY,p.y)end
local w,ht=math.max(.01,maxX-minX),math.max(.01,maxY-minY)
local t=h.texture
if not h.anchored or h.x~=minX or h.y~=minY then
t:ClearAllPoints();t:SetPoint("TOPLEFT",h.frame,"TOPLEFT",minX,-minY);h.x,h.y=minX,minY;h.anchored=true
end
if h.w~=w or h.h~=ht then t:SetSize(w,ht);h.w,h.h=w,ht end
local texture=material and material.texture or"Interface\\Buttons\\WHITE8X8"
local blend=material and material.blend or"BLEND"
if h.source~=texture then t:SetTexture(texture);h.source=texture;h.uv=nil end
if h.blend~=blend then t:SetBlendMode(blend);h.blend=blend end
local uv=material and material.texCoord or defaultUV
local old=h.uv
if not old or old[1]~=uv[1]or old[2]~=uv[2]or old[3]~=uv[3]or old[4]~=uv[4]then
t:SetTexCoord(unpack(uv));h.uv={unpack(uv)}
end
local coordinates={a.x-minX,-(a.y-minY),d.x-minX,ht-(d.y-minY),b.x-minX-w,-(b.y-minY),c.x-minX-w,ht-(c.y-minY)}
local vertices=h.vertices
for i=1,4 do
local j=i*2-1
if not vertices or vertices[j]~=coordinates[j]or vertices[j+1]~=coordinates[j+1]then t:SetVertexOffset(i,coordinates[j],coordinates[j+1])end
end
h.vertices=coordinates
paintColor(h,color,face.colorRevision)
if not h.visible then t:Show();h.visible=true end
end
function scene.render(alpha)
if scene.closed or session.stopping then return end
local scale=math.max(.1,math.min(parent:GetWidth()/width,parent:GetHeight()/height))
if lastScale~=scale then root:SetScale(scale)end
local v=scene.getViewport()
if selfViewportX~=v.x or selfViewportY~=v.y or selfViewportW~=v.w or selfViewportH~=v.h then
input:ClearAllPoints();input:SetPoint("TOPLEFT",root,"TOPLEFT",v.x,-v.y);input:SetSize(v.w,v.h)
selfViewportX,selfViewportY,selfViewportW,selfViewportH=v.x,v.y,v.w,v.h
end
input:Show()
if session.paused then drag=nil
elseif drag then
local x,y=point()
if x then
if G.IsMouseButtonDown and not G.IsMouseButtonDown(drag.button)then release(x,y)
elseif x~=drag.x or y~=drag.y then
local event={phase="move",x=x,y=y,dx=x-drag.x,dy=y-drag.y,button=drag.button}
drag.x,drag.y=x,y;send(event)
end
end
end
if session.stopping then return end
local fx=scene.particles
local particleRevision=fx and fx.revision or 0
if lastRevision==scene.revision and lastScale==scale and lastParticleRevision==particleRevision and(not fx or#fx.particles==0 or session.paused)then
if lastShadingRevision~=scene.shadingRevision then
scene.renderList()
for _,h in pairs(byKey)do local face=h.geometryFace
if face and h.colorRevision~=face.colorRevision then paintColor(h,face.color,face.colorRevision)end
end
lastShadingRevision=scene.shadingRevision
end
return
end
drawn,dropped=0,0
local geometry=scene.renderList();local geometryDraws=0
for _,face in ipairs(geometry)do geometryDraws=geometryDraws+(#face.points<=4 and 1 or#face.points-2)end
local started=session.host.profileMS()
local particles=fx and fx.renderList(session.paused and 1 or alpha or 1,math.max(0,4096-geometryDraws))or{}
session.perf.record("particles3DProjectMs",session.host.profileMS()-started)
local gi,pi=1,1;local particleDrawMS=0;local desired={};local count=0
local function command(face,points,key,isParticle)
if count>=4096 then dropped=dropped+1;return end
count=count+1;local c=commands[count]or{};commands[count]=c
c.face,c.points,c.key,c.particle=face,points,key,isParticle;desired[key]=true
end
while gi<=#geometry or pi<=#particles do
local isParticle=particles[pi]and(not geometry[gi]or particles[pi].depth>geometry[gi].depth)
local face=isParticle and particles[pi]or geometry[gi]
if#face.points<=4 then command(face,face.points,face.key,isParticle)
else for i=2,#face.points-1 do command(face,{face.points[1],face.points[i],face.points[i+1]},face.key..":"..i,false)end end
if isParticle then pi=pi+1 else gi=gi+1 end
end
for key,h in pairs(byKey)do
if not desired[key]then h.texture:Hide();h.visible=false;byKey[key]=nil;free[#free+1]=h end
end
local wanted,segments,ordered={},{},{};local previous,activeBatch
batchCount=0
for i=1,count do
local c=commands[i]
local base=c.particle and(c.face.blend=="ADD"and"additive"or c.key)or("surface:"..c.face.id..":"..c.face.sourceFace)
if base~=previous then
segments[base]=(segments[base]or 0)+1;activeBatch=base..":"..segments[base]
batchCount=batchCount+1;wanted[activeBatch]=true;ordered[batchCount]=activeBatch;previous=base
end
c.batchKey=activeBatch
end
for key,b in pairs(batches)do if not wanted[key]then b.frame:Hide();b.visible=false;batches[key]=nil;freeFrames[#freeFrames+1]=b end end
local baseLevel=root:GetFrameLevel()
for i,key in ipairs(ordered)do batch(key,baseLevel+i)end
local measure=session.perf.phase and session.perf.phase.measuring
for i=1,count do
local c=commands[i];local before=c.particle and measure and session.host.profileMS()
polygon(c.points,c.face.color,c.particle and c.face or nil,c.key,c.face,batches[c.batchKey])
if before then particleDrawMS=particleDrawMS+session.host.profileMS()-before end
end
for i=#commands,count+1,-1 do commands[i]=nil end
session.perf.record("particles3DDrawMs",particleDrawMS)
lastRevision,lastScale,lastParticleRevision=scene.revision,scale,particleRevision
lastShadingRevision=scene.shadingRevision
end
local coreStats,coreDispose=scene.stats,scene.dispose
function scene.stats()
local out=coreStats();out.scene3DDraws=drawn;out.scene3DPooledQuads=#cache.pool;out.scene3DDropped=dropped;out.scene3DNativeFrames=batchCount;out.scene3DPooledFrames=#cache.frames
if scene.particles then for key,value in pairs(scene.particles.stats())do out[key]=value end end;return out
end
function scene.dispose()
if scene.particles then scene.particles.dispose()end
callback=nil;drag=nil
for _,event in ipairs({"OnMouseDown","OnMouseUp","OnMouseWheel","OnHide"})do input:SetScript(event,nil)end
input:EnableMouse(false);input:Hide();root:Hide()
for _,h in ipairs(cache.pool)do h.texture:Hide();h.visible=false end
for _,b in ipairs(cache.frames)do b.frame:Hide();b.visible=false end
drawn=0;batchCount=0;coreDispose()
end
return scene
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local floor,ceil=math.floor,math.ceil
local function meter(quantum)
local self={n=0,sum=0,max=0,bins={},quantum=quantum}
function self.add(value)
if not E.util.finite(value)or value<0 then return end
self.n=self.n+1;self.sum=self.sum+value;self.max=math.max(self.max,value)
local bucket=ceil(value/quantum)
self.bins[bucket]=(self.bins[bucket]or 0)+1
end
function self.summary()
if self.n==0 then return{count=0,available=false}end
local keys={};for k in pairs(self.bins)do keys[#keys+1]=k end;table.sort(keys)
local function q(f)
local target,seen=ceil(self.n*f),0
for _,k in ipairs(keys)do seen=seen+self.bins[k];if seen>=target then return k*quantum end end
end
return{count=self.n,mean=self.sum/self.n,max=self.max,p50=q(.5),p95=q(.95),p99=q(.99),quantileResolutionMs=quantum}
end
return self
end
E.newMeter=meter
function E.newTelemetry(host,metadata,options)
options=options or{}
local self={phase=nil,completed=0,records={},dropped=0,droppedSummaries=0,nextPhase=0,frameCount=0,counters={}}
local started,sampleAt=host.now(),host.now()
metadata=E.util.copy(metadata)
metadata.hostKind=host.kind;metadata.schema="trp3-item-perf/1"
metadata.clock=host.profileClock;metadata.startedAt=host.date()
local header={type="run.start",t=0,data=metadata}
function self.note(kind,data)
local record={type=kind,t=host.now()-started,data=data or{}}
self.records[#self.records+1]=record
if#self.records>480 then
if self.records[1].type=="phase.end"then self.droppedSummaries=self.droppedSummaries+1 end
table.remove(self.records,1);self.dropped=self.dropped+1
end
end
function self.increment(name,amount)self.counters[name]=(self.counters[name]or 0)+(amount or 1)end
function self.finish(status,resources)
local p=self.phase
if not p then return end
resources=resources or{}
if status=="complete"and(p.metadata.expectedModels or 0)>(resources.loadedModels or 0)then status="models_not_verified"end
if status=="complete"and p.metadata.kind=="music"and resources.musicBackend=="silent"then status="music_not_started"end
local summaries={};for name,m in pairs(p.meters)do summaries[name]=m.summary()end
local summary={
id=p.id,name=p.name,status=status or"complete",metadata=p.metadata,
measuredSeconds=p.measureStart and host.now()-p.measureStart or 0,
frames=p.frames,framesOver33Ms=p.longFrames,metrics=summaries,
counters=E.util.copy(self.counters),resources=resources or{},
}
self.lastPhase=summary;self.note("phase.end",summary)
self.phase=nil;self.completed=self.completed+1
end
function self.begin(name,phaseMetadata,options)
if self.phase then self.finish("interrupted")end
options=options or{};self.nextPhase=self.nextPhase+1;self.counters={}
local now=host.now()
self.phase={
id=self.nextPhase,name=name,metadata=E.util.copy(phaseMetadata or{}),
start=now,warmUntil=now+(options.warmup or 2),duration=options.duration or 10,
measuring=false,frames=0,longFrames=0,meters={},
}
sampleAt=now
self.note("phase.start",{id=self.nextPhase,name=name,warmup=options.warmup or 2,duration=options.duration or 10,metadata=phaseMetadata or{}})
end
function self.beforeFrame()
local p=self.phase
if p and not p.measuring and host.now()>=p.warmUntil then
p.measuring=true;p.measureStart=host.now();sampleAt=host.now();self.counters={}
end
end
function self.record(name,milliseconds)
local p=self.phase
if not p or not p.measuring then return end
p.meters[name]=p.meters[name]or meter(name=="frameMs"and.1 or.01)
p.meters[name].add(milliseconds)
end
function self.snapshot()
local p=self.phase
if not p then return{active=false,hostKind=host.kind,hostFPS=host.fps(),last=self.lastPhase and E.util.copy(self.lastPhase)}end
local metrics={};for name,m in pairs(p.meters)do metrics[name]=m.summary()end
return{active=true,hostKind=host.kind,hostFPS=host.fps(),name=p.name,measuring=p.measuring,
seconds=p.measureStart and host.now()-p.measureStart or 0,duration=p.duration,frames=p.frames,metrics=metrics}
end
function self.afterFrame(elapsed,luaMs,stats)
self.frameCount=self.frameCount+1
local p=self.phase
if not p or not p.measuring then return end
p.frames=p.frames+1
if elapsed>1/30 then p.longFrames=p.longFrames+1 end
self.record("frameMs",elapsed*1000);self.record("luaFrameMs",luaMs)
local now=host.now()
if now-sampleAt>=1 then
sampleAt=now
self.note("sample",{phaseId=p.id,seconds=now-p.measureStart,frames=p.frames,
frameMs=p.meters.frameMs.summary(),luaFrameMs=p.meters.luaFrameMs.summary(),
resources=stats(),counters=E.util.copy(self.counters),memoryKB=host.memoryKB(),hostFPS=host.fps()})
end
if now-p.measureStart>=p.duration then self.finish("complete",stats())end
end
function self.export(maxBytes)
local limit=math.min(maxBytes or 190000,options.maxBytes or 190000)
local lines={E.JSON.encode(header)}
local selected,encoded,count,bytes,summariesDropped={},{},0,#lines[1]+1,self.droppedSummaries
for i=1,#self.records do encoded[i]=E.JSON.encode(self.records[i])end
for pass=1,2 do
for i=#self.records,1,-1 do
local sample=self.records[i].type=="sample"
if(pass==1 and not sample)or(pass==2 and sample)then
if bytes+#encoded[i]+1<=limit-220 then selected[i]=true;count=count+1;bytes=bytes+#encoded[i]+1
elseif self.records[i].type=="phase.end"then summariesDropped=summariesDropped+1 end
end
end
end
local omitted=self.dropped+#self.records-count
lines[#lines+1]=E.JSON.encode({type="log.status",t=host.now()-started,data={droppedRecords=omitted,droppedSummaries=summariesDropped,phaseActive=self.phase~=nil}})
for i=1,#self.records do if selected[i]then lines[#lines+1]=encoded[i]end end
return table.concat(lines,"\n").."\n"
end
function self.close(reason,stats)
self.finish(reason=="complete"and"complete"or"stopped",stats and stats()or nil)
self.note("run.end",{reason=reason,frames=self.frameCount,seconds=host.now()-started})
end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local pcall,error=G.pcall,G.error
function E.newWoWHost(args,manifest)
local API=G.TRP3_API
if not API or not API.inventory or not G.CreateFrame then error("WoW/TRP3 host unavailable")end
local item=args.object
local function permitted(id)
if id==manifest.rootId then return true end
for _,child in ipairs(manifest.sceneItems or{})do if id==manifest.rootId.." "..child then return true end end
return false
end
if type(item)~="table"or not permitted(item.id)then error("An authorized item instance is required")end
local instanceClassID=item.id
local host={kind="wow",G=G,item=item,rootId=manifest.rootId,objectVersion=manifest.objectVersion}
local initialClass=API.extended.getClass(host.rootId)
host.definitionVersion=initialClass and initialClass.MD and initialClass.MD.V
local function fingerprint(class)
return class and class.IN and class.IN.ig_manifest and class.IN.ig_manifest.PA and class.IN.ig_manifest.PA[1]and class.IN.ig_manifest.PA[1].TX
end
host.definitionFingerprint=fingerprint(initialClass)
host.bootstrapStartedMS=args._igLaunchMS
host.now=function()return G.GetTime()end
host.profileMS=G.debugprofilestop or function()return G.GetTime()*1000 end
host.profileClock=G.debugprofilestop and"debugprofilestop/ms"or"GetTime/ms-coarse"
host.date=function()return G.date("%Y-%m-%dT%H:%M:%S")end
host.fps=function()return G.GetFramerate and G.GetFramerate()or nil end
host.memoryKB=function()
if G.gcinfo then local ok,n=pcall(G.gcinfo);if ok and type(n)=="number"then return n end end
return nil
end
function host.inventoryRoot()return API.inventory.getInventory and API.inventory.getInventory()end
function host.findItem(predicate)
local seen,visited={},0
local function find(container,depth)
if type(container)~="table"or seen[container]or depth>32 then return end
seen[container]=true
for slot,object in pairs(container.content or{})do
visited=visited+1;if visited>20000 then return end
if predicate(object,container,slot)then return object,container,slot end
local a,b,c=find(object,depth+1);if a then return a,b,c end
end
end
return find(host.inventoryRoot(),0)
end
function host.owned()
if item.id~=instanceClassID then return false,"item_missing"end
local found,parent=host.findItem(function(o)return o==item end)
if not found then return false,"item_missing"end
if API.inventory.isInTransaction and API.inventory.isInTransaction(item)then return false,"item_in_trade"end
return true,parent
end
function host.read(key)return item.vars and item.vars[key]end
function host.write(key,value)
local allowed,reason=host.owned();if not allowed then return false,reason end
local limit=(key=="IG_SAVE_V1"or key=="IG_SAVE_BACKUP_V1")and(host.maxSaveBytes or 220000)or 220000
if type(value)=="string"and#value>limit then return false,"store_size_limit"end
if not API.script or not API.script.setVar then return false,"store_unavailable"end
local written,why=pcall(API.script.setVar,{object=item},"o","=",key,value)
if not written then return false,tostring(why)end
if host.read(key)==value then return true end
return false,"write_verification_failed"
end
function host.environment()
if not G.IsInInstance or not G.InCombatLockdown then return{allowed=false,reason="environment_unavailable"}end
local inside,kind=G.IsInInstance()
local combat=G.InCombatLockdown()==true
local blocked={party=true,raid=true,scenario=true,pvp=true,arena=true}
local known=not inside or kind=="none"or kind=="neighborhood"or kind=="interior"or blocked[kind]
return{inInstance=inside,instanceType=kind,inCombat=combat,
allowed=known and not combat and not blocked[kind],
reason=combat and"wow_combat"or(blocked[kind]and"wow_instance"or(not known and"unknown_instance"or nil))}
end
function host.definitionChanged()
local c=API.extended.getClass(host.rootId)
return not c or not c.MD or c.MD.V~=host.definitionVersion or fingerprint(c)~=host.definitionFingerprint
end
function host.metadata()
local version,build,date,toc=G.GetBuildInfo()
local result={clientVersion=version,clientBuild=build,interface=toc,clientDate=date,
objectRevision=host.definitionVersion,
extendedBuild=API.globals and API.globals.extended_version,locale=G.GetLocale and G.GetLocale(),
memoryScope="shared_client_lua_heap_not_gpu_or_engine_attribution",environment=host.environment()}
if G.GetCVar then
result.graphics={}
for _,k in ipairs({"gxWindow","gxResolution","gxVSync","maxFPS","graphicsQuality","Sound_EnableAllSound","Sound_EnableSFX","Sound_EnableMusic","Sound_MasterVolume","Sound_SFXVolume","Sound_MusicVolume","Sound_NumChannels"})do
local ok,v=pcall(G.GetCVar,k);if ok then result.graphics[k]=v end
end
end
return result
end
function host.watch(scope,callback)
E.eventFrame=E.eventFrame or G.CreateFrame("Frame")
local f=E.eventFrame
f:SetScript("OnEvent",function(_,name)callback(name)end)
for _,name in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","PLAYER_LOGOUT","PLAYER_REGEN_DISABLED","ZONE_CHANGED_NEW_AREA"})do pcall(f.RegisterEvent,f,name)end
scope.add(function()f:UnregisterAllEvents();f:SetScript("OnEvent",nil)end)
if G.TRP3_Extended and API.RegisterCallback then
for _,name in ipairs({"REFRESH_BAG","ON_OBJECT_UPDATED","SECURITY_CHANGED"})do
if G.TRP3_Extended.Events[name]then
local ok,registration=pcall(API.RegisterCallback,G.TRP3_Extended,name,function()callback(name)end)
if ok and registration then scope.add(function()registration:Unregister()end)end
end
end
end
end
function host.allowedEffects()
if not API.security or not API.security.resolveEffectSecurity then return false end
return API.security.resolveEffectSecurity(host.rootId,"script")and API.security.resolveEffectSecurity(host.rootId,"secure_macro")
end
function host.keyDown(key)
if not G.IsKeyDown then return nil end
local ok,value=pcall(G.IsKeyDown,key,true)
if not ok then ok,value=pcall(G.IsKeyDown,key)end
if ok and type(value)=="boolean"then return value end
return nil
end
function host.textFocused()
if G.GetCurrentKeyBoardFocus then
local ok,f=pcall(G.GetCurrentKeyBoardFocus);if ok then return f~=nil end
end
if G.GetCurrentKeyboardFocus then
local ok,f=pcall(G.GetCurrentKeyboardFocus);if ok then return f~=nil end
end
if G.ChatFrameUtil and G.ChatFrameUtil.GetActiveWindow then
local ok,f=pcall(G.ChatFrameUtil.GetActiveWindow)
if ok and f and f.HasFocus then local focused,value=pcall(f.HasFocus,f);return focused and value==true end
end
return false
end
function host.audioStatus(channel)
local result={channel=channel or"SFX",cvars={}}
local channels={
SFX={"Sound_EnableSFX","Sound_SFXVolume"},
Music={"Sound_EnableMusic","Sound_MusicVolume"},
Ambience={"Sound_EnableAmbience","Sound_AmbienceVolume"},
Dialog={"Sound_EnableDialog","Sound_DialogVolume"},
Master={},
}
local keys=channels[result.channel]
if not keys then result.reason="invalid_sound_channel";return result end
local function read(key)
if not key or not G.GetCVar then return nil end
local ok,value=pcall(G.GetCVar,key)
if ok and(type(value)=="string"or type(value)=="number")then result.cvars[key]=value;return value end
end
local all,volume,enabled,channelVolume=read("Sound_EnableAllSound"),read("Sound_MasterVolume"),read(keys[1]),read(keys[2])
if tonumber(all)==0 then result.reason="all_sound_disabled"
elseif tonumber(volume)==0 then result.reason="master_volume_zero"
elseif tonumber(enabled)==0 then result.reason="channel_disabled"
elseif tonumber(channelVolume)==0 then result.reason="channel_volume_zero"end
return result
end
function host.soundVolumeSupported(def)
return G.C_Sound~=nil and type(G.C_Sound.PlaySoundWithOptions)=="function"and
(def==nil or def.kind=="soundKitID"or def.volumeSoundKitID~=nil)
end
function host.playSound(def,volume)
local status=host.audioStatus(def.channel)
if status.reason then return nil,status.reason,status end
if volume~=nil and(not E.util.finite(volume)or volume<0 or volume>1)then return nil,"invalid_sound_volume",status end
if volume==0 then return nil,"volume_zero",status end
local volumePath=volume~=nil and(volume~=1 or def.baseVolume~=nil or def.volumeSoundKitID~=nil)
if volumePath then
if not host.soundVolumeSupported(def)then return nil,"sound_volume_unsupported",status end
status.volume=volume;status.volumeOverride=volume*(def.baseVolume or 1)
status.soundKitID=def.volumeSoundKitID or def.id
local ok,playing,handle=pcall(G.C_Sound.PlaySoundWithOptions,{soundKitID=status.soundKitID,
uiSoundSubType=status.channel,forceNoDuplicates=false,volumeOverride=status.volumeOverride})
if not ok then return nil,"sound_api_error",status end
if not playing or not handle then return nil,"sound_not_started",status end
return handle,nil,status
end
local fn=def.kind=="soundKitID"and G.PlaySound or G.PlaySoundFile
if not fn or type(def.id)~="number"then return nil,"sound_unavailable",status end
local ok,playing,handle=pcall(fn,def.id,status.channel)
if not ok then return nil,"sound_api_error",status end
if not playing or not handle then return nil,"sound_not_started",status end
return handle,nil,status
end
function host.stopSound(handle,fadeMs)if handle and G.StopSound then pcall(G.StopSound,handle,fadeMs or 0)end end
function host.soundPlaying(handle)
if G.C_Sound and G.C_Sound.IsPlaying then
local ok,active=pcall(G.C_Sound.IsPlaying,handle);if ok then return active end
end
return nil
end
function host.itemCount(classID)
return API.inventory.getItemCount and API.inventory.getItemCount(classID)or nil
end
function host.mutateInventory(operation,classID,amount,attributes)
local owned,reason=host.owned();if not owned then return{status="failed",applied=0,reason=reason}end
local found=host.findItem(function(o)return o.id==classID and API.inventory.isInTransaction and API.inventory.isInTransaction(o)end)
if found then return{status="failed",applied=0,reason="item_in_trade"}end
local before=host.itemCount(classID)
if before==nil then return{status="failed",applied=0,reason="inventory_unavailable"}end
if operation=="consume"and before<amount then return{status="failed",applied=0,reason="insufficient_items"}end
local ok,err
if operation=="grant"then
local data={count=amount}
if attributes then data.vars={IG_EQUIP_V1=E.JSON.encode(attributes)}end
ok,err=pcall(API.inventory.addItem,nil,classID,data,false)
else ok,err=pcall(API.inventory.removeItem,classID,amount)end
local after=host.itemCount(classID)
if not ok or after==nil then return{status="unknown",reason=tostring(err),requested=amount}end
local delta=operation=="grant"and after-before or before-after
if delta<0 or delta>amount then return{status="unknown",reason="unexpected_inventory_delta",requested=amount}end
return{status=delta==amount and"complete"or(delta==0 and"failed"or"partial"),requested=amount,applied=delta}
end
function host.openTrade(target)
if not target or target==""or not API.inventory.startEmptyExchangeWithUnit then return false,"select_a_player_target"end
if G.TRP3_ExchangeFrame and G.TRP3_ExchangeFrame:IsShown()then return false,"trade_already_open"end
local ok,err=pcall(API.inventory.startEmptyExchangeWithUnit,target);return ok,err
end
function host.targetPlayer()
if G.UnitIsPlayer and not G.UnitIsPlayer("target")then return nil end
if API.utils and API.utils.str and API.utils.str.getUnitID then return API.utils.str.getUnitID("target")end
return nil
end
return host
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local pcall=G.pcall
local defaultButtonInk={1,.96,.84,1}
local LAYER_STRIDE=288
function E.readModelBounds(actor,method)
if not actor or not actor[method]then return nil end
local ok,a,b,c,d,e,f=pcall(actor[method],actor)
if not ok then return nil end
if type(a)~="number"then
local function xyz(v)if v.GetXYZ then return v:GetXYZ()end;return v.x,v.y,v.z end
ok,a,b,c,d,e,f=pcall(function()
local x,y,z=xyz(a);local xx,yy,zz=xyz(b)
return x,y,z,xx,yy,zz
end)
if not ok then return nil end
end
if not(E.util.finite(a)and E.util.finite(b)and E.util.finite(c)and
E.util.finite(d)and E.util.finite(e)and E.util.finite(f))then return nil end
return{x=a,y=b,z=c},{x=d,y=e,z=f}
end
function E.fitModelBounds(bottom,top,aspect,yaw,fill)
local function xyz(v)if v.GetXYZ then return v:GetXYZ()end;return v.x,v.y,v.z end
local ok,x0,y0,z0,x1,y1,z1=pcall(function()
local a,b,c=xyz(bottom);local d,e,f=xyz(top);return a,b,c,d,e,f
end)
if not ok then return nil end
local values={x0,y0,z0,x1,y1,z1,aspect,yaw,fill}
for i=1,9 do if not E.util.finite(values[i])then return nil end end
if not x1 or x1<=x0 or y1<=y0 or z1<=z0 or aspect<=0 then return nil end
local c,s=math.cos(yaw),math.sin(yaw)
local dx,dy,h=x1-x0,y1-y0,z1-z0
local depth=math.abs(c)*dx+math.abs(s)*dy
local width=math.abs(s)*dx+math.abs(c)*dy
local tangent=math.tan(.55/2)
fill=E.util.clamp(fill,.35,.9)
local nearest=math.max(h/(2*tangent*fill),width/(2*tangent*aspect*fill),.01)
local cx,cy,cz=(x0+x1)/2,(y0+y1)/2,(z0+z1)/2
return{distance=depth/2+nearest,cameraZ=-h/2+.8*nearest*tangent,
actorX=-(cx*c-cy*s),actorY=-(cx*s+cy*c),actorZ=-cz,
width=width,height=h,depth=depth,nearest=nearest,fov=.55,
bottom={x=x0,y=y0,z=z0},top={x=x1,y=y1,z=z1}}
end
function E.resolveModel(def)
if def.kind~="petSpeciesID"then return def.kind,def.id end
local journal=G.C_PetJournal
if not journal then return nil,nil,"pet_journal_unavailable"end
local display
if journal.GetDisplayIDByIndex then
local ok,value=pcall(journal.GetDisplayIDByIndex,def.id,def.displayIndex or 1)
if ok and type(value)=="number"and value>0 then display=value end
end
if not display and journal.GetPetInfoTableBySpeciesID then
local ok,info=pcall(journal.GetPetInfoTableBySpeciesID,def.id)
if ok and type(info)=="table"and type(info.displayID)=="number"and info.displayID>0 then display=info.displayID end
end
if display then return"creatureDisplayID",display end
return nil,nil,"pet_display_unavailable"
end
function E.newSurface(session,parent,cache)
cache=cache or{pools={},layers={}}
if not cache.root then cache.root=G.CreateFrame("Frame",nil,parent)end
local root,nodes,generation,count=cache.root,{},0,0
local width,height=session.content.viewport.width,session.content.viewport.height
root:ClearAllPoints();root:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
root:SetSize(width,height);root:EnableMouse(false);root:Show()
local self={}
local actorSurface
local measuredBounds,preloadQueue,preloadSeen={},{},{}
local preloader
local function modelKey(def)return def.kind..":"..tostring(def.id)..":"..tostring(def.displayIndex or 1)end
local assets=session.content.assets or{}
local modelLimit=(session.content.limits or{}).maxSurfaceModels or 104
cache.modelCount=cache.modelCount or 0
cache.compatModelCount=cache.compatModelCount or 0
local function optional(object,method,...)
if object and object[method]then return pcall(object[method],object,...)end
return false
end
optional(root,"SetClipsChildren",false)
local function modelLevel(node,level)
optional(node.object,"SetFixedFrameLevel",true)
if node.object:GetFrameLevel()~=level then node.object:SetFrameLevel(level)end
local child=node.scene or node.model
if child then
optional(child,"SetFixedFrameLevel",true)
if child:GetFrameLevel()~=level+1 then child:SetFrameLevel(level+1)end
end
if node.compatModel then
optional(node.compatModel,"SetFixedFrameLevel",true)
if node.compatModel:GetFrameLevel()~=level+1 then node.compatModel:SetFrameLevel(level+1)end
end
node.drawLevel=level
end
local function texture(object,key,coords,color,repeatTexture,blend)
local def=(assets.textures or{})[key]
if not def then G.error("unknown surface texture: "..tostring(key))end
local wrap=repeatTexture and"REPEAT"or"CLAMP"
local ok,result,atlasApplied
if def.kind=="atlas"and object.SetAtlas then ok,result=pcall(object.SetAtlas,object,def.atlas,false)
atlasApplied=ok and result~=false
elseif def.kind=="atlas"then ok=false
else ok,result=pcall(object.SetTexture,object,def.id or def.path,wrap,wrap)end
if not ok or result==false then
pcall(object.SetTexture,object,def.fallbackPath or"Interface\\Icons\\INV_Misc_QuestionMark")
end
if coords or not atlasApplied then object:SetTexCoord(unpack(coords or{0,1,0,1}))end
object:SetVertexColor(unpack(color or{1,1,1,1}))
object:SetBlendMode(blend or"BLEND")
end
local function clearModel(node)
if node.model then
if not node.scene then optional(node.model,"SetScript","OnModelLoaded",nil)end
if node.scene then optional(node.scene,"SetPaused",true,false);node.scene:Hide()end
optional(node.model,"SetPaused",true);optional(node.model,"ClearModel")
node.model:Hide()
end
if node.compatModel then
node.compatModel:SetScript("OnModelLoaded",nil);optional(node.compatModel,"ClearModel");node.compatModel:Hide()
end
node.asset=nil;node.loaded=false;node.pose=nil;node.modelRequested=false;node.resolvedID=nil
node.bounds=nil;node.fitReady=false;node.framing=nil
node.compatActive=false;node.compatLoaded=false;node.compatRequested=false;node.failureNotice=false
node.hiddenAt=nil
end
local function legacyPose(model,spec,def,compat)
optional(model,"SetPortraitZoom",def.portraitZoom or 0)
optional(model,"SetCamDistanceScale",compat and(def.fallbackDistance or.65)or spec.distance or def.distance or 1)
optional(model,"SetModelScale",spec.scale or def.scale or 1)
optional(model,"SetFacing",spec.facing or def.facing or 0)
optional(model,"SetPosition",unpack(def.offset or{0,0,0}))
optional(model,"SetAnimation",spec.animation or def.animation or 0)
optional(model,"SetPaused",session.paused or spec.paused==true)
end
local function pose(node)
local model,spec,def=node.model,node.pose,node.modelDef
if not model or not spec or not def then return end
if node.scene then
if not node.loaded then return end
if not node.bounds then node.bounds=measuredBounds[modelKey(def)]end
if not node.bounds then
if session.host.now()-(node.requestedAt or 0)>3 then return end
optional(model,"SetScale",1);optional(model,"SetYaw",0);optional(model,"SetPosition",0,0,0)
optional(model,"SetUseCenterForOrigin",false,false,false)
local bottom,top=E.readModelBounds(model,"GetActiveBoundingBox")
local fit=E.fitModelBounds(bottom,top,(spec.w or 1)/(spec.h or 1),spec.facing or def.facing or 0,def.fitFill or.82)
if not fit then
bottom,top=E.readModelBounds(model,"GetMaxBoundingBox")
fit=E.fitModelBounds(bottom,top,(spec.w or 1)/(spec.h or 1),spec.facing or def.facing or 0,def.fitFill or.82)
end
if not fit then return end
node.bounds={fit.bottom,fit.top}
measuredBounds[modelKey(def)]=node.bounds
end
local fit=E.fitModelBounds(node.bounds[1],node.bounds[2],(spec.w or 1)/(spec.h or 1),spec.facing or def.facing or 0,def.fitFill or.82)
if not fit then return end
node.framing=fit;node.fitReady=true
optional(model,"SetScale",1);optional(model,"SetYaw",spec.facing or def.facing or 0)
optional(model,"SetPosition",fit.actorX,fit.actorY,fit.actorZ)
node.scene:SetCameraFieldOfView(fit.fov)
node.scene:SetCameraPosition(-fit.distance,0,fit.cameraZ)
optional(node.scene,"SetCameraNearClip",math.max(.001,fit.nearest*.01))
optional(node.scene,"SetCameraFarClip",fit.distance+fit.depth+fit.height+20)
optional(model,"SetAnimation",spec.animation or def.animation or 0)
optional(node.scene,"SetPaused",session.paused or spec.paused==true,false)
return
end
legacyPose(model,spec,def)
end
local function compatibilityModel(node,spec,def)
if not node.compatModel and cache.compatModelCount<modelLimit then
local ok,model=pcall(G.CreateFrame,"PlayerModel",nil,node.object)
if ok and model then
node.compatModel=model;cache.compatModelCount=cache.compatModelCount+1
model:SetAllPoints(node.object);model:EnableMouse(false)
model:SetFrameLevel(node.object:GetFrameLevel()+1)
end
end
local model=node.compatModel
if not model then return false end
if not node.compatActive then
node.compatActive=true
if node.scene then node.scene:Hide();optional(node.scene,"SetPaused",true,false)end
if node.model then node.model:Hide();optional(node.model,"ClearModel")end
end
if not node.compatRequested and session.host.now()>=(node.compatNextAt or 0)then
node.compatNextAt=session.host.now()+.5
local kind,id=E.resolveModel(def)
if kind then
node.compatRequested=true
model:SetScript("OnModelLoaded",function()
if node.claimed and not session.stopping and node.asset==spec.asset then
node.compatLoaded=true;legacyPose(model,node.pose or spec,def,true);model:Show()
end
end)
local ok,accepted=optional(model,kind=="creatureDisplayID"and"SetDisplayInfo"or"SetModel",id)
if not ok or accepted==false then node.compatRequested=false end
end
end
if model.GetModelFileID then
local ok,id=pcall(model.GetModelFileID,model)
node.compatLoaded=ok and type(id)=="number"and id>0
end
local signature=table.concat({spec.animation or def.animation or 0,(session.paused or spec.paused)and 1 or 0,spec.w or 1,spec.h or 1},":")
node.pose=spec
if node.compatLoaded then
if node.compatPose~=signature then legacyPose(model,spec,def,true);node.compatPose=signature end
model:Show()
else model:Hide()end
return node.compatLoaded
end
local function reportUnavailable(node,spec)
if node.preloading or node.failureNotice then return end
node.failureNotice=true
session.perf.note("model.unavailable",{asset=spec.asset,reason=node.loadReason or"model_or_bounds_unavailable"})
end
local function drawModel(node,spec)
local def=(assets.models or{})[spec.asset]
if not def then G.error("unknown surface model: "..tostring(spec.asset))end
local modelOnly=def.fallbackMode=="model"
local fallback=not modelOnly and(spec.fallback or def.fallback)
if fallback and node.fallbackAsset~=fallback then
texture(node.fallback,fallback,nil,{1,1,1,1});node.fallbackAsset=fallback
end
if not node.model and not node.unavailable and cache.modelCount<modelLimit then
if def.fitToBounds then
local ok,model=pcall(function()
node.scene=node.scene or G.CreateFrame("ModelScene",nil,node.object)
node.scene:SetAllPoints(node.object);node.scene:EnableMouse(false)
node.scene:SetAlpha(0)
node.scene:SetCameraOrientationByYawPitchRoll(0,0,0)
optional(node.scene,"SetLightVisible",true)
optional(node.scene,"SetLightAmbientColor",.72,.72,.72)
optional(node.scene,"SetLightDiffuseColor",.28,.28,.28)
optional(node.scene,"SetLightDirection",-1,-1,-1)
return node.scene:CreateActor("IGSurfaceModel"..tostring(cache.modelCount+1))
end)
if ok and model then node.model=model;cache.modelCount=cache.modelCount+1
else node.unavailable=true;if node.scene then node.scene:Hide()end end
else
local ok,model=pcall(G.CreateFrame,"PlayerModel",nil,node.object)
if ok and model then
node.model=model;cache.modelCount=cache.modelCount+1
model:SetAllPoints(node.object);model:EnableMouse(false)
optional(model,"SetClipsChildren",false)
else node.unavailable=true end
end
end
local model=node.model
if node.asset~=spec.asset then
clearModel(node);node.asset=spec.asset;node.modelDef=def;node.pose=spec
node.requestedAt=session.host.now();node.failed=false;node.resolveNextAt=0
node.compatNextAt=0;node.compatPose=nil
node.lastPose=nil
end
if node.compatActive then
local ready=compatibilityModel(node,spec,def);node.fallback:Hide()
if not ready and session.host.now()-node.requestedAt>=3 then reportUnavailable(node,spec)end
return
end
if model and not node.modelRequested and node.asset and session.host.now()>=(node.resolveNextAt or 0)and session.host.now()-node.requestedAt<=3 then
local kind,id,reason=E.resolveModel(def)
node.resolveNextAt=session.host.now()+.5
node.failed=not kind;node.loadReason=reason
if kind then
node.modelRequested=true;node.resolvedID=id
if node.scene then optional(node.scene,"SetPaused",false,false)end
if not node.scene then
model:SetScript("OnModelLoaded",function()
if node.claimed and not session.stopping and node.asset==spec.asset then
node.loaded=true;node.failed=false;pose(node);node.fallback:Hide()
end
end)
end
local ok,accepted
if node.scene then
ok,accepted=optional(model,kind=="creatureDisplayID"and"SetModelByCreatureDisplayID"or"SetModelByFileID",id)
elseif kind=="creatureDisplayID"then ok,accepted=optional(model,"SetDisplayInfo",id)
else ok,accepted=optional(model,"SetModel",id)end
if not ok or accepted==false then node.failed=true end
end
end
if model and not node.failed then
if not node.loaded and model.GetModelFileID then
local ok,id=pcall(model.GetModelFileID,model)
node.loaded=ok and type(id)=="number"and id>0
if node.loaded then node.lastPose=nil end
end
local signature=table.concat({spec.scale or def.scale or 1,spec.distance or def.distance or 1,
spec.facing or def.facing or 0,spec.animation or def.animation or 0,
(session.paused or spec.paused)and 1 or 0,spec.w or 1,spec.h or 1},":")
node.pose=spec
if node.lastPose~=signature or(node.scene and node.loaded and not node.fitReady)then pose(node);node.lastPose=signature end
if node.scene then
if node.loaded and node.fitReady then model:Show();node.scene:SetAlpha(1);node.scene:Show()
elseif session.host.now()-(node.requestedAt or 0)<3 then model:Show();node.scene:SetAlpha(0);node.scene:Show()
else node.scene:Hide()end
elseif node.loaded or session.host.now()-(node.requestedAt or 0)<3 then model:Show()else model:Hide()end
elseif model then model:Hide()end
local ready=node.loaded and not node.failed and(not node.scene or node.fitReady)
if modelOnly then
node.fallback:Hide()
if not ready and(node.unavailable or node.failed or session.host.now()-node.requestedAt>=3)then
ready=compatibilityModel(node,spec,def)
if not ready and session.host.now()-node.requestedAt>=3 then reportUnavailable(node,spec)end
end
elseif ready then node.fallback:Hide()else node.fallback:Show()end
end
local function layer(n)
if not cache.layers[n]then
local f=G.CreateFrame("Frame",nil,root)
f:SetAllPoints(root);f:SetFrameLevel(root:GetFrameLevel()+n*LAYER_STRIDE)
optional(f,"SetClipsChildren",false)
f:EnableMouse(false)
cache.layers[n]=f
end
return cache.layers[n]
end
local function bindEdit(node)
local object=node.object
local function reset()
node.editFocused=false;object:SetText(tostring(node.value or""));object:SetTextColor(1,1,1,1)
if node.hint then if tostring(node.value or"")==""then node.hint:Show()else node.hint:Hide()end end
end
object:SetScript("OnEditFocusGained",function()
node.editFocused=true;if node.hint then node.hint:Hide()end;object:HighlightText();if node.focus then session.safe("surface.edit_focus",node.focus)end
end)
object:SetScript("OnEditFocusLost",reset)
object:SetScript("OnEscapePressed",function()object:ClearFocus();reset()end)
object:SetScript("OnEnterPressed",function()
if not node.enabled or not node.commit then return end
local called,ok,why=session.safe("surface.edit",node.commit,object:GetText())
if called and ok~=false then object:ClearFocus();reset()
elseif called then object:SetTextColor(1,.4,.3,1);session.perf.note("surface.edit_rejected",{reason=tostring(why)})end
end)
end
local function acquire(kind,z,nativeButton)
local key=kind..":"..z..(nativeButton and":native"or"")
local pool=cache.pools[key]or{};cache.pools[key]=pool
for _,node in ipairs(pool)do if not node.claimed then node.claimed=true;return node end end
local parentLayer,object=layer(z)
if kind=="text"then object=parentLayer:CreateFontString(nil,"OVERLAY","GameFontNormal")
elseif kind=="cooldown"then
object=G.CreateFrame("Cooldown",nil,parentLayer,"CooldownFrameTemplate")
object:EnableMouse(false);object:SetHideCountdownNumbers(true)
object:SetDrawSwipe(true);object:SetDrawEdge(true);object:SetDrawBling(false)
object:SetSwipeColor(.015,.03,.02,.78)
elseif kind=="edit"then
object=G.CreateFrame("EditBox",nil,parentLayer);object:SetAutoFocus(false);object:SetMultiLine(false)
object:SetFontObject("ChatFontNormal");optional(object,"SetTextInsets",5,5,0,0)
elseif kind=="button"or kind=="model"or kind=="panel"then
object=G.CreateFrame(kind=="button"and"Button"or"Frame",nil,parentLayer,
nativeButton and"UIPanelButtonTemplate"or nil)
object:EnableMouse(false)
else object=parentLayer:CreateTexture(nil,"ARTWORK")end
local node={object=object,claimed=true,kind=kind,nativeButton=nativeButton==true}
if kind=="edit"then node.bg=object:CreateTexture(nil,"BACKGROUND");node.bg:SetAllPoints(object);bindEdit(node)end
if kind=="panel"then
node.bg=object:CreateTexture(nil,"BACKGROUND");node.bg:SetAllPoints(object)
end
if kind=="model"then
node.fallback=object:CreateTexture(nil,"BACKGROUND");node.fallback:SetAllPoints(object)
if object.SetClipsChildren then object:SetClipsChildren(false)end
end
if kind=="button"then
node.bg=object:CreateTexture(nil,"BACKGROUND");node.bg:SetAllPoints(object)
node.label=object:CreateFontString(nil,"OVERLAY","GameFontNormal")
node.label:SetAllPoints(object)
object:RegisterForClicks("LeftButtonUp","RightButtonUp")
object:SetScript("OnClick",function(_,button)
if node.enabled and node.fn then session.safe("surface.click",node.fn,button)end
end)
object:SetScript("OnEnter",function()
if node.enabled and not node.nativeButton then object:SetAlpha(.82)end
if node.tooltip and G.GameTooltip then G.GameTooltip:SetOwner(object,"ANCHOR_RIGHT");G.GameTooltip:SetText(node.tooltip);G.GameTooltip:Show()end
end)
local function leave()
object:SetAlpha(1)
if G.GameTooltip and G.GameTooltip.IsOwned and G.GameTooltip:IsOwned(object)then G.GameTooltip:Hide()end
end
object:SetScript("OnLeave",leave);object:SetScript("OnHide",leave)
end
pool[#pool+1]=node;return node
end
function self.begin()
generation=generation+1
if width~=session.content.viewport.width or height~=session.content.viewport.height then
width,height=session.content.viewport.width,session.content.viewport.height;root:SetSize(width,height)
end
if actorSurface then actorSurface.begin()end
root:SetScale(math.max(.1,math.min(parent:GetWidth()/width,parent:GetHeight()/height)))
end
function self.draw(id,spec)
local kind,z=spec.kind or"rect",spec.layer or 0
if kind~="rect"and kind~="text"and kind~="button"and kind~="texture"and kind~="model"and kind~="cooldown"and kind~="panel"and kind~="edit"then G.error("unsupported surface node")end
if z<0 or z>30 or z~=math.floor(z)then G.error("invalid surface layer")end
local node=nodes[id]
if not node then
count=count+1;if count>3600 then G.error("surface node budget exceeded")end
node=acquire(kind,z,kind=="button"and spec.nativeButton==true);node.z=z;node.order=count;nodes[id]=node
end
if node.kind~=kind or node.z~=z then G.error("surface node type/layer changed: "..id)end
if kind=="button"and(node.nativeButton==true)~=(spec.nativeButton==true)then G.error("surface button template changed: "..id)end
node.generation=generation
node.lastSpec=spec
if node.hiddenAt then node.hiddenAt=nil;node.lastPose=nil;node.compatPose=nil end
local object=node.object
local x,y,w,h=spec.x or 0,spec.y or 0,spec.w or 1,spec.h or 1
node.depth=spec.depth or(kind=="model"and spec.anchorY)or(y+h)
if not E.util.finite(node.depth)then G.error("invalid surface depth")end
if node.x~=x or node.y~=y then object:ClearAllPoints();object:SetPoint("TOPLEFT",layer(z),"TOPLEFT",x,-y);node.x=x;node.y=y end
if node.w~=w or node.h~=h then object:SetSize(math.max(.01,w),math.max(.01,h));node.w=w;node.h=h end
if kind=="panel"then
local layout=spec.layout or"Dialog"
if node.panelLayout~=layout then
local ns=G.NineSliceUtil
if node.panelLayout and ns and ns.HideLayout then pcall(ns.HideLayout,object)end
local ok=false
if ns and ns.GetLayout and ns.ApplyLayoutByName and ns.GetLayout(layout)then
ok=pcall(ns.ApplyLayoutByName,object,layout)
end
node.panelLayout=layout;node.panelBorderReady=ok
if not ok then
if ns and ns.HideLayout then pcall(ns.HideLayout,object)end
session.perf.note("surface.panel",{layout=layout,status="native_border_unavailable"})
end
end
end
local color=spec.color or((kind=="text"or kind=="texture")and{1,1,1,1}or{.2,.3,.2,1})
local signature=table.concat(color,":")
if kind=="texture"or((kind=="button"or kind=="panel")and spec.asset)then
local texSignature=tostring(spec.asset)..":"..signature..":"..table.concat(spec.texCoord or{0,1,0,1},":")..":"..tostring(spec.tile)..":"..(spec.blend or"BLEND")
if node.textureSignature~=texSignature then
texture(node.bg or object,spec.asset,spec.texCoord,color,spec.tile,spec.blend);node.textureSignature=texSignature
end
elseif kind=="model"then
if session.content.surfaceModelScene then
if not E.newSurfaceActors then G.error("package_not_included: surface-models")end
if not actorSurface then actorSurface=E.newSurfaceActors(session,root,cache,layer);actorSurface.begin()end
actorSurface.draw(node,spec,(assets.models or{})[spec.asset])
else drawModel(node,spec)end
elseif kind=="cooldown"then
local duration,remaining=spec.duration,spec.remaining
if not E.util.finite(duration)or duration<=0 or not E.util.finite(remaining)then G.error("invalid surface cooldown")end
remaining=math.max(0,math.min(duration,remaining))
duration=duration/(session.speed or 1);remaining=remaining/(session.speed or 1)
local now=session.host.now();local paused=session.paused or spec.paused==true
if node.cdDuration~=duration or node.cdPaused~=paused or not node.cdEnd or math.abs(node.cdEnd-now-remaining)>.12 then
object:SetCooldown(now-duration+remaining,duration)
object:SetPaused(paused);node.cdEnd=now+remaining;node.cdDuration=duration;node.cdPaused=paused
end
else
if node.textureSignature then node.color=nil;node.textureSignature=nil end
if node.color~=signature then
if kind=="text"then object:SetTextColor(unpack(color))
else(node.bg or object):SetColorTexture(unpack(color))end
node.color=signature
end
end
if kind=="edit"then
if node.binding~=spec.binding then object:ClearFocus();node.editFocused=false;node.binding=spec.binding end
node.value=spec.value;node.commit=spec.onCommit;node.focus=spec.onFocus;node.enabled=spec.enabled~=false
object:EnableMouse(node.enabled);optional(object,"SetEnabled",node.enabled)
object:SetMaxLetters(spec.maxLength or 32)
if not node.editFocused then object:SetText(tostring(node.value or""));object:SetTextColor(.93,.96,1,node.enabled and 1 or.4)end
if spec.placeholder then
if not node.hint then node.hint=object:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");node.hint:SetAllPoints(object);node.hint:SetTextColor(.6,.69,.74,1)end
node.hint:SetText(spec.placeholder)
if not node.editFocused and tostring(node.value or"")==""then node.hint:Show()else node.hint:Hide()end
elseif node.hint then node.hint:Hide()end
if node.size~=(spec.size or 13)then object:SetFont(G.STANDARD_TEXT_FONT or"Fonts\\FRIZQT__.TTF",spec.size or 13,"");node.size=spec.size or 13 end
end
if kind=="text"or kind=="button"then
local font=node.label or object
if node.text~=spec.text then font:SetText(spec.text or"");node.text=spec.text end
local size=spec.size or 14
if node.size~=size then font:SetFont(G.STANDARD_TEXT_FONT or"Fonts\\FRIZQT__.TTF",size,"");node.size=size end
local align=spec.align or"CENTER"
if node.align~=align then font:SetJustifyH(align);node.align=align end
if kind=="button"then
node.fn=spec.onClick;node.enabled=spec.enabled~=false;node.tooltip=spec.tooltip
object:EnableMouse(node.enabled)
if node.nativeButton then optional(object,"SetEnabled",node.enabled)end
if node.nativeButton or(not spec.asset and color[4]==0)then node.bg:Hide()else node.bg:Show()end
local ink=spec.textColor or defaultButtonInk
font:SetTextColor(ink[1],ink[2],ink[3],(ink[4]or 1)*(node.enabled and 1 or.45))
end
end
object:Show();return node
end
function self.finish()
local groups={}
for _,node in pairs(nodes)do
if node.generation~=generation then
node.object:Hide();node.fn=nil
if node.kind=="edit"then node.object:ClearFocus();node.editFocused=false;node.commit=nil;node.focus=nil end
if node.kind=="model"and node.asset and not node.sharedScene then
node.hiddenAt=node.hiddenAt or session.host.now()
if node.scene then optional(node.scene,"SetPaused",true,false);node.scene:Hide()end
if node.compatModel then optional(node.compatModel,"SetPaused",true);node.compatModel:Hide()end
if not node.scene and node.model then optional(node.model,"SetPaused",true);node.model:Hide()end
if session.host.now()-node.hiddenAt>=15 then clearModel(node)end
end
if node.kind=="cooldown"then node.object:Clear();node.cdEnd=nil end
elseif node.kind=="model"and not node.sharedScene then
groups[node.z]=groups[node.z]or{};groups[node.z][#groups[node.z]+1]=node
end
end
for z,group in pairs(groups)do
table.sort(group,function(a,b)if a.depth==b.depth then return a.order<b.order end;return a.depth<b.depth end)
for rank,node in ipairs(group)do
local level=layer(z):GetFrameLevel()+rank*2
modelLevel(node,level)
end
end
if actorSurface then actorSurface.finish()end
end
function self.preloadModel(asset)
if session.content.surfaceModelScene then
if not E.newSurfaceActors then G.error("package_not_included: surface-models")end
if not actorSurface then actorSurface=E.newSurfaceActors(session,root,cache,layer);actorSurface.begin()end
return actorSurface.preload(asset,4)
end
local def=(assets.models or{})[asset]
if not def or preloadSeen[asset]or measuredBounds[modelKey(def)]or#preloadQueue>=32 then return false end
preloadSeen[asset]=true;preloadQueue[#preloadQueue+1]=asset;return true
end
function self.blurInputs()
for _,node in pairs(nodes)do if node.kind=="edit"then node.object:ClearFocus();node.editFocused=false end end
end
function self.update()
if session.stopping then return end
if actorSurface then actorSurface.update()end
for _,node in pairs(nodes)do
if node.kind=="model"and not node.sharedScene and node.generation==generation and node.lastSpec then
local ready=(node.compatActive and node.compatLoaded)or(node.loaded and not node.failed and(not node.scene or node.fitReady))
if not ready then drawModel(node,node.lastSpec)end
if node.drawLevel then modelLevel(node,node.drawLevel)end
elseif node.kind=="model"and node.hiddenAt and session.host.now()-node.hiddenAt>=15 then clearModel(node)end
end
if#preloadQueue>0 then
if not preloader then
preloader=acquire("model",0);preloader.preloading=true
preloader.object:SetPoint("TOPLEFT",root,"TOPLEFT",0,0);preloader.object:SetSize(96,96)
preloader.object:SetAlpha(0);preloader.object:Show()
end
local asset=preloadQueue[1]
drawModel(preloader,{asset=asset,w=96,h=96,animation=0})
if preloader.fitReady or preloader.compatLoaded or(preloader.requestedAt and session.host.now()-preloader.requestedAt>=3.1)then
clearModel(preloader);table.remove(preloadQueue,1)
end
end
end
function self.dispose()
if actorSurface then actorSurface.dispose()end
if preloader then
clearModel(preloader);preloader.object:Hide();preloader.object:SetAlpha(1)
preloader.claimed=false;preloader.preloading=false;preloader.unavailable=nil
end
root:Hide()
for _,node in pairs(nodes)do
node.object:Hide();node.fn=nil;node.enabled=false;node.claimed=false;node.object:SetAlpha(1)
if node.kind=="button"then node.object:SetScript("OnClick",nil);node.object:SetScript("OnEnter",nil);node.object:SetScript("OnLeave",nil)end
if node.kind=="edit"then
node.object:ClearFocus();node.editFocused=false;node.commit=nil;node.focus=nil;node.value=nil;node.binding=nil
for _,event in ipairs({"OnEnterPressed","OnEscapePressed","OnEditFocusGained","OnEditFocusLost"})do node.object:SetScript(event,nil)end
end
if node.kind=="model"then
if node.sharedScene then node.scene=nil;node.sharedScene=nil else clearModel(node)end
node.fallbackAsset=nil;node.unavailable=nil
end
if node.kind=="cooldown"then node.object:Clear();node.object:SetPaused(false);node.cdEnd=nil end
node.textureSignature=nil;node.color=nil
end
end
for _,pool in pairs(cache.pools)do
for _,node in ipairs(pool)do
if node.kind=="button"then
node.object:SetScript("OnClick",function(_,button)if node.enabled and node.fn then session.safe("surface.click",node.fn,button)end end)
node.object:SetScript("OnEnter",function()if node.enabled and not node.nativeButton then node.object:SetAlpha(.82)end end)
node.object:SetScript("OnLeave",function()node.object:SetAlpha(1)end)
end
if node.kind=="edit"then bindEdit(node)end
end
end
self.cache=cache
function self.stats()
local active,loaded,fallback=0,0,0
for _,node in pairs(nodes)do
if node.kind=="model"and node.claimed and node.generation==generation then
active=active+1
if(node.compatActive and node.compatLoaded)or(not node.compatActive and node.loaded and not node.failed and(not node.scene or node.fitReady))then loaded=loaded+1 else fallback=fallback+1 end
end
end
return{surfaceModels=active,surfaceModelsLoaded=loaded,surfaceModelFallbacks=fallback,pooledSurfaceModels=cache.modelCount+cache.compatModelCount,surfaceNodes=count}
end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local pcall=G.pcall
local function label(parent,size,layer)
local f=parent:CreateFontString(nil,layer or"OVERLAY",size or"GameFontNormalSmall")
f:SetJustifyH("LEFT");return f
end
local function background(parent,r,g,b,a)
local t=parent:CreateTexture(nil,"BACKGROUND");t:SetAllPoints(parent);t:SetColorTexture(r,g,b,a);return t
end
function E.newWoWView(session)
local host,config=session.host,session.content
local cache=E.viewCache
if not cache then
cache={rects={},models={},actors={},terrain={},buttons={},bounds={},health={},created=0}
E.viewCache=cache
local f=G.CreateFrame("Frame",nil,G.UIParent)
cache.frame=f;f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true)
f:SetMovable(true);f:EnableMouse(true)
background(f,.035,.045,.065,.98)
cache.title=label(f,"GameFontNormalLarge");cache.title:SetPoint("TOPLEFT",14,-13)
cache.info=label(f);cache.info:SetPoint("TOPLEFT",14,-39);cache.info:SetSize(860,18)
cache.message=label(f);cache.message:SetPoint("BOTTOMLEFT",14,12);cache.message:SetSize(860,22)
cache.status=label(f);cache.status:SetPoint("BOTTOMLEFT",14,39);cache.status:SetSize(860,20)
cache.drag=G.CreateFrame("Frame",nil,f);cache.drag:SetPoint("TOPLEFT");cache.drag:SetPoint("TOPRIGHT",f,"TOPRIGHT",-46,0);cache.drag:SetHeight(33)
cache.drag:EnableMouse(true);cache.drag:RegisterForDrag("LeftButton")
cache.drag:SetScript("OnDragStart",function()f:StartMoving()end)
cache.drag:SetScript("OnDragStop",function()f:StopMovingOrSizing()end)
cache.close=G.CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
cache.close:SetSize(30,24);cache.close:SetPoint("TOPRIGHT",-8,-8);cache.close:SetText("X")
cache.canvas=G.CreateFrame("Frame",nil,f)
cache.canvas:SetPoint("TOPLEFT",12,-170);cache.canvas:SetPoint("BOTTOMRIGHT",-12,68)
if cache.canvas.SetClipsChildren then cache.canvas:SetClipsChildren(true)end
background(cache.canvas,.06,.08,.105,1)
cache.overlay=G.CreateFrame("Frame",nil,cache.canvas);cache.overlay:SetAllPoints(cache.canvas);cache.overlay:SetFrameLevel(cache.canvas:GetFrameLevel()+10)
cache.logFrame=G.CreateFrame("Frame",nil,f)
cache.logFrame:SetAllPoints(f);cache.logFrame:SetFrameLevel(f:GetFrameLevel()+9500);cache.logFrame:EnableMouse(true)
cache.close:SetFrameLevel(cache.logFrame:GetFrameLevel()+10)
background(cache.logFrame,.025,.03,.04,1)
local help=label(cache.logFrame);help:SetPoint("TOPLEFT",14,-15);help:SetWidth(690);cache.logHeader=help
local close=G.CreateFrame("Button",nil,cache.logFrame,"UIPanelButtonTemplate")
close:SetSize(90,24);close:SetPoint("TOPRIGHT",-52,-10);close:SetText("返回")
local function dismissPanel()
cache.logEdit:ClearFocus();cache.logFrame:Hide()
cache.apply:Hide();cache.apply:SetScript("OnClick",nil)
local dismissed=cache.onPromptDismiss;cache.onPromptDismiss=nil;if dismissed then dismissed()end
end
close:SetScript("OnClick",dismissPanel)
cache.apply=G.CreateFrame("Button",nil,cache.logFrame,"UIPanelButtonTemplate")
cache.apply:SetSize(90,24);cache.apply:SetPoint("TOPRIGHT",-148,-10);cache.apply:SetText("确定");cache.apply:Hide()
local scroll=G.CreateFrame("ScrollFrame",nil,cache.logFrame,"UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT",14,-45);scroll:SetPoint("BOTTOMRIGHT",-36,14)
local edit=G.CreateFrame("EditBox",nil,scroll)
edit:SetMultiLine(true);edit:SetAutoFocus(false);edit:SetFontObject("ChatFontNormal")
edit:SetWidth(830);edit:SetHeight(430);edit:SetMaxLetters(0)
edit:SetScript("OnEscapePressed",dismissPanel)
scroll:SetScrollChild(edit);cache.logEdit=edit;cache.logFrame:Hide()
end
local self={cache=cache,frame=cache.frame,canvas=cache.canvas,buttons=0,camera={x=0,y=0,zoom=1},showBounds=false,drawn=0,modelLoaded=0,modelFailed=0}
local f=cache.frame
f:SetScale(1)
local width=math.min(980,math.max(600,G.UIParent:GetWidth()-40))
local height=math.min(690,math.max(480,G.UIParent:GetHeight()-40))
f:SetSize(width,height);f:ClearAllPoints();f:SetPoint("CENTER")
local gameUI=config.presentation=="game"
cache.title:SetText(session.manifest.name..(gameUI and""or"  /  Engine "..E.VERSION))
cache.canvas:ClearAllPoints()
cache.canvas:SetPoint("TOPLEFT",12,gameUI and-44 or-170)
cache.canvas:SetPoint("BOTTOMRIGHT",-12,gameUI and 34 or 68)
if gameUI then cache.info:Hide();cache.status:Hide()else cache.info:Show();cache.status:Show()end
cache.logEdit:SetWidth(width-58)
cache.logHeader:SetWidth(width-265)
cache.title:SetWidth(width-70);cache.info:SetWidth(width-28);cache.message:SetWidth(width-28);cache.status:SetWidth(width-28)
cache.message:SetText(gameUI and""or"选择测试。性能数据必须在当前客户端运行后导出。")
if config.hideHostFooter then cache.message:Hide()else cache.message:Show()end
cache.logFrame:Hide();cache.logEdit:ClearFocus()
cache.close:SetScript("OnClick",function()session.requestClose("window_closed")end)
f:SetScript("OnHide",function()
if not session.stopping and not self.hiding then
self.hiding=true;if cache.escapeProxy then cache.escapeProxy:Hide()end;self.hiding=false
session.requestClose("window_hidden")
end
end)
f:Show()
local function acquire(pool,make)
for i=1,#pool do if not pool[i].active then pool[i].active=true;return pool[i]end end
if#pool>=1600 then return nil,"view_pool_limit"end
local h={object=make(),active=true};pool[#pool+1]=h;cache.created=cache.created+1;return h
end
function self.attach(entity)
local visual=entity.visual or{};local handle,kind
if visual.kind=="scene_model"then
local def=(config.assets.models or{})[visual.asset]
if not def then return nil,"missing_model_asset"end
local modelKind,modelID=E.resolveModel(def)
if not modelKind then return nil,"model_display_unavailable"end
local ok,result=pcall(function()
if not cache.scene then
cache.scene=G.CreateFrame("ModelScene",nil,cache.canvas)
cache.scene:SetPoint("BOTTOMLEFT",cache.canvas,"BOTTOMLEFT",0,0)
cache.scene:SetCameraFieldOfView(.9)
cache.scene:SetCameraPosition(-config.viewport.height/(24*math.tan(.45)),0,config.viewport.height/24)
if cache.scene.SetCameraFarClip then cache.scene:SetCameraFarClip(1000)end
end
local free=false;for _,h in ipairs(cache.actors)do if not h.active then free=true;break end end
if not free and#cache.actors>=40 then G.error("actor_pool_limit")end
return acquire(cache.actors,function()return cache.scene:CreateActor("IGActor"..(#cache.actors+1))end)
end)
if not ok or not result then self.modelFailed=self.modelFailed+1;return nil,"ModelScene_unavailable"end
handle=result;kind="scene_model";handle.loaded=false;handle.owner=session
local actor=handle.object
local called,accepted
if modelKind=="creatureDisplayID"then called,accepted=pcall(actor.SetModelByCreatureDisplayID,actor,modelID)
else called,accepted=pcall(actor.SetModelByFileID,actor,modelID)end
if not called or accepted==false then actor:Hide();handle.active=false;self.modelFailed=self.modelFailed+1;return nil,"actor_load_call_failed"end
if actor.SetScale then actor:SetScale(def.sceneScale or 1)end
if actor.SetYaw then actor:SetYaw(def.facing or 0)end
if actor.SetPaused then actor:SetPaused(false)end
cache.scene:Show()
elseif visual.kind=="model"then
if#cache.models>=40 then
local free=false;for _,h in ipairs(cache.models)do if not h.active then free=true;break end end
if not free then return nil,"model_pool_limit"end
end
local ok,result=pcall(acquire,cache.models,function()return G.CreateFrame("PlayerModel",nil,cache.canvas)end)
if not ok or not result then self.modelFailed=self.modelFailed+1;return nil,"PlayerModel_unavailable"end
handle=result;kind="model"
local def=(config.assets.models or{})[visual.asset]
if not def then handle.active=false;return nil,"missing_model_asset"end
local modelKind,modelID=E.resolveModel(def)
if not modelKind then handle.active=false;return nil,"model_display_unavailable"end
local model=handle.object
if model.ClearModel then model:ClearModel()end
model:SetSize(visual.width or 64,visual.height or 64)
handle.loaded=false;handle.owner=session
model:SetScript("OnModelLoaded",function()
if handle.active and handle.owner==session and not session.stopping and not handle.loaded then handle.loaded=true;self.modelLoaded=self.modelLoaded+1 end
end)
local success
if modelKind=="creatureDisplayID"and model.SetDisplayInfo then success=pcall(model.SetDisplayInfo,model,modelID)
elseif modelKind=="fileID"and model.SetModel then success=pcall(model.SetModel,model,modelID)end
if not success then model:Hide();handle.active=false;self.modelFailed=self.modelFailed+1;return nil,"model_load_call_failed"end
if model.SetModelScale then pcall(model.SetModelScale,model,def.scale or 1)end
if model.SetFacing then pcall(model.SetFacing,model,def.facing or 0)end
else
handle=acquire(cache.rects,function()return cache.canvas:CreateTexture(nil,"ARTWORK")end);kind="rect"
if not handle then return nil,"texture_pool_limit"end
local color=visual.color or{.3,.75,.95,1}
handle.object:SetColorTexture(color[1],color[2],color[3],color[4]or 1)
end
handle.kind=kind;handle.animation=nil;handle.object:Show();entity.view=handle
if entity.role=="player"or entity.ai then
entity.healthView=acquire(cache.health,function()return cache.overlay:CreateTexture(nil,"OVERLAY")end)
if entity.healthView then entity.healthView.object:SetColorTexture(.2,.95,.35,1);entity.healthView.object:Show()end
end
return handle
end
function self.detach(entity)
local h=entity.view
if h then
h.active=false;h.owner=nil;h.object:Hide()
if h.kind=="model"then h.object:SetScript("OnModelLoaded",nil);if h.object.ClearModel then h.object:ClearModel()end end
if h.kind=="scene_model"and h.object.SetPaused then h.object:SetPaused(true)end
entity.view=nil
end
if entity.boundsView then entity.boundsView.object:Hide();entity.boundsView.active=false;entity.boundsView=nil end
if entity.healthView then entity.healthView.object:Hide();entity.healthView.active=false;entity.healthView=nil end
end
function self.setTerrain(rectangles)
for _,h in ipairs(cache.terrain)do h.active=false;h.object:Hide()end
self.terrain=rectangles or{}
for _,rect in ipairs(self.terrain)do
local h=acquire(cache.terrain,function()return cache.canvas:CreateTexture(nil,"BACKGROUND")end)
if h then h.rect=rect;h.object:SetColorTexture(.19,.24,.29,1);h.object:Show()end
end
end
function self.render(world,alpha)
local logicalWidth=config.viewport.width or 960
local logicalHeight=config.viewport.height or 400
local scale=math.min(cache.canvas:GetWidth()/logicalWidth,cache.canvas:GetHeight()/logicalHeight)*self.camera.zoom
if scale<=0 then return end
local function place(object,x,y,w,h)
object:SetPoint("BOTTOMLEFT",cache.canvas,"BOTTOMLEFT",(x-self.camera.x)*scale,(y-self.camera.y)*scale)
object:SetSize(w*scale,h*scale)
end
self.drawn=0
local sceneActors=0
if cache.scene then cache.scene:SetSize(logicalWidth*scale,logicalHeight*scale)end
for _,h in ipairs(cache.terrain)do if h.active then local r=h.rect;place(h.object,r.x,r.y,r.w,r.h)end end
for i=1,#world.list do
local e=world.list[i];local h=e.view
if h and not e.removed then
local x=e.previousX+(e.x-e.previousX)*alpha
local y=e.previousY+(e.y-e.previousY)*alpha
local isModel=h.kind=="model"or h.kind=="scene_model"
local w=isModel and(e.visual.width or 64)or e.w
local height=isModel and(e.visual.height or 64)or e.h
if x+w>=self.camera.x and x-w<=self.camera.x+logicalWidth and y+height>=self.camera.y and y<=self.camera.y+logicalHeight then
h.object:Show()
if h.kind=="scene_model"then
sceneActors=sceneActors+1;h.object:SetPosition(0,(logicalWidth/2-x+self.camera.x)/12,(y-self.camera.y)/12)
else place(h.object,x-w/2,y,w,height)end
self.drawn=self.drawn+1
if isModel then
if not h.loaded and h.object.GetModelFileID then
local ok,id=pcall(h.object.GetModelFileID,h.object)
if ok and type(id)=="number"and id>0 then h.loaded=true;self.modelLoaded=self.modelLoaded+1 end
end
if e.animation~=h.animation and e.animation and h.object.SetAnimation then pcall(h.object.SetAnimation,h.object,e.animation);h.animation=e.animation end
end
else h.object:Hide()end
if e.healthView then
e.healthView.object:Show();place(e.healthView.object,x-e.w/2,y+height+3,math.max(.01,e.w*e.hp/e.maxHP),3)
end
if self.showBounds then
if not e.boundsView then e.boundsView=acquire(cache.bounds,function()return cache.overlay:CreateTexture(nil,"OVERLAY")end)end
if e.boundsView then e.boundsView.object:SetColorTexture(1,.25,.2,.22);e.boundsView.object:Show();place(e.boundsView.object,e.x-e.w/2,e.y,e.w,e.h)end
elseif e.boundsView then e.boundsView.object:Hide()end
end
end
if cache.scene then if sceneActors>0 then cache.scene:Show()else cache.scene:Hide()end end
end
function self.button(text,fn)
self.buttons=self.buttons+1;local n=self.buttons
if n>24 then G.error("UI button budget exceeded")end
local b=cache.buttons[n]
if not b then b=G.CreateFrame("Button",nil,f,"UIPanelButtonTemplate");cache.buttons[n]=b end
local columns,buttonWidth=8,(width-32)/8-4
b:ClearAllPoints();b:SetSize(buttonWidth,25)
b:SetPoint("TOPLEFT",14+((n-1)%columns)*(buttonWidth+4),-67-math.floor((n-1)/columns)*31)
b:SetText(text);b:Show();b:SetScript("OnClick",function()session.safe("ui",fn)end)
return b
end
function self.notify(text,visible)cache.message:SetText(tostring(text):sub(1,600));if visible then cache.message:Show()end end
function self.title(text)cache.title:SetText(tostring(text):sub(1,200))end
function self.resizeCanvas(w,h)
if not E.util.finite(w)or not E.util.finite(h)or w<240 or w>1600 or h<180 or h>1040 then return false,"invalid_canvas_size"end
config.viewport.width,config.viewport.height=w,h
width,height=w+24,h+78
local changed=self.canvasWidth~=w or self.canvasHeight~=h
self.canvasWidth,self.canvasHeight=w,h;f:SetSize(width,height)
f:SetScale(math.min(1,(G.UIParent:GetWidth()-40)/width,(G.UIParent:GetHeight()-40)/height))
if changed then f:ClearAllPoints();f:SetPoint("CENTER",G.UIParent,"CENTER",0,0)end
cache.title:SetWidth(width-70);cache.logEdit:SetWidth(width-58);cache.logHeader:SetWidth(width-265)
return true
end
function self.info(text)cache.info:SetText(text)end
function self.status(text)cache.status:SetText(text)end
function self.surface()
if not self.gameSurface then
self.gameSurface=E.newSurface(session,cache.canvas,cache.surface)
cache.surface=self.gameSurface.cache
end
return self.gameSurface
end
function self.scene3d(options)
if not self.gameScene3D then
self.gameScene3D=E.newWoWScene3D(session,cache.canvas,options,cache.scene3D)
cache.scene3D=self.gameScene3D.cache
end
return self.gameScene3D
end
function self.update()if self.gameSurface then self.gameSurface.update()end end
function self.showLog(text)
local wasPaused=session.paused
cache.onPromptDismiss=function()if not wasPaused and not session.stopping then session.resume()end end
session.pause("log_viewer")
cache.logHeader:SetText("日志：Ctrl+A / Ctrl+C 复制为 .ndjson；当前游戏暂停。")
cache.apply:Hide();cache.apply:SetScript("OnClick",nil)
cache.logEdit:SetText(text or"暂无日志");cache.logFrame:Show();cache.logEdit:SetFocus();cache.logEdit:HighlightText()
end
function self.prompt(title,initial,callback)
local wasPaused=session.paused
cache.onPromptDismiss=function()if not wasPaused and not session.stopping then session.resume()end end
session.pause("text_prompt");cache.logHeader:SetText(title)
cache.logEdit:SetText(initial or"");cache.logFrame:Show();cache.logEdit:SetFocus()
cache.apply:Show();cache.apply:SetScript("OnClick",function()
local text=cache.logEdit:GetText();cache.logEdit:ClearFocus();cache.logFrame:Hide()
cache.apply:Hide();cache.apply:SetScript("OnClick",nil)
local dismissed=cache.onPromptDismiss;cache.onPromptDismiss=nil;if dismissed then dismissed()end
session.safe("prompt",callback,text)
end)
end
function self.stats()
local rects,models,loaded,actors=0,0,0,0
for _,h in ipairs(cache.rects)do if h.active then rects=rects+1 end end
for _,h in ipairs(cache.models)do if h.active then models=models+1;if h.loaded then loaded=loaded+1 end end end
for _,h in ipairs(cache.actors)do if h.active then actors=actors+1;if h.loaded then loaded=loaded+1 end end end
local result={visible=self.drawn,activeTextures=rects,activeModels=models+actors,activePlayerModels=models,activeActors=actors,loadedModels=loaded,
failedModels=self.modelFailed,pooledTextures=#cache.rects,pooledModels=#cache.models,
pooledTerrain=#cache.terrain,pooledBounds=#cache.bounds,pooledActors=#cache.actors,pooledHealthBars=#cache.health,createdRenderObjects=cache.created}
if self.gameSurface then for key,value in pairs(self.gameSurface.stats())do result[key]=value end end
if self.gameScene3D then for key,value in pairs(self.gameScene3D.stats())do result[key]=value end end
return result
end
function self.hide()
self.hiding=true
if cache.escapeProxy then cache.escapeProxy:Hide()end
f:SetScript("OnUpdate",nil);f:StopMovingOrSizing();f:Hide();self.hiding=false
end
function self.suspend()
self.hiding=true;f:StopMovingOrSizing();cache.logEdit:ClearFocus();cache.logFrame:Hide()
f:Hide();if cache.escapeProxy then cache.escapeProxy:Hide()end;self.hiding=false
end
function self.show()
f:Show();if cache.escapeProxy then cache.escapeProxy:Show()end
end
function self.dispose()
if cache.escapeProxy then cache.escapeProxy:SetScript("OnHide",nil);cache.escapeProxy:Hide()end
if self.gameSurface then self.gameSurface.dispose()end
if self.gameScene3D then self.gameScene3D.dispose()end
f:SetScript("OnUpdate",nil);f:SetScript("OnHide",nil)
f:SetScript("OnKeyDown",nil);f:SetScript("OnKeyUp",nil)
cache.close:SetScript("OnClick",nil)
cache.apply:SetScript("OnClick",nil);cache.apply:Hide()
cache.onPromptDismiss=nil
for _,b in ipairs(cache.buttons)do b:Hide();b:SetScript("OnClick",nil)end
cache.logEdit:ClearFocus();cache.logEdit:SetText("");cache.logFrame:Hide();f:Hide()
if cache.scene then cache.scene:Hide()end
self.setTerrain({})
end
local escapeName="TRP3_ItemGameWindow"
if type(G.UISpecialFrames)=="table"then
if not cache.escapeProxy then
cache.escapeProxy=G.CreateFrame("Frame",nil,G.UIParent)
cache.escapeProxy:SetSize(1,1);cache.escapeProxy:EnableMouse(false)
end
cache.escapeProxy:SetScript("OnHide",function()
if session.stopping or self.hiding then return end
session.requestClose("escape")
if not session.stopping and f:IsShown()then cache.escapeProxy:Show()end
end)
cache.escapeProxy:Show();G[escapeName]=cache.escapeProxy
local registered=false
for _,name in ipairs(G.UISpecialFrames)do if name==escapeName then registered=true;break end end
if not registered then G.UISpecialFrames[#G.UISpecialFrames+1]=escapeName end
end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local pcall=G.pcall
function E.newInput(session)
local host,frame=session.host,session.view.frame
local self={mode="observe",down={},previous={},pressed={},blocked={},actionPress={},eventEdges={}}
local controls=session.content.controls or{left={"A","LEFT"},right={"D","RIGHT"},jump={"SPACE"},attack={"J"},fire={"K"}}
local keyActions={}
local requested,reason,detail,nextAttempt,lastKey,lastSource=false,nil,nil,0,nil,nil
local eventOwned,polledHeld={},{}
for action,keys in pairs(controls)do
for _,key in ipairs(keys)do keyActions[key]=keyActions[key]or{};keyActions[key][#keyActions[key]+1]=action end
end
local function reset()
self.mode="observe";self.down={};self.previous={};self.pressed={};self.actionPress={};self.blocked={};self.eventEdges={}
eventOwned={};polledHeld={};lastKey=nil;lastSource=nil
if frame.SetPropagateKeyboardInput then pcall(frame.SetPropagateKeyboardInput,frame,true)end
if frame.EnableKeyboard then pcall(frame.EnableKeyboard,frame,false)end
end
local function waitFor(why,err)
if self.mode=="capture"or reason~=why then reset()end
reason=why;detail=err and tostring(err):sub(1,160)or nil
return false,why
end
function self.release()
requested=false;reason=nil;detail=nil;nextAttempt=0;reset()
end
function self.acquire()
if session.stopping then return false,"session_stopped"end
requested=true;nextAttempt=host.now()+.25
if session.paused then return waitFor("paused")end
if not host.environment().allowed then return waitFor("input_context_blocked")end
if host.textFocused()then return waitFor("text_focus")end
if not frame.EnableKeyboard or not frame.SetPropagateKeyboardInput then return waitFor("keyboard_capture_unavailable")end
if self.mode=="capture"then return true end
reset()
local ok,err=pcall(frame.EnableKeyboard,frame,true)
if not ok then reset();return waitFor("keyboard_capture_failed",err)end
ok,err=pcall(frame.SetPropagateKeyboardInput,frame,true)
if not ok then reset();return waitFor("keyboard_capture_failed",err)end
self.mode="capture";reason=nil;detail=nil
for key in pairs(keyActions)do self.blocked[key]=host.keyDown(key)==true end
return true
end
function self.wantsCapture()return requested end
function self.status()return{mode=self.mode,requested=requested,reason=reason,detail=detail,lastKey=lastKey,source=lastSource}end
local function handle(key,down)
if session.stopping or self.mode~="capture"then return end
if host.textFocused()then waitFor("text_focus");return end
if key=="ESCAPE"and down and self.mode=="capture"then
session.requestClose("escape")
pcall(frame.SetPropagateKeyboardInput,frame,false);return
end
pcall(frame.SetPropagateKeyboardInput,frame,keyActions[key]==nil)
if not keyActions[key]then return end
local was=self.down[key]
eventOwned[key]=true;lastKey=key;lastSource="event"
if not down or not was then polledHeld[key]=nil end
self.down[key]=down
if down and not was and not self.blocked[key]then
for _,action in ipairs(keyActions[key])do self.actionPress[action]=true end
self.eventEdges[key]=true;session.perf.increment("inputEdges")
end
if not down then self.blocked[key]=nil end
end
frame:SetScript("OnKeyDown",function(_,key)handle(key,true)end)
frame:SetScript("OnKeyUp",function(_,key)handle(key,false)end)
function self.poll()
if session.stopping or session.paused then return end
if host.textFocused()then waitFor("text_focus");return end
if requested and self.mode~="capture"then
if host.now()>=nextAttempt then self.acquire()end
if self.mode~="capture"then return end
elseif not requested then reason=nil end
for key,actions in pairs(keyActions)do
local value=host.keyDown(key)
if self.mode=="capture"and eventOwned[key]then
if self.down[key]and value==true then polledHeld[key]=true
elseif value==false and polledHeld[key]then self.down[key]=false;polledHeld[key]=nil end
elseif value~=nil then self.down[key]=value end
if self.down[key]==false then self.blocked[key]=nil end
local active=self.down[key]==true and not self.blocked[key]
if active and not self.previous[key]and not self.eventEdges[key]then
for _,action in ipairs(actions)do self.actionPress[action]=true end
session.perf.increment("inputEdges")
if not eventOwned[key]then lastKey=key;lastSource="poll"end
end
self.previous[key]=active
end
self.eventEdges={}
end
function self.snapshot()
local held={}
for action,keys in pairs(controls)do
held[action]=false
for _,key in ipairs(keys)do if self.down[key]and not self.blocked[key]then held[action]=true end end
end
local out={
moveX=(held.right and 1 or 0)-(held.left and 1 or 0),
jumpPressed=self.actionPress.jump==true,attackPressed=self.actionPress.attack==true,
firePressed=self.actionPress.fire==true,attackHeld=held.attack==true,
held=held,pressed=E.util.copy(self.actionPress),
}
self.actionPress={};return out
end
function self.emitAction(action,phase)
if controls[action]==nil then return false,"unknown_action"end
if phase=="pressed"then self.actionPress[action]=true;return true end
return false,"only_engine_action_edges_supported"
end
function self.readKey(key)return host.keyDown(key)end
self.release()
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local pcall,error=G.pcall,G.error
E.games,E.lastLogs={},{}
function E.registerGame(id,definition)
if type(id)~="string"or type(definition.create)~="function"or definition.apiVersion~=E.API_VERSION then error("incompatible game definition")end
E.games[id]=definition
end
function E.start(host,manifest,content,viewFactory)
local initialEnvironment=host.environment()
if not initialEnvironment.allowed then return nil,initialEnvironment.reason end
if E.current and not E.current.stopping and not E.current.host.definitionChanged()and E.current.host.item==host.item and E.current.manifest.objectVersion==manifest.objectVersion then
if E.current.view.show then E.current.view.show()else E.current.view.frame:Show()end
return E.current
end
if E.current then E.current.stop("switch_game")end
local env=host.environment()
if not env.allowed then return nil,env.reason end
local owned,reason=host.owned();if not owned then return nil,reason end
local definition=E.games[manifest.gameId]
if not definition then return nil,"game_not_registered"end
local requested=(content.limits or{}).maxSaveBytes
local maxSaveBytes=E.util.finite(requested)and E.util.clamp(requested,200000,2097152)or 200000
host.maxSaveBytes=math.max(220000,maxSaveBytes)
local s={host=host,manifest=manifest,content=content,scope=E.newScope(),time=0,tick=0,
accumulator=0,speed=1,fixed=1/(content.simulationHz or 60),tasks={},nextTask=0,paused=false,stopping=false,
savePending=nil,revision=0,operations={},callbacks={},previousLog=host.read("IG_PERF_LOG_V1")or E.lastLogs[manifest.rootId],
id=manifest.gameId..":"..tostring(host.now()),nextWatch=0,nextHUD=0}
local metadata=host.metadata()
metadata.engineVersion=E.VERSION;metadata.gameId=manifest.gameId;metadata.rootId=manifest.rootId
metadata.objectVersion=manifest.objectVersion;metadata.sourceHash=manifest.sourceHash
metadata.releaseVersion=manifest.releaseVersion;metadata.simulationHz=content.simulationHz or 60
local logPolicy=manifest.logPolicy or{persist="auto",maxBytes=190000}
s.perf=E.newTelemetry(host,metadata,logPolicy)
function s.stats()
local out=s.view and s.view.stats()or{}
out.entities=s.world and#s.world.list or 0;out.scheduledTasks=#s.tasks
if s.effects then for key,value in pairs(s.effects.stats())do out[key]=value end end
out.soundVoices=s.sound and s.sound.count or 0;out.musicBackend=s.music and s.music.backend or"silent"
if s.sound then for key,value in pairs(s.sound.stats())do out[key]=value end end
out.musicState=s.music and s.music.state or"stopped"
out.musicChannel=s.music and s.music.channel;out.musicError=s.music and s.music.lastError
out.inputMode=s.input and s.input.mode or"none";return out
end
function s.saveLog()
local text=s.perf.export();E.lastLogs[manifest.rootId]=text
local start=host.profileMS();local ok,why=host.write("IG_PERF_LOG_V1",text)
s.perf.note("log.persist",{ok=ok,reason=why,bytes=#text,milliseconds=host.profileMS()-start})
return ok,why
end
function s.autoSaveLog()
if logPolicy.persist~="manual"then return s.saveLog()end
end
function s.fail(stage,message)
if s.stopping then return end
s.perf.note("error",{stage=stage,message=tostring(message):sub(1,3000)})
s.perf.finish("failed",s.stats());s.stop("script_error",{save=false})
if G.print then G.print("TRP3 游戏停止："..tostring(message))end
end
function s.safe(stage,fn,...)
if s.stopping then return false end
if not fn then return true end
local ok,a,b=pcall(fn,...)
if not ok then s.fail(stage,a)end
return ok,a,b
end
local gameState={}
local function decodeSave(raw)
if raw==nil or raw==""or raw=="nil"then return nil end
local ok,saved=pcall(E.JSON.decode,raw,host.maxSaveBytes)
if not ok or type(saved)~="table"then return nil,"invalid_save"end
if saved.gameId~=manifest.gameId then return nil,"save_game_mismatch"end
if saved.schemaVersion~=1 then return nil,"save_format_version_mismatch"end
if saved.gameSaveVersion~=definition.saveVersion then return nil,"save_version_mismatch"end
if type(saved.game)~="table"or type(saved.operations or{})~="table"then return nil,"invalid_save"end
return saved
end
local raw=host.read("IG_SAVE_V1")
local saved,saveError=decodeSave(raw)
if saveError then
if saveError~="invalid_save"then return nil,saveError..": save preserved; migration required"end
local backup=host.read("IG_SAVE_BACKUP_V1");local recovered=decodeSave(backup)
if not recovered then return nil,saveError..": keep item data and inspect the backup"end
saved,raw=recovered,backup;s.perf.note("save.recovered",{reason=saveError})
end
if saved then gameState=saved.game;s.operations=saved.operations or{};s.revision=saved.revision or 0;s.lastGoodRaw=raw end
function s.save(reason)
if s.saving then return false,"save_reentrant"end
local allowed,why=host.owned();if not allowed then return false,why end
s.saving=true;local start=host.profileMS()
local ok,state=true,gameState
if s.callbacks.onSave then ok,state=pcall(s.callbacks.onSave)end
if not ok or type(state)~="table"then s.saving=false;return false,"game_save_failed: "..tostring(state)end
local success,text=pcall(E.JSON.encode,{schemaVersion=1,gameSaveVersion=definition.saveVersion,
gameId=manifest.gameId,revision=s.revision+1,game=state,operations=s.operations})
if not success or#text>maxSaveBytes then s.saving=false;return false,"save_encode_or_size_failed"end
if s.lastGoodRaw then
local backed,backupError=host.write("IG_SAVE_BACKUP_V1",s.lastGoodRaw)
if not backed then s.saving=false;return false,backupError end
end
local written,writeError=host.write("IG_SAVE_V1",text)
if written then s.lastGoodRaw=text;s.revision=s.revision+1;gameState=E.util.copy(state)end
s.saving=false
s.perf.note("save.write",{reason=reason,ok=written,error=writeError,bytes=#text,milliseconds=host.profileMS()-start,revision=s.revision})
return written,writeError
end
function s.stop(reason,options)
if s.stopping then return end
s.stopping=true;s.stopReason=reason;options=options or{}
local failures={};s.cleanupErrors=failures
local function clean(stage,fn,...)
if not fn then return true end
local ok,a,b=pcall(fn,...)
if not ok then
local message=tostring(a):sub(1,1000)
failures[#failures+1]={stage=stage,message=message}
pcall(s.perf.note,"error",{stage="cleanup."..stage,message=message})
end
return ok,a,b
end
if s.input then clean("input",s.input.release)end
if s.view then clean("hide",s.view.hide)end
clean("phase",function()s.perf.finish("stopped",s.stats())end)
if s.effects then clean("effects",s.effects.dispose)end
if s.sound then clean("sound",s.sound.stopOwner)end
if s.music then clean("music",s.music.stop,reason)end
if options.save~=false and s.started then
local called,ok,why=clean("save",s.save,reason)
if called and not ok then clean("save_status",s.perf.note,"save.skipped",{reason=why})end
end
clean("onStop",s.callbacks.onStop,reason)
s.tasks={};if s.events then clean("events",s.events.close)end
if s.world then clean("world",s.world.clear)end
clean("scope",s.scope.dispose);if s.view then clean("view",s.view.dispose)end
if E.current==s then E.current=nil end
clean("stats",function()s.perf.note("cleanup",s.stats())end)
clean("log_close",s.perf.close,reason)
clean("log_save",s.autoSaveLog)
clean("log_export",function()E.lastLogs[manifest.rootId]=s.perf.export()end)
s.closed=true
if reason=="definition_changed"then
local message="[IG STOP] 道具定义在运行中发生变化，已关闭；请重新使用道具。"
if G.print then pcall(G.print,message)end
pcall(host.write,"IG_BOOT_STATUS_V1",message)
end
if#failures>0 and G.print then pcall(G.print,"[IG CLOSE] 界面已关闭；清理异常 "..#failures.." 项，请保留日志。")end
end
function s.pause(reason)
if s.stopping or s.paused then return end
s.captureBeforePause=s.input and s.input.wantsCapture()
s.paused=true;s.accumulator=0
s.perf.finish("paused",s.stats())
if s.input then s.input.release()end
if s.scene3d then s.scene3d.cancelPointer()end
if s.sound then s.sound.stopOwner()end
if s.music then pcall(s.music.pause)end
s.perf.note("runtime.pause",{reason=reason})
s.safe("onPause",s.callbacks.onPause,reason)
end
function s.requestClose(reason)
if s.stopping then return false end
if s.callbacks.onCloseRequested then return s.safe("onCloseRequested",s.callbacks.onCloseRequested,reason)end
s.stop(reason);return true
end
function s.resume()
if s.stopping then return false,"stopped"end
local state=host.environment();local present,why=host.owned()
if not state.allowed or not present then s.stop(state.reason or why,{save=present});return false end
if not s.paused then return true end
s.paused=false;s.accumulator=0
if s.music then pcall(s.music.resume)end
if s.captureBeforePause then s.input.acquire()end
s.safe("onResume",s.callbacks.onResume);return true
end
E.current=s
s.events=E.newEvents(function(err)s.fail("event",err)end)
local constructed,view=pcall(viewFactory or E.newWoWView,s)
if not constructed then s.fail("view_init",view);return nil,tostring(view)end
s.view=view;s.input=E.newInput(s)
if E.newWorld then s.world=E.newWorld(s)end
if E.newSound then s.sound=E.newSound(s);s.music=E.newMusic(s)end
if E.newEffects then s.effects=E.newEffects(s,view)end
local packages=E.packages or{runtime=true,surface=E.newSurface~=nil,["surface-models"]=E.newSurfaceActors~=nil,["housing-blueprints"]=E.installHousingBlueprintContext~=nil,
world=E.newWorld~=nil,audio=E.newSound~=nil,effects=E.newEffects~=nil,scene3d=E.newWoWScene3D~=nil,particles3d=E.newParticles3D~=nil,surfaceEffects3D=E.newSurfaceEffects3D~=nil,world3d=E.newWorld3D~=nil}
local function requirePackage(name)
if not packages[name]then error("package_not_included: "..tostring(name).."; add it to item.json packages")end
return true
end
local function unavailable(name)
return G.setmetatable({},{__index=function()requirePackage(name)end})
end
local ctx={session={id=s.id,pause=s.pause,resume=s.resume,stop=s.stop,isPaused=function()return s.paused end},
content=content,events=s.events,world=unavailable("world"),motion=unavailable("world"),combat=unavailable("world"),collision=unavailable("world"),level=unavailable("world"),
sound=s.sound or unavailable("audio"),music=s.music or unavailable("audio"),input=s.input,fx=unavailable("effects"),clock={},save={},inventory={},trade={},ui={},perf={},assets={},data=E.JSON}
ctx.hasPackage=function(name)return packages[name]==true end
ctx.requirePackage=requirePackage
s.ctx=ctx
ctx.housingBlueprints=unavailable("housing-blueprints")
if E.installHousingBlueprintContext then E.installHousingBlueprintContext(ctx,s)end
if E.installModelSceneContext then E.installModelSceneContext(ctx,s,view)end
if E.installSnapshotContext then E.installSnapshotContext(ctx,s)end
if E.installFormsContext then E.installFormsContext(ctx,s,view)end
ctx.scene3d=unavailable("scene3d")
if E.newWoWScene3D then ctx.scene3d={math=E.math3d,boxMesh=E.boxMesh,create=function(options)
if s.stopping then return nil,"session_stopped"end
if s.scene3d then return s.scene3d end
s.scene3d=view.scene3d(options);return s.scene3d
end}end
ctx.session.isStopped=function()return s.stopping end
ctx.session.suspend=function()
if s.stopping then return false end
s.pause("suspend");if not s.stopping then view.suspend();return true end
return false
end
ctx.session.getSpeed=function()return s.speed end
ctx.session.setSpeed=function(speed)
if s.stopping or not E.util.finite(speed)or speed<.25 or speed>4 then return false,"invalid_simulation_speed"end
s.speed=speed;return true
end
if s.world then
ctx.world.spawn=s.world.spawn;ctx.world.despawn=s.world.despawn;ctx.world.clear=s.world.clear
ctx.world.get=function(id)return s.world.byId[id]end
ctx.world.count=function()return#s.world.list end
ctx.motion.setIntent=s.world.setIntent;ctx.combat.requestAction=s.world.requestAction
ctx.collision.query=s.world.query;ctx.collision.sweep=E.sweep
ctx.collision.setBroadphase=function(mode)if mode~="grid"and mode~="naive"then return false end;s.world.mode=mode;s.world.gridDirty=true;return true end
ctx.level.load=s.world.loadLevel
end
if s.effects then
ctx.fx.burst=s.effects.burst;ctx.fx.start=s.effects.start;ctx.fx.stop=s.effects.stop;ctx.fx.clear=s.effects.clear;ctx.fx.stats=s.effects.stats
end
ctx.level.checkpoint=function(id)s.perf.note("checkpoint",{id=id});s.savePending="checkpoint"end
ctx.clock.now=function()return s.time end;ctx.clock.wall=host.now
ctx.clock.frame=function()return s.frameSerial or 0 end
ctx.clock.after=function(delay,fn)
if s.stopping or not E.util.finite(delay)or delay<0 or#s.tasks>=256 then return nil,"task_budget_or_delay"end
s.nextTask=s.nextTask+1
local task={id=s.nextTask,at=s.time+delay,fn=fn}
s.tasks[#s.tasks+1]=task;return function()task.cancelled=true end
end
ctx.save.data=E.util.copy(gameState)
ctx.save.request=function(reason)if not s.stopping and not s.saving then s.savePending=reason or"requested";return true end;return false end
ctx.save.flush=function(reason)
if s.stopping or s.saving then return false,"session_busy"end
local ok,why=s.save(reason or"explicit")
if ok then s.savePending=nil end
return ok,why
end
ctx.save.probe=function()
local key,old="IG_STORAGE_PROBE_V1",host.read("IG_STORAGE_PROBE_V1")
local text=E.JSON.encode({test="变量往返",nonce=s.id,position={1.25,-4},enabled=true})
local start=host.profileMS();local ok,why=host.write(key,text)
local readOK=ok and host.read(key)==text
local restored,restoreWhy=host.write(key,old)
local result={ok=readOK and restored,writeReason=why,restoreReason=restoreWhy,milliseconds=host.profileMS()-start,bytes=#text}
s.perf.note("check.storage",result);return result
end
local function itemDefinition(id)
local d=content.items[id];if not d then return nil end
return manifest.rootId.." "..d.innerId,d
end
ctx.inventory.count=function(id)local class=itemDefinition(id);if not class then return nil,"unknown_item"end;return host.itemCount(class)end
local function mutate(operation,id,n,operationId)
if s.saving or s.stopping then return{status="failed",reason="session_busy"}end
local class,d=itemDefinition(id)
if not class or not E.util.finite(n)or n<1 or n>100 or n~=math.floor(n)or type(operationId)~="string"or#operationId>100 then return{status="failed",reason="invalid_request"}end
if s.operations[operationId]then
local op=s.operations[operationId]
if op.item~=id or op.requested~=n or op.operation~=operation then return{status="failed",reason="operation_id_conflict"}end
return op.result or{status="unknown",reason="pending_operation_not_retried"}
end
if operation=="consume"and not d.stack then return{status="failed",reason="use_exact_instance_ui_for_equipment"}end
if E.util.count(s.operations)>=128 then return{status="failed",reason="operation_journal_full"}end
local record={item=id,requested=n,operation=operation}
s.operations[operationId]=record
local persisted,why=s.save("inventory_pending")
if not persisted then s.operations[operationId]=nil;return{status="failed",reason=why}end
local result=host.mutateInventory(operation,class,n,d.attributes);record.result=result
local written=s.save("inventory_result")
if not written then record.result=nil;result={status="unknown",reason="inventory_changed_but_receipt_not_saved",applied=result.applied}end
s.perf.note("inventory.operation",{operationId=operationId,item=id,operation=operation,result=result})
s.events.emit("inventory.changed",{item=id,result=result});return result
end
ctx.inventory.grant=function(id,n,op)return mutate("grant",id,n,op)end
ctx.inventory.consume=function(id,n,op)return mutate("consume",id,n,op)end
ctx.trade.open=function(target)s.pause("trade");return host.openTrade(target or host.targetPlayer())end
ctx.ui.button=view.button;ctx.ui.notify=view.notify;ctx.ui.status=view.status;ctx.ui.prompt=view.prompt
ctx.ui.resizeCanvas=view.resizeCanvas
ctx.ui.title=view.title
ctx.ui.surface=function()requirePackage("surface");return view.surface()end
ctx.ui.showLog=function(previous)
view.showLog(previous and(s.previousLog or"暂无上次日志")or s.perf.export())
end
ctx.ui.toggleBounds=function()view.showBounds=not view.showBounds;return view.showBounds end
if E.installWindowContext then E.installWindowContext(ctx,s,view)end
ctx.perf.begin=function(name,metadata,options)s.resume();s.perf.begin(name,metadata,options)end
ctx.perf.finish=function(status)s.perf.finish(status or"manual",s.stats())end
ctx.perf.isRunning=function()return s.perf.phase~=nil end
ctx.perf.note=s.perf.note;ctx.perf.stats=s.stats;ctx.perf.saveLog=s.saveLog
ctx.perf.snapshot=s.perf.snapshot
ctx.perf.measure=function(name,fn)
local start=host.profileMS();local ok,result=s.safe(name,fn)
s.perf.record(name,host.profileMS()-start);return ok,result
end
ctx.assets.recordModels=function()
local result={}
for _,e in ipairs(s.world and s.world.list or{})do
if e.view and(e.view.kind=="model"or e.view.kind=="scene_model")then
local ok,id=E.util.call(e.view.object.GetModelFileID,e.view.object)
local bounds
if e.view.kind=="scene_model"and e.view.loaded then
local bottom,top=E.readModelBounds(e.view.object,"GetActiveBoundingBox")
if bottom and top then bounds={bottom=bottom,top=top}end
end
result[#result+1]={entity=e.id,asset=e.visual.asset,fileID=ok and id or nil,
backend=e.view.kind,loaded=e.view.loaded==true,collider=E.util.copy(e.box),nativeBounds=bounds or"unavailable_for_this_backend_or_load_state"}
end
end
s.perf.note("check.models",{models=result,count=#result});return result
end
if s.sound then
for name,sound in pairs(content.feedback or{})do s.events.on(name,function()if not s.paused then s.sound.play(sound)end end)end
end
local function changed(event)
if s.stopping then return end
if event=="PLAYER_LEAVING_WORLD"or event=="PLAYER_LOGOUT"then s.stop(event);return end
local state=host.environment();local present,why=host.owned()
if not state.allowed or not present then s.stop(state.reason or why,{save=present});return end
if host.definitionChanged()then s.stop("definition_changed");return end
local command=host.read("IG_CONTROL_V1")
if command then
host.write("IG_CONTROL_V1",nil)
if command=="stop"or command=="destroy"then s.stop(command,{save=command~="destroy"});return end
if command=="pause"then s.pause("item_workflow")end
end
if event=="SECURITY_CHANGED"and not host.allowedEffects()then s.stop("security_changed",{save=false})end
end
host.watch(s.scope,changed)
local ok,callbacks=s.safe("createGame",definition.create,ctx)
if not ok or type(callbacks)~="table"or type(callbacks.onStart)~="function"then if not s.stopping then s.fail("createGame","onStart callback required")end;return nil,"invalid_game"end
s.callbacks=callbacks
local startOK=s.safe("onStart",callbacks.onStart)
if not startOK then return nil,"onStart_failed"end
s.started=true
s.perf.note("runtime.started",s.stats())
if host.bootstrapStartedMS then s.perf.note("startup",{bootstrapLuaToOnStartMs=host.profileMS()-host.bootstrapStartedMS,excludes="macro, intentional 0.1s delay, import, permission UI"})end
local function stage(name,fn,...)
local start=host.profileMS();fn(...);s.perf.record(name,host.profileMS()-start)
end
local function fixedStep()
s.time=s.time+s.fixed;s.tick=s.tick+1
local input=s.input.snapshot()
stage("gameMs",function()s.safe("onFixedUpdate",s.callbacks.onFixedUpdate,s.fixed,input)end)
if s.stopping or s.paused then return end
if s.world then
stage("aiMs",s.world.updateAI)
stage("actionsMs",s.world.updateActions,s.fixed)
stage("motionMs",s.world.move,s.fixed)
end
if s.scene3d then stage("scene3DStepMs",s.scene3d.step,s.fixed)end
if s.scene3d and s.scene3d.particles then stage("particles3DStepMs",s.scene3d.particles.update,s.fixed)end
if s.world then stage("collisionMs",s.world.collide)end
stage("eventsMs",s.events.flush)
if s.effects then stage("effectsMs",s.effects.update,s.fixed)end
if s.stopping then return end
if#s.tasks>0 then
local current=s.tasks;s.tasks={}
for _,task in ipairs(current)do
if not task.cancelled then
if task.at<=s.time then s.safe("scheduled",task.fn)else s.tasks[#s.tasks+1]=task end
end
if s.stopping then break end
end
end
if s.world then s.world.cleanup()end
if s.savePending and not s.stopping then
local why=s.savePending;s.savePending=nil
local ok,err=s.save(why)
if not ok then s.perf.note("save.failed",{reason=why,error=tostring(err)});view.notify("存档失败："..tostring(err))end
end
end
function s.frame(elapsed)
if s.stopping then return end
s.frameSerial=(s.frameSerial or 0)+1
local frameStart=host.profileMS();local now=host.now()
if now>=s.nextWatch then s.nextWatch=now+.25;changed("poll");if s.stopping then return end end
if view.update then s.safe("asset_update",view.update)end
if s.modelScene then s.safe("model_scene_update",s.modelScene.update)end
if not s.paused then s.safe("onFrame",s.callbacks.onFrame,elapsed)end
if s.stopping then return end
s.perf.beforeFrame();stage("inputMs",s.input.poll)
if not s.paused then
s.accumulator=s.accumulator+math.min(elapsed,.25)*s.speed
if elapsed>.25 then s.perf.increment("clampedSimulationMs",(elapsed-.25)*1000)end
local steps=0
while s.accumulator>=s.fixed and steps<5 and not s.stopping and not s.paused do
s.accumulator=s.accumulator-s.fixed;steps=steps+1;fixedStep()
end
if s.stopping then return end
if s.accumulator>=s.fixed then
local dropped=math.floor(s.accumulator/s.fixed)*s.fixed
s.accumulator=s.accumulator-dropped;s.perf.increment("droppedSimulationMs",dropped*1000)
end
if s.world then stage("renderMs",view.render,s.world,E.util.clamp(s.accumulator/s.fixed,0,1))end
if s.effects then stage("effectsRenderMs",s.effects.render,E.util.clamp(s.accumulator/s.fixed,0,1))end
end
if s.scene3d then
if not s.paused and s.scene3d.particles then s.scene3d.particles.observeFrame(elapsed*1000)end
stage("scene3DRenderMs",s.scene3d.render,s.paused and 1 or E.util.clamp(s.accumulator/s.fixed,0,1))
end
if s.sound then s.sound.update()end
if s.music then
local audioOK,audioError=pcall(s.music.update)
if not audioOK then s.perf.note("music.error",{reason=tostring(audioError)});pcall(s.music.stop,"backend_error")end
end
if now>=s.nextHUD then
s.nextHUD=now+.3
local p=s.perf.phase
local mode=s.input.mode=="capture"and"键盘接管"or"按键只读/透传"
view.info((s.paused and"已暂停"or"运行中").." | "..mode.." | 实体 "..(s.world and#s.world.list or 0).." | Music "..(s.music and s.music.backend or"silent"))
if content.presentation~="game"then view.status(p and(p.name..(p.measuring and" 采样 "or" 预热 ")..string.format("%.1fs",now-(p.measureStart or p.start)))or"空闲：选择一项测试；自动基准包含预热，导出日志会暂停。")end
end
s.perf.afterFrame(elapsed,host.profileMS()-frameStart,s.stats)
if s.perf.completed~=s.lastLoggedCompletion then
s.lastLoggedCompletion=s.perf.completed
if s.perf.completed>0 then s.autoSaveLog()end
end
end
view.frame:SetScript("OnUpdate",function(_,elapsed)s.safe("frame",s.frame,elapsed)end)
return s
end
end
end)();install(E,G)end
G.TRP3_ItemGame=E
end
local gameModules={}
gameModules["fireworks"]=(function()
local F={}
function F.new(ctx,scene,getOrder)
local M,fx=ctx.scene3d.math,scene.particles
local self={};local queue,time,serial,rewards={},0,0,0
local function schedule(delay,fn)queue[#queue+1]={at=time+delay,fn=fn}end
local function launch(kind,index)
serial=serial+1;local seed=serial*7919
local camera=scene.getCamera();local toward=M.unit(M.sub(camera.position,camera.target))
local right=M.unit(M.cross(M.vec(0,1,0),toward))
local start=M.add(camera.target,M.add(M.mul(right,(index%2==0 and-2.15 or 2.15)*1.25),M.mul(toward,serial%3==0 and-.5 or 1.6)))
start.y=-1.35
if kind=="fountain"then fx.start(kind,{position=start,seed=seed});return end
local flight=.65;local rise=M.vec(0,3.5,0);local acceleration=M.vec(0,-2,0)
fx.start("rocket_trail",{position=start,emitterVelocity=rise,emitterAcceleration=acceleration,duration=flight,seed=seed})
local center=M.add(start,M.add(M.mul(rise,flight),M.mul(acceleration,.5*flight*flight)))
schedule(flight,function()
fx.burst(kind,{position=center,seed=seed+1});fx.burst("flash",{position=center,seed=seed+2})
if kind=="crackle"then for i=1,7 do
local theta=i*2*math.pi/7;local p=M.add(center,M.vec(math.cos(theta)*.65,math.sin(theta)*.65,(i%3-1)*.5))
schedule(.16+i*.065,function()fx.burst("crackle",{position=p,countScale=.6,seed=seed+i*17})end)
end end
end)
end
function self.stop()
queue={};fx.clear();fx.setRenderPolicy({adaptive=true,minPixels=.5,maxScreenArea=4})
end
function self.celebrate(reason)
self.stop();fx.resetStats();rewards=rewards+1
for i,kind in ipairs({"peony","ring","willow","fountain","crackle"})do
schedule((i-1)*.55,function()launch(kind,i)end)
end
ctx.perf.note("fireworks.reward",{reason=reason,sequence=rewards,order=getOrder()})
end
function self.update(dt)
time=time+dt;local ready={}
for i=#queue,1,-1 do if queue[i].at<=time then ready[#ready+1]=table.remove(queue,i)end end
for i=#ready,1,-1 do ready[i].fn()end
end
self.stop();return self
end
return F
end)()
gameModules["geometry"]=(function()
local A={}
A.colors={U={.90,.92,.84,1},D={1,.73,.14,1},R={.86,.17,.15,1},L={1,.39,.08,1},F={.12,.72,.43,1},B={.13,.43,.94,1}}
A.names={U="月石 · 白",D="圣光 · 金",R="烈焰 · 红",L="琥珀 · 橙",F="翡翠 · 绿",B="寒霜 · 蓝"}
A.faceTextures={U="crystal",D="moon",R="trident",L="shell",F="wave",B="whirlpool"}
local faceAxes={R={{0,0,-1},{0,1,0}},L={{0,0,1},{0,1,0}},U={{1,0,0},{0,0,-1}},D={{1,0,0},{0,0,1}},F={{1,0,0},{0,1,0}},B={{-1,0,0},{0,1,0}}}
function A.registerSkin(scene,pixels)
for _,face in ipairs(pixels.faces)do if not scene.pixelTextures[face.id]then
assert(scene.definePixelTexture(face.id,{width=pixels.width,height=pixels.height,codec=pixels.codec,palette=pixels.palette,data=face.data}))
end end
end
function A.mesh(c,api,puzzle,skin,n)
local M=api.math;local mesh=api.boxMesh(.93,{.065,.073,.082,1});local bindings={}
if skin=="tidal"then
for i,face in ipairs({"B","F","L","R","U","D"})do mesh.faces[i].surfaceGroup=face end
end
local function quad(normal,u,v,depth,cx,cy,rx,ry,color,tag)
local start=#mesh.vertices
for _,corner in ipairs({{-1,-1},{1,-1},{1,1},{-1,1}})do
mesh.vertices[#mesh.vertices+1]=M.add(M.mul(normal,depth),M.add(M.mul(u,cx+corner[1]*rx),M.mul(v,cy+corner[2]*ry)))
end
mesh.faces[#mesh.faces+1]={start+1,start+2,start+3,start+4,color=color,tag=tag}
if skin=="tidal"then mesh.faces[#mesh.faces].surfaceGroup=tag end
return#mesh.faces
end
for _,face in ipairs({"R","L","U","D","F","B"})do if c.stickers[face]then
local normal=puzzle.normals[face];local uv=faceAxes[face]
local u,v=M.vec(unpack(uv[1])),M.vec(unpack(uv[2]))
if skin=="tidal"then
quad(normal,u,v,.467,0,0,.435,.435,A.colors[face],face)
local at=quad(normal,u,v,.469,0,0,.414,.414,{1,1,1,1},face)
local col=(M.dot(c.home,u)+n-1)/2;local row=(n-1-M.dot(c.home,v))/2
local l,r,t,b=col/n,(col+1)/n,row/n,(row+1)/n
mesh.faces[at].uv={{u=l,v=b},{u=r,v=b},{u=r,v=t},{u=l,v=t}}
bindings[at]=A.faceTextures[face]
else
quad(normal,u,v,.467,0,0,.423,.423,{.48,.35,.16,1},face)
quad(normal,u,v,.469,0,0,.381,.381,A.colors[face],face)
local color=A.colors[face];local shine={math.min(1,color[1]*.55+.45),math.min(1,color[2]*.55+.45),math.min(1,color[3]*.55+.45),1}
quad(normal,u,v,.471,0,.335,.325,.018,shine,face)
end
end end
return mesh,bindings
end
return A
end)()
gameModules["pixel_art"]=(function()
return{width=24,height=24,codec="rle4",palette={"081A28","103449","185466","247C86","50BFB7","A8EFDA","B38E45","66512E","E9D69B","327A92","D9FFF0","244654"},faces={
{id="wave",name="潮涌",data="OZZZZZXOWSeS5D76D6SeSOWSGS4C5DRC5D4SGSOWU6P75P6UOW74O775O74OW7O777O7OW6O74EKC7O6OW5O7NNL5O5OW5O6MFDM4O5OW4O6MFFL5O4OW4O5ME7DM4O4OW4O5LE6CKDLG4O4OW4O4LEG6NL5O4OW4O4LEG6CLD6O4OW4O4FCG74C5e5O4OW5ODaDG775O5OW5O4DaDH77O5OW6ODaFJG4CO6OW7ODaFFD7OW74EbFF7OWSeS6P5db6SeSOWSGS4C5DRC5D4SGSOWU5D76D6URRRRRRO"},
{id="shell",name="海贝",data="OZZZZZXOWSeS5D76D6SeSOWSGS4C5DRC5D4SGSOWU6P75P6UOW74O775O74OW7O75O74O7OW6O74WSPW7O6OW5O6OSOWSPSXO5O5OW5O5WOSOWSPSXP4O5OW4O6XOSOSPSWOSO5O4OW4O5WSWOSOSOSXSPW4O4OW4O5OWSWSOSOSWOSOX4O4OW4O6OSWOTOSWSOWS5O4OW4O6PSWSWTOSWSW5O4OW4O7PSOVOSW6O4OW5O4C5OWVTW5GO5OW5O4C5PVSP5GO5OW6OC6PUP6G6OW7OC6RO6G7OW74OC5RO5G74OWSeS6P6W5P6SeSOWSGS4C5DRC5D4SGSOWU5D76D6URRRRRRO"},
{id="trident",name="潮汐戟",data="OZZZZZXOWSeS5D76D6SeSOWSGS4C5DRC5D4SGSOWU6P75P6UOW74O74O7O74OW7O75O74O7OW6O75Q74O6OW5O6W6Q6W5O5OW5O5Y4RO4Y4O5OW4O6Y6X5Y5O4OW4O5ZW5X4ZW4O4OW4O7P6X5P6O4OW4O7P6CW5P6O4OW4O7P5CeC5P6O4OW4O7QFCQ6O4OW5O74PEP7O5OW5O5G6PCP6C4O5OW6OG4H6X5D4C6OW7O5G6X5C4O7OW74O4G6X5CO74OWSeS6P75P6SeSOWSGS4C5DRC5D4SGSOWU5D76D6URRRRRRO"},
{id="whirlpool",name="漩涡",data="OZZZZZXOWSeS5D76D6SeSOWSGS4C5DRC5D4SGSOWU6P75P6UOW74O775O74OW7O777O7OW6O74CNE4O6OW5O4G6CKFF4O5OW5OE4CKC75EO5OW4O4D4CKC4EKC5D4O4OW4O4D4CKFDKC7O4OW4O4D4FC6CKC6O4OW4O4CKC4FE4KC6O4OW4O5CK5FD4KC6O4OW4O5CKE4F4KC6O4OW5O5CMCLC4CKC5O5OW5O74CKC6LC4eO5OW6O77F5O6OW7O7FD5O7OW74O6F6O74OWSeS6P75P6SeSOWSGS4C5DRC5D4SGSOWU5D76D6URRRRRRO"},
{id="crystal",name="海晶",data="OZZZZZXOWSeS5D76D6SeSOWSGS4C5DRC5D4SGSOWU6P75P6UOW74O74e7O74OW7O75e74O7OW6O4O7KeC7P6OW5O4WOW6KeC6WOWO5OW5O5O6LeD6O4O5OW4O76LeD75O4OW4O75MeE74O4OW4O75KJD74O4OW4O74Je8I7O4OW4O75IeA74O4OW4O75IeA74O4OW5O75He974O5OW5O5O6He96O4O5OW6OWOW6Ge86WOW6OW7P7Ge87O7OW74O74e7O74OWSeS6P6e5P6SeSOWSGS4C5DRC5D4SGSOWU5D76D6URRRRRRO"},
{id="moon",name="月潮",data="OZZZZZXOWSeS5D76D6SeSOWSGS4C5DRC5D4SGSOWU6P776UOW74O7777OW7O6W7774OW6O5OW7775OW5O5OX77K5O5OW5O5Y776O5OW4O5OY775G4O4OW4O5OY777O4OW4O5OZ776O4OW4O5OZW76e5O4OW4O6OZW774O4OW4O6PZYO74O4OW5O6PZWO74O5OW5O74QNK6O5OW6OK7NN4O6OW7NL75M6OW74O4K74FC7OWSeS5DO6D4P6SeSOWSGS4C5FPC5D4SGSOWU5D76D6URRRRRRO"},
}}
end)()
gameModules["puzzle"]=(function()
local P={MIN_ORDER=2,MAX_ORDER=7,MAX_HISTORY=2000}
local axes={"x","y","z"}
local normals={R={x=1,y=0,z=0},L={x=-1,y=0,z=0},U={x=0,y=1,z=0},D={x=0,y=-1,z=0},F={x=0,y=0,z=1},B={x=0,y=0,z=-1}}
P.normals=normals
local function vector(x,y,z)return{x=x,y=y,z=z}end
local function copy(v)return vector(v.x,v.y,v.z)end
function P.validOrder(n)return type(n)=="number"and n%1==0 and n>=P.MIN_ORDER and n<=P.MAX_ORDER end
function P.validMove(move,n)
return type(move)=="table"and(move.axis=="x"or move.axis=="y"or move.axis=="z")and
type(move.layer)=="number"and move.layer%1==0 and move.layer>=1 and move.layer<=n and(move.dir==1 or move.dir==-1)
end
function P.rotate(v,axis,dir)
if axis=="x"then return vector(v.x,-dir*v.z,dir*v.y)
elseif axis=="y"then return vector(dir*v.z,v.y,-dir*v.x)
else return vector(-dir*v.y,dir*v.x,v.z)end
end
function P.new(n)
assert(P.validOrder(n),"魔方阶数必须为 2–7")
local s={n=n,cubies={}}
for x=1,n do for y=1,n do for z=1,n do
if x==1 or y==1 or z==1 or x==n or y==n or z==n then
local stickers={}
if x==n then stickers.R=true end;if x==1 then stickers.L=true end
if y==n then stickers.U=true end;if y==1 then stickers.D=true end
if z==n then stickers.F=true end;if z==1 then stickers.B=true end
s.cubies[#s.cubies+1]={id=x.."_"..y.."_"..z,position=vector(2*x-n-1,2*y-n-1,2*z-n-1),
home=vector(2*x-n-1,2*y-n-1,2*z-n-1),
basis={vector(1,0,0),vector(0,1,0),vector(0,0,1)},stickers=stickers}
end
end end end
return s
end
function P.inSlice(c,n,axis,layer)return c.position[axis]==2*layer-n-1 end
function P.apply(s,move)
assert(P.validMove(move,s.n),"invalid cube move")
for _,c in ipairs(s.cubies)do if P.inSlice(c,s.n,move.axis,move.layer)then
c.position=P.rotate(c.position,move.axis,move.dir)
for i=1,3 do c.basis[i]=P.rotate(c.basis[i],move.axis,move.dir)end
end end
end
function P.direction(c,v)
return vector(c.basis[1].x*v.x+c.basis[2].x*v.y+c.basis[3].x*v.z,
c.basis[1].y*v.x+c.basis[2].y*v.y+c.basis[3].y*v.z,c.basis[1].z*v.x+c.basis[2].z*v.y+c.basis[3].z*v.z)
end
function P.isSolved(s)
local colors,counts={},{}
for _,c in ipairs(s.cubies)do for color in pairs(c.stickers)do
local normal=P.direction(c,normals[color]);local key=normal.x..":"..normal.y..":"..normal.z
if colors[key]and colors[key]~=color then return false end
colors[key]=color;counts[key]=(counts[key]or 0)+1
end end
local n=0;for key in pairs(colors)do if counts[key]~=s.n*s.n then return false end;n=n+1 end
return n==6
end
function P.inverse(move)return{axis=move.axis,layer=move.layer,dir=-move.dir}end
function P.scramble(n,seed,count)
assert(P.validOrder(n));local rng=math.floor(math.abs(seed or 1))%2147483646+1
local function random(max)rng=(rng*16807)%2147483647;return rng%max+1 end
local out,last={},nil
for i=1,(count or(20+n*6))do
local axis=axes[random(3)]
if axis==last then axis=axes[(axis=="x"and 1 or axis=="y"and 2 or 3)%3+1]end
out[i]={axis=axis,layer=random(n),dir=random(2)==1 and 1 or-1};last=axis
end
return out
end
function P.restore(n,history)
assert(P.validOrder(n)and type(history)=="table"and#history<=P.MAX_HISTORY,"invalid cube save")
local count=0;for key in pairs(history)do assert(type(key)=="number"and key%1==0 and key>=1 and key<=#history,"invalid cube history");count=count+1 end
assert(count==#history,"sparse cube history")
local s=P.new(n);for _,move in ipairs(history)do P.apply(s,move)end;return s
end
function P.euler(c)
local b=c.basis;local y=math.asin(math.max(-1,math.min(1,-b[1].z)))
if math.abs(math.cos(y))>1e-7 then return vector(math.atan2(b[2].z,b[3].z),y,math.atan2(b[1].y,b[1].x))end
return vector(math.atan2(-b[3].y,b[2].y),y,0)
end
return P
end)()
gameModules["ui"]=(function()
local U={}
function U.new(ctx,art)
local surface=ctx.ui.surface();local self={};local layer=20
local colors={ink={.055,.061,.078,1},panel={.10,.115,.145,1},gold={.72,.55,.28,1},muted={.59,.64,.70,1},white={.93,.92,.86,1}}
local function rect(id,x,y,w,h,color,z)surface.draw(id,{kind="rect",x=x,y=y,w=w,h=h,color=color,layer=z or layer})end
local function text(id,value,x,y,w,h,size,color,align,z)
surface.draw(id,{kind="text",text=value,x=x,y=y,w=w,h=h,size=size or 14,color=color or colors.white,align=align or"LEFT",layer=z or layer})
end
local function button(id,value,x,y,w,h,fn,enabled,selected,z)
surface.draw(id,{kind="button",text=value,x=x,y=y,w=w,h=h,size=14,
color=selected and{.34,.27,.13,1}or colors.panel,onClick=fn,enabled=enabled,layer=z or layer})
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
button("pause",s.paused and"继续"or"暂停",818,22,110,32,actions.pause,true,s.paused)
text("order-label","阶数",29,83,48,26,13,colors.muted)
for n=2,7 do button("order"..n,n.." 阶",84+(n-2)*75,80,66,32,function()actions.order(n)end,not s.busy,n==s.n)end
button("skin",s.skin=="tidal"and"皮肤：海潮"or"皮肤：经典",552,80,120,32,actions.skin,not s.busy and not s.paused,s.skin=="tidal")
text("mode",s.challenge and(s.assisted and"辅助练习"or"计时挑战")or"自由练习",552,118,120,20,12,colors.gold,"RIGHT")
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
button("replay",s.replaying and"停止演示"or"回放复原",821,447,107,32,actions.replay,not s.paused and(s.replaying or not s.busy and s.hasHistory))
button("camera-reset","重置视角",705,491,107,30,actions.camera,true)
button("reset","还原为初始",821,491,107,30,actions.reset,not s.busy)
text("status",s.message,30,540,900,26,14,s.won and{.45,.9,.65,1}or colors.white)
text("hint","右键拖动观察 · 滚轮缩放 · 左键点选 / 拖动转层",30,572,650,20,12,colors.muted)
text("keyboard","J / K 转层  ·  Z 撤销",695,572,235,20,11,colors.muted,"RIGHT")
for i,face in ipairs({"U","D","R","L","F","B"})do
rect("gem"..face,34+(i-1)*104,510,9,9,art.colors[face])
text("gem-name"..face,art.names[face],48+(i-1)*104,504,86,22,10,colors.muted)
end
local best=s.bests[tostring(s.n)]
text("best",best and("本阶最佳  "..time(best.time).." / "..best.moves.." 次")or"六面各归一色，即为复原。",30,118,625,20,12,colors.muted)
if s.paused or s.confirm then
rect("modal-shade",0,0,960,610,{.025,.03,.04,.93},25)
rect("modal-edge",236,191,488,218,colors.gold,25)
rect("modal-body",238,193,484,214,colors.ink,25)
text("modal-title",s.confirm and"开始新的魔方？"or"时间已暂停",266,219,425,34,24,colors.white,"CENTER",25)
text("modal-note",s.confirm and"当前局面将被替换；已取得的最佳成绩保留。"or"继续后再转动。关闭窗口会保存完整局面。",267,267,426,42,14,colors.muted,"CENTER",25)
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
end)()
local gameFactory=(function()
return function(ctx,modules)
local P,art=modules.puzzle,modules.geometry
local M=ctx.scene3d.math
local s={schema=1,n=3,history={},moves=0,elapsed=0,started=false,won=false,challenge=false,assisted=false,bests={},
yaw=.63,pitch=.42,distance=7.8,axis="y",layer=3,skin="tidal",message="海潮皮肤已应用。转动视角，或打乱魔方开始挑战。"}
local saved=ctx.save.data
if next(saved)then
assert(saved.schema==1 and P.validOrder(saved.n),"魔方存档版本或阶数无效；原存档已保留。")
P.restore(saved.n,saved.history)
for _,k in ipairs({"moves","elapsed"})do assert(type(saved[k])=="number"and saved[k]>=0 and saved[k]<1e9,"invalid cube counter")end
assert(saved.moves%1==0 and type(saved.bests)=="table","invalid cube score")
for _,move in ipairs(saved.history)do assert(move.source=="scramble"or move.source=="player","invalid cube history source")end
for key,b in pairs(saved.bests)do
assert(P.validOrder(tonumber(key))and type(b)=="table"and type(b.time)=="number"and b.time>=0 and b.time<1e9 and type(b.moves)=="number"and b.moves>=0 and b.moves%1==0,"invalid cube best score")
end
for _,k in ipairs({"n","history","moves","elapsed","started","won","challenge","assisted","bests"})do s[k]=saved[k]end
for _,k in ipairs({"started","won","challenge","assisted"})do assert(type(s[k])=="boolean","invalid cube session flag")end
for _,k in ipairs({"yaw","pitch","distance"})do if type(saved[k])=="number"and saved[k]==saved[k]and math.abs(saved[k])<1000 then s[k]=saved[k]end end
s.pitch=math.max(-1.35,math.min(1.35,s.pitch));s.distance=math.max(5.4,math.min(12,s.distance))
s.axis=(saved.axis=="x"or saved.axis=="y"or saved.axis=="z")and saved.axis or"y"
s.layer=type(saved.layer)=="number"and saved.layer%1==0 and math.max(1,math.min(s.n,saved.layer))or s.n
assert(saved.skin==nil or saved.skin=="tidal"or saved.skin=="classic","invalid cube skin")
s.skin=saved.skin or"tidal"
s.message="已恢复上次局面；从完整的一步继续。"
end
local puzzle=P.restore(s.n,s.history)
if s.won then assert(P.isSolved(puzzle),"invalid solved cube save")end
local scene,ui,active,gesture,confirmation,fireworks
local byNode,actions={},{}
local nextUI,nextSave=0,10
local function display()
if not ui then return end
s.paused=ctx.session.isPaused();s.busy=active~=nil or s.replaying==true
s.confirm=confirmation~=nil;s.hasHistory=#s.history>0
s.canUndo=#s.history>0 and s.history[#s.history].source=="player"
ui.draw(s,actions)
end
local function message(text)s.message=text;display()end
local function remember()ctx.save.request("cube_move")end
local function camera()
scene.orbit(s.yaw,s.pitch,s.distance,M.vec());display()
end
local function selectSlice()
for id,c in pairs(byNode)do
local bright=P.inSlice(c,s.n,s.axis,s.layer)and 1 or.82
scene.setTint(id,{bright,bright,bright,1})
end
display()
end
local function pose(c)
local cell=3.35/s.n
return{position=M.mul(c.position,cell/2),rotation=P.euler(c),scale=M.vec(cell,cell,cell)}
end
local function rebuild()
scene.clear();byNode={};scene.create("turn",{})
if s.skin=="tidal"then art.registerSkin(scene,modules.pixel_art)end
for _,c in ipairs(puzzle.cubies)do
local spec=pose(c);local bindings
spec.mesh,bindings=art.mesh(c,ctx.scene3d,P,s.skin,s.n);spec.tag=c.id
local id="cubie_"..c.id;scene.create(id,spec);byNode[id]=c
if s.skin=="tidal"then assert(scene.setPixelMaterials(id,bindings),"cube skin exceeds face budget")end
end
selectSlice();camera()
end
local function checkWin()
local solved=P.isSolved(puzzle)
if solved and s.started and not s.replaying then
if not s.won then
s.won=true
if s.challenge and not s.assisted then
local key=tostring(s.n);local best=s.bests[key]
if not best or s.elapsed<best.time then s.bests[key]={time=s.elapsed,moves=s.moves}end
message("六面归一！挑战完成，用时与成绩已保存。")
else message("六面归一！已完成本次练习。")end
fireworks.celebrate("solved")
end
elseif not solved then s.won=false end
end
local function startTurn(move,kind)
if active or ctx.session.isPaused()or confirmation then return false end
if kind=="player"and#s.history>=P.MAX_HISTORY then message("本局已达 2000 步记录上限，请开始新局。");return false end
assert(P.validMove(move,s.n))
if kind=="player"then
if s.won then s.challenge=false;s.started=false;s.won=false;s.elapsed=0;s.moves=0 end
s.started=true
s.message="正在转动 "..string.upper(move.axis).." 轴第 "..move.layer.." 层。"
end
active={move={axis=move.axis,layer=move.layer,dir=move.dir},kind=kind,elapsed=0,duration=kind=="replay"and.085 or.19,ids={}}
for id,c in pairs(byNode)do if P.inSlice(c,s.n,move.axis,move.layer)then
active.ids[#active.ids+1]=id;scene.setParent(id,"turn")
end end
display();return true
end
local function finishTurn()
local turn=active;P.apply(puzzle,turn.move)
scene.setTransform("turn",{rotation=M.vec()})
for _,id in ipairs(turn.ids)do scene.setParent(id,nil);scene.setTransform(id,pose(byNode[id]))end
if turn.kind=="player"then
local move=turn.move;move.source="player";s.history[#s.history+1]=move;s.moves=s.moves+1
else table.remove(s.history);s.assisted=true end
active=nil;selectSlice()
if turn.kind=="replay"then
if#s.history==0 then
s.replaying=false;s.won=P.isSolved(puzzle);s.started=false
message("回放复原完成。演示按本局操作倒序返回，不计挑战成绩。")
if s.won then fireworks.celebrate("replay_solved")end
end
else
if not P.isSolved(puzzle)then s.message=turn.kind=="undo"and"已撤销一步，本局作为辅助练习。"or"继续转动，让六个面各归一色。"end
checkWin()
end
remember();display()
end
local function fresh(n,scramble)
fireworks.stop("new_game")
active=nil;gesture=nil;s.replaying=false;s.n=n;s.history={};s.moves=0;s.elapsed=0;s.started=false;s.won=false
s.challenge=scramble;s.assisted=false;s.axis="y";s.layer=n;puzzle=P.new(n)
if scramble then
local seed=math.floor(ctx.clock.wall()*1000)+n*173+#s.history
for _,move in ipairs(P.scramble(n,seed))do move.source="scramble";s.history[#s.history+1]=move;P.apply(puzzle,move)end
if P.isSolved(puzzle)then local move={axis="x",layer=n,dir=1,source="scramble"};P.apply(puzzle,move);s.history[#s.history+1]=move end
s.message="已打乱。第一次转层开始计时，六面归一完成挑战。"
else s.message="全新 "..n.." 阶魔方。可自由练习，也可打乱后计时挑战。"end
rebuild();remember()
end
local function requestFresh(n,scramble)
if active then return end
if#s.history>0 then confirmation={n=n,scramble=scramble};gesture=nil;display()
else fresh(n,scramble)end
end
actions.order=function(n)if n~=s.n then requestFresh(n,false)end end
actions.skin=function()
if active or s.replaying or ctx.session.isPaused()then return end
s.skin=s.skin=="tidal"and"classic"or"tidal";rebuild();remember()
ctx.perf.note("cube.skin",{skin=s.skin,order=s.n})
message(s.skin=="tidal"and"已切换海潮皮肤；图案随实际方块一起转动。"or"已切换经典六色皮肤。")
end
actions.axis=function(axis)if not active and not s.replaying then s.axis=axis;selectSlice()end end
actions.layer=function(layer)if not active and not s.replaying then s.layer=layer;selectSlice()end end
actions.turn=function(dir)if not s.replaying then startTurn({axis=s.axis,layer=s.layer,dir=dir},"player")end end
actions.scramble=function()requestFresh(s.n,true)end
actions.reset=function()requestFresh(s.n,false)end
actions.confirm=function()local c=confirmation;confirmation=nil;if c then fresh(c.n,c.scramble)end end
actions.cancel=function()confirmation=nil;display()end
actions.undo=function()
if active or s.replaying then return end
local last=s.history[#s.history]
if last and last.source=="player"then s.assisted=true;startTurn(P.inverse(last),"undo");s.message="已使用撤销，本局作为辅助练习。"end
end
actions.replay=function()
if s.replaying then s.replaying=false;message("已停止演示，可以继续操作。");return end
if active or#s.history==0 then return end
s.replaying=true;s.assisted=true
message("正在倒序回放本局操作；可随时停止演示。")
end
actions.camera=function()s.yaw=.63;s.pitch=.42;s.distance=7.8;camera()end
actions.pause=function()
if confirmation then confirmation=nil end
if ctx.session.isPaused()then ctx.session.resume()else ctx.session.pause("cube_pause")end;display()
end
local function selectedPoint(hit)
local c=byNode[hit.id];if not c then return end
local normal=hit.normal;local axis="x"
if math.abs(normal.y)>math.abs(normal.x)then axis="y"end
if math.abs(normal.z)>math.abs(normal[axis])then axis="z"end
s.axis=axis;s.layer=math.floor((c.position[axis]+s.n+1)/2);selectSlice()
end
local function pointer(event)
if confirmation or ctx.session.isPaused()then gesture=nil;return end
if event.phase=="wheel"then s.distance=math.max(5.4,math.min(12,s.distance-event.delta*.45));camera();return end
if event.phase=="cancel"then gesture=nil;return end
if event.phase=="down"then
local hit=scene.pick(event.x,event.y)
gesture={x=event.x,y=event.y,button=event.button,hit=hit,rotated=false}
if event.button=="LeftButton"and hit and not active and not s.replaying then
selectedPoint(hit)
end
elseif event.phase=="move"and gesture then
if event.button=="RightButton"or not gesture.hit then
s.yaw=(s.yaw-(event.dx or 0)*.008)%(2*math.pi);s.pitch=math.max(-1.35,math.min(1.35,s.pitch+(event.dy or 0)*.008));camera()
end
elseif event.phase=="up"and gesture then
local g=gesture;gesture=nil
if event.button~="LeftButton"or not g.hit or active or s.replaying then return end
local dx,dy=event.x-g.x,event.y-g.y
if dx*dx+dy*dy<225 then return end
local c=byNode[g.hit.id];if not c then return end
local best,bestScore=nil,0
for _,axis in ipairs({"x","y","z"})do
if math.abs(g.hit.normal[axis])<.5 then
local tangent=M.cross(axis=="x"and M.vec(1,0,0)or axis=="y"and M.vec(0,1,0)or M.vec(0,0,1),g.hit.point)
local x1,y1=scene.project(g.hit.point);local x2,y2=scene.project(M.add(g.hit.point,M.mul(tangent,.1)))
if x1 and x2 then
local tx,ty=x2-x1,y2-y1;local length=math.sqrt(tx*tx+ty*ty)
if length>1e-6 then
local score=(dx*tx+dy*ty)/length
if math.abs(score)>bestScore then bestScore=math.abs(score);best={axis=axis,layer=math.floor((c.position[axis]+s.n+1)/2),dir=score>=0 and 1 or-1}end
end
end
end
end
if best then s.axis=best.axis;s.layer=best.layer;startTurn(best,"player")end
end
end
return{
onStart=function()
scene=ctx.scene3d.create({viewport={x=20,y=143,w=640,h=355}})
fireworks=modules.fireworks.new(ctx,scene,function()return s.n end)
ui=modules.ui.new(ctx,art);rebuild();scene.onPointer(pointer);ctx.input.acquire();display()
end,
onFixedUpdate=function(dt,input)
fireworks.update(dt)
if s.started and not s.won and not s.replaying then s.elapsed=s.elapsed+dt end
if active then
active.elapsed=active.elapsed+dt
local t=math.min(1,active.elapsed/active.duration);local smooth=t*t*(3-2*t)
local rotation=M.vec();rotation[active.move.axis]=active.move.dir*math.pi/2*smooth
scene.setTransform("turn",{rotation=rotation})
if t>=1 then finishTurn()end
elseif s.replaying then
local last=s.history[#s.history]
if last then startTurn(P.inverse(last),"replay")else s.replaying=false end
end
if not confirmation and not active and not s.replaying then
if input.pressed.turn then actions.turn(1)elseif input.pressed.inverse then actions.turn(-1)elseif input.pressed.undo then actions.undo()end
end
if ctx.clock.now()>=nextSave then nextSave=ctx.clock.now()+10;remember()end
end,
onFrame=function()
if ctx.clock.now()>=nextUI then nextUI=ctx.clock.now()+.1;display()end
end,
onPause=function()gesture=nil;display()end,
onResume=function()display()end,
onCloseRequested=function(reason)
if reason=="escape"then actions.pause();return end
local ok=ctx.save.flush("cube_close")
if ok then ctx.session.stop(reason,{save=false})
else ctx.session.pause("save_failed");message("保存未成功，窗口已保留。请检查道具后再次关闭。")end
end,
onSave=function()
return{schema=1,n=s.n,history=s.history,moves=s.moves,elapsed=s.elapsed,started=s.started,won=s.won,
challenge=s.challenge,assisted=s.assisted,bests=s.bests,yaw=s.yaw,pitch=s.pitch,distance=s.distance,axis=s.axis,layer=s.layer,skin=s.skin}
end,
onStop=function()gesture=nil;active=nil;if fireworks then fireworks.stop("stopped")end end,
}
end
end)()
local function createGame(ctx)return gameFactory(ctx,gameModules)end
E.registerGame("arcane_cube",{apiVersion=1,saveVersion=1,create=createGame})
args.custom.ig_status="ready"
G.TRP3_API.script.runWorkflow(args,"o","wf_open")