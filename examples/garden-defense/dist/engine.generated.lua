local G=args._G
if not G then effect("text",args,"GUI host missing; use the item from your bag.",1);return end
local assert,error=G.assert,G.error
local old=G.TRP3_ItemGame
if old and old.bundleId~="264d96591388a2920b92094b93a83d40552653c0b7d39420b8d52c33c3e7b12d"and old.current then old.current.stop("engine_update")end
local E=old
if not E or E.bundleId~="264d96591388a2920b92094b93a83d40552653c0b7d39420b8d52c33c3e7b12d"then
E={bundleId="264d96591388a2920b92094b93a83d40552653c0b7d39420b8d52c33c3e7b12d",packages={["audio"]=true,["runtime"]=true,["surface"]=true,["world"]=true}}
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
local abs,min,max=math.abs,math.min,math.max
function E.overlap(a,b)return a.x<b.x+b.w and a.x+a.w>b.x and a.y<b.y+b.h and a.y+a.h>b.y end
function E.sweep(a,dx,dy,b)
if E.overlap(a,b)then return 0 end
local entry,exit=0,1
local function axis(p,size,delta,low,extent)
if delta==0 then return p+size>=low and p<=low+extent end
local first,last=(low-p-size)/delta,(low+extent-p)/delta
if first>last then first,last=last,first end
entry=max(entry,first);exit=min(exit,last)
return entry<=exit
end
if axis(a.x,a.w,dx,b.x,b.w)and axis(a.y,a.h,dy,b.y,b.h)and entry>=0 and entry<=1 then return entry end
return nil
end
function E.newWorld(session)
local self={list={},byId={},nextId=0,attackId=0,terrain={},mode="grid",gridDirty=true,grid={},usedCells={},queryStamp=0,queryBuffer={},candidateCount=0,contacts=0}
local data,events,perf=session.content,session.events,session.perf
local function updateBox(e)e.box.x=e.x-e.w/2;e.box.y=e.y;e.box.w=e.w;e.box.h=e.h end
function self.spawn(prefabId,position,overrides)
local def=data.prefabs[prefabId]
if not def then G.error("Unknown prefab: "..tostring(prefabId))end
if#self.list>=(data.limits.maxEntities or 1200)then G.error("entity budget exceeded")end
position=position or{x=0,y=0}
if not E.util.finite(position.x)or not E.util.finite(position.y)or abs(position.x)>100000 or abs(position.y)>100000 then G.error("invalid entity position")end
self.nextId=self.nextId+1
local e={id=self.nextId,prefabId=prefabId,x=position.x,y=position.y,previousX=position.x,previousY=position.y,
w=def.width or 16,h=def.height or 16,vx=def.vx or 0,vy=def.vy or 0,
hp=def.health or 100,maxHP=def.health or 100,role=def.role,faction=def.faction or"neutral",
motion=def.motion or"static",visual=def.visual or{},speed=def.speed or 180,
jumpSpeed=def.jumpSpeed or 330,gravity=def.gravity or 850,facing=1,intent={},box={},
ai=def.ai,ttl=def.ttl,spawnedAt=session.time,projectile=def.projectile==true,
damage=def.damage or 1,allowedActions=def.actions,invulnerability=def.invulnerability or.06,
animation=def.animation,wrap=def.wrap,removed=false,beforeBox={},sweepBox={}}
for _,k in ipairs({"vx","vy","faction","damage","sourceId","ttl"})do if overrides and overrides[k]~=nil then e[k]=overrides[k]end end
updateBox(e);self.list[#self.list+1]=e;self.byId[e.id]=e;self.gridDirty=true
local handle,reason=session.view.attach(e)
if not handle then perf.increment("renderAttachmentFailures");perf.note("capability",{feature="render",prefab=prefabId,reason=reason})end
return e.id
end
function self.despawn(id)
local e=self.byId[id];if not e or e.removed then return false end
e.removed=true;self.byId[id]=nil;self.gridDirty=true;session.view.detach(e);return true
end
function self.cleanup()
local n=1
for i=1,#self.list do local e=self.list[i];if not e.removed then self.list[n]=e;n=n+1 end end
for i=#self.list,n,-1 do self.list[i]=nil end
end
function self.clear()
for i=1,#self.list do self.despawn(self.list[i].id)end
self.list={};self.byId={};self.terrain={};self.grid={};self.usedCells={};self.queryBuffer={};self.gridDirty=true
session.view.setTerrain({})
end
function self.loadLevel(id)
local level=data.levels[id];if not level then G.error("Unknown level: "..tostring(id))end
self.clear();self.levelId=id;self.terrain=E.util.copy(level.terrain or{})
session.view.setTerrain(self.terrain)
for _,spawn in ipairs(level.spawns or{})do self.spawn(spawn.prefab,spawn)end
return true
end
function self.setIntent(id,intent)
local e=self.byId[id];if not e or e.hp<=0 then return false,"entity_unavailable"end
if intent.moveX~=nil then e.intent.moveX=E.util.clamp(tonumber(intent.moveX)or 0,-1,1)end
if intent.jumpPressed then e.intent.jumpPressed=true end
return true
end
function self.requestAction(id,actionId)
local e,def=self.byId[id],data.actions[actionId]
if not e or e.hp<=0 or e.removed then return false,"entity_unavailable"end
if not def then return false,"unknown_action"end
if e.allowedActions then
local allowed=false;for _,a in ipairs(e.allowedActions)do if a==actionId then allowed=true end end
if not allowed then return false,"action_not_allowed"end
end
if e.action then return false,"busy"end
self.attackId=self.attackId+1
e.action={id=self.attackId,def=def,start=session.time,last=session.time,hits={},active=false,box={}}
events.emit("combat.action",{sourceId=id,action=actionId,attackId=self.attackId,tick=session.tick})
return true
end
function self.updateAI()
local player
for i=1,#self.list do local e=self.list[i];if e.role=="player"and e.hp>0 then player=e;break end end
if not player then return end
for i=1,#self.list do
local e=self.list[i]
if e.ai and e.hp>0 and session.time>=(e.nextDecision or 0)then
e.nextDecision=session.time+(e.ai.interval or.2)
local dx=player.x-e.x;e.facing=dx>=0 and 1 or-1
self.setIntent(e.id,{moveX=abs(dx)>(e.ai.range or 48)and e.facing or 0})
if abs(dx)<=(e.ai.range or 48)and abs(player.y-e.y)<70 then self.requestAction(e.id,e.ai.action or"slash")end
perf.increment("aiDecisions")
end
end
end
function self.updateActions(dt)
local count=#self.list
for i=1,count do
local e,a=self.list[i],self.list[i].action
if a then
local age=session.time-a.start;local d=a.def
local activeFrom,activeTo=d.windup or 0,(d.windup or 0)+(d.active or.1)
a.active=age>=activeFrom and a.last-a.start<activeTo
if a.active and d.projectile and not a.fired then
a.fired=true
self.spawn(d.projectile,{x=e.x+e.facing*(e.w/2+12),y=e.y+e.h*.5},
{vx=e.facing*(d.projectileSpeed or 600),faction=e.faction,sourceId=e.id,damage=d.damage or 5})
end
a.finished=age>=activeTo+(d.recovery or.15)
a.last=session.time
end
end
end
function self.move(dt)
for i=1,#self.list do
local e=self.list[i]
e.previousX,e.previousY=e.x,e.y
if e.ttl and session.time-e.spawnedAt>=e.ttl then self.despawn(e.id)
elseif not e.removed then
if e.motion=="dynamic"and e.hp>0 then
local movement=e.intent.moveX or 0
if movement~=0 then e.facing=movement>0 and 1 or-1 end
e.vx=movement*e.speed+(e.knockbackX or 0)
e.knockbackX=(e.knockbackX or 0)*max(0,1-dt*10)
if e.intent.jumpPressed and e.grounded then e.vy=e.jumpSpeed;e.grounded=false end
e.intent.jumpPressed=false;e.vy=e.vy-e.gravity*dt
end
if e.motion~="static"then
local dx,dy=e.vx*dt,e.vy*dt
if e.motion=="dynamic"then
for _,r in ipairs(self.terrain)do
if e.y+e.h>r.y and e.y<r.y+r.h then
if dx>0 and e.x+e.w/2<=r.x and e.x+e.w/2+dx>=r.x then dx=min(dx,r.x-e.x-e.w/2)end
if dx<0 and e.x-e.w/2>=r.x+r.w and e.x-e.w/2+dx<=r.x+r.w then dx=max(dx,r.x+r.w-e.x+e.w/2)end
end
end
e.x=e.x+dx;e.grounded=false
for _,r in ipairs(self.terrain)do
if e.x+e.w/2>r.x and e.x-e.w/2<r.x+r.w then
if dy<=0 and e.y>=r.y+r.h-.001 and e.y+dy<=r.y+r.h then dy=max(dy,r.y+r.h-e.y);e.vy=0;e.grounded=true end
if dy>0 and e.y+e.h<=r.y and e.y+e.h+dy>=r.y then dy=min(dy,r.y-e.y-e.h);e.vy=0 end
end
end
e.y=e.y+dy
else e.x=e.x+dx;e.y=e.y+dy end
if e.wrap then
local width,height=data.viewport.width,data.viewport.height
if e.x<0 or e.x>width then e.x=e.x%width;e.previousX=e.x end
if e.y<25 or e.y>height-e.h then e.y=25+(e.y-25)%(height-e.h-25);e.previousY=e.y end
elseif e.x<-300 or e.x>data.viewport.width+300 or e.y<-300 then self.despawn(e.id)end
end
if e.x~=e.previousX or e.y~=e.previousY then self.gridDirty=true end
updateBox(e)
end
end
end
function self.rebuildGrid()
if not self.gridDirty then return end
self.gridDirty=false
for _,bucket in ipairs(self.usedCells)do bucket.n=0 end
self.usedCells={}
if self.mode=="naive"then return end
for _,e in ipairs(self.list)do
if not e.removed and not e.projectile and e.hp>0 then
local b=e.box
for x=math.floor(b.x/96),math.floor((b.x+b.w)/96)do
for y=math.floor(b.y/96),math.floor((b.y+b.h)/96)do
local key=x..":"..y
local bucket=self.grid[key]
if not bucket then bucket={n=0,values={}};self.grid[key]=bucket end
if bucket.n==0 then self.usedCells[#self.usedCells+1]=bucket end
bucket.n=bucket.n+1;bucket.values[bucket.n]=e
end
end
end
end
end
local function candidates(box)
self.queryStamp=self.queryStamp+1
local out,n=self.queryBuffer,0
local function add(e)
if not e.removed and not e.projectile and e.hp>0 and e.queryStamp~=self.queryStamp then
e.queryStamp=self.queryStamp;n=n+1;out[n]=e
end
end
if self.mode=="naive"then for _,e in ipairs(self.list)do add(e)end
else
for x=math.floor(box.x/96),math.floor((box.x+box.w)/96)do
for y=math.floor(box.y/96),math.floor((box.y+box.h)/96)do
local bucket=self.grid[x..":"..y]
if bucket then for i=1,bucket.n do add(bucket.values[i])end end
end
end
end
for i=#out,n+1,-1 do out[i]=nil end
self.candidateCount=self.candidateCount+n;return out
end
function self.query(box,faction)
self.rebuildGrid();local out={};local before=self.candidateCount
for _,e in ipairs(candidates(box))do if(not faction or e.faction==faction)and E.overlap(box,e.box)then out[#out+1]=e.id end end
perf.increment("queryCandidates",self.candidateCount-before)
return out
end
local function hit(source,target,damage,attackId)
if target.hp<=0 or session.time<(target.invUntil or 0)then return false end
target.hp=max(0,target.hp-damage);target.invUntil=session.time+target.invulnerability
target.knockbackX=((target.x>=source.x)and 1 or-1)*50
self.contacts=self.contacts+1;perf.increment("hits")
events.emit("combat.hit",{sourceId=source.sourceId or source.id,targetId=target.id,attackId=attackId,damage=damage,tick=session.tick})
if target.hp==0 then
target.vx,target.vy,target.action=0,0,nil
events.emit("entity.died",{sourceId=source.sourceId or source.id,targetId=target.id,attackId=attackId,tick=session.tick})
end
return true
end
function self.collide()
self.candidateCount=0;self.rebuildGrid()
for _,e in ipairs(self.list)do
if not e.removed then
if e.projectile then
local dx,dy=e.x-e.previousX,e.y-e.previousY
local before=e.beforeBox;before.x=e.previousX-e.w/2;before.y=e.previousY;before.w=e.w;before.h=e.h
local swept=e.sweepBox;swept.x=min(before.x,e.box.x);swept.y=min(before.y,e.box.y);swept.w=e.w+abs(dx);swept.h=e.h+abs(dy)
local first,earliest
for _,wall in ipairs(self.terrain)do local at=E.sweep(before,dx,dy,wall);if at and(not earliest or at<earliest)then earliest=at;first=nil end end
for _,target in ipairs(candidates(swept))do
if target.faction~=e.faction and target.faction~="neutral"and target.id~=e.sourceId then
local at=E.sweep(before,dx,dy,target.box)
if at and(not earliest or at<earliest)then first,earliest=target,at end
end
end
if earliest then if first then hit(e,first,e.damage,e.id)end;self.despawn(e.id)end
elseif e.action then
local a,d=e.action,e.action.def
if a.active and not d.projectile then
local box=a.box;box.w=d.width or 50;box.h=d.height or 36
box.x=e.x+(e.facing>0 and e.w/2 or-e.w/2-box.w);box.y=e.y+(d.offsetY or 0)
for _,target in ipairs(candidates(box))do
if target.id~=e.id and target.faction~=e.faction and target.faction~="neutral"and not a.hits[target.id]and E.overlap(box,target.box)then
if hit(e,target,d.damage or 10,a.id)then a.hits[target.id]=true end
end
end
end
if a.finished then e.action=nil end
end
end
end
perf.increment("collisionCandidates",self.candidateCount)
end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local pcall=G.pcall
function E.newSound(session)
local host,perf=session.host,session.perf
local self={enabled=true,playing={},last={},nextId=0,count=0,
limit=(session.content.limits or{}).maxSoundVoices or 12,peak=0,volume=1}
local buses=E.util.copy(session.content.soundBuses or{})
local groups,bySound,retryAt={},{},{}
local nextSweep=0
local function state(id,now)
local group=groups[id]
if not group then group={density=0,updated=now,nextAt=0,blockedUntil=0,active=0};groups[id]=group end
return group
end
local function admit(def,now)
local policy=def.group and(session.content.soundGroups or{})[def.group]
if not policy then return true end
local group=state(def.group,now)
group.density=group.density*math.exp(-(now-group.updated)/(policy.window or 1))+1;group.updated=now
if now<group.blockedUntil then return false,nil,nil,"ducked"end
if now<group.nextAt then return false,nil,nil,"interval"end
if group.active>=(policy.maxConcurrent or 1)then return false,nil,nil,"concurrency"end
return true,group,policy
end
function self.play(id,options)
options=options or{};local def=session.content.sounds[id]
if session.stopping then return nil,"stopped"end
if not self.enabled then return nil,"disabled"end
if not def then return nil,"unknown_sound"end
local requested=options.volume or 1
if not E.util.finite(requested)or requested<0 or requested>1 then return nil,"invalid_volume"end
local volume=self.volume*(def.volume or 1)*(def.bus and buses[def.bus]or 1)*requested
if volume==0 then perf.increment("soundVolumeMuted");return nil,"volume_zero"end
perf.increment("soundAttempts")
local now=host.now()
self.update(now)
if now<(retryAt[id]or 0)then perf.increment("soundRetryBackoff");return nil,"retry_backoff"end
if now-(self.last[id]or-100)<(def.cooldown or.08)then perf.increment("soundThrottled");return nil,"throttled"end
local allowed,group,policy,detail=admit(def,now)
if not allowed then
perf.increment("soundGroupMerged");perf.increment("soundGroup_"..detail);return nil,"group_merged",detail
end
if(bySound[id]or 0)>=(def.maxConcurrent or self.limit)then perf.increment("soundTypeBudgetDrops");return nil,"sound_budget"end
local victim,priority
if self.count>=self.limit then
for token,p in pairs(self.playing)do
local voicePriority=p.priority or 0
if not priority or voicePriority<priority or(voicePriority==priority and token<victim)then victim=token;priority=voicePriority end
end
if not victim or(def.priority or 0)<=priority then perf.increment("soundBudgetDrops");return nil,"voice_budget"end
end
perf.increment("soundRequests")
local handle,reason=host.playSound(def,volume)
if not handle then
retryAt[id]=now+.25;perf.increment("soundFailures")
perf.note("sound.failure",{sound=id,reason=reason,group=def.group});return nil,reason
end
if victim then self.stop(victim,60);perf.increment("soundPreemptions")end
self.last[id]=now;retryAt[id]=nil;perf.increment("soundStarted")
if group then group.nextAt=now+(policy.interval or.5)+math.min(policy.maxExtra or.6,group.density*(policy.densityStep or.025))end
for _,id in ipairs(def.duckGroups or{})do
local ducked=state(id,now)
ducked.blockedUntil=math.max(ducked.blockedUntil,now+(def.duckDuration or.8))
for token,voice in pairs(self.playing)do if voice.group==id then self.stop(token,80);perf.increment("soundDuckStops")end end
end
self.nextId=self.nextId+1
self.playing[self.nextId]={handle=handle,soundId=id,bus=def.bus,volume=volume,owner=options.owner,group=def.group,fadeMs=def.fadeMs or 0,
priority=def.priority or 0,expires=now+(def.maxDuration or 5)}
self.count=self.count+1;self.peak=math.max(self.peak,self.count)
bySound[id]=(bySound[id]or 0)+1
if group then group.active=group.active+1 end
return self.nextId
end
function self.stop(token,fadeMs)
local p=self.playing[token];if not p then return end
host.stopSound(p.handle,fadeMs or 0);self.playing[token]=nil;self.count=self.count-1
bySound[p.soundId]=bySound[p.soundId]-1
if p.group and groups[p.group]then groups[p.group].active=groups[p.group].active-1 end
end
function self.stopOwner(owner)
for token,p in pairs(self.playing)do if owner==nil or p.owner==owner then self.stop(token)end end
end
function self.update(now)
now=now or host.now()
if now<nextSweep then return end
nextSweep=now+.02
if self.count==0 then return end
perf.increment("soundSweeps")
for token,p in pairs(self.playing)do
if now>=p.expires then self.stop(token,p.fadeMs);perf.increment("soundTimeoutStops")
elseif host.soundPlaying(p.handle)==false then self.stop(token);perf.increment("soundFinished")end
end
end
function self.stats()
local active={};for id,g in pairs(groups)do if g.active>0 then active[id]=g.active end end
return{soundVoices=self.count,soundVoiceLimit=self.limit,peakSoundVoices=self.peak,soundGroups=active,soundVolume=self.volume,soundBusVolumes=E.util.copy(buses)}
end
function self.capabilities()return{volume=host.soundVolumeSupported and host.soundVolumeSupported()or false,volumeAppliesTo="new_voices"}end
function self.setVolume(volume)
if not E.util.finite(volume)or volume<0 or volume>1 then return false,"invalid_volume"end
self.volume=volume;if volume==0 then self.stopOwner()end;return true
end
function self.getVolume()return self.volume end
function self.setBusVolume(bus,volume)
if not buses[bus]then return false,"unknown_bus"end
if not E.util.finite(volume)or volume<0 or volume>1 then return false,"invalid_volume"end
buses[bus]=volume
if volume==0 then for token,p in pairs(self.playing)do if p.bus==bus then self.stop(token)end end end
return true
end
function self.getBusVolume(bus)return buses[bus]end
function self.setEnabled(enabled)self.enabled=enabled==true;if not self.enabled then self.stopOwner()end end
return self
end
function E.newMusic(session)
local host,perf=session.host,session.perf
local self={enabled=true,backend="silent",state="stopped",generation=0,loop=false,
volume=1,preference="auto",paused=false,playWhilePaused=false}
local failedImports={}
local function changed()
local fn=session.callbacks and session.callbacks.onMusicChanged
if not session.stopping and type(fn)=="function"then
if session.safe then session.safe("onMusicChanged",fn)else pcall(fn)end
end
end
local function state(backend,value)
local different=self.backend~=backend or self.state~=value
self.backend=backend;self.state=value
if different then changed()end
end
local function musicianAvailable()
local m=G.Musician
return m~=nil and m.Song~=nil and type(m.Song.create)=="function"
end
local function preferred(def)
return self.preference~="native"and def and def.musicianCode and musicianAvailable()and"musician"or"native"
end
local function nativeSource(def)
if not def or not def.nativeFileId then return nil end
return{kind="fileID",id=def.nativeFileId,channel=def.channel or"SFX",
volumeSoundKitID=def.volumeSoundKitID,baseVolume=def.baseVolume}
end
function self.capabilities(id)
local def=id and session.content.music[id]or self.definition
local selected=preferred(def)
if not def and self.preference=="auto"and musicianAvailable()then selected="musician"end
if def==self.definition and self.state~="stopped"and self.backend~="silent"then selected=self.backend end
local source=nativeSource(def)
local volumeSupported=selected=="native"and(id==nil or def~=nil)and
host.soundVolumeSupported~=nil and host.soundVolumeSupported(source)or false
return{native=G.PlaySoundFile~=nil,musician=musicianAvailable(),selectedBackend=selected,
preferredBackend=preferred(def),localOnly=true,independentVolume=volumeSupported,
nativeDefaultChannel="SFX",nativePauseMode="restart",
pauseMode=selected=="musician"and"resume"or"restart",
volumeChangeMode=selected=="musician"and"mute_only"or"restart",
seek=self.song~=nil and type(self.song.Seek)=="function"}
end
local function songCall(fn,song,...)
if type(fn)~="function"then return false,"unsupported_song_method"end
local settings=G.Musician_Settings
local previous=type(settings)=="table"and settings.autoAdjustAudioSettings
if type(settings)=="table"then settings.autoAdjustAudioSettings=false end
local ok,result=pcall(fn,song,...)
if type(settings)=="table"then settings.autoAdjustAudioSettings=previous end
return ok and result~=false,result
end
local function clearSong()
local song=self.song
self.song=nil;self.importDeadline=nil;self.needsFirstPlay=false
if song then
if song.CancelImport then songCall(song.CancelImport,song)end
if song.Stop then songCall(song.Stop,song)end
end
end
function self.stop(reason)
self.generation=self.generation+1
if self.handle then host.stopSound(self.handle);self.handle=nil end
clearSong();self.paused=false;self.playWhilePaused=false
self.channel=nil;self.lastError=nil;self.fallbackReason=nil
state("silent","stopped")
end
function self.getBackend()return self.preference end
function self.setBackend(preference)
if preference~="auto"and preference~="native"then return false,"invalid_music_backend"end
if self.preference~=preference then
self.stop("backend_changed");self.preference=preference;failedImports={};changed()
end
return true
end
local function native(def)
self.channel=def and def.channel or"SFX"
local source=nativeSource(def)
local handle,reason,status
if not source then reason="no_fallback_track"
elseif self.channel~="SFX"and self.channel~="Music"then reason="invalid_music_channel"
elseif self.paused then self.lastError=nil;state("native","paused");return true
elseif self.volume==0 then self.lastError=nil;state("native","muted");return true
else
if self.volume==1 then source.volumeSoundKitID=nil;source.baseVolume=nil end
handle,reason,status=host.playSound(source,self.volume)
end
self.lastError=reason
perf.note("music.playback",{trackId=self.trackId,fileID=def and def.nativeFileId,
channel=self.channel,ok=handle~=nil,reason=reason,audio=status,volume=self.volume,
fallbackReason=self.fallbackReason})
if not handle then
state("silent","unavailable");perf.increment("musicFailures");return false,reason
end
self.handle=handle;self.started=host.now();state("native","playing");return true
end
local function fallback(reason,remember)
if remember then failedImports[self.trackId]=reason end
clearSong();self.fallbackReason=reason
perf.note("music.fallback",{trackId=self.trackId,reason=reason})
local ok,why=native(self.definition);changed();return ok,why
end
local function startSong()
if self.paused then state("musician","paused");return true end
if self.volume==0 then state("musician","muted");return true end
local song=self.song
if not song then return fallback("musician_song_missing",true)end
local fn=self.needsFirstPlay and song.Play or song.Resume
local ok,why=songCall(fn,song)
if not ok then
perf.note("music.error",{reason=tostring(why)})
return fallback("musician_play_failed",true)
end
self.needsFirstPlay=false;self.lastError=nil;self.channel=nil
state("musician","playing");return true
end
function self.getVolume()return self.volume end
function self.setVolume(volume)
if not E.util.finite(volume)or volume<0 or volume>1 then return false,"invalid_music_volume"end
if volume==self.volume then return true end
if self.backend~="musician"and self.definition and volume~=0 and volume~=1 and
not self.capabilities().independentVolume then return false,"music_volume_unsupported"end
self.volume=volume
if self.backend=="musician"then
if volume==0 and self.state=="playing"then
if self.song then songCall(self.song.Stop,self.song)end
state("musician","muted")
elseif volume>0 and self.state=="muted"then startSong()end
changed();return true
end
if self.backend=="native"and(self.state=="playing"or self.state=="muted")then
if self.handle then host.stopSound(self.handle);self.handle=nil end
local ok,why=native(self.definition);changed();return ok,why
end
changed();return true
end
function self.play(id,options)
options=options or{}
local def=session.content.music[id]
if not def then return false,"unknown_track"end
if session.stopping then return false,"stopped"end
if not self.enabled then return false,"disabled"end
if options.retry then failedImports[id]=nil end
if self.trackId==id and not options.retry and
(self.state=="playing"or self.state=="loading"or self.state=="paused"or self.state=="muted")then return true end
self.stop("switch");self.trackId=id;self.definition=def;self.loop=options.loop==true
self.playWhilePaused=options.playWhilePaused==true
self.paused=session.paused==true and not self.playWhilePaused
if preferred(def)~="musician"then
if self.preference=="auto"and def.musicianCode then self.fallbackReason="musician_unavailable"end
return native(def)
end
if failedImports[id]then return fallback(failedImports[id],false)end
local m=G.Musician
if m.Song.GetPlayingSongCount then
local ok,count=pcall(m.Song.GetPlayingSongCount)
if not ok or(type(count)=="number"and count>0)then return fallback("musician_busy",false)end
end
if m.Live and m.Live.IsPlaying then
local ok,playing=pcall(m.Live.IsPlaying)
if not ok or playing then return fallback("musician_busy",false)end
end
if m.Sampler and m.Sampler.GetMuted then
local ok,muted=pcall(m.Sampler.GetMuted)
if not ok or muted then return fallback("musician_muted",false)end
end
local settings=G.Musician_Settings
local channels=settings and settings.audioChannels
if type(channels)=="table"and not channels.Master and not channels.SFX and not channels.Dialog then
return fallback("musician_no_channel",false)
end
local ok,song=pcall(m.Song.create)
if not ok or not song or type(song.ImportFromBase64)~="function"or type(song.Play)~="function"or
type(song.Resume)~="function"or type(song.Stop)~="function"or type(song.IsPlaying)~="function"then
return fallback("musician_api_unavailable",true)
end
self.song=song;self.importDeadline=host.now()+30
local generation=self.generation;local started=host.profileMS()
state("musician","loading")
local imported,why=pcall(song.ImportFromBase64,song,def.musicianCode,false,function(success)
if generation~=self.generation or session.stopping or self.song~=song then return end
self.importDeadline=nil
perf.note("music.import",{trackId=id,success=success,milliseconds=host.profileMS()-started,bytes=#def.musicianCode})
if success then self.needsFirstPlay=true;startSong()
else fallback("musician_import_failed",true)end
end)
if not imported and self.song==song then
perf.note("music.error",{reason=tostring(why)});return fallback("musician_import_failed",true)
end
if self.state=="unavailable"then return false,self.lastError end
return true
end
function self.playCode(code)
if type(code)~="string"or#code==0 or#code>150000 then return false,"music_code_size_limit"end
session.content.music.__imported={musicianCode=code}
self.stop("manual_import");return self.play("__imported",{loop=false,retry=true})
end
function self.pause()
self.paused=true
if self.state=="playing"or self.state=="muted"then
if self.song then songCall(self.song.Stop,self.song)
elseif self.handle then host.stopSound(self.handle);self.handle=nil end
state(self.backend,"paused")
end
end
function self.resume()
self.paused=false
if self.state~="paused"or not self.enabled then return end
if self.song then return startSong()else return native(self.definition)end
end
function self.update()
if self.importDeadline and host.now()>=self.importDeadline then fallback("musician_import_timeout",true)end
if self.state~="playing"then return end
local ended=self.handle and host.soundPlaying(self.handle)==false
if self.song then
local ok,playing=pcall(self.song.IsPlaying,self.song)
if not ok then fallback("musician_play_failed",true);return end
ended=not playing
end
if ended then
if self.loop then
if self.song then self.needsFirstPlay=true;startSong()
else self.handle=nil;native(self.definition)end
else self.stop("finished")end
end
end
function self.setEnabled(enabled)
self.enabled=enabled==true
if not self.enabled then self.stop("disabled")end
changed()
end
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
gameModules["sprites"]=(function()
return(function()
local palette={
g={.31,.67,.18,1},G={.55,.86,.27,1},d={.14,.32,.10,1},w={1,.97,.81,1},k={.10,.12,.10,1},
y={1,.77,.18,1},o={.89,.43,.12,1},b={.45,.25,.12,1},B={.74,.47,.23,1},r={.87,.20,.21,1},
c={.26,.72,.88,1},C={.65,.93,1,1},p={.50,.30,.66,1},P={.77,.56,.87,1},s={.57,.64,.44,1},
t={.44,.40,.33,1},a={.67,.70,.65,1},n={.27,.36,.39,1}}
local spriteRows={
pea={"  GGGG      "," GGGGGG     "," GGGkGGGGGG "," GGGwGGGGkG ","  GGGGGGGGG ","   gggg     ","    gg      ","    gg      "," gg gg gg   ","  gggggg    "},
snow={"  CCCC      "," CCCCCC     "," CCCkCCCCCC "," CCCwCCCCkC ","  CCCCCCCCC ","   cccc     ","    cc      ","    cc      "," cc cc cc   ","  cccccc    "},
repeater={" dddGGG     "," dGGGGGG    "," GGGkGGGGGG "," GGGwGGGGkG ","  GGGGGGGGG ","   ggggGGGG ","    ggGGGkG ","    gg GGGG "," gg gg gg   ","  gggggg    "},
sunflower={"   y yy     "," yyoooo yy  "," yowwwwooy  "," yo kwk oy  "," yo wkw oy  "," yyoooo yy  ","   y yy     ","    gg      "," gg gg gg   ","  gggggg    "},
cherry={"    gg gg   ","     ggg    ","    bb bb   ","  rrr   rrr "," rwwrr rwwrr"," rrkrr rrkrr"," rrrrr rrrrr","  rrr   rrr ","            ","            "},
wall={"    BBBB    ","  BBBBBBBB  "," BBBBBBBBBB "," BBwkBBwkBB "," BBBBBBBBBB "," BBBBbbBBBB "," BBBBBBBBBB "," BBbBBBBbBB ","  BBBBBBBB  ","   bbbbbb   "},
mine={"     r      ","     b      ","    BBB     ","  BBBBBBB   "," BBwkBwkBB  "," BBBBBBBBB  ","  bbbbbbb   ","            ","            ","            "},
chomper={"   PPPPP    ","  PPPPPPP   "," PPPwkPPPP  "," PPPPPPPPPP "," PPkwkwkwkw ","  PPkkkkkk  ","   PPPPPP   ","     gg     ","  gg gg gg  ","   gggggg   "},
puff={"            ","            ","    PPPP    ","  PPwwPPPP  "," PPPPPPwwPP "," pppppppppp ","   wwkwkw   ","   wwwwwwww ","    wwwwwwk ","    wwwwww  "},
sunshroom={"            ","    yyyy    ","  yyoo yyyy "," yyyyyyyoyy "," oooooooooo ","   wwwwww   ","   wwkwkw   ","   wwwwww   ","    wwww    ","    wwww    "},
zombie={"   ssss     ","  ssssss    ","  swkswk    ","  ssssss    ","   skww     ","  tttttt    "," sttrttttss "," s ttntt  s ","   nnnn     ","   nn nn    ","  bb  bb    "}
}
local sprites={}
for id,rows in pairs(spriteRows)do
local runs={}
for y,line in ipairs(rows)do
local x=1
while x<=#line do
local key=line:sub(x,x);local last=x
while last<#line and line:sub(last+1,last+1)==key do last=last+1 end
if palette[key]then runs[#runs+1]={x=x-1,y=y-1,w=last-x+1,color=palette[key]}end
x=last+1
end
end
sprites[id]=runs
end
return{palette=palette,sprites=sprites}
end)()
end)()
gameModules["ui"]=(function()
return function(ctx,read,actions,art)
local C,floor,min,max=ctx.content,math.floor,math.min,math.max
local ui,render=ctx.ui.surface()
local palette,sprites=art.palette,art.sprites
local plants={};for _,p in ipairs(C.plants)do plants[p.id]=p end
local book,slot,run,screen,selected,message,saveStatus,flashes,help,confirm
local cellKey,cellX,rowY,rowActive=actions.cellKey,actions.cellX,actions.rowY,actions.rowActive
local unlockCount,createSlot,loadSlot=actions.unlockCount,actions.createSlot,actions.loadSlot
local startLevel,leaveBattle,plantAt=actions.startLevel,actions.leaveBattle,actions.plantAt
local collect,collectAll,persist=actions.collect,actions.collectAll,actions.persist
local selectPlant=actions.selectPlant
local colors={wood={.26,.16,.09,1},woodLight={.42,.27,.14,1},cream={.96,.88,.64,1},ink={.15,.20,.12,1},
leaf={.22,.40,.16,1},button={.26,.43,.18,1},gold={.89,.63,.19,1},muted={.57,.65,.47,1},red={.62,.24,.19,1}}
local function R(id,x,y,w,h,color,z)ui.draw(id,{x=x,y=y,w=w,h=h,color=color,layer=z or 0})end
local function T(id,text,x,y,w,h,size,color,z,align)
ui.draw(id,{kind="text",text=text,x=x,y=y,w=w,h=h,size=size or 14,color=color or colors.cream,layer=z or 3,align=align})
end
local function B(id,text,x,y,w,h,fn,color,z,enabled,size)
ui.draw(id,{kind="button",text=text,x=x,y=y,w=w,h=h,onClick=function(mouse)fn(mouse);if render then render()end end,
color=color or colors.button,layer=z or 8,enabled=enabled,size=size or 15})
end
local function sprite(id,kind,x,y,scale,z)
for i,p in ipairs(sprites[kind]or sprites.pea)do R(id.."/"..i,x+p.x*scale,y+p.y*scale,p.w*scale,scale,p.color,z or 4)end
end
local function gardenBackdrop(night)
R("background",0,0,960,600,night and{.08,.13,.19,1}or{.15,.25,.12,1})
R("topwood",0,0,960,60,colors.wood)
R("toptrim",0,57,960,3,colors.gold)
R("bottomwood",0,552,960,48,colors.wood)
R("path",78,155,48,360,night and{.28,.30,.33,1}or{.50,.48,.37,1})
R("road",890,155,70,360,night and{.21,.23,.27,1}or{.39,.40,.34,1})
for row=1,5 do
R("paver"..row,82,rowY(row)+8,38,58,night and{.33,.35,.38,1}or{.60,.56,.43,1})
for col=1,9 do
local c=night and((row+col)%2==0 and{.17,.29,.29,1}or{.19,.32,.29,1})or((row+col)%2==0 and{.35,.52,.19,1}or{.40,.57,.22,1})
R("tile"..row.."_"..col,130+(col-1)*84,rowY(row),82,66,c)
end
end
for n=1,22 do R("fence"..n,125+n*34,147,7,15,night and{.36,.35,.30,1}or{.77,.70,.48,1})end
R("fencebar",130,151,756,4,colors.woodLight)
R("porch",0,210,74,270,colors.woodLight);R("door",12,254,53,163,colors.wood)
T("house","家\n\n门",20,276,40,100,20)
R("knob",54,333,5,5,colors.gold,2)
end
local function footer()
T("saveStatus",saveStatus,18,565,225,20,12,colors.muted,3,"LEFT")
T("message",message,18,518,924,27,14,colors.cream,3,"LEFT")
end
local function drawProfiles()
gardenBackdrop(false)
T("heading","艾泽拉斯庭院",28,10,450,38,28,colors.cream,3,"LEFT")
T("tagline","十个清晨与夜晚 · 一座属于你的花园",36,80,880,34,21)
sprite("welcomepea","pea",85,320,9,4);sprite("welcomesun","sunflower",760,314,9,4)
R("profilesPanel",230,130,500,370,colors.wood,10)
T("profilesTitle","选择存档",253,143,450,40,24,nil,11)
for i=1,3 do
local value=book.slots[tostring(i)];local y=202+(i-1)*92
if value then
local details=value.name.."  ·  "..value.cleared.." / 10 关  ·  "..value.coins.." 金币"
T("slotText"..i,details,254,y,445,26,16,nil,11,"LEFT")
B("load"..i,value.run and"读档 · 第 "..value.run.level.." 关"or"读档 · 庭院地图",254,y+31,318,36,function()loadSlot(i)end,nil,12)
B("delete"..i,"删档",584,y+31,114,36,function()actions.requestDelete(i)end,colors.red,12)
else
B("create"..i,"＋  建档 · 花园 "..i,254,y+12,444,53,function()createSlot(i)end,nil,12)
end
end
T("profilesNote","三个独立存档 · 建档、战局、通关均保存在本道具",235,565,690,22,14)
end
local function drawMap()
gardenBackdrop(false)
T("heading",slot.name.." / 庭院地图",24,12,470,34,24,nil,3,"LEFT")
T("coins",slot.coins.." 金币  ·  已守住 "..slot.cleared.." / 10 关",537,14,400,30,17)
T("mapTitle","从一颗豌豆，到整座花园。",120,84,740,38,26)
R("mapBoard",150,167,710,331,{.21,.32,.15,1},10)
for i=1,10 do
local col=(i-1)%5;local row=floor((i-1)/5);local x=170+col*137;local y=190+row*150
local unlocked=i<=min(10,slot.cleared+1)
R("mapline"..i,x+15,y+37,130,6,unlocked and colors.gold or colors.leaf,10)
B("level"..i,tostring(i)..(i<=slot.cleared and"  ✓"or""),x+30,y,68,50,function()actions.chooseLevel(i)end,unlocked and colors.button or colors.wood,12,unlocked,22)
T("levelName"..i,C.campaign[i].title,x,y+57,126,22,15,nil,11)
T("unlock"..i,C.plants[i].name,x,y+85,126,22,13,unlocked and colors.gold or colors.muted,11)
end
B("profiles","存档管理",692,560,116,32,actions.openProfiles)
B("continue",run and"继续战局"or"开始第一关",822,560,126,32,actions.continueBattle)
end
local function drawBattle()
local def=C.campaign[run.level];gardenBackdrop(def.theme=="night")
T("heading",string.format("%02d",run.level).."  "..def.title,24,8,320,36,23,nil,3,"LEFT")
T("sunTotal","阳光  "..run.sun,371,10,175,34,24,colors.gold)
local waveText=run.wave==0 and("准备  "..math.ceil(max(0,run.nextWave-run.time)).." 秒")or("波次 "..run.wave.." / "..#def.waves.."    场上 "..#run.zombies)
T("wave",waveText,594,14,337,26,17)
for i,p in ipairs(C.plants)do
local x=12+(i-1)*94;local unlocked=i<=unlockCount();local cooldown=run.cooldowns[p.id]or 0
R("seedborder"..i,x,69,90,72,selected==p.id and colors.gold or colors.wood,2)
R("seedpaper"..i,x+3,72,84,66,unlocked and{.66,.65,.40,1}or{.29,.33,.23,1},2)
if unlocked then sprite("seedart"..i,p.id,x+4,74,3,4)end
T("seedcost"..i,unlocked and tostring(p.cost)or(i.."关"),x+43,78,43,22,16,colors.ink,5)
T("seedname"..i,p.name,x+2,116,86,19,12,unlocked and colors.ink or colors.muted,5)
if cooldown>0 then T("seedcool"..i,math.ceil(cooldown).."s",x+41,97,46,19,13,colors.red,5)end
B("seed"..i,"",x,69,90,72,function()selectPlant(p.id)end,{0,0,0,0},8)
end
for row=1,5 do
if rowActive(run.level,row)then
local mower=run.mowers[row]
if mower>=0 then
local x=mower==0 and 95 or mower
R("mowerbody"..row,x-15,rowY(row)+35,31,18,colors.red,5)
R("mowerwheels"..row,x-18,rowY(row)+51,37,6,colors.ink,5)
R("mowerhandle"..row,x-18,rowY(row)+19,4,20,colors.cream,5)
end
for col=1,9 do
local key=cellKey(row,col);local p=run.plants[key];local x=cellX(col)
B("cell"..key,"",x-42,rowY(row),82,66,function(mouse)plantAt(row,col,mouse)end,{0,0,0,0},7)
if p then
sprite("plant"..key,p.kind,x-26,rowY(row)+12,4,4)
if p.hp<plants[p.kind].hp then
R("hpbase"..key,x-25,rowY(row)+60,50,3,colors.wood,5)
R("hp"..key,x-25,rowY(row)+60,50*p.hp/plants[p.kind].hp,3,colors.gold,5)
end
if p.kind=="mine"and p.age<12 then T("pstate"..key,math.ceil(12-p.age).."s",x-23,rowY(row)+38,46,22,13,nil,5)
elseif p.kind=="chomper"and p.timer>0 then T("pstate"..key,math.ceil(p.timer).."s",x-23,rowY(row)+38,46,22,13,nil,5)
elseif(p.kind=="puff"or p.kind=="sunshroom")and def.theme~="night"then T("pstate"..key,"Z z",x-23,rowY(row)+10,46,22,15,nil,5)
elseif p.kind=="sunshroom"and p.age>=90 then T("pstate"..key,"＋",x+15,rowY(row)+13,20,20,15,colors.gold,5)end
end
end
else
R("inactive"..row,130,rowY(row),756,66,{.18,.24,.15,.88},6)
T("inactiveText"..row,"草坪养护中",135,rowY(row)+21,745,24,17,colors.muted,6)
end
end
for i,z in ipairs(run.zombies)do
local x=z.x-24;local y=rowY(z.row)+6+math.sin(run.time*4+i)*2
sprite("zombie"..i,"zombie",x,y,4,5)
if z.kind=="cone"and z.hp>200 then
R("zacc1"..i,x+13,y-9,17,11,{1,.49,.13,1},6);R("zacc2"..i,x+8,y-1,27,5,colors.cream,6)
elseif z.kind=="bucket"and z.hp>200 then
R("zacc1"..i,x+8,y-8,28,17,{.60,.65,.65,1},6);R("zacc2"..i,x+5,y+6,33,4,{.82,.85,.81,1},6)
elseif z.kind=="pole"and not z.jumped then
R("zacc1"..i,x-14,y+26,70,4,colors.woodLight,6)
elseif z.kind=="paper"and z.hp>180 then
R("zacc1"..i,x-5,y+23,25,22,colors.cream,6);R("zacc2"..i,x-2,y+28,18,3,colors.woodLight,6)
elseif z.kind=="flag"then
R("zacc1"..i,x-6,y-13,3,55,colors.woodLight,6);R("zacc2"..i,x-29,y-13,24,19,colors.red,6)
end
if z.hp<C.enemies[z.kind].hp then R("zhp"..i,x+4,y+49,38*z.hp/C.enemies[z.kind].hp,3,z.slow>0 and palette.c or colors.red,6)end
if z.slow>0 then T("zslow"..i,"冰",x+27,y-7,22,20,12,palette.C,6)end
end
for i,b in ipairs(run.bullets)do
R("bullet"..i,b.x-4,rowY(b.row)+28,b.spore and 12 or 8,b.spore and 6 or 8,b.ice and palette.C or(b.spore and palette.P or palette.G),6)
end
for i,s in ipairs(run.suns)do
B("sun"..i,"＋"..s.value,s.x-20,s.y-10,43,33,function()collect(i)end,{.90,.64,.08,s.ttl<3 and.6 or 1},9,true,15)
end
for i,f in ipairs(flashes)do
R("flash"..i,max(125,f.x-f.radius),rowY(max(1,f.row-f.rows)),min(f.radius*2,756),68*(1+2*f.rows),{1,.69,.20,f.ttl},6)
end
B("shovel",selected=="shovel"and"铲子 ✓"or"铲子",258,560,82,32,actions.toggleShovel,selected=="shovel"and colors.gold or colors.button)
B("collectAll","收阳",350,560,76,32,collectAll)
B("pause","暂停",436,560,76,32,function()ctx.session.pause("user")end)
B("map","地图",522,560,76,32,leaveBattle)
B("sound",book.sound and"音效 开"or"音效 关",608,560,94,32,actions.toggleSound)
B("help","玩法",712,560,76,32,actions.showHelp)
B("save","保存",798,560,76,32,function()persist("manual")end)
B("profiles","存档",884,560,65,32,actions.openProfiles)
end
local function modal(title)
B("shield","",0,0,960,600,function()end,{.03,.06,.03,.75},20)
R("modalborder",222,173,516,256,colors.gold,21)
R("modalpanel",226,177,508,248,colors.wood,21)
T("modalTitle",title,244,192,472,42,27,nil,22)
end
render=function()
local state=read()
book,slot,run,screen,selected=state.book,state.slot,state.run,state.screen,state.selected
message,saveStatus,flashes,help,confirm=state.message,state.saveStatus,state.flashes,state.help,state.confirm
ui.begin()
if screen=="profiles"then drawProfiles()elseif screen=="map"then drawMap()else drawBattle()end
footer()
if screen=="battle"and run.status~="playing"then
modal(run.status=="won"and(run.level==10 and"庭院守护者"or"守住了！")or"僵尸进屋了")
local result=run.status=="won"and(run.level<10 and("下一关解锁："..C.plants[run.level+1].name)or"十关全部完成 · 十种植物已收集")or"这次的阵型没守住。换个布局再试一次。"
T("result",result,250,250,460,32,18,nil,22)
T("resultKills","击退 "..run.kills.." 个敌人  ·  用时 "..floor(run.time).." 秒",250,291,460,30,16,nil,22)
B("resultMap","返回地图",274,349,190,42,leaveBattle,nil,23)
B("resultNext",run.status=="won"and run.level<10 and"下一关"or"重玩本关",496,349,190,42,function()startLevel(run.status=="won"and min(10,run.level+1)or run.level)end,nil,23)
elseif help then
modal("草坪守卫指南")
T("helpBody","选种子 → 点草坪种植；点击阳光收集。\n铲子不返还阳光。每路有一台一次性割草机。\n撑杆跳过首株植物；读报破损后加速。\n夜间没有天降阳光，蘑菇白天会睡觉。\n战局自动保存。重开后读档可继续。",249,239,463,119,16,nil,22)
B("helpBack","明白，继续守卫",320,372,320,35,actions.hideHelp,nil,23)
elseif screen=="battle"and ctx.session.isPaused()then
modal("庭院已暂停")
T("pausedNote","阳光、敌人和种子冷却都已停止。\n"..saveStatus,254,257,452,58,18,nil,22)
B("resume","继续游戏",276,354,190,43,function()ctx.session.resume()end,nil,23)
B("pauseMap","保存并返回地图",495,354,190,43,leaveBattle,nil,23)
end
if confirm then
modal(confirm.kind=="delete"and"删除这份花园存档？"or"重新开始一个关卡？")
T("confirmNote",confirm.kind=="delete"and"该槽的关卡、金币和进行中的战局将被删除。\n其他存档不受影响。"or"当前战局会被替换。已通关进度和金币保留。",246,251,468,63,17,nil,22)
B("confirmYes","确认",277,353,190,42,actions.acceptConfirm,colors.red,24)
B("confirmNo","取消",495,353,190,42,actions.cancelConfirm,nil,24)
end
ui.finish()
end
return render
end
end)()
local gameFactory=(function()
return function(ctx,modules)
local C,floor,min,max,abs=ctx.content,math.floor,math.min,math.max,math.abs
local plants,plantIndex={},{}
for i,p in ipairs(C.plants)do plants[p.id]=p;plantIndex[p.id]=i end
local function copy(v)
if type(v)~="table"then return v end
local out={};for k,value in pairs(v)do out[k]=copy(value)end;return out
end
local function number(v,lo,hi,integer)
return type(v)=="number"and v==v and v>=lo and v<=hi and(not integer or v==floor(v))
end
local function check(ok)if not ok then error("庭院存档格式无效，原存档已保留。")end end
local function array(t,limit)
check(type(t)=="table"and#t<=limit)
local n=0;for k in pairs(t)do check(number(k,1,#t,true));n=n+1 end;check(n==#t)
end
local function rowActive(level,row)
for _,r in ipairs(C.campaign[level].rows)do if r==row then return true end end
return false
end
local function cellKey(row,col)return tostring((row-1)*9+col)end
local function cellX(col)return 130+(col-.5)*84 end
local function rowY(row)return 164+(row-1)*68 end
local function validateRun(r,cleared)
check(type(r)=="table"and number(r.level,1,min(10,cleared+1),true))
check(r.status=="playing"or r.status=="won"or r.status=="lost")
for _,key in ipairs({"time","nextSky","waveTime","nextWave","spawnClock"})do check(number(r[key],0,1e7))end
check(number(r.sun,0,9990,true)and number(r.wave,0,#C.campaign[r.level].waves,true))
check(number(r.spawnIndex,1,100,true)and number(r.rng,1,2147483646,true)and number(r.kills,0,10000,true))
check(type(r.plants)=="table"and type(r.cooldowns)=="table")
for k,p in pairs(r.plants)do
check(type(p)=="table"and plants[p.kind]and plantIndex[p.kind]<=min(10,cleared+1))
check(number(p.row,1,5,true)and rowActive(r.level,p.row)and number(p.col,1,9,true)and k==cellKey(p.row,p.col))
check(number(p.hp,.001,plants[p.kind].hp)and number(p.age,0,1e7)and number(p.timer,0,100))
end
for id,v in pairs(r.cooldowns)do check(plants[id]and number(v,0,100))end
array(r.zombies,48);array(r.bullets,160);array(r.suns,60);array(r.mowers,5);check(#r.mowers==5)
for _,z in ipairs(r.zombies)do
check(type(z)=="table"and C.enemies[z.kind]and number(z.hp,.001,C.enemies[z.kind].hp))
check(number(z.row,1,5,true)and rowActive(r.level,z.row)and number(z.x,0,1000)and number(z.slow,0,6)and type(z.jumped)=="boolean")
end
for _,b in ipairs(r.bullets)do
check(type(b)=="table"and number(b.row,1,5,true)and number(b.x,0,1100)and number(b.remaining,0,1100))
check(number(b.damage,1,100)and type(b.ice)=="boolean"and type(b.spore)=="boolean")
end
for _,s in ipairs(r.suns)do
check(type(s)=="table"and number(s.x,100,940)and number(s.y,140,520)and number(s.ttl,0,20))
check(s.value==15 or s.value==25)
end
for _,m in ipairs(r.mowers)do check(number(m,-1,1000))end
end
local book=copy(ctx.save.data)
if next(book)==nil then book={format=1,slots={},active=0,sound=true}end
check(book.format==1 and type(book.slots)=="table"and number(book.active,0,3,true)and type(book.sound)=="boolean")
for key,slot in pairs(book.slots)do
check(key=="1"or key=="2"or key=="3")
check(type(slot)=="table"and type(slot.name)=="string"and#slot.name<=60)
check(number(slot.cleared,0,10,true)and number(slot.coins,0,1000000,true))
if slot.run then validateRun(slot.run,slot.cleared)end
end
local screen,selected,message,saveStatus="profiles","pea","","存档保存在本道具"
local slot,run,render,confirm,help,dirty,saveTimer,drawTimer
saveTimer,drawTimer=0,0
local flashes={}
local function say(text)message=text end
local function sound(id)if book.sound then ctx.sound.play(id)end end
local function persist(reason)
local ok,why=ctx.save.flush(reason)
if ok then dirty=false;saveTimer=0;saveStatus="已自动保存"
else dirty=true;saveTimer=0;saveStatus="保存失败，请勿关闭道具";ctx.ui.notify("存档未写入："..tostring(why))end
return ok
end
local function changed()dirty=true end
local function random(n)
run.rng=(run.rng*16807)%2147483647
return(run.rng%n)+1
end
local function unlockCount()return slot and min(10,slot.cleared+1)or 1 end
local function addSun(x,y,value)
if#run.suns>=60 then return end
run.suns[#run.suns+1]={x=x,y=y,value=value,ttl=16}
end
local function collect(index)
if screen~="battle"or not run or run.status~="playing"or ctx.session.isPaused()then return end
local s=run.suns[index];if not s then return end
run.sun=min(9990,run.sun+s.value);table.remove(run.suns,index);sound("sun");changed()
end
local function collectAll()
if not run then return end
for i=#run.suns,1,-1 do collect(i)end
end
local function createSlot(index)
local key=tostring(index);if book.slots[key]then return end
local previous=book.active
local value={name="花园 "..index,cleared=0,coins=0}
book.slots[key]=value;book.active=index
if not persist("create_profile")then book.slots[key]=nil;book.active=previous;return end
slot=value;run=nil;screen="map";message="第一关已开放。点击地图上的 1 开始。"
end
local function loadSlot(index)
local value=book.slots[tostring(index)];if not value then return end
if dirty and not persist("before_load")then return end
slot=value;run=slot.run;book.active=index;screen=run and"battle"or"map";selected="pea"
ctx.level.load(run and C.campaign[run.level].theme=="night"and"lawn_night"or"lawn_day")
changed();persist("load_profile");message=run and"战局已恢复。阳光、冷却和波次均保留。"or"选择已开放的关卡。"
if run and run.status=="playing"then ctx.session.pause("loaded_game")end
end
local function deleteSlot(index)
local key=tostring(index);local previous=book.slots[key];local active=book.active
book.slots[key]=nil;if active==index then book.active=0 end
if not persist("delete_profile")then book.slots[key]=previous;book.active=active;return end
if active==index then slot=nil;run=nil end
confirm=nil;say("存档已删除，可以在这个位置重新建档。")
end
local function startLevel(level)
if not slot or level>min(10,slot.cleared+1)then return end
local def=C.campaign[level]
run={level=level,status="playing",time=0,sun=def.sun,nextSky=def.sky>0 and def.sky or 0,
nextWave=def.prepare,wave=0,waveTime=0,spawnIndex=1,spawnClock=0,plants={},zombies={},bullets={},suns={},
mowers={0,0,0,0,0},cooldowns={},kills=0,rng=1977+level*7919}
slot.run=run;selected="pea";screen="battle";flashes={};ctx.level.load(def.theme=="night"and"lawn_night"or"lawn_day")
say("新植物："..C.plants[level].name.."。"..C.plants[level].tip)
changed();persist("level_start");ctx.session.resume()
end
local function leaveBattle()
if not persist("return_to_map")then return end
screen="map";help=false;ctx.session.resume();say("当前战局已保留，点击“继续战局”返回。")
end
local function plantAt(row,col,mouse)
if screen~="battle"or ctx.session.isPaused()or not run or run.status~="playing"or not rowActive(run.level,row)then return end
if mouse=="RightButton"then selected=nil;say("已取消选择。");return end
local key=cellKey(row,col)
if selected=="shovel"then
if run.plants[key]then run.plants[key]=nil;changed();sound("plant");say("已铲除，不返还阳光。")end
return
end
local p=plants[selected];if not p then say("先点击一张种子卡。");return end
if run.plants[key]then say("这里已有植物。用铲子移除后再种植。");return end
if plantIndex[selected]>unlockCount()then return end
if run.sun<p.cost then say("阳光不足：需要 "..p.cost.." 阳光。");return end
if(run.cooldowns[selected]or 0)>0 then say("种子还在冷却。");return end
local value={kind=selected,row=row,col=col,hp=p.hp,age=0,timer=(selected=="sunflower"or selected=="sunshroom")and 6 or 0}
run.plants[key]=value;run.sun=run.sun-p.cost;run.cooldowns[selected]=p.reload;sound("plant");changed()
say(p.name.."已种下。"..(selected=="mine"and"12秒后武装。"or p.tip))
end
local function nearest(row,x,range)
local target
for _,z in ipairs(run.zombies)do
if z.hp>0 and z.row==row and z.x>=x-18 and z.x-x<=range and(not target or z.x<target.x)then target=z end
end
return target
end
local function blast(row,x,radius,rows)
for _,z in ipairs(run.zombies)do if abs(z.row-row)<=rows and abs(z.x-x)<=radius then z.hp=z.hp-1800 end end
flashes[#flashes+1]={row=row,x=x,radius=radius,rows=rows,ttl=.45};sound("explode")
end
local function fire(p,offset)
if#run.bullets>=160 then return end
run.bullets[#run.bullets+1]={row=p.row,x=cellX(p.col)+24-(offset or 0),remaining=p.kind=="puff"and 252 or 920,
damage=plants[p.kind].damage,ice=p.kind=="snow",spore=p.kind=="puff"}
end
local schedules={}
for level,def in ipairs(C.campaign)do
schedules[level]={}
for w,wave in ipairs(def.waves)do
local list={};for _,group in ipairs(wave.types)do for _=1,group[2]do list[#list+1]=group[1]end end
schedules[level][w]=list
end
end
local function finish(status)
run.status=status
for i=#run.zombies,1,-1 do if run.zombies[i].hp<=0 then table.remove(run.zombies,i);run.kills=run.kills+1 end end
if status=="won"then
local first=run.level>slot.cleared
if first then slot.cleared=run.level;slot.coins=slot.coins+100+run.level*25 end
say(first and("首次通关！获得 "..(100+run.level*25).." 金币。")or"再次守住了庭院。")
sound("win")
else say("僵尸进入了家门。重试本关，调整你的防线。");sound("lose")end
changed();persist(status)
end
local function simulate(dt)
if screen~="battle"or not run or run.status~="playing"then return end
local def=C.campaign[run.level];run.time=run.time+dt
for id,value in pairs(run.cooldowns)do run.cooldowns[id]=max(0,value-dt)end
if def.sky>0 and run.time>=run.nextSky then
addSun(150+random(700),168+random(315),25);run.nextSky=run.time+def.sky
end
for i=#run.suns,1,-1 do local s=run.suns[i];s.ttl=s.ttl-dt;if s.ttl<=0 then table.remove(run.suns,i)end end
if run.wave==0 then
if run.time>=run.nextWave then run.wave=1;run.waveTime=run.time;run.spawnClock=0;sound("wave");changed()end
end
if run.wave>0 then
local sequence=schedules[run.level][run.wave];local wave=def.waves[run.wave]
run.spawnClock=max(0,run.spawnClock-dt)
if run.spawnIndex<=#sequence and run.spawnClock<=0 and#run.zombies<48 then
local kind=sequence[run.spawnIndex];local d=C.enemies[kind]
local row=def.rows[random(#def.rows)]
run.zombies[#run.zombies+1]={kind=kind,row=row,x=925,hp=d.hp,slow=0,jumped=false}
run.spawnIndex=run.spawnIndex+1;run.spawnClock=wave.interval
end
if run.spawnIndex>#sequence and#run.zombies==0 then
if run.wave==#def.waves then finish("won");return end
if run.nextWave<=run.waveTime then run.nextWave=run.time+wave.gap;changed()end
if run.time>=run.nextWave then
run.wave=run.wave+1;run.waveTime=run.time;run.spawnIndex=1;run.spawnClock=0
sound("wave");say(run.wave==#def.waves and"最后一波！守住家门！"or"第 "..run.wave.." 波来袭。");changed()
end
end
end
for key,p in pairs(run.plants)do
p.age=p.age+dt;p.timer=max(0,p.timer-dt)
local sleeping=(p.kind=="puff"or p.kind=="sunshroom")and def.theme~="night"
if not sleeping then
if p.kind=="cherry"and p.age>=1.2 then blast(p.row,cellX(p.col),126,1);run.plants[key]=nil
elseif p.kind=="mine"and p.age>=12 and nearest(p.row,cellX(p.col),32)then blast(p.row,cellX(p.col),48,0);run.plants[key]=nil
elseif p.kind=="chomper"then
local z=nearest(p.row,cellX(p.col),90)
if p.timer<=0 and z then z.hp=0;p.timer=20;sound("hit")end
elseif p.kind=="sunflower"or p.kind=="sunshroom"then
if p.timer<=0 then addSun(cellX(p.col)+8,rowY(p.row)+20,p.kind=="sunshroom"and p.age<90 and 15 or 25);p.timer=plants[p.kind].interval end
elseif plants[p.kind].damage and p.timer<=0 and nearest(p.row,cellX(p.col),p.kind=="puff"and 252 or 1000)then
fire(p);if p.kind=="repeater"then fire(p,24)end;p.timer=plants[p.kind].interval
end
end
end
for i=#run.bullets,1,-1 do
local b=run.bullets[i];local old=b.x;local dx=min(320*dt,b.remaining);b.x=b.x+dx;b.remaining=b.remaining-dx
local target
for _,z in ipairs(run.zombies)do
if z.hp>0 and z.row==b.row and z.x+18>=old and z.x-18<=b.x and(not target or z.x<target.x)then target=z end
end
if target then target.hp=target.hp-b.damage;if b.ice then target.slow=5 end;sound("hit")end
if target or b.x>950 or b.remaining<=0 then table.remove(run.bullets,i)end
end
for _,z in ipairs(run.zombies)do
if z.hp>0 then
local d=C.enemies[z.kind];z.slow=max(0,z.slow-dt)
local speed=d.speed*(z.slow>0 and.5 or 1)
if z.kind=="pole"and z.jumped then speed=speed*.58 end
if z.kind=="paper"and z.hp<=180 then speed=speed*2.2 end
local obstacle
for _,p in pairs(run.plants)do
local x=cellX(p.col)
if p.row==z.row and z.x>=x-18 and z.x<=x+38 and(not obstacle or p.col>obstacle.col)then obstacle=p end
end
if obstacle then
if z.kind=="pole"and not z.jumped then z.jumped=true;z.x=cellX(obstacle.col)-52
else obstacle.hp=obstacle.hp-d.bite*dt;if obstacle.hp<=0 then run.plants[cellKey(obstacle.row,obstacle.col)]=nil end end
else z.x=z.x-speed*dt end
if z.x<=108 then
if run.mowers[z.row]==0 then run.mowers[z.row]=108;sound("wave")
elseif run.mowers[z.row]<0 and z.x<80 then finish("lost");return end
end
end
end
for row,x in ipairs(run.mowers)do
if x>0 then
local nextX=x+460*dt
for _,z in ipairs(run.zombies)do if z.row==row and z.x>=x-35 and z.x<=nextX+35 then z.hp=0 end end
run.mowers[row]=nextX>965 and-1 or nextX
end
end
for i=#run.zombies,1,-1 do if run.zombies[i].hp<=0 then table.remove(run.zombies,i);run.kills=run.kills+1 end end
for i=#flashes,1,-1 do flashes[i].ttl=flashes[i].ttl-dt;if flashes[i].ttl<=0 then table.remove(flashes,i)end end
end
local function selectPlant(id)
if plantIndex[id]>unlockCount()then say("通关前一关后，在第 "..plantIndex[id].." 关解锁。");return end
selected=id;say(plants[id].name.."："..plants[id].tip)
end
local actions={
cellKey=cellKey,cellX=cellX,rowY=rowY,rowActive=rowActive,unlockCount=unlockCount,
createSlot=createSlot,loadSlot=loadSlot,startLevel=startLevel,leaveBattle=leaveBattle,
plantAt=plantAt,collect=collect,collectAll=collectAll,persist=persist,selectPlant=selectPlant,
requestDelete=function(index)confirm={kind="delete",index=index}end,
chooseLevel=function(level)
if run and run.status=="playing"then confirm={kind="replace",level=level}else startLevel(level)end
end,
openProfiles=function()if persist("profiles")then screen="profiles";ctx.session.resume()end end,
continueBattle=function()
if run then screen="battle";ctx.level.load(C.campaign[run.level].theme=="night"and"lawn_night"or"lawn_day")else startLevel(1)end
end,
toggleShovel=function()selected=selected=="shovel"and nil or"shovel";say("点击植物铲除；不返还阳光。")end,
toggleSound=function()book.sound=not book.sound;ctx.sound.setEnabled(book.sound);changed();persist("sound_setting")end,
showHelp=function()help=true;ctx.session.pause("help")end,
hideHelp=function()help=false;ctx.session.resume()end,
acceptConfirm=function()
local c=confirm;confirm=nil;if not c then return end
if c.kind=="delete"then deleteSlot(c.index)else startLevel(c.level)end
end,
cancelConfirm=function()confirm=nil end,
}
local function presentationState()
return{book=book,slot=slot,run=run,screen=screen,selected=selected,message=message,
saveStatus=saveStatus,flashes=flashes,help=help,confirm=confirm}
end
return{
onStart=function()
ctx.level.load("lawn_day");ctx.input.release();ctx.sound.setEnabled(book.sound)
render=modules.ui(ctx,presentationState,actions,modules.sprites);say("选择一份存档，或在空槽建立新的花园。");render()
end,
onFixedUpdate=function(dt)
simulate(dt);saveTimer=saveTimer+dt;drawTimer=drawTimer+dt
if(dirty and saveTimer>=.65)or(screen=="battle"and run.status=="playing"and saveTimer>=5)then persist("autosave")end
if drawTimer>=.1 then drawTimer=0;render()end
end,
onPause=function()persist("pause");render()end,
onResume=function()render()end,
onSave=function()return copy(book)end,
}
end
end)()
local function createGame(ctx)return gameFactory(ctx,gameModules)end
E.registerGame("garden_defense",{apiVersion=1,saveVersion=1,create=createGame})
args.custom.ig_status="ready"
G.TRP3_API.script.runWorkflow(args,"o","wf_open")