local G=args._G
if not G then effect("text",args,"GUI host missing; use the item from your bag.",1);return end
local assert,error=G.assert,G.error
local old=G.TRP3_ItemGame
if old and old.bundleId~="8d04bac6c475dc28f58d6d096dc7523a79d8977bd553ef59b89504f6c1ab5994"and old.current then old.current.stop("engine_update")end
local E=old
if not E or E.bundleId~="8d04bac6c475dc28f58d6d096dc7523a79d8977bd553ef59b89504f6c1ab5994"then
E={bundleId="8d04bac6c475dc28f58d6d096dc7523a79d8977bd553ef59b89504f6c1ab5994",packages={["forms"]=true,["housing-blueprints"]=true,["model-scene"]=true,["runtime"]=true,["snapshot-items"]=true,["surface"]=true,["window"]=true}}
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
E.SCENE_MODEL_LIMIT=2048
E.SCENE_LOADS_PER_FRAME=4
E.SCENE_DATA_LIMIT=1048576
E.SCENE_PAYLOAD_LIMIT=math.ceil((E.SCENE_DATA_LIMIT+16)*4/3)+3
local function number(v,lo,hi,label,integer)
assert(E.util.finite(v)and v>=lo and v<=hi and(not integer or v==math.floor(v)),"invalid "..label)
return v
end
local function vector(v,lo,hi,label)
assert(type(v)=="table","invalid "..label)
return{x=number(v.x,lo,hi,label),y=number(v.y,lo,hi,label),z=number(v.z,lo,hi,label)}
end
local function text(v,max,label)
assert(type(v)=="string"and#v<=max and not v:find("[%z\1-\31|]"),"invalid "..label)
return v
end
local function array(v,max,label)
assert(type(v)=="table"and#v<=max,"invalid "..label)
for k in pairs(v)do assert(type(k)=="number"and k>=1 and k<=#v and k==math.floor(k),"invalid "..label)end
return v
end
local function color(v)
array(v,3,"color");assert(#v==3,"invalid color")
return{number(v[1],0,1,"color"),number(v[2],0,1,"color"),number(v[3],0,1,"color")}
end
local counts={}
function E.sceneFaces(raw,emit)
if not emit and counts[raw]then return counts[raw]end
assert(type(raw)=="string"and#raw>0 and#raw<=640000 and not raw:find("[^%d,;%-]"),"invalid mesh data")
local count=0
for row in(raw..";"):gmatch("([^;]*);")do
count=count+1;assert(count<=6000 and#row<=192,"mesh triangle limit")
local face={}
for field in(row..","):gmatch("([^,]*),")do
assert(#field<=11 and field:match("^%-?%d+$")and#face<16,"invalid mesh number")
local n=tonumber(field)
if#face==0 then assert(n~=0 and n>=-16777216 and n<=2147483647,"invalid material")
else assert(math.abs(n)<=1000000,"invalid mesh coordinate")end
face[#face+1]=n
end
assert(#face==16,"invalid triangle")
if emit then emit(face)end
end
return count
end
local function geometry(g)
assert(type(g)=="table","invalid geometry")
local result={meshes={},instances={}};local nextCounts,total,placed={},0,0
for i,m in ipairs(array(g.meshes,256,"meshes"))do
local n=E.sceneFaces(m.triangles)
total=total+n;assert(total<=6000,"mesh triangle limit")
nextCounts[m.triangles]=n
result.meshes[i]={fileID=number(m.fileID,0,2147483647,"mesh ID",true),triangles=m.triangles}
end
for i,o in ipairs(array(g.instances,512,"instances"))do
local id=number(o.mesh,1,#result.meshes,"mesh index",true)
placed=placed+nextCounts[result.meshes[id].triangles];assert(placed<=12000,"instance triangle limit")
local matrix=array(o.matrix,12,"matrix");assert(#matrix==12,"incomplete matrix")
local row={name=text(o.name,80,"mesh name"),mesh=id,matrix={}}
for k=1,12 do row.matrix[k]=number(matrix[k],-1000,1000,"matrix")end
result.instances[i]=row
end
assert(placed>0,"empty geometry")
counts=nextCounts
return result
end
function E.validateSceneDocument(value)
local ok,result=G.pcall(function()
assert(type(value)=="table"and value.schema==1,"unsupported scene schema")
local d={schema=1,title=text(value.title,120,"title"),width=number(value.width,240,1600,"width",true),height=number(value.height,180,1000,"height",true),models={}}
local c=value.camera;assert(type(c)=="table","invalid camera")
d.camera=vector(c,-10000,10000,"camera")
for _,k in ipairs({"yaw","pitch","roll"})do d.camera[k]=number(c[k],-math.pi*2,math.pi*2,"camera "..k)end
d.camera.fov=number(c.fov,.15,1.8,"fov")
assert(type(value.background)=="table"and type(value.filter)=="table","invalid appearance")
d.background={color=color(value.background.color),fileID=number(value.background.fileID,0,2147483647,"background ID",true)}
d.filter={tint=color(value.filter.tint),exposure=number(value.filter.exposure,0,2,"exposure"),desaturation=number(value.filter.desaturation,0,1,"desaturation")}
local seen={}
for _,m in ipairs(array(value.models,E.SCENE_MODEL_LIMIT,"models"))do
assert(type(m)=="table"and type(m.source)=="table","invalid model")
local id=text(m.id,40,"model id");assert(id~=""and not seen[id],"duplicate model id");seen[id]=true
assert(m.source.kind=="fileID"or m.source.kind=="creatureDisplayID","nonportable model source")
local o={id=id,name=text(m.name,80,"model name"),source={kind=m.source.kind,id=number(m.source.id,1,2147483647,"model ID",true)},
position=vector(m.position,-1000,1000,"position"),rotation=vector(m.rotation,-math.pi*2,math.pi*2,"rotation"),
scale=number(m.scale,.01,100,"scale"),animation=number(m.animation,0,2000,"animation",true),poseTime=number(m.poseTime,0,60,"pose time"),equipment={}}
local slots={}
for _,e in ipairs(array(m.equipment,19,"equipment"))do
local slot=number(e.slot,1,19,"slot",true);assert(not slots[slot],"duplicate equipment slot");slots[slot]=true
o.equipment[#o.equipment+1]={slot=slot,appearanceID=number(e.appearanceID,0,2147483647,"appearanceID",true),
secondaryAppearanceID=number(e.secondaryAppearanceID or 0,0,2147483647,"secondaryAppearanceID",true),illusionID=number(e.illusionID or 0,0,2147483647,"illusionID",true)}
end
d.models[#d.models+1]=o
end
if value.geometry~=nil then d.geometry=geometry(value.geometry)end
assert(#E.JSON.encode(d)<=E.SCENE_DATA_LIMIT,"scene size limit")
return d
end)
if ok then return result end
return nil,tostring(result)
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local function call(o,k,...)
assert(o and type(o[k])=="function","unsupported model API: "..k)
local result=o[k](o,...);assert(result~=false,"model API failed: "..k);return result
end
E.nativeScene={}
function E.nativeScene.camera(frame,c)
local cy,sy,cp,sp=math.cos(c.yaw),math.sin(c.yaw),math.cos(c.pitch),math.sin(c.pitch)
local f={x=cy*cp,y=sy*cp,z=sp};local r={x=sy,y=-cy,z=0};local u={x=-cy*sp,y=-sy*sp,z=cp}
local cr,sr=math.cos(c.roll),math.sin(c.roll)
local right={x=r.x*cr+u.x*sr,y=r.y*cr+u.y*sr,z=r.z*cr+u.z*sr}
local up={x=u.x*cr-r.x*sr,y=u.y*cr-r.y*sr,z=u.z*cr-r.z*sr}
call(frame,"SetCameraPosition",c.x,c.y,c.z);call(frame,"SetCameraFieldOfView",c.fov)
call(frame,"SetCameraOrientationByYawPitchRoll",c.yaw,-c.pitch,c.roll)
local function basis(method,fallback)
if not frame[method]then return fallback end
local ok,x,y,z=G.pcall(frame[method],frame)
if ok and E.util.finite(x)and E.util.finite(y)and E.util.finite(z)then return{x=x,y=y,z=z}end
return fallback
end
f,right,up=basis("GetCameraForward",f),basis("GetCameraRight",right),basis("GetCameraUp",up)
return f,right,up
end
function E.nativeScene.clipping(frame,c,models,bounds,visible)
local far,nearest=50,math.huge
for _,m in ipairs(models or{})do
if not visible or visible(m.id)then
local box=bounds and bounds(m.id);local radius=10*m.scale
if box then
local x=math.max(math.abs(box.min.x),math.abs(box.max.x));local y=math.max(math.abs(box.min.y),math.abs(box.max.y));local z=math.max(math.abs(box.min.z),math.abs(box.max.z))
radius=math.sqrt(x*x+y*y+z*z)*m.scale
end
local p=m.position;local distance=math.sqrt((p.x-c.x)^2+(p.y-c.y)^2+(p.z-c.z)^2)
far=math.max(far,distance+radius+20);nearest=math.min(nearest,distance-radius)
end
end
local near=nearest==math.huge and.1 or math.max(.01,math.min(100,nearest*.02))
if frame._igNear~=near then call(frame,"SetCameraNearClip",near);frame._igNear=near end
if frame._igFar~=far then call(frame,"SetCameraFarClip",far);frame._igFar=far end
end
function E.nativeScene.transform(actor,m)
call(actor,"SetScale",m.scale);call(actor,"SetPosition",m.position.x/m.scale,m.position.y/m.scale,m.position.z/m.scale)
call(actor,"SetYaw",m.rotation.z);call(actor,"SetPitch",m.rotation.y);call(actor,"SetRoll",m.rotation.x)
end
function E.nativeScene.pose(actor,m)
for _,item in ipairs(m.equipment)do
if item.appearanceID==0 then call(actor,"UndressSlot",item.slot)
else
local reason=call(actor,"SetItemTransmogInfo",{appearanceID=item.appearanceID,secondaryAppearanceID=item.secondaryAppearanceID,illusionID=item.illusionID},item.slot,true)
if type(reason)=="number"and reason~=0 then error("装备外观不兼容："..reason)end
end
end
call(actor,"SetAnimation",m.animation,0,0,m.poseTime)
end
function E.nativeScene.light(frame,filter)
local t,e=filter.tint,filter.exposure
call(frame,"SetLightVisible",true);call(frame,"SetLightDirection",-1,-1,-1)
call(frame,"SetLightAmbientColor",t[1]*e*.7,t[2]*e*.7,t[3]*e*.7)
call(frame,"SetLightDiffuseColor",t[1]*e*.3,t[2]*e*.3,t[3]*e*.3)
end
local function buildEnvironment(g)
local meshes,world={},{}
for i,m in ipairs(g.meshes)do
local list={};meshes[i]=list
E.sceneFaces(m.triangles,function(face)list[#list+1]=face end)
end
for _,obj in ipairs(g.instances)do
local m=obj.matrix
local function corner(row,i)
local x,y,z=row[i]/1000,row[i+1]/1000,row[i+2]/1000
return{m[1]*x+m[2]*y+m[3]*z+m[4],m[5]*x+m[6]*y+m[7]*z+m[8],
m[9]*x+m[10]*y+m[11]*z+m[12],row[i+3]/1024,row[i+4]/1024}
end
for _,row in ipairs(meshes[obj.mesh])do
local a,b,c=corner(row,2),corner(row,7),corner(row,12)
local x,y,z=b[1]-a[1],b[2]-a[2],b[3]-a[3]
local u,v,w=c[1]-a[1],c[2]-a[2],c[3]-a[3]
local nx,ny,nz=y*w-z*v,z*u-x*w,x*v-y*u
local length=math.sqrt(nx*nx+ny*ny+nz*nz)
if length>1e-10 then
local shade=.64+.36*math.abs(.36*nx-.48*ny+.8*nz)/length
world[#world+1]={a,b,c,row[1],shade}
end
end
end
return world
end
local function clip(poly,axis,sign,limit)
local a=poly[#poly]
local da=a[axis]*sign+(axis==3 and-.03 or a[3]*limit)
local out={}
for _,b in ipairs(poly)do
local db=b[axis]*sign+(axis==3 and-.03 or b[3]*limit)
if(da>=0)~=(db>=0)then
local p,t={},da/(da-db)
for i=1,5 do p[i]=a[i]+(b[i]-a[i])*t end
out[#out+1]=p
end
if db>=0 then out[#out+1]=b end
a,da=b,db
end
return out
end
local function projectEnvironment(world,c,f,r,u,w,h,frame)
local hw,hh=w/2,h/2
local focal=hh/math.tan(c.fov/2)
local depth=math.max(10,(frame._igNear or.01)*2)
if frame.Project3DPointTo2D then
local x,y,z=c.x+f.x*depth,c.y+f.y*depth,c.z+f.z*depth
local ok,center=G.pcall(frame.Project3DPointTo2D,frame,x,y,z)
local valid,side=G.pcall(frame.Project3DPointTo2D,frame,x+r.x,y+r.y,z+r.z)
if ok and valid and E.util.finite(center)and E.util.finite(side)and side>center then
focal=(side-center)*depth/frame:GetEffectiveScale()
end
end
local function camera(p)
local x,y,z=p[1]-c.x,p[2]-c.y,p[3]-c.z
return{(r.x*x+r.y*y+r.z*z)*focal,-(u.x*x+u.y*y+u.z*z)*focal,
f.x*x+f.y*y+f.z*z,p[4],p[5]}
end
local list={}
local function append(a,b,d,face)
local cross=(b[1]-a[1])*(d[2]-a[2])-(b[2]-a[2])*(d[1]-a[1])
if math.abs(cross)<.4 then return end
if cross<0 then b,d=d,b end
list[#list+1]={a,b,d,face[4],face[5],(a[3]+b[3]+d[3])/3,#list}
end
for _,face in ipairs(world)do
local a,b,d=camera(face[1]),camera(face[2]),camera(face[3])
if a[3]>.03 or b[3]>.03 or d[3]>.03 then
local poly={a,b,d}
if a[3]<.03 or b[3]<.03 or d[3]<.03 then poly=clip(poly,3,1,0)end
for axis=1,2 do
local half=axis==1 and hw or hh
for sign=-1,1,2 do
if#poly<3 then break end
local inside,outside=false,false
for _,p in ipairs(poly)do
if p[axis]*sign<-half*p[3]then outside=true else inside=true end
end
if not inside then poly={};break end
if outside then poly=clip(poly,axis,sign,half)end
end
end
if#poly>=3 then
for _,p in ipairs(poly)do p[1],p[2]=hw+p[1]/p[3],hh+p[2]/p[3]end
for i=2,#poly-1 do append(poly[1],poly[i],poly[i+1],face)end
end
end
end
table.sort(list,function(a,b)if a[6]==b[6]then return a[7]<b[7]end;return a[6]>b[6]end)
return list,focal
end
local function drawFace(parent,pool,i,face,filter)
local slot=pool[i]
if not slot then
local t=parent:CreateTexture(nil,"OVERLAY")
if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false)end
slot={region=t};pool[i]=slot
end
local t,code=slot.region,face[4]
local a,b,c=face[1],face[2],face[3]
local x,y=math.min(a[1],b[1],c[1]),math.min(a[2],b[2],c[2])
local w,h=math.max(a[1],b[1],c[1])-x,math.max(a[2],b[2],c[2])-y
t:ClearAllPoints();t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);t:SetSize(w,h)
t:SetVertexOffset(1,a[1]-x,y-a[2]);t:SetVertexOffset(2,c[1]-x,y+h-c[2])
t:SetVertexOffset(3,b[1]-x-w,y-b[2]);t:SetVertexOffset(4,c[1]-x-w,y+h-c[2])
if code~=slot.code then
slot.failed=false;slot.code=code
if code>0 then
local ok,loaded=G.pcall(t.SetTexture,t,code,"REPEAT","REPEAT")
slot.failed=not ok or loaded==false
end
if code<0 or slot.failed then t:SetColorTexture(1,1,1,1)end
end
local red,green,blue=1,1,1
if code>0 and not slot.failed then
t:SetTexCoord(a[4],a[5],c[4],c[5],b[4],b[5],c[4],c[5])
else
t:SetTexCoord(0,1,0,1)
local rgb=slot.failed and 8421504 or-1-code
red,green,blue=math.floor(rgb/65536)/255,math.floor(rgb/256)%256/255,rgb%256/255
end
local shade=face[5]*filter.exposure;local tint=filter.tint
if t.SetDesaturation then t:SetDesaturation(filter.desaturation)end
t:SetVertexColor(math.min(1,red*tint[1]*shade),math.min(1,green*tint[2]*shade),math.min(1,blue*tint[3]*shade),1)
t:Show()
return slot.failed
end
local function depthIndex(list,w,h)
local cells={}
for i=#list,1,-1 do
local tri=list[i];local a,b,c=tri[1],tri[2],tri[3]
local left=math.floor(math.min(a[1],b[1],c[1])*16/w)
local right=math.floor(math.max(a[1],b[1],c[1])*16/w)
local top=math.floor(math.min(a[2],b[2],c[2])*12/h)
local bottom=math.floor(math.max(a[2],b[2],c[2])*12/h)
for y=math.max(0,top),math.min(11,bottom)do
for x=math.max(0,left),math.min(15,right)do
local index=y*16+x;local cell=cells[index]or{}
cell[#cell+1]=tri;cells[index]=cell
end
end
end
return cells
end
local function blocked(env,x,y,depth)
if x<0 or y<0 or x>=env.w or y>=env.h then return false end
local cell=env.cells[math.floor(y*12/env.h)*16+math.floor(x*16/env.w)]
if not cell then return false end
for _,tri in ipairs(cell)do
local a,b,c=tri[1],tri[2],tri[3]
local s=(b[1]-x)*(c[2]-y)-(c[1]-x)*(b[2]-y)
local t=(c[1]-x)*(a[2]-y)-(a[1]-x)*(c[2]-y)
local u=(a[1]-x)*(b[2]-y)-(b[1]-x)*(a[2]-y)
if s>=0 and t>=0 and u>=0 and(s/a[3]+t/b[3]+u/c[3])*depth>s+t+u then return true end
end
return false
end
function E.nativeScene.occluded(cache,m,box)
local env=cache.environment
if not env or not env.cells or not box then return false end
local lo,hi=box.min,box.max;local radius=0
for _,k in ipairs({"x","y","z"})do radius=radius+math.max(math.abs(lo[k]),math.abs(hi[k]))^2 end
radius=math.sqrt(radius)*m.scale
local x,y,z=m.position.x-env.c.x,m.position.y-env.c.y,m.position.z-env.c.z
local f,r,u=env.f,env.r,env.u
local depth=f.x*x+f.y*y+f.z*z
if depth<=radius+.04 then return false end
local cx=env.w/2+env.focal*(r.x*x+r.y*y+r.z*z)/depth
local cy=env.h/2-env.focal*(u.x*x+u.y*y+u.z*z)/depth
local edge=radius*env.focal/(depth-radius)
for j=-1,1 do for i=-1,1 do
if not blocked(env,cx+i*edge,cy+j*edge,depth-radius-.03)then return false end
end end
return true
end
function E.nativeScene.clearEnvironment(cache)
local env=cache.environment
if not env then return end
for i=1,env.drawn do env.pool[i].region:Hide()end
cache.environment={pool=env.pool,drawn=0}
end
function E.nativeScene.environment(cache,parent,frame,d,c,f,r,u,w,h)
local g=d.geometry
if not cache.environment and not g then return end
local env=cache.environment or{pool={},drawn=0}
cache.environment=env
if env.source~=g then
local key=g and E.JSON.encode(g)
if env.key~=key then
env.world=g and buildEnvironment(g);env.key=key;env.view=nil
end
env.source=g
end
local view=g and E.JSON.encode({c,w,h,d.filter})
if view and view==env.view then return env.warning end
local list,focal={}
if g then list,focal=projectEnvironment(env.world,c,f,r,u,w,h,frame)end
env.focal,env.c,env.f,env.r,env.u,env.w,env.h=focal,c,f,r,u,w,h
local count=math.min(#list,4096)
env.cells=count>0 and count==#list and depthIndex(list,w,h)or nil
local missing=false
for i=1,count do
if drawFace(parent,env.pool,i,list[#list-count+i],d.filter)then missing=true end
end
for i=count+1,env.drawn do env.pool[i].region:Hide()end
env.drawn,env.view,env.total=count,view,#list
env.warning=#list>count and"可见布景超过 4096 面，请在 Blender 减面"or missing and"部分布景贴图不可用，已显示灰色"or nil
return env.warning
end
function E.modelSceneReadBounds(actor)
for _,method in ipairs({"GetActiveBoundingBox","GetMaxBoundingBox"})do
local ok,a,b,c,d,e,f=G.pcall(function()return actor[method](actor)end)
if ok and type(a)~="number"then
ok,a,b,c,d,e,f=G.pcall(function()
local function xyz(v)if v.GetXYZ then return v:GetXYZ()end;return v.x,v.y,v.z end
local x,y,z=xyz(a);local xx,yy,zz=xyz(b);return x,y,z,xx,yy,zz
end)
end
if ok and E.util.finite(a)and E.util.finite(b)and E.util.finite(c)and E.util.finite(d)and E.util.finite(e)and E.util.finite(f)and d>=a and e>=b and f>=c and d-a+e-b+f-c>1e-5 then
return{min={x=a-.005,y=b-.005,z=c-.005},max={x=d+.005,y=e+.005,z=f+.005}}
end
end
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local M={};E.modelSceneMath=M
function M.add(a,b,k)return{x=a.x+b.x*(k or 1),y=a.y+b.y*(k or 1),z=a.z+b.z*(k or 1)}end
function M.sub(a,b)return{x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}end
function M.dot(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end
function M.length(v)return math.sqrt(M.dot(v,v))end
function M.unit(v)local n=M.length(v);if n<1e-9 then return nil end;return{x=v.x/n,y=v.y/n,z=v.z/n}end
function M.cross(a,b)return{x=a.y*b.z-a.z*b.y,y=a.z*b.x-a.x*b.z,z=a.x*b.y-a.y*b.x}end
function M.atan2(y,x)
if math.atan2 then return math.atan2(y,x)end
if x>0 then return math.atan(y/x)elseif x<0 then return math.atan(y/x)+(y>=0 and math.pi or-math.pi)end
return y>=0 and math.pi/2 or-math.pi/2
end
function M.rotate(v,r,inverse)
local x,y,z=v.x,v.y,v.z
local function rx(a)local c,s=math.cos(a),math.sin(a);y,z=c*y-s*z,s*y+c*z end
local function ry(a)local c,s=math.cos(a),math.sin(a);x,z=c*x+s*z,-s*x+c*z end
local function rz(a)local c,s=math.cos(a),math.sin(a);x,y=c*x-s*y,s*x+c*y end
if inverse then rz(-r.z);ry(-r.y);rx(-r.x)else rx(r.x);ry(r.y);rz(r.z)end
return{x=x,y=y,z=z}
end
function M.rotateWorldEuler(rotation,axis,angle)
local delta={x=0,y=0,z=0};delta[axis]=angle
local x=M.rotate(M.rotate({x=1,y=0,z=0},rotation),delta)
local y=M.rotate(M.rotate({x=0,y=1,z=0},rotation),delta)
local z=M.rotate(M.rotate({x=0,y=0,z=1},rotation),delta)
local pitch=math.asin(E.util.clamp(-x.z,-1,1))
if math.abs(math.cos(pitch))<.00001 then return{x=0,y=pitch,z=M.atan2(-y.x,y.y)}end
return{x=M.atan2(y.z,z.z),y=pitch,z=M.atan2(x.y,x.x)}
end
local axes={x={x=1,y=0,z=0},y={x=0,y=1,z=0},z={x=0,y=0,z=1}}
local colors={x={.95,.25,.22,1},y={.35,.86,.35,1},z={.27,.56,1,1},selected={1,.65,.18,1},grid={.40,.48,.54,.3},camera={.65,.79,.93,.8}}
local edges={{1,2},{1,3},{2,4},{3,4},{5,6},{5,7},{6,8},{7,8},{1,5},{2,6},{3,7},{4,8}}
local function corners(box)
local out={};for z=0,1 do for y=0,1 do for x=0,1 do out[#out+1]={x=x==0 and box.min.x or box.max.x,y=y==0 and box.min.y or box.max.y,z=z==0 and box.min.z or box.max.z}end end end
return out
end
local function clip(x1,y1,x2,y2,w,h)
local dx,dy=x2-x1,y2-y1;local lo,hi=0,1
for _,v in ipairs({{-dx,x1},{dx,w-x1},{-dy,y1},{dy,h-y1}})do
local p,q=v[1],v[2]
if p==0 then if q<0 then return end
else local r=q/p;if p<0 then lo=math.max(lo,r)else hi=math.min(hi,r)end;if lo>hi then return end end
end
return x1+dx*lo,y1+dy*lo,x1+dx*hi,y1+dy*hi
end
local function segmentDistance(x,y,a,b,c,d)
local dx,dy=c-a,d-b;local l=dx*dx+dy*dy
local t=l>.001 and E.util.clamp(((x-a)*dx+(y-b)*dy)/l,0,1)or 0
return math.sqrt((x-a-dx*t)^2+(y-b-dy*t)^2)
end
function E.attachModelSceneTools(stage,session,cache)
local overlay=cache.guides or G.CreateFrame("Frame",nil,stage.root);cache.guides=overlay;stage.guidesFrame=overlay
overlay:SetFrameLevel(stage.inputFrame:GetFrameLevel()-1);overlay:EnableMouse(false)
local ground=cache.groundGuides or G.CreateFrame("Frame",nil,stage.root);cache.groundGuides=ground;stage.groundGuidesFrame=ground
ground:SetFrameLevel(stage.frame:GetFrameLevel()-1);ground:EnableMouse(false)
overlay:Hide();ground:Hide()
cache.guideLines=cache.guideLines or{};cache.guideLabels=cache.guideLabels or{}
cache.groundLines=cache.groundLines or{}
local linePool,labelPool,groundPool=cache.guideLines,cache.guideLabels,cache.groundLines
local lineCount,labelCount,groundCount,drawingGround=0,0,0,false
stage.guides={enabled=false};stage.gizmoSegments={}
function stage.setGuides(options)stage.guides=E.util.copy(options);stage.guidesDirty=true end
function stage.setReferenceCamera(camera)stage.referenceCamera=E.util.copy(camera);stage.guidesDirty=true end
function stage.worldPoint(model,p)return M.add(model.position,M.rotate(p,model.rotation),model.scale)end
function stage.modelBounds(id)
local h=stage.actors[id];if not h or not h.bounds or not stage.isVisible(id)then return end
local center={x=(h.bounds.min.x+h.bounds.max.x)/2,y=(h.bounds.min.y+h.bounds.max.y)/2,z=(h.bounds.min.z+h.bounds.max.z)/2}
return stage.worldPoint(h.model,center),M.length(M.sub(h.bounds.max,h.bounds.min))*h.model.scale*.5
end
function stage.ray(x,y)
if not stage.camera then return end
local p=M.add(stage.camera,stage.forward,math.max(10,(stage.frame._igNear or.01)*2))
local px,py=stage.project(p);local rx,ry=stage.project(M.add(p,stage.right));local ux,uy=stage.project(M.add(p,stage.up))
if not px or not rx or not ux then return end
rx,ry,ux,uy=rx-px,ry-py,ux-px,uy-py;local det=rx*uy-ry*ux
if math.abs(det)<1e-9 then return end
local a=((x-px)*uy-(y-py)*ux)/det;local b=(rx*(y-py)-ry*(x-px))/det
return stage.camera,M.unit(M.sub(M.add(M.add(p,stage.right,a),stage.up,b),stage.camera))
end
function stage.pick(x,y)
local origin,direction=stage.ray(x,y);if not direction then return end
local best,nearest
for id,h in pairs(stage.actors)do if h.ready and not h.occluded and h.bounds and stage.isVisible(id)then
local model=h.model;local p=M.rotate(M.sub(origin,model.position),model.rotation,true);local d=M.rotate(direction,model.rotation,true)
for _,k in ipairs({"x","y","z"})do p[k]=p[k]/model.scale;d[k]=d[k]/model.scale end
local lo,hi=0,math.huge
for _,k in ipairs({"x","y","z"})do
local low,high=h.bounds.min[k],h.bounds.max[k]
if math.abs(d[k])<1e-10 then if p[k]<low or p[k]>high then hi=-1;break end
else local a,b=(low-p[k])/d[k],(high-p[k])/d[k];if a>b then a,b=b,a end;lo,hi=math.max(lo,a),math.min(hi,b)end
end
if hi>=lo and(not nearest or lo<nearest or(lo==nearest and id<best))then best,nearest=id,lo end
end end
return best,nearest
end
local function screenLine(x1,y1,x2,y2,color,thickness,axis)
if not x1 or not x2 then return end
x1,y1,x2,y2=clip(x1,y1,x2,y2,stage.viewport.w,stage.viewport.h);if not x1 then return end
if lineCount+groundCount>=256 then return end
if drawingGround then groundCount=groundCount+1 else lineCount=lineCount+1 end
local pool,index,parent=drawingGround and groundPool or linePool,drawingGround and groundCount or lineCount,drawingGround and ground or overlay
local line=pool[index]
if not line then line=parent:CreateLine(nil,"OVERLAY");pool[index]=line end
line:SetStartPoint("TOPLEFT",x1,-y1);line:SetEndPoint("TOPLEFT",x2,-y2)
line:SetThickness(thickness or 1);line:SetColorTexture(color[1],color[2],color[3],color[4]);line:Show()
if axis then stage.gizmoSegments[#stage.gizmoSegments+1]={x1=x1,y1=y1,x2=x2,y2=y2,axis=axis}end
end
local function label(text,x,y,color)
if not x or x<0 or y<0 or x>stage.viewport.w-18 or y>stage.viewport.h-16 then return end
labelCount=labelCount+1;local f=labelPool[labelCount]
if not f then f=overlay:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");labelPool[labelCount]=f end
f:ClearAllPoints();f:SetPoint("TOPLEFT",overlay,"TOPLEFT",x,-y);f:SetSize(math.min(100,stage.viewport.w-x),18);f:SetJustifyH("LEFT")
f:SetText(text);f:SetTextColor(color[1],color[2],color[3],1);f:Show()
end
local function worldLine(a,b,color,width,axis)
local da=M.dot(M.sub(a,stage.camera),stage.forward);local db=M.dot(M.sub(b,stage.camera),stage.forward)
local near=math.max(.03,stage.frame._igNear or.03)
if da<near and db<near then return end
if da<near then a=M.add(a,M.sub(b,a),(near-da)/(db-da))elseif db<near then b=M.add(b,M.sub(a,b),(near-db)/(da-db))end
local x1,y1=stage.project(a);local x2,y2=stage.project(b);screenLine(x1,y1,x2,y2,color,width,axis)
end
function stage.hitGizmo(x,y)
stage.renderGuides()
local best,dist
for _,line in ipairs(stage.gizmoSegments)do
local d=segmentDistance(x,y,line.x1,line.y1,line.x2,line.y2)
if d<=8 and(not dist or d<dist)then best,dist=line.axis,d end
end
return best
end
function stage.renderGuides()
if not stage.guidesDirty then return end;stage.guidesDirty=false
lineCount,labelCount,groundCount=0,0,0;stage.gizmoSegments={}
local guide=stage.guides
if not stage.editing or not guide.enabled or not stage.camera then overlay:Hide();ground:Hide();return end
overlay:ClearAllPoints();overlay:SetPoint("TOPLEFT",stage.root,"TOPLEFT",stage.viewport.x,-stage.viewport.y);overlay:SetSize(stage.viewport.w,stage.viewport.h);overlay:Show()
ground:ClearAllPoints();ground:SetPoint("TOPLEFT",stage.root,"TOPLEFT",stage.viewport.x,-stage.viewport.y);ground:SetSize(stage.viewport.w,stage.viewport.h);ground:Show()
local target=guide.target or{x=0,y=0,z=0}
if guide.grid~=false then
drawingGround=true
local distance=M.length(M.sub(stage.camera,target));local step=10^math.floor(math.log(math.max(.01,distance/2))/math.log(10))
local cx,cy=math.floor(target.x/step)*step,math.floor(target.y/step)*step;local extent=step*10
for i=-10,10 do
worldLine({x=cx+i*step,y=cy-extent,z=0},{x=cx+i*step,y=cy+extent,z=0},colors.grid)
worldLine({x=cx-extent,y=cy+i*step,z=0},{x=cx+extent,y=cy+i*step,z=0},colors.grid)
end
worldLine({x=cx-extent,y=0,z=0},{x=cx+extent,y=0,z=0},colors.x,2)
worldLine({x=0,y=cy-extent,z=0},{x=0,y=cy+extent,z=0},colors.y,2)
worldLine({x=0,y=0,z=0},{x=0,y=0,z=step*3},colors.z,2)
drawingGround=false
label("网格 "..string.format("%.2g",step).." 单位",12,stage.viewport.h-25,{.7,.76,.8})
end
local c=stage.referenceCamera
if c and M.length(M.sub(c,stage.camera))>.2 then
local f={x=math.cos(c.yaw)*math.cos(c.pitch),y=math.sin(c.yaw)*math.cos(c.pitch),z=math.sin(c.pitch)}
local r={x=math.sin(c.yaw),y=-math.cos(c.yaw),z=0};local u={x=-math.cos(c.yaw)*math.sin(c.pitch),y=-math.sin(c.yaw)*math.sin(c.pitch),z=math.cos(c.pitch)}
local rawRight=r
r=M.add({x=r.x*math.cos(c.roll),y=r.y*math.cos(c.roll),z=r.z*math.cos(c.roll)},u,math.sin(c.roll))
u=M.add({x=u.x*math.cos(c.roll),y=u.y*math.cos(c.roll),z=u.z*math.cos(c.roll)},rawRight,-math.sin(c.roll))
local center=M.add(c,f,1.2);local h=math.tan(c.fov/2)*1.2;local w=h*(stage.document.width/stage.document.height)
local points={M.add(M.add(center,r,-w),u,-h),M.add(M.add(center,r,w),u,-h),M.add(M.add(center,r,w),u,h),M.add(M.add(center,r,-w),u,h)}
for i=1,4 do worldLine(c,points[i],colors.camera);worldLine(points[i],points[i%4+1],colors.camera)end
local x,y=stage.project(c);if x then label("主摄像机",x,y,colors.camera)end
end
local h=stage.actors[guide.selected]
if h and h.ready and h.bounds and stage.isVisible(guide.selected)then
local points=corners(h.bounds);for i,p in ipairs(points)do points[i]=stage.worldPoint(h.model,p)end
for _,e in ipairs(edges)do worldLine(points[e[1]],points[e[2]],colors.selected,1.5)end
local p=h.model.position;local px,py=stage.project(p);local rx,ry=stage.project(M.add(p,stage.right))
if px and rx then
local length=70/math.max(1,math.sqrt((rx-px)^2+(ry-py)^2));local mode=guide.tool or"move"
stage.gizmoOrigin={x=px,y=py};stage.gizmoLength=length
for _,axis in ipairs({"x","y","z"})do
local color=guide.axis==axis and colors.selected or colors[axis]
if mode=="rotate"then
local a,b=axis=="x"and axes.y or axes.x,axis=="z"and axes.y or axes.z
for i=1,40 do local t1,t2=(i-1)*math.pi/20,i*math.pi/20
worldLine(M.add(M.add(p,a,math.cos(t1)*length),b,math.sin(t1)*length),M.add(M.add(p,a,math.cos(t2)*length),b,math.sin(t2)*length),color,2,axis)
end
else
local endpoint=M.add(p,axes[axis],length);worldLine(p,endpoint,color,3,axis)
local x,y=stage.project(endpoint)
if x then
if mode=="scale"then
screenLine(x-4,y-4,x+4,y-4,color,2,axis);screenLine(x+4,y-4,x+4,y+4,color,2,axis)
screenLine(x+4,y+4,x-4,y+4,color,2,axis);screenLine(x-4,y+4,x-4,y-4,color,2,axis)
else
local dx,dy=x-px,y-py;local len=math.sqrt(dx*dx+dy*dy)
if len>1 then dx,dy=dx/len,dy/len;screenLine(x,y,x-dx*10+dy*5,y-dy*10-dx*5,color,2,axis);screenLine(x,y,x-dx*10-dy*5,y-dy*10+dx*5,color,2,axis)end
end
label(axis:upper(),x+6,y+4,color)
end
end
end
end
end
local x,y=stage.viewport.w-49,48
for _,axis in ipairs({"x","y","z"})do
local dx,dy=M.dot(axes[axis],stage.right)*28,-M.dot(axes[axis],stage.up)*28
screenLine(x,y,x+dx,y+dy,colors[axis],2);label(axis:upper(),x+dx+3,y+dy-8,colors[axis])
end
for i=lineCount+1,#linePool do linePool[i]:Hide()end
for i=groundCount+1,#groundPool do groundPool[i]:Hide()end
for i=labelCount+1,#labelPool do labelPool[i]:Hide()end
stage.guideLineCount=lineCount+groundCount
end
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local function call(o,k,...)
if not o or type(o[k])~="function"then return false,"unsupported: "..k end
return G.pcall(o[k],o,...)
end
local function required(o,k,...)
local ok,result=call(o,k,...);if not ok or result==false then error("model API: "..k.." / "..tostring(result))end
return result
end
function E.newModelScene(session,parent)
local cache=E.modelSceneCache or{pool={}};E.modelSceneCache=cache
local self={actors={},pool=cache.pool,pending={},hidden={},errors={},disposed=false,frozen=true,counters={pointerEvents=0,pointerMoves=0,documents=0,transforms=0,resourcePolls=0,backgrounds=0,lights=0,visibility=0,loads=0}}
local loadFrame,loadBudget;local loadQueue,loadHead={},1
local root=cache.root or G.CreateFrame("Frame",nil,parent);cache.root=root;self.root=root;root:SetParent(parent);root:Show()
root:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0);root:SetSize(session.content.viewport.width,session.content.viewport.height);root:EnableMouse(false)
local frame=cache.frame or G.CreateFrame("ModelScene",nil,root);cache.frame=frame;self.frame=frame;frame:Show()
frame:SetFrameLevel(parent:GetFrameLevel()+20);frame:EnableMouse(false)
call(frame,"SetClipsChildren",true);call(frame,"SetAllowOverlappedModels",true)
call(frame,"ClearFog")
local bg=cache.bg or G.CreateFrame("Frame",nil,root);cache.bg=bg;bg:SetFrameLevel(parent:GetFrameLevel()+18);bg:EnableMouse(false)
local color=cache.color or bg:CreateTexture(nil,"BACKGROUND");cache.color=color;color:SetAllPoints(bg)
local texture=cache.texture or bg:CreateTexture(nil,"ARTWORK");cache.texture=texture;texture:SetAllPoints(bg)
local input=cache.input or G.CreateFrame("Frame",nil,root);cache.input=input;self.inputFrame=input;input:SetFrameLevel(parent:GetFrameLevel()+25);input:Show()
input:EnableMouse(true);call(input,"EnableMouseWheel",true)
local gesture,lastX,lastY,handler,dispatching
local function cursor()
if not G.GetCursorPosition or not frame.GetLeft or not frame:GetLeft()then return end
local x,y=G.GetCursorPosition();local scale=frame:GetEffectiveScale()
return x/scale-frame:GetLeft(),frame:GetTop()-y/scale
end
local function emit(phase,button,delta)
local x,y=cursor();if not x then return end
local event={phase=phase,button=button,x=x,y=y,dx=x-(lastX or x),dy=y-(lastY or y),delta=delta,
shift=G.IsShiftKeyDown and G.IsShiftKeyDown()or false,ctrl=G.IsControlKeyDown and G.IsControlKeyDown()or false}
lastX,lastY=x,y
if handler and not dispatching then
self.counters.pointerEvents=self.counters.pointerEvents+1
if phase=="move"then self.counters.pointerMoves=self.counters.pointerMoves+1 end
dispatching=true;session.safe("model_pointer",handler,event);dispatching=false
end
end
input:SetScript("OnMouseDown",function(_,button)lastX,lastY=cursor();gesture=button;emit("down",button)end)
input:SetScript("OnMouseUp",function(_,button)gesture=nil;emit("up",button)end)
input:SetScript("OnMouseWheel",function(_,delta)emit("wheel",nil,delta)end)
function self.cancelPointer()local old,active=gesture,gesture or self.freePointer;gesture=nil;self.freePointer=false;if active then emit("cancel",old)end;lastX,lastY=nil,nil end
input:SetScript("OnHide",self.cancelPointer)
function self.onPointer(fn)handler=fn end
self.pointerPosition=cursor
function self.trackPointer(enabled)self.freePointer=enabled;lastX,lastY=cursor()end
function self.setInteractive(enabled)
if self.editing==enabled then return end
self.editing=enabled;input:EnableMouse(enabled);call(input,"EnableMouseWheel",enabled)
if enabled then call(frame,"SetPaused",false,false);self.frozen=false
else
self.cancelPointer();self.freePointer=false;self.freezeAt=session.host.now()+.05
if self.guidesFrame then self.guidesFrame:Hide()end
if self.groundGuidesFrame then self.groundGuidesFrame:Hide()end
end
self.guidesDirty=true
end
local function invalidateFrame()
if self.frozen then call(frame,"SetPaused",false,false);self.frozen=false end
self.freezeAt=session.host.now()+.05
end
function self.setViewport(v)
assert(v.w>0 and v.h>0,"invalid viewport")
local old=self.viewport
if old and old.x==v.x and old.y==v.y and old.w==v.w and old.h==v.h then return end
invalidateFrame()
self.viewport=E.util.copy(v);self.environmentDirty=true
self.guidesDirty=true
for _,f in ipairs({frame,bg,input})do f:ClearAllPoints();f:SetPoint("TOPLEFT",root,"TOPLEFT",v.x,-v.y);f:SetSize(v.w,v.h)end
end
function self.setCamera(c)
local key=E.JSON.encode(c);if key==self.cameraKey then return end;self.cameraKey=key
invalidateFrame()
self.camera=E.util.copy(c);self.environmentDirty=true
self.guidesDirty=true
self.forward,self.right,self.up=E.nativeScene.camera(frame,c)
self.clipDirty=true
end
local function release(h)
if h.model and not self.disposed then invalidateFrame()end
self.pending[h]=nil
h.occluded=false
if h.actor then h.actor:Hide();call(h.actor,"ClearModel")end
if h.lease then h.lease.owner=nil end
h.actor=nil;h.lease=nil;h.key=nil;h.ready=false;h.error=nil;h.model=nil;h.transformKey=nil;h.bounds=nil;h.posedAt=nil;h.desaturation=nil;h.shown=false;h.queued=nil;h.started=nil
end
local function showActor(h)
if not h.actor then return end
local shown=not h.queued and not h.error and not h.occluded and not self.hidden[h.model.id]
if h.shown==shown then return end
h.shown=shown;self.counters.visibility=self.counters.visibility+1
invalidateFrame()
if shown then h.actor:Show()else h.actor:Hide()end
end
function self.setHidden(ids)
local hidden={}
for id,value in pairs(ids or{})do if value==true and self.actors[id]then hidden[id]=true end end
self.hidden=hidden
for _,h in pairs(self.actors)do showActor(h)end
self.guidesDirty=true;self.clipDirty=true
end
function self.isVisible(id)
return self.actors[id]~=nil and not self.hidden[id]
end
local function applyTransform(h)
local a,m=h.actor,h.model
local key=table.concat({m.position.x,m.position.y,m.position.z,m.rotation.x,m.rotation.y,m.rotation.z,m.scale},":")
if key==h.transformKey then return end
invalidateFrame()
E.nativeScene.transform(a,m)
if not self.environmentDirty then
h.occluded=E.nativeScene.occluded(cache,m,h.bounds);showActor(h)
end
h.transformKey=key;self.guidesDirty=true;self.clipDirty=true
self.counters.transforms=self.counters.transforms+1
end
function self.setTransform(id,transform)
local h=self.actors[id];if not h then return false,"unknown_model"end
for _,key in ipairs({"position","rotation"})do
local v=transform[key];local limit=key=="position"and 1000 or math.pi*2
if type(v)~="table"then return false,"invalid_transform"end
for _,axis in ipairs({"x","y","z"})do if not E.util.finite(v[axis])or math.abs(v[axis])>limit then return false,"invalid_transform"end end
end
if not E.util.finite(transform.scale)or transform.scale<.01 or transform.scale>100 then return false,"invalid_scale"end
h.model.position=E.util.copy(transform.position);h.model.rotation=E.util.copy(transform.rotation);h.model.scale=transform.scale
if h.ready then applyTransform(h)end;return true
end
function self.setDocument(doc)
if self.disposed then return false,"session_stopped"end
local d,why=E.validateSceneDocument(doc);if not d then return false,why end
self.counters.documents=self.counters.documents+1
self.document=d;self.errors={};self.setCamera(d.camera);self.guidesDirty=true;self.clipDirty=true;self.environmentDirty=true
local backgroundKey=E.JSON.encode(d.background)
if backgroundKey~=self.backgroundKey then
invalidateFrame()
self.backgroundKey=backgroundKey;self.backgroundError=nil;self.counters.backgrounds=self.counters.backgrounds+1
color:SetColorTexture(d.background.color[1],d.background.color[2],d.background.color[3],1)
if d.background.fileID>0 then
local ok,accepted=call(texture,"SetTexture",d.background.fileID)
if not ok or accepted==false then self.backgroundError="背景贴图无法加载；请检查 FileDataID"end
texture:Show()
else texture:Hide()end
end
local lightKey=E.JSON.encode({d.filter.tint,d.filter.exposure})
if lightKey~=self.lightKey then invalidateFrame();E.nativeScene.light(frame,d.filter);self.lightKey=lightKey;self.counters.lights=self.counters.lights+1 end
local keep={};for _,m in ipairs(d.models)do keep[m.id]=true end
for id,h in pairs(self.actors)do if not keep[id]then release(h);self.actors[id]=nil;self.hidden[id]=nil end end
loadQueue={};loadHead=1
for _,m in ipairs(d.models)do
local h=self.actors[m.id]
if not h then
h={}
self.actors[m.id]=h
end
local key=E.JSON.encode({source=m.source,equipment=m.equipment,animation=m.animation,poseTime=m.poseTime})
if key~=h.key then
release(h);h.key=key;h.queued=true
end
if h.queued then loadQueue[#loadQueue+1]=h end
h.model=m;local a=h.actor
showActor(h)
if h.ready then applyTransform(h)end
if not h.queued and h.desaturation~=d.filter.desaturation then invalidateFrame();call(a,"SetDesaturation",d.filter.desaturation);h.desaturation=d.filter.desaturation end
end
self.updateResources();return true
end
function self.update()
if self.disposed then return end
local scale=math.max(.1,math.min(parent:GetWidth()/session.content.viewport.width,parent:GetHeight()/session.content.viewport.height))
if self.scale~=scale then root:SetScale(scale);self.scale=scale end
if self.width~=session.content.viewport.width or self.height~=session.content.viewport.height then
self.width,self.height=session.content.viewport.width,session.content.viewport.height;root:SetSize(self.width,self.height)
end
if session.paused then self.cancelPointer()end
if(gesture or self.freePointer)and not session.paused and not dispatching then
if gesture and G.IsMouseButtonDown and not G.IsMouseButtonDown(gesture)then local old=gesture;gesture=nil;emit("up",old)
else local x,y=cursor();if x and(x~=lastX or y~=lastY)then emit("move",gesture)end end
end
self.updateResources()
if self.renderGuides then self.renderGuides()end
end
function self.updateResources()
if self.disposed then return end
local serial=session.frameSerial or 0
if loadFrame~=serial then loadFrame=serial;loadBudget=E.SCENE_LOADS_PER_FRAME end
while loadBudget>0 and loadHead<=#loadQueue do
local h=loadQueue[loadHead];loadHead=loadHead+1
if h.model and h.queued then
loadBudget=loadBudget-1;h.queued=nil;h.started=session.host.now();self.counters.loads=self.counters.loads+1
local lease
for _,p in ipairs(self.pool)do if not p.owner then lease=p;break end end
if not lease then
assert(#self.pool<E.SCENE_MODEL_LIMIT,"model budget")
lease={actor=frame:CreateActor("IGStageActor"..(#self.pool+1))};self.pool[#self.pool+1]=lease
end
lease.owner=h;h.lease=lease;h.actor=lease.actor;self.pending[h]=true
local a,m=h.actor,h.model;invalidateFrame()
call(a,"SetUseCenterForOrigin",false,false,false);call(a,"SetAutoDress",false)
call(a,"SetScale",1);call(a,"SetPosition",0,0,0);call(a,"SetYaw",0);call(a,"SetPitch",0);call(a,"SetRoll",0);call(a,"SetAlpha",.01);a:Show();h.shown=true
local ok,result=call(a,m.source.kind=="fileID"and"SetModelByFileID"or"SetModelByCreatureDisplayID",m.source.id)
if not ok or result==false then h.error="模型 ID 无法加载"end
call(a,"SetDesaturation",self.document.filter.desaturation);h.desaturation=self.document.filter.desaturation
showActor(h)
end
end
for h in pairs(self.pending)do
self.counters.resourcePolls=self.counters.resourcePolls+1
if not h.queued and not h.ready and not h.error then
local ok,loaded=call(h.actor,"IsLoaded")
if ok and loaded and not h.posedAt then
local a,m=h.actor,h.model
local applied,err=G.pcall(E.nativeScene.pose,a,m)
if applied then h.posedAt=session.host.now()else h.error=tostring(err)end
elseif h.posedAt and session.host.now()>h.posedAt then
h.bounds=E.modelSceneReadBounds(h.actor)
if h.bounds then h.ready=true;applyTransform(h);call(h.actor,"SetAlpha",1);self.guidesDirty=true;self.freezeAt=session.host.now()+.1
session.perf.note("model_scene.ready",{id=h.model.id,source=E.util.copy(h.model.source),bounds=E.util.copy(h.bounds),seconds=session.host.now()-h.started})
elseif session.host.now()-h.started>8 then h.error="模型边界未就绪，请检查 ID"end
elseif session.host.now()-h.started>8 then h.error="模型加载超时；检查 ID 后重试"end
end
if h.error then showActor(h);session.perf.note("model_scene.error",{id=h.model.id,reason=h.error})end
if h.ready or h.error then self.pending[h]=nil end
end
if self.clipDirty and self.camera then
E.nativeScene.clipping(frame,self.camera,self.document and self.document.models,function(id)local h=self.actors[id];return h and h.bounds end,self.isVisible)
self.clipDirty=false
end
if self.environmentDirty and self.document then
self.environmentDirty=false
self.environmentError=E.nativeScene.environment(cache,bg,frame,self.document,self.camera,
self.forward,self.right,self.up,self.viewport.w,self.viewport.h)
for _,h in pairs(self.actors)do
if h.ready then h.occluded=E.nativeScene.occluded(cache,h.model,h.bounds);showActor(h)end
end
end
if not self.editing and not self.frozen and self.freezeAt and session.host.now()>=self.freezeAt then
if not next(self.pending)and loadHead>#loadQueue then call(frame,"SetPaused",true,false);self.frozen=true end
end
end
function self.status()
local out={ready=0,pending=0,hidden=0,errors={}}
if self.backgroundError then out.errors[1]=self.backgroundError end
if self.environmentError then out.errors[#out.errors+1]=self.environmentError end
for id,h in pairs(self.actors)do
if self.hidden[id]then out.hidden=out.hidden+1 end
if h.error then out.errors[#out.errors+1]=h.model.name..": "..h.error
elseif h.ready then out.ready=out.ready+1 else out.pending=out.pending+1 end
end
return out
end
function self.diagnostics()
local function native(object,method)
local ok,a,b,c=call(object,method);if not ok then return nil end
local out={};for _,value in ipairs({a,b,c})do if E.util.finite(value)or type(value)=="boolean"then out[#out+1]=value end end
return out
end
local out={camera=E.util.copy(self.camera),viewport=E.util.copy(self.viewport),editing=self.editing,frozen=self.frozen,
counters=E.util.copy(self.counters),status=self.status(),actors={},actorsOmitted=0,clip={near=frame._igNear,far=frame._igFar},guideLines=self.guideLineCount or 0,
hostFPS=session.host.fps(),nativeCamera={position=native(frame,"GetCameraPosition"),forward=native(frame,"GetCameraForward"),right=native(frame,"GetCameraRight"),up=native(frame,"GetCameraUp")},
frame={width=frame:GetWidth(),height=frame:GetHeight(),scale=frame:GetEffectiveScale(),shown=frame:IsShown()}}
for id,h in pairs(self.actors)do
if#out.actors>=64 then out.actorsOmitted=out.actorsOmitted+1 else
local ok,fileID=call(h.actor,"GetModelFileID");local loaded,ready=call(h.actor,"IsLoaded")
local p=h.model.position;local x,y,depth=self.project(p)
out.actors[#out.actors+1]={id=id,source=E.util.copy(h.model.source),position=E.util.copy(p),scale=h.model.scale,
ready=h.ready,hidden=self.hidden[id]==true,error=h.error,bounds=E.util.copy(h.bounds),fileID=ok and E.util.finite(fileID)and fileID or nil,
nativeLoaded=loaded and ready==true,nativePosition=native(h.actor,"GetPosition"),nativeScale=native(h.actor,"GetScale"),nativeAlpha=native(h.actor,"GetAlpha"),screen={x=x,y=y,depth=depth}}
end
end
out.status.errorCount=#out.status.errors;for i=#out.status.errors,17,-1 do out.status.errors[i]=nil end
local env=cache.environment
if env and env.world then out.geometry={triangles=#env.world,visible=env.total,drawn=env.drawn}end
return out
end
function self.project(p)
local ok,x,y,depth=call(frame,"Project3DPointTo2D",p.x,p.y,p.z)
if not ok or not E.util.finite(x)or not E.util.finite(y)or not E.util.finite(depth)or depth<=0 then return end
local scale=frame:GetEffectiveScale();return x/scale,self.viewport.h-y/scale,depth
end
function self.dragDelta(position,dx,dy,axis)
local depth=(position.x-self.camera.x)*self.forward.x+(position.y-self.camera.y)*self.forward.y+(position.z-self.camera.z)*self.forward.z
local factor=2*math.max(.1,depth)*math.tan(self.camera.fov/2)/self.viewport.h
local px,py=self.project(position)
local v={x=0,y=0,z=0}
if axis and axis~="screen"then
local p=E.util.copy(position);p[axis]=p[axis]+1;local ax,ay=self.project(p)
local length=px and ax and((ax-px)^2+(ay-py)^2)or 0
v[axis]=length>.01 and(dx*(ax-px)+dy*(ay-py))/length or-dy*factor
else
local function offset(b)return{x=position.x+b.x,y=position.y+b.y,z=position.z+b.z}end
local rx,ry=self.project(offset(self.right));local ux,uy=self.project(offset(self.up))
local horizontal,vertical=dx*factor,-dy*factor
if px and rx and ux then
rx,ry,ux,uy=rx-px,ry-py,ux-px,uy-py
local determinant=rx*uy-ux*ry
if math.abs(determinant)>.001 then horizontal=(dx*uy-ux*dy)/determinant;vertical=(rx*dy-dx*ry)/determinant end
end
for _,k in ipairs({"x","y","z"})do v[k]=self.right[k]*horizontal+self.up[k]*vertical end
end
return v
end
function self.capturePlayer()
self.probe=self.probe or cache.probe
if not self.probe then self.probe=G.CreateFrame("PlayerModel",nil,root);cache.probe=self.probe;self.probe:SetSize(32,32);self.probe:SetAlpha(0)end
local probe=self.probe
if not self.playerRequested then
probe:Show()
local ok,why=call(probe,"SetUnit","player");if not ok or why==false then return nil,"当前客户端不能读取自身模型"end
self.playerProbe=self.playerProbe or cache.playerProbe or frame:CreateActor("IGStagePlayerProbe");cache.playerProbe=self.playerProbe
local a=self.playerProbe;call(frame,"SetPaused",false,false);self.frozen=false;self.freezeAt=nil
call(a,"SetAlpha",0);local loaded,accepted=call(a,"SetModelByUnit","player",false,true)
if not loaded or accepted==false then return nil,"当前客户端不能读取自身装备"end
a:Show();self.playerRequested=true
end
local got,display=call(probe,"GetDisplayInfo")
if not got or not E.util.finite(display)or display<=0 then return nil,"自身模型尚未载入，请稍后重试"end
local a=self.playerProbe
local loaded,ready=call(a,"IsLoaded");if not loaded or not ready then return nil,"正在读取自身装备，请稍后再次点击导入"end
local equipment={}
for slot=1,19 do
local read,info=call(a,"GetItemTransmogInfo",slot)
if not read then return nil,"客户端不支持保存装备外观"end
equipment[#equipment+1]={slot=slot,appearanceID=info and info.appearanceID or 0,secondaryAppearanceID=info and info.secondaryAppearanceID or 0,illusionID=info and info.illusionID or 0}
end
a:Hide();probe:Hide();self.playerRequested=false;self.freezeAt=session.host.now()+.05
return{source={kind="creatureDisplayID",id=display},equipment=equipment}
end
function self.dispose()
if self.disposed then return end;self.disposed=true;gesture=nil;handler=nil
E.nativeScene.clearEnvironment(cache)
for _,h in pairs(self.actors)do release(h)end;loadQueue={};loadHead=1
if self.playerProbe then self.playerProbe:Hide();call(self.playerProbe,"ClearModel")end
if self.probe then self.probe:Hide();call(self.probe,"ClearModel")end
for _,event in ipairs({"OnMouseDown","OnMouseUp","OnMouseWheel","OnHide"})do input:SetScript(event,nil)end
root:Hide();frame:Hide();input:Hide()
if self.guidesFrame then self.guidesFrame:Hide()end
if self.groundGuidesFrame then self.groundGuidesFrame:Hide()end
end
session.scope.add(self.dispose)
self.setViewport({x=0,y=0,w=640,h=480})
E.attachModelSceneTools(self,session,cache)
return self
end
function E.installModelSceneContext(ctx,session,view)
ctx.modelScene={validate=E.validateSceneDocument,math=E.modelSceneMath,maxModels=E.SCENE_MODEL_LIMIT,create=function()
if session.stopping then return nil,"session_stopped"end
if not session.modelScene then session.modelScene=E.newModelScene(session,view.canvas)end
return session.modelScene
end}
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local floor,char,byte=math.floor,string.char,string.byte
local alphabet="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()"
local inverse={};for i=1,64 do inverse[alphabet:sub(i,i)]=i-1 end
local function unprint(text)
local out,acc,bits={},0,0
for i=1,#text do local v=inverse[text:sub(i,i)];assert(v,"invalid snapshot encoding")
acc=acc+v*2^bits;bits=bits+6
if bits>=8 then out[#out+1]=char(acc%256);acc=floor(acc/256);bits=bits-8 end
end
assert(acc==0 and bits<6,"invalid snapshot padding");return table.concat(out)
end
local function reader(raw)
local r={pos=1}
function r.bytes(n)assert(n>=0 and r.pos+n-1<=#raw,"truncated snapshot");local s=raw:sub(r.pos,r.pos+n-1);r.pos=r.pos+n;return s end
function r.var()
local n,m=0,1
for i=1,5 do local b=byte(r.bytes(1));n=n+(b%128)*m
if b<128 then assert(n<=4294967295,"integer overflow");return n end;m=m*128
end
error("invalid varint")
end
function r.word()local a,b,c,d=byte(r.bytes(4),1,4);return a*16777216+b*65536+c*256+d end
function r.num()
local tag=r.var()
if tag>0 then tag=tag-1;return tag%2==0 and tag/2 or-(tag+1)/2 end
local hi,lo=r.word(),r.word();local sign=hi>=2147483648 and-1 or 1
local exponent=floor(hi/1048576)%2048;assert(exponent<2047,"nonfinite snapshot")
local fraction=(hi%1048576)*4294967296+lo
return sign*(exponent==0 and fraction*2^-1074 or(1+fraction/4503599627370496)*2^(exponent-1023))
end
function r.text()local n=r.var();assert(n<=120,"snapshot text limit");return r.bytes(n)end
return r
end
local function checksum(raw)
local a,b=1,0;for i=1,#raw do a=(a+byte(raw,i))%65521;b=(b+a)%65521 end;return b*65536+a
end
local function decompress(raw,size)
local r=reader(raw);local out={}
while#out<size do
local flags=byte(r.bytes(1))
for bit=0,7 do
if#out==size then assert(floor(flags/2^bit)==0,"trailing flags");break end
if floor(flags/2^bit)%2==1 then
local a,b=byte(r.bytes(2),1,2);local code=a*256+b;local distance,length=floor(code/16)+1,code%16+3
assert(distance<=#out and#out+length<=size,"invalid snapshot reference")
for _=1,length do out[#out+1]=out[#out-distance+1]end
else out[#out+1]=r.bytes(1)end
end
end
assert(r.pos==#raw+1,"trailing compressed data");return table.concat(out)
end
local function unpackDocument(raw,hasGeometry)
local r=reader(raw);local d={schema=1,title=r.text(),width=r.var(),height=r.var(),camera={},background={color={}},filter={tint={}},models={}}
for _,k in ipairs({"x","y","z","yaw","pitch","roll","fov"})do d.camera[k]=r.num()end
for i=1,3 do d.background.color[i]=r.num()end;d.background.fileID=r.var()
for i=1,3 do d.filter.tint[i]=r.num()end;d.filter.exposure=r.num();d.filter.desaturation=r.num()
local count=r.var();assert(count<=E.SCENE_MODEL_LIMIT,"prototype limit");local prototypes={}
for i=1,count do
local kind=r.var();assert(kind<=1,"invalid source")
local p={source={kind=kind==1 and"fileID"or"creatureDisplayID",id=r.var()},animation=r.var(),poseTime=r.num(),equipment={}}
local n=r.var();assert(n<=19,"equipment limit")
for j=1,n do p.equipment[j]={slot=r.var(),appearanceID=r.var(),secondaryAppearanceID=r.var(),illusionID=r.var()}end;prototypes[i]=p
end
count=r.var();assert(count<=E.SCENE_MODEL_LIMIT,"model limit")
for i=1,count do
local p=prototypes[r.var()];assert(p,"unknown prototype");local m=E.util.copy(p)
local flags=r.var();assert(flags<=127,"invalid transform flags");local v={0,0,0,0,0,0,1}
for j=1,7 do if floor(flags/2^(j-1))%2==1 then v[j]=r.num()end end
m.id="photo_"..i;m.name="";m.position={x=v[1],y=v[2],z=v[3]};m.rotation={x=v[4],y=v[5],z=v[6]};m.scale=v[7];d.models[i]=m
end
if hasGeometry then d.geometry=E.JSON.decode(r.bytes(r.var()),E.SCENE_DATA_LIMIT)end
assert(r.pos==#raw+1,"trailing snapshot data");return d
end
E.snapshotCodec={checksum=checksum}
function E.snapshotCodec.decode(payload)
local ok,document=G.pcall(function()
assert(type(payload)=="string"and#payload<=E.SCENE_PAYLOAD_LIMIT,"snapshot size limit")
local mode=payload:sub(1,3);assert(mode:match("^S[23][zr]$"),"unknown snapshot version")
local decoded=unprint(payload:sub(4));local r=reader(decoded);local size=r.var();assert(size<=E.SCENE_DATA_LIMIT,"decoded snapshot limit")
local sum=r.word();local body=decoded:sub(r.pos)
local raw=mode:sub(3)=="z"and decompress(body,size)or body
assert(#raw==size and checksum(raw)==sum,"snapshot checksum mismatch")
return unpackDocument(raw,mode:sub(2,2)=="3")
end)
if not ok then return nil,tostring(document)end
return E.validateSceneDocument(document)
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local floor,char,byte=math.floor,string.char,string.byte
local alphabet="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()"
local checksum=E.snapshotCodec.checksum
local function printable(raw)
local out,acc,bits={},0,0
for i=1,#raw do acc=acc+byte(raw,i)*2^bits;bits=bits+8
while bits>=6 do out[#out+1]=alphabet:sub(acc%64+1,acc%64+1);acc=floor(acc/64);bits=bits-6 end
end
if bits>0 then out[#out+1]=alphabet:sub(acc+1,acc+1)end
return table.concat(out)
end
local function writer()
local chunks={};local w={}
function w.bytes(s)chunks[#chunks+1]=s end
function w.var(n)
assert(n>=0 and n==floor(n)and n<=4294967295,"invalid integer")
repeat local b=n%128;n=floor(n/128);w.bytes(char(b+(n>0 and 128 or 0)))until n==0
end
function w.word(n)w.bytes(char(floor(n/16777216)%256,floor(n/65536)%256,floor(n/256)%256,n%256))end
function w.num(n)
if n==floor(n)and math.abs(n)<=2147483647 then w.var((n>=0 and n*2 or-n*2-1)+1);return end
w.var(0)
local sign=n<0 and 2147483648 or 0;n=math.abs(n)
local m,e=G.math.frexp(n);local exponent=e+1022;local fraction
if exponent<=0 then exponent=0;fraction=n/2^-1074 else fraction=(m*2-1)*4503599627370496 end
w.word(sign+exponent*1048576+floor(fraction/4294967296));w.word(fraction%4294967296)
end
function w.text(s)w.var(#s);w.bytes(s)end
function w.result()return table.concat(chunks)end
return w
end
local function compress(raw)
local out,last,previous={},{},{};local pos=1
while pos<=#raw do
local flags,index=0,#out+1;out[index]=""
for bit=0,7 do
if pos>#raw then break end
local length,distance=0,0;local candidate=last[raw:sub(pos,pos+2)];local tries=0
while candidate and pos-candidate<=4096 and tries<12 do
local n=0;while n<18 and pos+n<=#raw and byte(raw,candidate+n)==byte(raw,pos+n)do n=n+1 end
if n>length then length,distance=n,pos-candidate end
if n==18 then break end;candidate=previous[candidate];tries=tries+1
end
if length>=3 then
flags=flags+2^bit;local code=(distance-1)*16+length-3;out[#out+1]=char(floor(code/256),code%256)
else length=1;out[#out+1]=raw:sub(pos,pos)end
for p=pos,pos+length-1 do local key=raw:sub(p,p+2);previous[p]=last[key];last[key]=p end
pos=pos+length
end
out[index]=char(flags)
end
return table.concat(out)
end
local function pack(d)
local w=writer();w.text(d.title);w.var(d.width);w.var(d.height)
for _,k in ipairs({"x","y","z","yaw","pitch","roll","fov"})do w.num(d.camera[k])end
for _,n in ipairs(d.background.color)do w.num(n)end;w.var(d.background.fileID)
for _,n in ipairs(d.filter.tint)do w.num(n)end;w.num(d.filter.exposure);w.num(d.filter.desaturation)
local prototypes,keys,indices={},{},{}
for _,m in ipairs(d.models)do
local key=E.JSON.encode({m.source,m.animation,m.poseTime,m.equipment})
if not keys[key]then prototypes[#prototypes+1]=m;keys[key]=#prototypes end
indices[#indices+1]=keys[key]
end
w.var(#prototypes)
for _,m in ipairs(prototypes)do
w.var(m.source.kind=="fileID"and 1 or 0);w.var(m.source.id);w.var(m.animation);w.num(m.poseTime);w.var(#m.equipment)
for _,e in ipairs(m.equipment)do for _,k in ipairs({"slot","appearanceID","secondaryAppearanceID","illusionID"})do w.var(e[k])end end
end
w.var(#d.models)
for i,m in ipairs(d.models)do
w.var(indices[i]);local v={m.position.x,m.position.y,m.position.z,m.rotation.x,m.rotation.y,m.rotation.z,m.scale-1};local flags=0
for j,n in ipairs(v)do if n~=0 then flags=flags+2^(j-1)end end;w.var(flags)
for j,n in ipairs(v)do if n~=0 then w.num(j==7 and m.scale or n)end end
end
if d.geometry then w.text(E.JSON.encode(d.geometry))end
return w.result()
end
function E.snapshotCodec.encode(document)
local d,why=E.validateSceneDocument(document);if not d then return nil,why end
local ok,payload,stats=G.pcall(function()
local raw=pack(d);assert(#raw<=E.SCENE_DATA_LIMIT,"snapshot limit");local compressed=compress(raw)
local useCompressed=#compressed<#raw;local envelope=writer();envelope.var(#raw);envelope.word(checksum(raw));envelope.bytes(useCompressed and compressed or raw)
local result=(d.geometry and"S3"or"S2")..(useCompressed and"z"or"r")..printable(envelope.result())
return result,{jsonBytes=#E.JSON.encode(d),binaryBytes=#raw,payloadBytes=#result,compression=useCompressed and"LZSS"or"raw"}
end)
if ok then return payload,stats end;return nil,tostring(payload)
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
function E.openSnapshot(args)
local item=args.object;local API=G.TRP3_API
assert(item and item.id==args.classID,"请从背包打开截图")
local class=API.extended.getClass(item.id)
local data=class and class.IN and class.IN.image
local document,why=E.snapshotCodec.decode(data and data.PA and data.PA[1]and data.PA[1].TX);assert(document,why)
local function owned()
if API.inventory.isInTransaction and API.inventory.isInTransaction(item)then return false end
local visited,seen=0,{}
local function find(container,depth)
if type(container)~="table"or seen[container]or depth>32 then return false end;seen[container]=true
for _,o in pairs(container.content or{})do visited=visited+1;if visited>20000 then return false end;if o==item or find(o,depth+1)then return true end end
return false
end
return find(API.inventory.getInventory(),0)
end
local function allowed()
if G.InCombatLockdown()then return false end
local inside,kind=G.IsInInstance();return not inside or kind=="none"or kind=="neighborhood"or kind=="interior"
end
assert(owned()and allowed(),"截图不在背包中、正在交易或当前环境不可打开")
if G.TRP3_ScenePhoto then G.TRP3_ScenePhoto.close()end
local cache=G.TRP3_ScenePhotoCache or{actors={}};G.TRP3_ScenePhotoCache=cache
if not cache.frame then
local f=G.CreateFrame("Frame",nil,G.UIParent);cache.frame=f;f:SetFrameStrata("DIALOG");f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true)
local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(f);bg:SetColorTexture(.025,.035,.045,1)
cache.title=f:CreateFontString(nil,"OVERLAY","GameFontNormal");cache.title:SetPoint("TOPLEFT",12,-10);cache.title:SetJustifyH("LEFT")
cache.close=G.CreateFrame("Button",nil,f,"UIPanelButtonTemplate");cache.close:SetPoint("TOPRIGHT",-8,-6);cache.close:SetSize(28,24);cache.close:SetText("X")
cache.drag=G.CreateFrame("Frame",nil,f);cache.drag:SetPoint("TOPLEFT");cache.drag:SetPoint("TOPRIGHT",f,"TOPRIGHT",-45,0);cache.drag:SetHeight(32);cache.drag:EnableMouse(true);cache.drag:RegisterForDrag("LeftButton")
cache.drag:SetScript("OnDragStart",function()f:StartMoving()end);cache.drag:SetScript("OnDragStop",function()f:StopMovingOrSizing()end)
cache.canvas=G.CreateFrame("Frame",nil,f);cache.canvas:SetPoint("TOPLEFT",f,"TOPLEFT",10,-38);cache.canvas:EnableMouse(false)
cache.color=cache.canvas:CreateTexture(nil,"BACKGROUND");cache.color:SetAllPoints(cache.canvas)
cache.texture=cache.canvas:CreateTexture(nil,"ARTWORK");cache.texture:SetAllPoints(cache.canvas)
cache.scene=G.CreateFrame("ModelScene",nil,cache.canvas);cache.scene:SetAllPoints(cache.canvas);cache.scene:SetFrameLevel(f:GetFrameLevel()+5);cache.scene:EnableMouse(false)
cache.message=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");cache.message:SetPoint("BOTTOMLEFT",12,1);cache.message:SetHeight(16)
end
local frame,scene=cache.frame,cache.scene
local self={frame=frame,scene=scene,document=document,item=item,models={},closed=false};G.TRP3_ScenePhoto=self
function self.close()
if self.closed then return end;self.closed=true
E.nativeScene.clearEnvironment(cache)
frame:SetScript("OnUpdate",nil);frame:SetScript("OnEvent",nil);frame:SetScript("OnHide",nil);frame:UnregisterAllEvents();frame:StopMovingOrSizing()
for _,a in ipairs(cache.actors)do a:Hide();a:ClearModel()end
scene:SetPaused(true,false);frame:Hide();cache.close:SetScript("OnClick",nil)
if G.TRP3_ScenePhoto==self then G.TRP3_ScenePhoto=nil end
end
local ok,err=G.pcall(function()
frame:ClearAllPoints();frame:SetPoint("CENTER");frame:SetSize(document.width+20,document.height+58)
frame:SetScale(math.min(1,(G.UIParent:GetWidth()-20)/(document.width+20),(G.UIParent:GetHeight()-20)/(document.height+58)))
cache.title:SetText(document.title.." · 三维截图");cache.title:SetWidth(document.width-35);cache.message:SetWidth(document.width);cache.message:SetText("载入场景…")
cache.canvas:SetSize(document.width,document.height)
scene:SetSize(document.width,document.height)
cache.color:SetColorTexture(document.background.color[1],document.background.color[2],document.background.color[3],1)
if document.background.fileID>0 then assert(cache.texture:SetTexture(document.background.fileID)~=false,"背景贴图无法加载");cache.texture:Show()else cache.texture:Hide()end
scene:SetPaused(false,false);scene:ClearFog();scene:SetAllowOverlappedModels(true)
local f,r,u=E.nativeScene.camera(scene,document.camera);E.nativeScene.light(scene,document.filter)
local warning=E.nativeScene.environment(cache,cache.canvas,scene,document,document.camera,f,r,u,document.width,document.height)
for i,m in ipairs(document.models)do
self.models[i]={model=m,index=i}
end
local nextWatch,freezeAt=0,nil
local waiting,bounds,nextModel,ready,clipDirty={},{},1,0,true
local function update()
local now=G.GetTime()
if now>=nextWatch then nextWatch=now+.25;if not owned()or not allowed()then self.close();return end end
if self.frozen then return end
for _=1,E.SCENE_LOADS_PER_FRAME do
local h=self.models[nextModel];if not h then break end;nextModel=nextModel+1
h.started=now
local a=cache.actors[h.index]or scene:CreateActor("IGPhotoActor"..h.index);cache.actors[h.index]=a
h.actor=a;a:ClearModel();local m=h.model
a:SetUseCenterForOrigin(false,false,false);a:SetAutoDress(false);a:SetScale(1);a:SetPosition(0,0,0);a:SetYaw(0);a:SetPitch(0);a:SetRoll(0);a:SetAlpha(.01);a:Show()
local accepted
if m.source.kind=="fileID"then accepted=a:SetModelByFileID(m.source.id)else accepted=a:SetModelByCreatureDisplayID(m.source.id)end
assert(accepted~=false,"无法加载模型 "..m.source.id);a:SetDesaturation(document.filter.desaturation)
waiting[h]=true
end
for h in pairs(waiting)do
if h.actor:IsLoaded()and not h.posedAt then E.nativeScene.pose(h.actor,h.model);h.posedAt=now
elseif h.posedAt and now>h.posedAt then
local box=E.modelSceneReadBounds(h.actor)
if box then
bounds[h.model.id]=box;E.nativeScene.transform(h.actor,h.model);h.actor:SetAlpha(1)
if E.nativeScene.occluded(cache,h.model,box)then h.actor:Hide()end
h.ready=true;freezeAt=now+.1;clipDirty=true
end
end
assert(h.ready or now-h.started<8,"场景模型加载失败或超时，请检查客户端资源")
if h.ready then ready=ready+1;waiting[h]=nil end
end
if clipDirty then E.nativeScene.clipping(scene,document.camera,document.models,function(id)return bounds[id]end);clipDirty=false end
if ready==#self.models then
if not freezeAt then freezeAt=now+.1 end
if now>=freezeAt and not self.frozen then scene:SetPaused(true,false);cache.message:SetText(warning or"");self.frozen=true end
else cache.message:SetText("载入场景："..ready.." / "..#self.models)end
end
frame:SetScript("OnUpdate",function()local worked,message=G.pcall(update);if not worked then self.close();G.print("[三维截图] "..tostring(message))end end)
frame:SetScript("OnEvent",self.close);frame:SetScript("OnHide",self.close);cache.close:SetScript("OnClick",self.close)
for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_LEAVING_WORLD","PLAYER_LOGOUT"})do frame:RegisterEvent(event)end
G.TRP3_ScenePhotoWindow=frame
if G.UISpecialFrames then local found=false;for _,name in ipairs(G.UISpecialFrames)do if name=="TRP3_ScenePhotoWindow"then found=true end end;if not found then G.UISpecialFrames[#G.UISpecialFrames+1]="TRP3_ScenePhotoWindow"end end
frame:Show()
end)
if not ok then self.close();error(err)end
return self
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local function fingerprint(value)
local a,b=1,7
for i=1,#value do local byte=value:byte(i);a=(a*131+byte)%2147483647;b=(b*137+byte)%2147483629 end
return#value..":"..string.format("%.0f:%.0f",a,b),string.format("%08x%08x",a,b)
end
function E.installSnapshotContext(ctx,s)
local host,API=s.host,G.TRP3_API
local isPhoto=host.item.id~=s.manifest.rootId
ctx.snapshots={isViewer=isPhoto}
local template
local function readerDefinition()
if template then return template end
local root=API.extended.getClass(s.manifest.rootId)
local doc=root and root.IN and root.IN.ig_snapshot_reader
if not doc or not doc.PA or not doc.PA[1]then return nil,"独立截图查看器定义缺失，请重新导入工坊"end
local ok,value=G.pcall(E.JSON.decode,doc.PA[1].TX,180000)
if not ok or type(value)~="table"or type(value.rootId)~="string"or not value.rootId:match("^P%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x$")or type(value.definition)~="table"then return nil,"截图查看器定义损坏"end
template=value;return template
end
local function registerReader(t)
local old=API.extended.getClass(t.rootId)
local db=G.TRP3_DB
local exists=(API.extended.classExists and API.extended.classExists(t.rootId))or(db and db.global and db.global[t.rootId]~=nil)or(old and not old.missing)
if exists then
if old.TY~="IT"or(old.BA and old.BA.ST)or E.JSON.encode(old.SC)~=E.JSON.encode(t.definition.SC)or E.JSON.encode(old.IN)~=E.JSON.encode(t.definition.IN)then return false,"独立截图定义 ID 冲突，已保留原定义"end
return true
end
if not db or not db.my or not API.extended.registerObject or not API.security.computeSecurity then return false,"TRP3 对象数据库尚未就绪"end
if db.my[t.rootId]then return false,"截图数据库存在未注册定义，已保留原数据"end
local definition=E.util.copy(t.definition)
local ok,why=G.pcall(function()
db.my[t.rootId]=definition
API.security.computeSecurity(t.rootId,definition)
API.extended.registerObject(t.rootId,definition,0)
end)
if not ok then
if db.my[t.rootId]==definition then db.my[t.rootId]=nil end
if db.global and db.global[t.rootId]==definition then db.global[t.rootId]=nil end
return false,tostring(why)
end
return true
end
local function photoDefinition(t,payload,title)
local _,key=fingerprint(t.readerHash..":"..payload)
local id="S"..key;local definition=E.util.copy(t.definition)
for _,wf in pairs(definition.SC)do for _,step in pairs(wf.ST)do for _,effect in ipairs(step.e or{})do
if effect.id=="secure_macro"or effect.id=="script"then effect.args[1]=effect.args[1]:gsub(t.rootId,id)end
end end end
definition.BA.NA="三维截图 · "..title
definition.IN={image={TY="DO",MD={MO="NO"},BA={NA="画面数据"},BT=true,PA={{TX=payload}},SC={},LI={},HA={}}}
return{rootId=id,definition=definition}
end
function ctx.snapshots.read()
if not isPhoto then return nil,"not_snapshot_item"end
if host.read("IG_SCENE_V2")then return E.snapshotCodec.decode(host.read("IG_SCENE_V2"))end
local raw=host.read("IG_SCENE_V1")
if type(raw)~="string"or#raw>60000 then return nil,"截图数据缺失或过大"end
local ok,d=G.pcall(E.JSON.decode,raw,60000)
if not ok then return nil,"截图数据损坏"end
return E.validateSceneDocument(d)
end
function ctx.snapshots.publish(id,document,operationId)
local function fail(reason)return{status="failed",reason=reason}end
if isPhoto or s.stopping or s.saving then return fail("session_busy")end
local owned,reason=host.owned();if not owned then return fail(reason)end
local def=s.content.items[id]
if not def or def.viewer~="scene"or def.stack then return fail("invalid_snapshot_item")end
if type(operationId)~="string"or#operationId<1 or#operationId>100 then return fail("invalid_operation_id")end
local d,why=E.validateSceneDocument(document);if not d then return fail(why)end
local canonical=E.JSON.encode(d)
local signature=fingerprint(canonical)
local op=s.operations[operationId]
if op then
if op.operation~="snapshot"or op.item~=id or(op.payload and op.payload~=canonical)or(not op.payload and op.signature~=signature)then return fail("operation_id_conflict")end
return op.result or{status="unknown",reason="pending_operation_not_retried"}
end
if E.util.count(s.operations)>=128 then return fail("operation_journal_full")end
local payload,storage=E.snapshotCodec.encode(d);if not payload then return fail(storage)end
local t,templateError=readerDefinition();if not t then return fail(templateError)end
t=photoDefinition(t,payload,d.title)
local registered,registerError=registerReader(t);if not registered then return fail(registerError)end
op={operation="snapshot",item=id,signature=signature,receipt=s.id..":"..operationId};s.operations[operationId]=op
local saved,saveError=s.save("snapshot_pending")
if not saved then s.operations[operationId]=nil;return fail(saveError)end
local classID=t.rootId
local called,code,count=G.pcall(API.inventory.addItem,nil,classID,{count=1,vars={IG_SCENE_RECEIPT=op.receipt}},false)
local found=host.findItem(function(o)return o.id==classID and o.vars and o.vars.IG_SCENE_RECEIPT==op.receipt end)
local result
if found then result={status="complete",applied=1,classID=classID,storage=storage}
elseif called and type(code)=="number"and code~=0 and(count or 0)==0 then result=fail("背包已满或容器不接受截图道具")
else result={status="unknown",reason="发放结果不确定，请检查背包；不会自动重试"}end
op.result=result
s.perf.note("snapshot.publish",{classID=classID,status=result.status,storage=storage})
if not s.save("snapshot_receipt")then op.result=nil;return{status="unknown",reason="道具可能已发放，但回执保存失败；请检查背包"}end
return result
end
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
function E.installWindowContext(ctx,session,view)
local frame,cache=view.frame,view.cache
local self={active=false,normal={width=1124,height=718},fullscreen=false};ctx.ui.window=self
local baseResize=ctx.ui.resizeCanvas;local oldUpdate=view.update
local resizing,applying=false,false
local layoutW,layoutH,logicalW,logicalH,outerW,lastSurface,lastModel
if not cache.windowToggle then
cache.windowToggle=G.CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
cache.windowToggle:SetSize(58,24);cache.windowToggle:SetPoint("TOPRIGHT",-44,-8)
cache.windowGrip=G.CreateFrame("Button",nil,frame)
cache.windowGrip:SetPoint("BOTTOMRIGHT",-2,2);cache.windowGrip:SetSize(22,22);cache.windowGrip:EnableMouse(true)
local text=cache.windowGrip:CreateFontString(nil,"OVERLAY","GameFontNormal");text:SetAllPoints(cache.windowGrip);text:SetText("◢")
end
local toggle,grip=cache.windowToggle,cache.windowGrip
toggle:SetFrameLevel(cache.close:GetFrameLevel());grip:SetFrameLevel(cache.close:GetFrameLevel())
toggle:Hide();grip:Hide()
local function bounded(w,h)
local maxW,maxH=G.UIParent:GetWidth(),G.UIParent:GetHeight()
return E.util.clamp(w,math.min(760,maxW),maxW),E.util.clamp(h,math.min(480,maxH),maxH)
end
local function fitRoots()
if not self.enabled then return end
local canvas=view.canvas;local w,h=session.content.viewport.width,session.content.viewport.height
local cw,ch=canvas:GetWidth(),canvas:GetHeight();local sr=view.gameSurface and view.gameSurface.cache.root;local mr=session.modelScene and session.modelScene.root
if layoutW==cw and layoutH==ch and logicalW==w and logicalH==h and outerW==frame:GetWidth()and lastSurface==sr and lastModel==mr then return end
layoutW,layoutH,logicalW,logicalH,outerW,lastSurface,lastModel=cw,ch,w,h,frame:GetWidth(),sr,mr
local scale=math.max(.1,math.min(cw/w,ch/h))
local x,y=(cw/scale-w)/2,(ch/scale-h)/2
for _,root in pairs({surface=sr,model=mr})do
local key=tostring(w)..":"..h..":"..scale..":"..x..":"..y
if root._igWindowLayout~=key then
root:ClearAllPoints();root:SetPoint("TOPLEFT",canvas,"TOPLEFT",x,-y);root:SetScale(scale);root._igWindowLayout=key
end
end
local width=frame:GetWidth()
cache.title:SetWidth(width-(self.active and 125 or 70));cache.logEdit:SetWidth(width-58);cache.logHeader:SetWidth(width-265)
end
local function rememberPosition()
if frame.GetCenter and G.UIParent.GetCenter then
local x,y=frame:GetCenter();local px,py=G.UIParent:GetCenter()
if x and y and px and py then self.normal.x,self.normal.y=x-px,y-py end
end
end
local function notify()
session.perf.note("window.changed",self.state());ctx.save.request("window_preferences")
end
local function cancelInput()
if session.modelScene then session.modelScene.cancelPointer()end
if view.gameSurface then view.gameSurface.blurInputs()end
if ctx.ui.forms then ctx.ui.forms.close()end
end
local function apply()
if not self.active then toggle:Hide();grip:Hide();return end
applying=true;frame:SetScale(1)
if self.fullscreen then
frame:ClearAllPoints();frame:SetPoint("CENTER",G.UIParent,"CENTER",0,0);frame:SetSize(G.UIParent:GetWidth(),G.UIParent:GetHeight())
toggle:SetText("还原");grip:Hide()
else
self.normal.width,self.normal.height=bounded(self.normal.width,self.normal.height)
frame:SetSize(self.normal.width,self.normal.height)
frame:ClearAllPoints();frame:SetPoint("CENTER",G.UIParent,"CENTER",self.normal.x or 0,self.normal.y or 0)
toggle:SetText("全屏");grip:Show()
end
cache.drag:ClearAllPoints();cache.drag:SetPoint("TOPLEFT");cache.drag:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-112,0);cache.drag:SetHeight(33)
if frame.SetResizable then frame:SetResizable(not self.fullscreen)end
if frame.SetResizeBounds then local w,h=bounded(760,480);frame:SetResizeBounds(w,h,G.UIParent:GetWidth(),G.UIParent:GetHeight())end
toggle:Show();outerW=nil;fitRoots();applying=false
end
function self.state()
return{width=self.normal.width,height=self.normal.height,fullscreen=self.fullscreen,x=self.normal.x,y=self.normal.y}
end
function self.canvasSize()
local w,h=math.max(240,view.canvas:GetWidth()),math.max(180,view.canvas:GetHeight())
local scale=math.max(1,w/1600,h/1040)
return w/scale,h/scale
end
function self.enable(state)
self.enabled=true
if type(state)=="table"then
if E.util.finite(state.width)and E.util.finite(state.height)then self.normal.width,self.normal.height=bounded(state.width,state.height)end
self.fullscreen=state.fullscreen==true
if E.util.finite(state.x)and E.util.finite(state.y)then self.normal.x=E.util.clamp(state.x,-G.UIParent:GetWidth()/2,G.UIParent:GetWidth()/2);self.normal.y=E.util.clamp(state.y,-G.UIParent:GetHeight()/2,G.UIParent:GetHeight()/2)end
end
self.active=true;apply()
end
function self.setActive(enabled)
if enabled then self.enabled=true end
if self.active and not self.fullscreen then rememberPosition()end
self.active=enabled==true
if not self.active then
frame:StopMovingOrSizing();resizing=false;toggle:Hide();grip:Hide()
if frame.SetResizable then frame:SetResizable(false)end
else apply()end
end
function self.setSize(w,h)
if not E.util.finite(w)or not E.util.finite(h)then return false,"invalid_window_size"end
cancelInput()
self.normal.width,self.normal.height=bounded(w,h);self.fullscreen=false;apply();notify();return true
end
function self.toggleFullscreen()
if not self.active then return end
cancelInput()
if not self.fullscreen then rememberPosition()end
frame:StopMovingOrSizing();resizing=false;self.fullscreen=not self.fullscreen;apply();notify()
end
local function endResize()
if not resizing then return end;frame:StopMovingOrSizing();resizing=false
self.normal.width,self.normal.height=bounded(frame:GetWidth(),frame:GetHeight());fitRoots();notify()
end
toggle:SetScript("OnClick",self.toggleFullscreen)
grip:SetScript("OnMouseDown",function(_,button)
if button~="LeftButton"or not self.active or self.fullscreen then return end
cancelInput()
resizing=true;frame:StartSizing("BOTTOMRIGHT")
end)
grip:SetScript("OnMouseUp",endResize)
frame:SetScript("OnSizeChanged",function(_,w,h)
if self.active and resizing and not applying then self.normal.width,self.normal.height=bounded(w,h)end
if not applying then fitRoots()end
end)
ctx.ui.resizeCanvas=function(w,h)
applying=true;local ok,why=baseResize(w,h);applying=false
if ok and self.active then apply()else fitRoots()end
return ok,why
end
view.update=function()
if oldUpdate then oldUpdate()end
if resizing and G.IsMouseButtonDown and not G.IsMouseButtonDown("LeftButton")then endResize()end
fitRoots()
end
session.scope.add(function()
frame:StopMovingOrSizing();frame:SetScript("OnSizeChanged",nil);if frame.SetResizable then frame:SetResizable(false)end
toggle:Hide();grip:Hide();toggle:SetScript("OnClick",nil);grip:SetScript("OnMouseDown",nil);grip:SetScript("OnMouseUp",nil)
end)
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
function E.newForms(session,view)
local cache=E.formCache or{rows={}};E.formCache=cache
local self={cache=cache};local definition
local frame=cache.frame
if not frame then
frame=G.CreateFrame("Frame",nil,view.frame);cache.frame=frame
frame:EnableMouse(true);frame:SetClampedToScreen(true)
local bg=frame:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(frame);bg:SetColorTexture(.08,.105,.13,.99)
local function label(size)
local f=frame:CreateFontString(nil,"OVERLAY",size or"GameFontNormalSmall");f:SetJustifyH("LEFT");return f
end
cache.title=label("GameFontNormal");cache.title:SetPoint("TOPLEFT",16,-14);cache.title:SetSize(270,25)
cache.hint=label();cache.hint:SetPoint("TOPLEFT",16,-44);cache.hint:SetSize(300,36)
cache.error=label();cache.error:SetTextColor(1,.4,.3);cache.error:SetPoint("BOTTOMLEFT",16,46);cache.error:SetSize(300,36)
local function button(text,x)
local b=G.CreateFrame("Button",nil,frame,"UIPanelButtonTemplate");b:SetSize(92,26);b:SetPoint("BOTTOMRIGHT",x,12);b:SetText(text);return b
end
cache.apply=button("应用",-16);cache.cancel=button("取消",-116)
cache.extra=button("",-216)
end
frame:SetParent(view.frame);frame:SetFrameLevel(view.frame:GetFrameLevel()+9000);frame:Hide()
function self.isOpen()return definition~=nil end
function self.close()
definition=nil
for _,row in ipairs(cache.rows)do row.edit:ClearFocus();row.edit:Hide();row.label:Hide()end
cache.error:SetText("");frame:Hide()
end
local function submit(extra)
if not definition or session.stopping then return end
local def=definition;local values={}
for i,field in ipairs(def.fields)do
local raw=cache.rows[i].edit:GetText();local value=raw
if field.kind=="number"then
value=raw==cache.rows[i].initialText and E.util.finite(field.value)and field.value or tonumber(raw)
if not E.util.finite(value)or(field.min and value<field.min)or(field.max and value>field.max)or(field.integer and value~=math.floor(value))then
local range=field.min and field.max and("（"..field.min.." ～ "..field.max.."）")or""
cache.error:SetText((field.label or field.id).."：请输入有效"..(field.integer and"整数"or"数值")..range);cache.rows[i].edit:SetFocus();return false
end
elseif#raw>(field.maxLength or 120)then cache.error:SetText((field.label or field.id).."：内容过长");return false end
values[field.id]=value
end
local fn=extra and def.onExtra or def.onApply
local ok,result,why=G.pcall(fn,values)
if not ok or result==false then
cache.error:SetText(tostring(ok and why or result):sub(1,180));session.perf.note("form.rejected",{title=def.title,reason=tostring(ok and why or result):sub(1,180)});return false
end
if definition==def then self.close()end
return true
end
function self.open(def)
assert(type(def)=="table"and type(def.onApply)=="function"and#def.fields>=1 and#def.fields<=12,"invalid form")
self.close();definition=def
cache.title:SetText(def.title or"参数");cache.hint:SetText(def.hint or"Enter 应用 · Esc 取消")
local columns=def.columns or(#def.fields>3 and 2 or 1)
assert(columns==1 or columns==2,"invalid form columns")
local rows=math.ceil(#def.fields/columns)
local height=rows*58+160;local offset=math.min(124,math.max(44,view.frame:GetHeight()-height-12))
frame:ClearAllPoints();frame:SetPoint("TOPRIGHT",view.frame,"TOPRIGHT",-18,-offset);frame:SetSize(336,height)
for i,field in ipairs(def.fields)do
local row=cache.rows[i]
if not row then
row={};cache.rows[i]=row
row.label=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");row.label:SetJustifyH("LEFT")
row.edit=G.CreateFrame("EditBox",nil,frame,"InputBoxTemplate");row.edit:SetAutoFocus(false);row.edit:SetFontObject("ChatFontNormal")
row.edit:SetMultiLine(false)
end
local x=16+((i-1)%columns)*156;local y=84+math.floor((i-1)/columns)*58;local w=columns==1 and 300 or 144
row.id=field.id
row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y);row.label:SetSize(w,18);row.label:SetText(field.label or field.id);row.label:Show()
row.edit:ClearAllPoints();row.edit:SetPoint("TOPLEFT",frame,"TOPLEFT",x+5,-y-23);row.edit:SetSize(w-10,25)
local initial=tostring(field.value or"")
if field.kind=="number"and E.util.finite(field.value)then
initial=field.integer and string.format("%.0f",field.value)or string.format("%.4f",field.value):gsub("0+$",""):gsub("%.$","")
end
row.initialText=initial
row.edit:SetMaxLetters(field.maxLength or(field.kind=="number"and 24 or 120));row.edit:SetText(initial);row.edit:Show()
row.edit:SetScript("OnEscapePressed",self.close);row.edit:SetScript("OnEnterPressed",function()submit(false)end)
row.edit:SetScript("OnTabPressed",function()
row.edit:ClearFocus();local nextRow=cache.rows[i%#def.fields+1];nextRow.edit:SetFocus();nextRow.edit:HighlightText()
end)
end
if def.onExtra then cache.extra:SetText(def.extraLabel or"重置");cache.extra:Show()else cache.extra:Hide()end
frame:Show();cache.rows[1].edit:SetFocus();cache.rows[1].edit:HighlightText()
end
cache.apply:SetScript("OnClick",function()submit(false)end);cache.cancel:SetScript("OnClick",self.close)
cache.extra:SetScript("OnClick",function()submit(true)end)
session.scope.add(function()
self.close();for _,b in ipairs({cache.apply,cache.cancel,cache.extra})do b:SetScript("OnClick",nil)end
for _,r in ipairs(cache.rows)do for _,event in ipairs({"OnEscapePressed","OnEnterPressed","OnTabPressed"})do r.edit:SetScript(event,nil)end end
end)
return self
end
function E.installFormsContext(ctx,session,view)
session.forms=E.newForms(session,view);ctx.ui.forms=session.forms
end
end
end)();install(E,G)end
do local install=(function()
return function(E,G)
local function integer(v,lo,hi)return E.util.finite(v)and v==math.floor(v)and v>=lo and v<=hi end
local function name(v)
local s=type(v)=="string"and v:sub(1,256):gsub("[%z\1-\31|]"," ")or"未命名条目"
if#s>76 then s=s:sub(1,76):gsub("[\128-\191]+$",""):gsub("[\194-\244]$","").."…"end
return s
end
local function array(v,limit)
assert(type(v)=="table"and#v<=limit,"invalid_list")
local count=0
for k in pairs(v)do count=count+1;assert(count<=limit and integer(k,1,#v),"invalid_list")end
assert(count==#v,"invalid_list");return v
end
function E.newHousingBlueprints(session)
local self={};local frame,listener,closed,code,deadline,queue,head,tail,nextTick,lastRequest
local state={phase="idle",message="输入家宅蓝图分享码，读取家具清单。",entries={}}
local labels={[1]="房屋",[2]="房间",[3]="装饰",[4]="染料",[5]="配件",[6]="其他"}
local function notify()
if listener and not closed and not session.stopping then session.safe("housing_blueprint",listener,E.util.copy(state))end
end
local function stopWork()deadline=nil;queue=nil;if frame then frame:SetScript("OnUpdate",nil)end end
local function fail(reason,message)
stopWork();code=nil;state={phase="failed",reason=reason,message=message,entries={}};notify()
session.perf.note("housing_blueprint.failed",{reason=reason})
end
function self.snapshot()return E.util.copy(state)end
function self.onChange(fn)listener=fn end
function self.available()
local api=G.C_HousingBlueprint
if not api or type(api.RequestBlueprintContents)~="function"or type(api.IsShareCodeValid)~="function"then return false,"当前客户端没有家宅蓝图查询接口。"end
if api.GetFeatureAvailability then
local ok,value=G.pcall(api.GetFeatureAvailability)
local success=G.Enum and G.Enum.HousingResult and G.Enum.HousingResult.Success or 0
if not ok or value~=success then return false,"家宅蓝图功能当前不可用，请在支持该功能的客户端重试。"end
end
return true
end
local function parse(info)
assert(type(info)=="table","invalid_contents")
local out={phase="resolving",message="清单已收到，正在查询可预览模型。",entries={},decorQuantity=0,missingDecor=0,previewable=0,budgets={}}
for _,group in ipairs(array(info.contentGroups,32))do
assert(type(group)=="table"and integer(group.contentType,0,255),"invalid_group")
for _,entry in ipairs(array(group.entries,4096))do
assert(#out.entries<4096 and type(entry)=="table","entry_limit")
assert(integer(entry.recordID,1,2147483647)and integer(entry.total,0,100000)and integer(entry.numMissing or 0,0,100000),"invalid_entry")
local kind=entry.contentType or group.contentType;assert(kind==group.contentType,"invalid_type")
local row={recordID=entry.recordID,kind=kind,kindName=labels[kind]or"其他",name=name(entry.name),quantity=entry.total,missing=entry.numMissing or 0,invalid=entry.invalid==true}
row.reason=entry.total==0 and"此条目数量为零"or kind==3 and"模型目录待查询"or"此类条目暂不支持预览"
out.entries[#out.entries+1]=row
if kind==3 then out.decorQuantity=out.decorQuantity+row.quantity;out.missingDecor=out.missingDecor+row.missing end
end
end
if type(info.budgetInfo)=="table"then
for _,scope in ipairs({"interiorBudgets","exteriorBudgets"})do
local budgets=info.budgetInfo[scope]
if type(budgets)=="table"then
local seen=0
for key,b in pairs(budgets)do
seen=seen+1;assert(seen<=16,"budget_limit")
local kind=type(b)=="table"and(b.budgetType or key)
if integer(kind,0,255)and E.util.finite(b.cost)and b.cost>=0 then
out.budgets[#out.budgets+1]={scope=scope,kind=kind,cost=b.cost,max=E.util.finite(b.max)and b.max or nil}
end
end
end
end
end
out.unmetFlags=integer(info.unmetRequirementFlags,0,2147483647)and info.unmetRequirementFlags or nil
return out
end
local function ready()
stopWork();code=nil;state.phase="ready";state.message="已读取清单；原始位置、旋转和缩放未提供。";notify()
session.perf.note("housing_blueprint.ready",{entries=#state.entries,decorQuantity=state.decorQuantity,previewable=state.previewable})
end
local function update()
if closed or session.stopping then stopWork();return end
local now=session.host.now()
if deadline and now>=deadline then
if state.phase=="requesting"then fail("timeout","蓝图查询超时；请检查分享码、网络或其他家宅插件的查询，再重试。")
else
for _,row in ipairs(state.entries)do if row.reason=="模型目录待查询"then row.reason="模型目录查询超时"end end;ready()
end
return
end
if state.phase~="resolving"or now<(nextTick or 0)then return end;nextTick=now+.05
local catalog=G.C_HousingCatalog;local decor=G.Enum and G.Enum.HousingCatalogEntryType and G.Enum.HousingCatalogEntryType.Decor or 1
for i=1,16 do
if head>tail then ready();return end
local job=queue[head];queue[head]=nil;head=head+1
local row=job.row
if now<(job.at or 0)then tail=tail+1;queue[tail]=job
elseif not catalog or type(catalog.GetCatalogEntryInfoByRecordID)~="function"then row.reason="当前客户端没有家宅模型目录接口"
else
local ok,info=G.pcall(catalog.GetCatalogEntryInfoByRecordID,decor,row.recordID)
if not ok then row.reason="模型目录查询失败"
elseif info==nil then
job.at=now+.5;job.attempts=(job.attempts or 0)+1
if job.attempts<3 then tail=tail+1;queue[tail]=job else row.reason="模型目录未就绪或条目不存在"end
elseif type(info)~="table"then row.reason="模型目录返回格式不支持"
elseif info.recordID and info.recordID~=row.recordID then row.reason="模型目录条目不匹配"
elseif integer(info.asset,1,2147483647)then
row.source={kind="fileID",id=info.asset};row.reason=nil;state.previewable=state.previewable+1
else row.reason="此条目没有可用的界面预览模型"end
end
end
if head>tail then ready()end
end
local function receive(_,event,payload,result)
if closed or session.stopping or state.phase~="requesting"then return end
if event=="HOUSING_BLUEPRINT_CONTENTS_FAILURE"then
if payload==code then fail("server_failure","蓝图读取失败（"..tostring(type(result)=="number"and result or"未知").."）；分享码可能失效或不适用于当前区域。")end
elseif event=="HOUSING_BLUEPRINT_CONTENTS_RECEIVED"and type(payload)=="table"and payload.shareCode==code then
local ok,value=G.pcall(parse,payload)
if not ok then fail("invalid_contents","蓝图清单格式异常或超过 4096 条限制，未导入任何物体。");return end
state=value;queue={};head=1;tail=0;nextTick=0;deadline=session.host.now()+45
for _,row in ipairs(state.entries)do if row.kind==3 and row.quantity>0 then tail=tail+1;queue[tail]={row=row}end end
notify();if tail==0 then ready()end
end
end
function self.request(raw)
if closed or session.stopping then return false,"会话已关闭。"end
if state.phase=="requesting"or state.phase=="resolving"then return false,"查询进行中，请等待或取消。"end
local supported,why=self.available();if not supported then fail("unavailable",why);return false,why end
if type(raw)~="string"or#raw>1024 then return false,"分享码过长或无效。"end
local input=raw:match("^%s*(.-)%s*$");local api=G.C_HousingBlueprint
if api.UpdateBlueprintStringFromInput then
local ok,normalized=G.pcall(api.UpdateBlueprintStringFromInput,input)
if not ok then return false,"无法读取分享码，请粘贴原生蓝图分享码。"end
if type(normalized)=="string"then input=normalized end
end
if#input==0 or#input>128 or input:find("[%z\1-\32|]")then return false,"请粘贴完整的家宅蓝图分享码。"end
local ok,valid=G.pcall(api.IsShareCodeValid,input)
if not ok or valid~=true then return false,"客户端未识别此蓝图码；请检查复制是否完整。"end
local now=session.host.now();if lastRequest and now-lastRequest<1 then return false,"请稍候一秒再查询。"end
if not frame then
frame=G.CreateFrame("Frame");frame:SetScript("OnEvent",receive)
local registered=G.pcall(function()frame:RegisterEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED");frame:RegisterEvent("HOUSING_BLUEPRINT_CONTENTS_FAILURE")end)
if not registered then frame:UnregisterAllEvents();frame:SetScript("OnEvent",nil);frame:Hide();frame=nil;fail("unsupported_events","客户端不支持蓝图查询事件。");return false,state.message end
end
lastRequest=now;code=input;deadline=now+20;state={phase="requesting",message="正在向客户端查询蓝图清单…",entries={}}
frame:SetScript("OnUpdate",update);notify()
local called,accepted=G.pcall(api.RequestBlueprintContents,input)
if not called or accepted==false then fail("request_failed","客户端未能发起蓝图查询，请稍后重试。");return false,state.message end
return true
end
function self.cancel()
stopWork();code=nil;state={phase="idle",message="查询已取消，未改变场景。",entries={}};notify()
end
session.scope.add(function()
closed=true;listener=nil;code=nil;stopWork()
if frame then frame:UnregisterAllEvents();frame:SetScript("OnEvent",nil);frame:Hide()end
end)
return self
end
function E.installHousingBlueprintContext(ctx,session)
session.housingBlueprints=E.newHousingBlueprints(session);ctx.housingBlueprints=session.housingBlueprints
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
gameModules["blueprints"]=(function()
local B={}
function B.bind(ctx,s,controls,a,display)
local service=ctx.housingBlueprints
local saved=ctx.save.data.blueprintCode
local b={code=type(saved)=="string"and#saved<=128 and saved or"",page=1,onlyModels=true,byQuantity=true,state=service.snapshot()};s.blueprint=b
local stage=ctx.modelScene.create();local nextProgress=0
service.onChange(function(state)b.state=state;b.page=1;b.notice=nil;if state.phase=="ready"then b.onlyModels=true end;display.draw(false)end)
a.assetTab=function(tab)ctx.ui.forms.close();s.catalogMenu=false;s.assetTab=tab;display.draw()end
a.blueprintQuery=function()
controls.finish(false);ctx.ui.surface().blurInputs()
ctx.ui.forms.open({title="读取家宅蓝图",fields={{id="code",label="蓝图分享码",value=b.code,maxLength=128}},
hint="只读取清单，不会修改原生家宅；当前接口不提供摆放坐标。",
onApply=function(v)
local ok,why=service.request(v.code)
if ok then b.code=v.code;s.menu="add";s.assetTab="blueprint";ctx.save.request("blueprint_code");display.draw(false)end
return ok,why
end})
end
a.blueprintCancel=function()service.cancel();display.draw()end
a.importLayout=function()
if b.generation and not b.generation.done then s.message="请等待当前模型加载完成。";display.draw();return end
controls.finish(false);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
ctx.ui.prompt("导入实验布局：粘贴提取工具生成的 layout.json（不是分享码）","",function(text)
local parsed,data=ctx.data.tryDecode(text,1048576)
if not parsed or type(data)~="table"or data.format~="trp3-housing-layout/1"or data.completeHouse~=false
or(data.evidenceKind~="synthetic-fixture"and data.evidenceKind~="unverified-capture")then
s.message="布局数据格式无效，未改变场景。请粘贴提取工具生成的完整 layout.json。";display.draw();return
end
local ok,why,ids,count=s.importLayout(data.scene)
if not ok then s.message="布局未导入："..tostring(why);display.draw();return end
controls.exitLocal();s.menu=nil;s.focusAfterImport=nil
local label=data.evidenceKind=="synthetic-fixture"and"模拟布局"or"提取布局（待实机核对）"
b.generation={ids=ids,total=count,ready=0,failed=0,pending=count,layoutLabel=label,message="正在加载"..label.."：0 / "..count}
s.message=b.generation.message;b.notice=nil;nextProgress=0;display.changed(true)
end)
end
local function entries()
local list={};for _,row in ipairs(b.state.entries or{})do if not b.onlyModels or row.source then list[#list+1]=row end end
return list
end
a.blueprintPage=function(delta,rows)b.page=math.max(1,math.min(math.max(1,math.ceil(#entries()/rows)),b.page+delta));display.draw()end
a.blueprintFilter=function(value)b.onlyModels=value;b.page=1;display.draw()end
a.blueprintQuantity=function()b.byQuantity=not b.byQuantity;b.notice=nil;display.draw()end
local function plannedCount()
local total=0;for _,row in ipairs(b.state.entries or{})do if row.source then total=total+(b.byQuantity and row.quantity or 1)end end;return total
end
a.blueprintAdd=function(row)
if b.state.phase~="ready"or not row.source then return end
if#s.document.models>=ctx.modelScene.maxModels then b.notice="场景已满（"..ctx.modelScene.maxModels.." 个模型），请先删除不需要的物体。";display.draw();return end
a.import({kind=row.source.kind,id=row.source.id,name=row.name})
end
a.blueprintArrange=function()
if b.state.phase~="ready"then return end
if b.generation and not b.generation.done then b.notice="上一批物体仍在加载，请等待完成。";display.draw();return end
controls.finish(false)
local total=plannedCount();local remaining=ctx.modelScene.maxModels-#s.document.models
if total>remaining then b.notice="需要 "..total.." 个位置，场景仅剩 "..remaining.." 个；可切换为每种 1 个或逐件添加。";display.draw();return end
local models={};for _,row in ipairs(b.state.entries)do if row.source then for _=1,(b.byQuantity and row.quantity or 1)do models[#models+1]=row end end end
local ok,why,ids=s.addBatch(models,s.orbitTarget)
if ok then
controls.exitLocal();s.menu=nil;s.focusAfterImport=nil
b.generation={ids=ids,total=#models,ready=0,failed=0,pending=#models,message="正在陈列模型（非家宅布局）：0 / "..#models}
s.message=b.generation.message;b.notice=nil;nextProgress=0;display.changed(true)
else
b.notice=tostring(why):find("scene size limit",1,true)and"场景数据过大，请减少已有物体或逐件添加。"or tostring(why)
s.message=b.notice;display.draw()
end
end
a.blueprintResetProgress=function()b.generation=nil;b.notice=nil end
a.blueprintUpdate=function()
local g=b.generation;if not g or g.done or ctx.clock.now()<nextProgress then return end;nextProgress=ctx.clock.now()+.1
local ready,failed,pending,removed=0,0,0,0
for id in pairs(g.ids)do
local actor=stage.actors[id]
if not actor then removed=removed+1 elseif actor.error then failed=failed+1 elseif actor.ready then ready=ready+1 else pending=pending+1 end
end
local message=(g.layoutLabel and("正在加载"..g.layoutLabel.."：")or"正在陈列模型（非家宅布局）：")..ready.." / "..g.total
if pending==0 then
g.done=true
message=removed==g.total and"这批陈列已撤销或移除。"or("模型陈列完成："..ready.." 个就绪"..(failed>0 and("，"..failed.." 个加载失败")or"").."；未重建家宅，可撤销。")
if g.layoutLabel then message=g.layoutLabel.."："..ready.." 个就绪，"..failed.." 个失败；按数据坐标导入，可撤销。"end
if ready>0 then controls.focus(true,g.ids)end
end
g.ready,g.failed,g.pending=ready,failed,pending
if message~=g.message then g.message=message;b.notice=message;s.message=message;display.draw(false)end
end
a.blueprintDraw=function(ui,x,y,w,h)
local state=b.state;local busy=state.phase=="requesting"or state.phase=="resolving"
local list=entries();local rows=math.max(1,math.floor((h-180)/44));local pages=math.max(1,math.ceil(#list/rows));b.page=math.min(b.page,pages)
ui.button("blueprint_query",b.code==""and"输入分享码"or"重新读取",x+w-116,y+36,104,a.blueprintQuery,false,not busy,nil,24)
ui.text("blueprint_summary",state.phase=="ready"and("装饰 "..state.decorQuantity.." 件 · 可预览 "..state.previewable.." 种")or"家宅蓝图清单",x+12,y+36,w-138,24,12)
local status=state.phase=="ready"and(b.notice or"无法重建家宅：清单缺少每件物体的位置、旋转、缩放及房间连接。下方仅可陈列模型。")or state.message
ui.text("blueprint_status",status,x+12,y+66,w-24,38,11)
if busy then ui.button("blueprint_cancel","取消查询",x+w-116,y+h-34,104,a.blueprintCancel,false,true,nil,24)
elseif state.phase=="ready"then
ui.button("blueprint_all","全部条目",x+12,y+106,84,function()a.blueprintFilter(false)end,not b.onlyModels,true,nil,22)
ui.button("blueprint_models","可预览模型",x+104,y+106,94,function()a.blueprintFilter(true)end,b.onlyModels,true,nil,22)
ui.button("blueprint_arrange","仅陈列模型 ("..plannedCount()..")",x+w-218,y+106,206,a.blueprintArrange,false,state.previewable>0,"按网格陈列模型，不使用家宅坐标，不会重建家宅",24)
for i=1,rows do
local row=list[(b.page-1)*rows+i]
if row then
local ry=y+134+(i-1)*44
ui.text("blueprint_name_"..i,row.name,x+12,ry,w-172,20,12)
ui.text("blueprint_quantity_"..i,"×"..row.quantity,x+w-154,ry,54,20,12)
ui.text("blueprint_info_"..i,row.kindName.." #"..row.recordID..(row.source and(row.missing>0 and(" · 需求缺 "..row.missing)or" · 可预览")or(" · "..row.reason)),x+12,ry+20,w-24,18,10)
ui.button("blueprint_add_"..i,"添加 1 个",x+w-94,ry,82,function()a.blueprintAdd(row)end,false,row.source~=nil,nil,22)
end
end
ui.button("blueprint_prev","‹",x+12,y+h-34,24,function()a.blueprintPage(-1,rows)end,false,b.page>1,nil,24)
ui.text("blueprint_page",b.page.." / "..pages,x+44,y+h-34,64,24,11)
ui.button("blueprint_next","›",x+110,y+h-34,24,function()a.blueprintPage(1,rows)end,false,b.page<pages,nil,24)
ui.button("blueprint_quantity",b.byQuantity and"数量：按蓝图"or"数量：每种 1 个",x+150,y+h-34,174,a.blueprintQuantity,b.byQuantity,true,"切换生成数量；只添加可预览条目",24)
ui.button("blueprint_close","返回场景",x+w-108,y+h-34,96,a.closePanel,false,true,nil,24)
end
end
end
return B
end)()
gameModules["editor"]=(function()
local Editor={}
local function copy(t)if type(t)~="table"then return t end;local out={};for k,v in pairs(t)do out[k]=copy(v)end;return out end
function Editor.new(ctx)
local saved=ctx.save.data
local maxModels=ctx.modelScene.maxModels
local default={schema=1,title="未命名场景",width=800,height=500,
camera={x=-8.1,y=-6.15,z=5.55,yaw=.65,pitch=-.42,roll=0,fov=.65},
background={color={.23,.23,.23},fileID=0},filter={tint={1,1,1},exposure=1,desaturation=0},models={}}
local d,why=ctx.modelScene.validate(next(saved)and saved.document or default);assert(d,why)
local self={document=d,workingCamera=copy(d.camera),selected=nil,serial=0,exportSerial=0,undoStack={},redoStack={},axis="screen",orbitTarget={x=0,y=0,z=1},message="中键环绕 · G/R/S 变换 · T 工具栏 · N 侧栏 · Ctrl+Space 最大化",page=1,pageSize=6,objectQuery="",hidden={},properties="object",workspace="layout",showTools=true,results={},preview=false}
self.assets,self.cameras={},{}
function self.validateCameras(rows)
if type(rows)~="table"or rows==ctx.data.null or#rows>32 then return nil,"最多保存 32 个备用机位"end
local out,probe={},copy(default)
for k in pairs(rows)do if type(k)~="number"or k<1 or k>#rows then return nil,"机位列表无效"end end
for i,row in ipairs(rows)do
if type(row)~="table"or type(row.name)~="string"or#row.name>60 or not row.name:find("%S")then return nil,"机位名称无效"end
probe.title,probe.camera=row.name,row.camera
local valid,err=ctx.modelScene.validate(probe);if not valid then return nil,err end
out[i]={name=valid.title,camera=valid.camera}
end
return out
end
if next(saved)then
assert(saved.schema==1,"不支持的项目版本")
assert(type(saved.serial)=="number"and saved.serial>=0 and saved.serial<1000000000 and saved.serial==math.floor(saved.serial),"invalid serial")
assert(type(saved.exportSerial)=="number"and saved.exportSerial>=0 and saved.exportSerial<1000000000 and saved.exportSerial==math.floor(saved.exportSerial),"invalid export serial")
self.serial,self.exportSerial=saved.serial,saved.exportSerial
self.cameras=assert(self.validateCameras(saved.cameras or{}))
if type(saved.assets)=="table"then
for _,r in ipairs(saved.assets)do
if type(r)=="table"and type(r.name)=="string"and#r.name<=80 and not r.name:find("[%z\1-\31|]")
and(r.kind=="fileID"or r.kind=="creatureDisplayID")and type(r.id)=="number"and r.id>0 and r.id<=2147483647 and r.id==math.floor(r.id)and#self.assets<256 then
self.assets[#self.assets+1]={name=r.name,kind=r.kind,id=r.id}
end
end
end
if type(saved.hidden)=="table"then for _,m in ipairs(d.models)do if saved.hidden[m.id]==true then self.hidden[m.id]=true end end end
if saved.workingCamera then local probe=copy(d);probe.camera=saved.workingCamera;local valid,err=ctx.modelScene.validate(probe);assert(valid,err);self.workingCamera=valid.camera end
if type(saved.orbitTarget)=="table"then
for _,k in ipairs({"x","y","z"})do local v=saved.orbitTarget[k];assert(type(v)=="number"and v==v and math.abs(v)<=10000,"invalid orbit target");self.orbitTarget[k]=v end
end
end
function self.snapshot()return copy(self.document)end
function self.selectedModel()
for _,m in ipairs(self.document.models)do if m.id==self.selected then return m end end
end
function self.objectList()
local result={};local query=self.objectQuery:lower():match("^%s*(.-)%s*$")
for _,m in ipairs(self.document.models)do
if query==""or(m.name.." "..m.id.." "..m.source.id):lower():find(query,1,true)then result[#result+1]=m end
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
self.undoStack[#self.undoStack+1]=history(before,withView);if#self.undoStack>20 then table.remove(self.undoStack,1)end;self.redoStack={}
end
function self.edit(fn)
local draft=self.snapshot();fn(draft)
local validated,err=ctx.modelScene.validate(draft);if not validated then return false,err end
self.checkpoint();self.document=validated;self.reconcile();return true
end
function self.undo(redo)
local from,to=redo and self.redoStack or self.undoStack,redo and self.undoStack or self.redoStack
if#from==0 then return false end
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
for i,m in ipairs(draft.models)do m.id="model_"..(self.serial+i)end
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
if#self.document.models>=maxModels then return false,"最多放置 "..maxModels.." 个模型"end
self.serial=self.serial+1;local id="model_"..self.serial
options=options or{}
local ok,err=self.edit(function(d)d.models[#d.models+1]={id=id,name=name,source=copy(source),equipment=copy(equipment or{}),position=copy(options.position or{x=0,y=0,z=0}),rotation={x=0,y=0,z=0},scale=options.scale or 1,animation=0,poseTime=0}end)
if ok then self.select(id,true)end
return ok,err
end
function self.duplicate()
local m=self.selectedModel();if not m then return false,"请先选择对象"end
if#self.document.models>=maxModels then return false,"最多放置 "..maxModels.." 个模型"end
self.serial=self.serial+1;local clone=copy(m);clone.id="model_"..self.serial;clone.name=m.name:sub(1,65).." 副本";clone.position.y=clone.position.y+.5
local ok,err=self.edit(function(d)d.models[#d.models+1]=clone end);if ok then self.select(clone.id,true)end;return ok,err
end
function self.addBatch(entries,origin)
if#entries==0 then return false,"清单中没有可预览模型。"end
if#entries>maxModels-#self.document.models then return false,"需要 "..#entries.." 个位置，场景仅剩 "..(maxModels-#self.document.models).." 个；请减少已有物体或逐件添加。"end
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
if count==0 and not(modelsOnly and imported.geometry)then return false,"布局中没有模型。"end
if count>maxModels-#self.document.models then return false,"场景剩余容量不足，未导入。"end
local serial,ids=self.serial,{}
local ok,err=self.edit(function(d)
if not modelsOnly and#d.models==0 then d.title=imported.title;d.camera=copy(imported.camera)end
if modelsOnly and imported.geometry then
local g=d.geometry or{meshes={},instances={}};d.geometry=g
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
self.results={};query=query:lower():match("^%s*(.-)%s*$");self.query=query;self.catalogPage=1;self.category=self.category or"all"
if self.category=="mine"and(query:match("^file%s+%d+$")or query:match("^display%s+%d+$"))then self.category="all"end
if self.category=="mine"then
for i,r in ipairs(self.assets)do
if(r.name.." "..r.id.." "..r.kind):lower():find(query,1,true)then
local entry=copy(r);entry.index=i;self.results[#self.results+1]=entry
end
end
return true
end
local kind,id=query:match("^(%a+)%s+(%d+)$")
if not id and query:match("^%d+$")then
for _,entry in ipairs(ctx.content.modelCatalog)do if entry.id==tonumber(query)then self.results[#self.results+1]=copy(entry)end end
if#self.results>0 then return true end
kind,id="display",query
end
if id then
if kind~="display"and kind~="file"then return false,"使用 display 123 或 file 123"end
id=tonumber(id);if id<=0 or id>2147483647 then return false,"ID 必须为正整数"end
self.results[1]={name=(kind=="file"and"文件模型 "or"显示模型 ")..id,kind=kind=="file"and"fileID"or"creatureDisplayID",id=id}
else
for _,entry in ipairs(ctx.content.modelCatalog)do
local matches=self.category=="all"or entry.category==self.category
local haystack=entry.name.." "..tostring(entry.id).." "..(entry.path or"").." "..(entry.tags or"")
if matches and(query==""or haystack:lower():find(query,1,true))then self.results[#self.results+1]=copy(entry)end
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
return{schema=1,document=self.snapshot(),assets=copy(self.assets),cameras=copy(self.cameras),hidden=copy(self.hidden),workingCamera=copy(view and view.camera or self.workingCamera),orbitTarget=copy(view and view.target or self.orbitTarget),serial=self.serial,exportSerial=self.exportSerial}
end
self.search("")
return self
end
return Editor
end)()
gameModules["inspector"]=(function()
local I={}
function I.bind(ctx,s,controls,a,display)
local function number(id,label,value,min,max,integer)
return{id=id,label=label,value=value,kind="number",min=min,max=max,integer=integer}
end
local function open(title,fields,apply,hint,modelID,extra)
controls.finish(false);ctx.ui.surface().blurInputs()
local function check(fn)
return function(values)
if modelID and(not s.selectedModel()or s.selected~=modelID)then return false,"选择的对象已改变，请重新打开参数。"end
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
local low,high=mode=="move"and-1000 or mode=="rotate"and-360 or.01,mode=="move"and 1000 or mode=="rotate"and 360 or 100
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
local old=m.equipment[1]or{slot=1,appearanceID=0,secondaryAppearanceID=0,illusionID=0}
open("编辑装备部位",{number("slot","装备槽位（1–19）",old.slot,1,19,true),number("appearance","物品外观 ID",old.appearanceID,0,2147483647,true),
number("secondary","副外观 ID",old.secondaryAppearanceID or 0,0,2147483647,true),number("illusion","附魔外观 ID",old.illusionID or 0,0,2147483647,true)},
function(v)return edit(function(o)
local found
for i,e in ipairs(o.equipment)do if e.slot==v.slot then found=i;break end end
o.equipment[found or(#o.equipment+1)]={slot=v.slot,appearanceID=v.appearance,secondaryAppearanceID=v.secondary,illusionID=v.illusion}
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
end)()
gameModules["library"]=(function()
local L={}
function L.bind(ctx,stage,s,controls,a,display)
local function notice(t)s.message=t;display.draw()end
a.mine=function()
s.catalogMenu=false;s.category="mine";s.search("");display.draw()
end
a.storeAsset=function(r)
controls.finish(false);ctx.ui.surface().blurInputs()
local index
for i,row in ipairs(s.assets)do if row.kind==r.kind and row.id==r.id then index=i;break end end
if not index and#s.assets>=256 then notice("资产库已满（256 种），请先移除不用的条目。");return end
ctx.ui.forms.open({title=index and"修改资产名称"or"加入我的资产",hint=r.kind.."  "..r.id.." · 仅收藏模型，不会向场景添加对象。",
fields={{id="name",label="资产名称",value=index and s.assets[index].name or r.name,maxLength=80}},
onApply=function(v)
if not v.name:find("%S")or v.name:find("[%z\1-\31|]")then return false,"请输入有效名称"end
s.assets[index or(#s.assets+1)]={kind=r.kind,id=r.id,name=v.name}
ctx.save.request("asset");s.menu="add";s.assetTab="catalog";a.mine()
s.catalogPage=math.ceil((index or#s.assets)/5);notice("已保存资产 · 拖到视口放置，点击直接添加。")
return true
end})
end
a.storeSelected=function()
local m=s.selectedModel()
if m then a.storeAsset({name=m.name,id=m.source.id,kind=m.source.kind})end
end
a.forgetAsset=function(r)
table.remove(s.assets,r.index);ctx.save.request("asset")
local page=s.catalogPage;s.search(s.query);a.catalogPage(page-1)
end
local bound={}
local function drop(r)
local x,y=stage.pointerPosition();local v=stage.viewport
if not x or x<0 or y<0 or x>v.w or y>v.h then notice("已取消放置 · 请拖到三维视口。");return end
local origin,dir=stage.ray(x,y)
if not dir then notice("无法定位，请调整视角。");return end
local depth=math.abs(dir.z)>.0001 and-origin.z/dir.z or-1
if depth<=.01 or depth>2000 then
local M=ctx.modelScene.math
depth=M.dot(M.sub(s.orbitTarget,origin),stage.forward)/M.dot(dir,stage.forward)
end
if depth<=.01 then notice("请将目标区域转到镜头前方。");return end
local p=ctx.modelScene.math.add(origin,dir,depth)
if math.max(math.abs(p.x),math.abs(p.y),math.abs(p.z))>1000 then notice("落点超出场景坐标范围。");return end
a.import(r,p)
end
function a.assetButton(node,r)
local button=node.object
if not bound[button]then
bound[button]=true;button:RegisterForDrag("LeftButton")
button:SetScript("OnMouseDown",function()node.dragged=false end)
button:SetScript("OnDragStart",function()
if not node.enabled or s.menu~="add"then return end
node.dragged=true;s.dragAsset=node.assetRow
notice("正在放置 "..s.dragAsset.name.." · 松开放到地面，拖出视口取消")
end)
button:SetScript("OnDragStop",function()
local row=s.dragAsset;s.dragAsset=nil
if row and s.menu=="add"and not s.preview then drop(row)end
end)
end
node.assetRow=r
end
function a.releaseLibrary()
for button in pairs(bound)do
button:RegisterForDrag()
for _,event in ipairs({"OnMouseDown","OnDragStart","OnDragStop"})do button:SetScript(event,nil)end
end
end
end
return L
end)()
gameModules["photography"]=(function()
local P={}
function P.bind(ctx,stage,s,controls,a,display)
local function page(value,count,size)return math.max(1,math.min(value,math.ceil(count/size)))end
local function framed(c)
controls.finish(false);controls.exitLocal();s.lookThrough(c);s.menu=nil
ctx.save.request("camera_view");display.render()
end
a.recall=function()framed(s.document.camera)end
local meshPage,meshQuery=1,""
local function meshEdit(i,op)
local current=s.document.geometry.instances[i]
if op=="remove"then
display.changed(s.edit(function(d)
local g=d.geometry
local removed=table.remove(g.instances,i)
if#g.instances==0 then d.geometry=nil;return end
for _,o in ipairs(g.instances)do if o.mesh==removed.mesh then return end end
table.remove(g.meshes,removed.mesh)
for _,o in ipairs(g.instances)do if o.mesh>removed.mesh then o.mesh=o.mesh-1 end end
end))
return
end
local m=current.matrix
local function field(id,label,value,min,max)
return{id=id,label=label,value=value,kind="number",min=min,max=max}
end
ctx.ui.forms.open({title=current.name,hint="世界位置为绝对值。角度与缩放基于当前状态叠加。",
fields={field("x","位置 X",m[4],-1000,1000),field("y","位置 Y",m[8],-1000,1000),
field("z","位置 Z",m[12],-1000,1000),field("angle","绕 Z 旋转（度）",0,-360,360),
field("factor","缩放倍率",1,.01,100)},
onApply=function(v)
if not s.document.geometry or s.document.geometry.instances[i]~=current then return false,"布景已变化，请重新选择"end
local angle=v.angle*math.pi/180
local co,si=math.cos(angle)*v.factor,math.sin(angle)*v.factor
return display.changed(s.edit(function(d)
local t=d.geometry.instances[i].matrix
for k=1,3 do
t[k],t[k+4],t[k+8]=co*m[k]-si*m[k+4],si*m[k]+co*m[k+4],v.factor*m[k+8]
end
t[4],t[8],t[12]=v.x,v.y,v.z
end))
end})
end
function a.meshPanel(ui,x,y)
local g=s.document.geometry;local rows={}
if g then
for i,o in ipairs(g.instances)do
if(o.name.." "..g.meshes[o.mesh].fileID):lower():find(meshQuery,1,true)then rows[#rows+1]=i end
end
end
meshPage=page(meshPage,#rows,6)
ui.edit("mesh_query",meshQuery,x,y,310,function(q)meshQuery=q:lower();meshPage=1;display.draw();return true end,a.editFocus,nil,true,"布景名称 / FileDataID")
ui.button("mesh_close","关闭",x+320,y,78,a.closePanel)
ui.text("mesh_hint","静态布景按整件估算遮挡 · 变换和删除均可撤销",x,y+28,398,20,11)
for j=1,6 do
local i=rows[(meshPage-1)*6+j]
if i then
local o=g.instances[i];local ry=y+50+(j-1)*31
ui.text("mesh_label_"..j,o.name,x,ry,252,24)
ui.button("mesh_transform_"..j,"变换",x+258,ry,66,function()meshEdit(i)end,false,true,"文件 #"..g.meshes[o.mesh].fileID)
ui.button("mesh_remove_"..j,"删除",x+332,ry,66,function()meshEdit(i,"remove")end)
end
end
ui.button("mesh_prev","上一页",x,y+242,80,function()meshPage=meshPage-1;display.draw()end,false,meshPage>1)
ui.text("mesh_pages",meshPage.." / "..math.max(1,math.ceil(#rows/6)).."   共 "..#rows.." 件",x+100,y+242,186,22)
ui.button("mesh_next","下一页",x+318,y+242,80,function()meshPage=meshPage+1;display.draw()end,false,meshPage*6<#rows)
end
local function aim()
controls.finish(false)
local m=s.selectedModel()
if not m or not stage.isVisible(m.id)then s.message="请选择可见的拍摄对象。";display.draw();return end
local target=stage.modelBounds(m.id)or m.position
local c=s.workingCamera;local M=ctx.modelScene.math
local delta=M.sub(target,c)
if M.length(delta)<.001 then s.message="相机与拍摄对象重合。";display.draw();return end
c.yaw=M.atan2(delta.y,delta.x)
c.pitch=M.atan2(delta.z,math.sqrt(delta.x^2+delta.y^2))
s.orbitTarget={x=target.x,y=target.y,z=target.z}
s.focusAfterImport=nil;s.cameraView=true;s.menu=nil
s.message="已原地对准 "..m.name.." · 可保存机位或设为主摄像机。"
ctx.save.request("camera_aim");display.render()
end
local function thirds()
s.thirds=not s.thirds;s.cameraView=true;s.menu=nil;s.focusAfterImport=nil
display.render()
end
local function saveCamera(index)
controls.finish(false);ctx.ui.surface().blurInputs()
local candidate=s.workingCamera
local row=s.cameras[index]
ctx.ui.forms.open({title=row and"更新机位"or"保存当前机位",
fields={{id="name",label="机位名称",value=row and row.name or"机位 "..(#s.cameras+1),maxLength=60}},
hint="保存当前工作视角和视野角，主摄像机保持不变。",
onApply=function(v)
local valid,why=s.validateCameras({{name=v.name,camera=candidate}})
if not valid then return false,why end
s.checkpoint();s.cameras[index]=valid[1];s.cameraPage=math.ceil(index/5)
s.message="已保存机位 "..v.name;display.changed(true);return true
end})
end
local function remove(i)
s.checkpoint();table.remove(s.cameras,i);s.message="已移除备用机位，可撤销。";display.changed(true)
end
function a.cameraPanel(ui,x,y)
local button,text=ui.button,ui.text
local n=#s.cameras
s.cameraPage=page(s.cameraPage or 1,n,5)
text("lens_heading","机位  "..n.." / 32     ·     F12 使用主摄像机",x,y,318,24)
button("lens_close","×",x+374,y,24,a.closePanel)
button("lens_add","保存当前机位",x,y+30,128,function()saveCamera(n+1)end,false,n<32)
button("lens_edit","精确调镜",x+134,y+30,98,a.camera)
button("lens_main","当前设为主机位",x+238,y+30,160,a.mainCamera)
button("lens_recall","主镜头  "..string.format("%.1f°",s.document.camera.fov*180/math.pi),x,y+60,128,a.recall,true)
button("lens_thirds","三分线",x+134,y+60,98,thirds,s.thirds,true,"仅在取景时显示，不进入照片")
button("lens_aim","原地对准选中对象",x+238,y+60,160,aim,false,s.selected~=nil)
for j=1,5 do
local i=(s.cameraPage-1)*5+j;local row=s.cameras[i]
if row then
local ry=y+60+j*30
button("lens_view_"..j,row.name,x,ry,174,function()framed(row.camera)end,false,true,"切到此工作视角 · "..row.name)
button("lens_use_"..j,"设主机位",x+180,ry,88,function()
framed(row.camera);a.mainCamera()
end)
button("lens_update_"..j,"更新",x+274,ry,60,function()saveCamera(i)end,false,true,"用当前工作视角覆盖此机位")
button("lens_remove_"..j,"删除",x+340,ry,58,function()remove(i)end)
end
end
if n==0 then text("lens_hint","构好图后保存机位。点击已存的名称试拍，满意后设为主机位。",x+6,y+96,388,54,12)end
button("lens_prev","上一页",x,y+246,80,function()s.cameraPage=s.cameraPage-1;display.draw()end,false,s.cameraPage>1)
text("lens_page",s.cameraPage.." / "..math.max(1,math.ceil(n/5)),x+94,y+246,76,22)
button("lens_next","下一页",x+318,y+246,80,function()s.cameraPage=s.cameraPage+1;display.draw()end,false,s.cameraPage*5<n)
end
local gallery={query="",page=1,rows={}}
local function search(q)
q=q:match("^%s*(.-)%s*$"):lower()
gallery.query=q;gallery.rows={};gallery.page=1
for _,r in ipairs(ctx.content.backgrounds)do
if(r[2].." "..r[3].." "..r[1]):lower():find(q,1,true)then
gallery.rows[#gallery.rows+1]=r
end
end
if#gallery.rows==0 and q:match("^%d+$")and tonumber(q)>0 and tonumber(q)<=2147483647 then
gallery.rows[1]={tonumber(q),"自定义贴图",""}
end
gallery.choice=gallery.rows[1];display.draw();return true
end
a.gallery=function()
controls.finish(false);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
s.menu=s.menu=="gallery"and nil or"gallery"
if s.menu then search(gallery.query)else display.draw()end
end
local function apply(id)
s.menu=nil;s.message=id==0 and"已切换到纯色背景"or"已使用背景 #"..id
display.changed(s.edit(function(d)d.background.fileID=id end))
end
function a.galleryPanel(ui,x,y)
local n=#gallery.rows
local function change(delta)
gallery.page=gallery.page+delta;gallery.choice=gallery.rows[(gallery.page-1)*5+1];display.draw()
end
ui.edit("bg_search",gallery.query,x,y,292,search,a.editFocus,nil,true,"搜索地名、主题或贴图 ID · Enter")
ui.button("bg_clear","全部",x+298,y,60,function()search("")end)
ui.button("bg_close","×",x+428,y,24,a.closePanel)
local selected=gallery.choice
for i=1,5 do
local row=gallery.rows[(gallery.page-1)*5+i]
if row then
ui.button("bg_item_"..i,row[2],x,y+30+(i-1)*32,148,function()gallery.choice=row;display.draw()end,
selected==row,true,row[3].."  #"..row[1],28)
end
end
if selected then
local id=selected[1]
ui.image("bg_preview",id,x+156,y+30,296,156)
ui.text("bg_label",selected[2].."  #"..id,x+156,y+188,296,24)
else ui.text("bg_empty","没有匹配的贴图，可输入 FileDataID。",x+14,y+70,420,40)end
ui.button("bg_prev","‹",x,y+192,34,function()change(-1)end,false,gallery.page>1)
ui.text("bg_page",gallery.page.." / "..math.max(1,math.ceil(n/5)),x+48,y+192,60,22)
ui.button("bg_next","›",x+114,y+192,34,function()change(1)end,false,gallery.page*5<n)
ui.button("bg_color","还原纯色",x,y+226,148,function()apply(0)end)
ui.button("bg_apply","使用这张背景",x+156,y+226,296,function()apply(selected[1])end,true,selected~=nil)
ui.text("bg_hint","预览不改动场景 · 问号表示贴图不可用 · 照片按画幅拉伸背景",x,y+254,452,20,11)
end
end
return P
end)()
gameModules["transfer"]=(function()
local T={}
local format,geometryFormat,limit="trp3-studio/1","trp3-studio/2",1179648
local function readScene(ctx,s,text)
local ok,data=ctx.data.tryDecode(text,limit)
if not ok or type(data)~="table"or type(data.scene)~="table"or data.scene.models==ctx.data.null
or data.format~=(data.scene.geometry and geometryFormat or format)then
return nil,"请使用完整的摄影工坊场景码（最大 1152 KiB）。"
end
local doc,why=ctx.modelScene.validate(data.scene)
if not doc then return nil,why end
for i in ipairs(doc.models)do
if data.scene.models[i].equipment==ctx.data.null then return nil,"装备列表无效"end
end
local cameras,err=s.validateCameras(data.cameras)
if not cameras then return nil,err end
return{scene=doc,cameras=cameras}
end
local function exportScene(ctx,stage,s)
local files={}
for _,m in ipairs(s.document.models)do
local h=stage.actors[m.id]
if m.source.kind=="creatureDisplayID"and h and h.ready and h.actor and h.actor.GetModelFileID then
local ok,id=G.pcall(h.actor.GetModelFileID,h.actor)
if ok and type(id)=="number"and id>0 and id<=2147483647 then files[tostring(m.source.id)]=id end
end
end
return ctx.data.encode({format=s.document.geometry and geometryFormat or format,scene=s.document,cameras=s.cameras,previewFiles=files})
end
function T.bind(ctx,stage,s,controls,a,display)
local function notice(message)s.message=message;display.draw()end
local function prepare()
controls.finish(false);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
end
local function review(text)
local data,why=readScene(ctx,s,text)
if not data then notice("未导入："..tostring(why));return end
s.pendingScene=data;s.menu="incoming";display.draw()
end
a.pasteScene=function()
prepare()
ctx.ui.prompt("粘贴完整场景码 · 确定后可选择替换场景或仅追加模型","",review)
end
a.readScene=function()
prepare()
if not G or type(G.TRP3StudioInbox)~="string"or G.TRP3StudioInbox==""then
notice("收件箱为空。请在 Blender 写入魔兽，启用 TRP3StudioBridge 后 /reload。");return
end
review(G.TRP3StudioInbox)
end
a.applyScene=function(append)
local data=s.pendingScene;if not data then return end
local d=data.scene
controls.finish(false)
if append then
local ok,why=s.importLayout(d,true)
if not ok then notice("未追加："..tostring(why));return end
controls.exitLocal()
else
local ok,why=s.replaceScene(d,data.cameras,controls.exitLocal)
if not ok then notice("未替换："..tostring(why));return end
end
a.blueprintResetProgress()
s.menu=nil;s.pendingScene=nil;s.focusAfterImport=nil
s.message=(append and"已追加 "or"已载入 ")..#d.models.." 个模型"..(d.geometry and"、"..#d.geometry.instances.." 个布景网格"or"").." · Ctrl+Z 可撤销"
display.changed(true)
end
local function send(disk)
prepare()
if disk and(not G or type(G.TRP3StudioInbox)~="string")then
notice("请先从 Blender 安装并启用 TRP3StudioBridge。");return
end
local ok,text=G.pcall(exportScene,ctx,stage,s)
if not ok or#text>limit then notice("场景过大，无法完整导出。");return end
if disk then
G.TRP3StudioOutbox=text
notice("已写入发件箱 · /reload 后，在 Blender 打开 SavedVariables 中的 TRP3StudioBridge.lua")
else
ctx.ui.prompt("完整场景码 · Ctrl+A、Ctrl+C 复制到 Blender，Esc 返回（"..#text.." 字节）",text,function()end)
end
end
a.copyScene=function()send(false)end
a.writeScene=function()send(true)end
end
return T
end)()
gameModules["ui"]=(function()
local UI={}
function UI.layout(w,h,_,focus,s)
local right=focus and 0 or math.max(220,math.min(300,math.floor(w*.20)))
local timeline=focus and 0 or(s and s.workspace=="animation"and 110 or 56)
local split=math.max(132,math.min(230,math.floor(h*.34)))
return{w=w,h=h,dock=right,x=w-right,split=split,rows=math.max(1,math.floor((split-84)/20)),timeline=timeline,viewport={x=0,y=48,w=w-right,h=h-68-timeline}}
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
for i,line in ipairs(shapes[kind]or shapes.object)do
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
text(prefix.."label_"..mode,mode=="move"and"位置"or mode=="rotate"and"旋转"or"缩放（等比）",x+4,y,w-8,group,11,c.muted);y=y+group
for i,axis in ipairs(mode=="scale"and{"x"}or{"x","y","z"})do
local v=m and(mode=="move"and m.position[axis]or mode=="rotate"and m.rotation[axis]*180/math.pi or m.scale)or(mode=="scale"and 1 or 0)
text(prefix..mode..axis,mode=="scale"and"XYZ"or axis:upper(),x+9,y,29,row,11,c.muted)
local id=prefix..(mode=="move"and"axis_value_"or mode=="rotate"and"rotation_value_"or"scale_value_")..axis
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
button("focus_view",s.focusView and"还原"or"□",right-42,26,36,a.focusView,s.focusView,true,"最大化区域 / Ctrl+Space",20)
text("viewport_heading",s.navigation=="fly"and"漫游 · WASD / QE"or s.localID and"用户透视（局部）"or s.cameraView and"摄像机透视"or"用户透视",52,57,220,20,12)
text("active_object",m and("(1) 场景集合 | "..m.name)or"场景集合",52,78,280,20,11)
local generation=s.blueprint and s.blueprint.generation
if generation and not generation.done then text("generation_progress",generation.message,52,102,math.max(200,right-100),24,13)end
if s.showTools~=false then
for i,t in ipairs({{"move","移动 G"},{"rotate","旋转 R"},{"scale","缩放 S"}})do
iconButton("tool_"..t[1],t[1],8,104+(i-1)*36,function()a.tool(t[1])end,s.tool==t[1]and s.navigation=="object",t[2])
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
local id=o.id;local hidden=s.hidden[id]or(s.localID and s.localID~=id)
local ry=72+(row-1)*20
button("object_"..row,"       "..o.name,right+8,ry,l.dock-42,function()a.select(id)end,s.selected==id,true,o.name,20,c.header,"LEFT")
rect("object_icon_"..row,right+19,ry+6,7,7,c.orange)
button("visibility_"..row,hidden and"−"or"○",w-30,72+(row-1)*20,24,function()a.hide(id)end,false,true,hidden and"显示对象"or"隐藏对象",20)
end
end
local pages=math.max(1,math.ceil(#objects/s.pageSize));local py=l.split-22
button("prev","‹",right+8,py,24,function()a.page(-1)end,false,s.page>1,nil,20)
text("object_page",s.page.." / "..pages,right+40,py,80,20,11,c.muted)
button("next","›",w-32,py,24,function()a.page(1)end,false,s.page<pages,nil,20)
local y=l.split+2
rect("properties",right,y,l.dock,h-20-y,c.panel);rect("properties_header",right,y,l.dock,24,c.header)
text("properties_context",s.properties=="object"and(m and m.name or"物体")or s.properties=="world"and"世界环境"or s.properties=="pose"and"动画定格"or"输出属性",right+38,y,l.dock-44,24,12)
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
if s.menu=="gallery"or s.menu=="cameras"or s.menu=="incoming"or s.menu=="meshes"then
local incoming=s.menu=="incoming"
local bw=s.menu=="gallery"and 476 or 422
local bh=incoming and 164 or 300
local x,y=math.max(4,math.min(416,w-bw-6)),28
z=3;button("studio_popup","",x,y,bw,function()end,false,true,nil,bh,c.bg);z=4
if s.menu=="gallery"then a.galleryPanel(widgets,x+12,y+12)
elseif s.menu=="cameras"then a.cameraPanel(widgets,x+12,y+12)
elseif s.menu=="meshes"then a.meshPanel(widgets,x+12,y+12)
else
local data=s.pendingScene;local d=data.scene
text("incoming_title",d.title,x+12,y+8,390,26,14)
text("incoming_count",#d.models.." 模型 · "..(d.geometry and#d.geometry.instances or 0).." 布景 · "..#data.cameras.." 备用机位 · "..d.width.." × "..d.height,x+12,y+36,398,22)
text("incoming_help","替换会更新模型、镜头、背景、滤镜与尺寸。可一次撤销。",x+12,y+60,398,44,12,c.muted)
button("incoming_replace","替换整个场景",x+12,y+116,138,function()a.applyScene(false)end,true)
button("incoming_append",d.geometry and"追加模型与布景"or"仅追加模型",x+156,y+116,142,function()a.applyScene(true)end,false,#d.models>0 or d.geometry~=nil)
button("incoming_cancel","取消",x+304,y+116,106,a.closePanel)
end
elseif s.menu=="add"then
local x,y=192,50;local blueprint=s.assetTab=="blueprint";local bw,bh=blueprint and 440 or 278,blueprint and math.min(480,h-60)or 340
z=3;button("asset_popup","",x,y,bw,function()end,false,true,nil,bh,c.bg);z=4
button("asset_tab_catalog","模型库",x+12,y+4,120,function()a.assetTab("catalog")end,not blueprint,true,nil,24)
button("asset_tab_blueprint","家宅蓝图",x+144,y+4,122,function()a.assetTab("blueprint")end,blueprint,true,nil,24)
if blueprint then a.blueprintDraw(widgets,x,y,bw,bh)else
local mine=s.category=="mine"
edit("search",s.query or"",x+12,y+32,254,a.search,a.editFocus,nil,true,mine and"搜索我的资产 · 名称或 ID"or"名称 / display ID / file ID")
local name="全部模型";for _,r in ipairs(ctx.content.modelCategories)do if r.id==s.category then name=r.name end end
button("category",(mine and"切换分类"or name).." ▾",x+12,y+61,120,a.catalogMenu,s.catalogMenu,true,nil,24,c.field)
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
button("store_"..i,mine and"改名"or"收藏",x+(mine and 173 or 210),ry,mine and 44 or 56,function()a.storeAsset(r)end,false,true,nil,25)
if mine then button("forget_"..i,"移除",x+221,ry,45,function()a.forgetAsset(r)end,false,true,"仅从资产库移除",25)end
end
end
if#s.results==0 then text("empty_library",mine and"在模型库搜索并收藏，或收藏选中模型。"or"可输入 file 198115 或 display 28449",x+16,y+100,242,66,12,c.muted)end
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
help={{"diagnostic","诊断日志",a.log}},view={{"walk_view","漫游 WASD（Shift+F）",function()a.navigation("fly")end},{"view_perspective","透视",function()a.view("perspective")end},{"view_front","前视 1",function()a.view("front")end},{"view_right","右视 3",function()a.view("right")end},{"view_top","顶视 7",function()a.view("top")end},{"focus","聚焦 F",a.focus},{"local_view",s.localID and"退出独立查看 /"or"独立查看 /",a.localView},{"recall_menu","回到主镜头",a.recall}},
select={{"show_all","显示全部",a.showAll},{"hide","隐藏选中 H",function()a.hide()end}},object={{"transform","精确变换",a.transform},{"rename_object","对象名称",a.rename},{"duplicate","复制对象",a.duplicate},{"delete","删除对象",a.delete},{"equipment_menu","NPC / 角色装备",a.equipment},{"pose_menu","动画与定格时间",a.pose}}}
local entries=menus[s.menu]or{};local xs={file=4,edit=48,render=92,window=136,help=180,view=118,select=160,object=244}
local x,y=xs[s.menu]or 4,(s.menu=="view"or s.menu=="select"or s.menu=="object")and 48 or 24
rect("menu_bg",x,y,202,#entries*27+8,c.bg)
for i,t in ipairs(entries)do
local enabled=(s.menu~="object"and t[1]~="hide")or m~=nil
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
end)()
gameModules["viewport"]=(function()
local V={}
local function copy(v)if type(v)~="table"then return v end;local out={};for k,n in pairs(v)do out[k]=copy(n)end;return out end
local function clamp(n,a,b)return math.max(a,math.min(b,n))end
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end
local function wrap(n)return(n+math.pi)%(2*math.pi)-math.pi end
function V.new(ctx,stage,s,redraw,layout)
local self={};local drag,nav;local cameraMoving=false
local M=ctx.modelScene.math
s.tool=s.tool or"move";s.navigation="object";s.grid=true;s.snap=false;s.axis="screen";s.cameraView=false
s.orbitTarget=s.orbitTarget or{x=0,y=0,z=1}
function self.guides()
stage.setGuides({enabled=not s.preview,grid=s.grid,selected=s.selected,tool=s.tool,axis=s.axis,target=s.orbitTarget})
stage.setReferenceCamera(s.document.camera)
end
local function leaveLocal()
if s.localReturn then
s.workingCamera=copy(s.localReturn.camera);s.orbitTarget=copy(s.localReturn.target);s.cameraView=s.localReturn.cameraView
layout()
end
s.localID=nil;s.localReturn=nil
end
function self.exitLocal()
if s.localID then leaveLocal();stage.setCamera(s.workingCamera)end
end
function self.visibility()
if s.localID then
local exists=false;for _,m in ipairs(s.document.models)do if m.id==s.localID then exists=true;break end end
if not exists then leaveLocal();stage.setCamera(s.workingCamera)end
end
local hidden={}
if not s.preview then
for _,m in ipairs(s.document.models)do
if s.hidden[m.id]or(s.localID and m.id~=s.localID)then hidden[m.id]=true end
end
end
stage.setHidden(hidden);self.guides()
end
function self.hide(id)
self.finish(false)
id=id or s.selected;if not stage.actors[id]then s.message="请先选择对象";redraw(true);return end
local wasHidden=s.hidden[id]or(s.localID and s.localID~=id)
if s.localID then leaveLocal();stage.setCamera(s.workingCamera)end
s.hidden[id]=not wasHidden or nil
s.message=s.hidden[id]and"已在工作视口隐藏；截图仍包含此对象。"or"已恢复对象显示。"
self.visibility();ctx.save.request("viewport_visibility");redraw(true)
end
function self.showAll()
self.finish(false);leaveLocal();s.hidden={};stage.setCamera(s.workingCamera);self.visibility()
s.message="已恢复所有对象显示。";ctx.save.request("viewport_visibility");redraw(true)
end
function self.localView()
self.finish(false)
if s.localID then leaveLocal();stage.setCamera(s.workingCamera);self.visibility();s.message="已返回全局视图。"
else
local m=s.selectedModel()
if not m or s.hidden[m.id]then s.message="请先选择可见对象，再进入独立查看。";redraw(true);return end
s.localReturn={camera=copy(s.workingCamera),target=copy(s.orbitTarget),cameraView=s.cameraView};s.localID=m.id
self.visibility();self.focus(false);s.message="独立查看：仅显示当前对象；再次点击退出，截图仍包含完整场景。"
end
redraw(true)
end
local function cameraChanged()
if s.cameraView then s.cameraView=false;layout()end
stage.setCamera(s.workingCamera);self.guides();redraw(false)
end
local function setOrbit(yaw,pitch,radius)
local c=s.workingCamera;c.yaw=wrap(yaw);c.pitch=clamp(pitch,-math.pi/2+.001,math.pi/2-.001);c.roll=0
local cp=math.cos(c.pitch)
c.x=clamp(s.orbitTarget.x-math.cos(c.yaw)*cp*radius,-9999,9999);c.y=clamp(s.orbitTarget.y-math.sin(c.yaw)*cp*radius,-9999,9999);c.z=clamp(s.orbitTarget.z-math.sin(c.pitch)*radius,-9999,9999)
cameraChanged()
end
function self.focus(all,ids)
local center,radius
if not all and s.selected and not stage.isVisible(s.selected)then s.message="对象在当前视口中隐藏，请先恢复显示。";redraw(true);return end
if not all and s.selected then center,radius=stage.modelBounds(s.selected)end
if not center then
center={x=0,y=0,z=0};local count=0
for _,m in ipairs(s.document.models)do local p=(not ids or ids[m.id])and stage.modelBounds(m.id);if p then count=count+1;for _,k in ipairs({"x","y","z"})do center[k]=center[k]+p[k]end end end
if count>0 then for _,k in ipairs({"x","y","z"})do center[k]=center[k]/count end end
radius=2
for _,m in ipairs(s.document.models)do if not ids or ids[m.id]then local p,r=stage.modelBounds(m.id);if p then radius=math.max(radius,distance(center,p)+r)end end end
end
s.orbitTarget=center;setOrbit(s.workingCamera.yaw,s.workingCamera.pitch,clamp(radius*1.3/math.sin(s.workingCamera.fov/2),1,2000));ctx.save.request("frame_selection")
end
function self.view(kind)
self.finish(false)
local yaw,pitch=.65,-.42
if kind=="front"then yaw,pitch=0,0 elseif kind=="right"then yaw,pitch=math.pi/2,0 elseif kind=="top"then yaw,pitch=0,-math.pi/2+.001 end
setOrbit(yaw,pitch,math.max(1,distance(s.workingCamera,s.orbitTarget)));ctx.save.request("view_preset")
end
function self.finish(commit)
if drag then
ctx.perf.note("studio.transform_end",{id=drag.id,tool=s.tool,axis=s.axis,commit=commit,changed=drag.changed,dx=drag.totalX,dy=drag.totalY})
local m=s.selectedModel()
if m and m.id==drag.id then
if commit and drag.changed then
s.checkpoint(drag.before);ctx.save.request("transform")
elseif not commit then m.position=copy(drag.original.position);m.rotation=copy(drag.original.rotation);m.scale=drag.original.scale;stage.setTransform(m.id,m)end
end
end
local active=drag~=nil or nav~=nil;drag=nil;nav=nil;stage.trackPointer(false);self.guides();redraw(true);return active
end
local function begin(x,y,modal)
local m=s.selectedModel();if not m or not stage.isVisible(m.id)then return false end
drag={id=m.id,original=copy(m),before=s.snapshot(),startX=x,startY=y,totalX=0,totalY=0,changed=false,modal=modal}
ctx.perf.note("studio.transform_begin",{id=m.id,tool=s.tool,axis=s.axis,modal=modal,position=copy(m.position),x=x,y=y})
if modal then stage.trackPointer(true)end
return true
end
function self.tool(mode,modal)
self.finish(false);s.tool=mode;s.navigation="object"
if modal then local x,y=stage.pointerPosition();if not x or not begin(x,y,true)then s.message="请先选择可见的场景对象"end end
self.guides();redraw(true)
end
function self.navigation(mode)
self.finish(false);s.navigation=s.navigation==mode and"object"or mode
s.message=s.navigation=="object"and"左键选择并变换物体"or(s.navigation=="fly"and"漫游：WASD 移动，Q/E 升降，Shift 加速，右键看向；Esc 退出。"or s.navigation=="orbit"and"左键拖动：围绕目标旋转视角"or s.navigation=="pan"and"左键拖动：平移视角"or"左键上下拖动：推近 / 拉远视角")
redraw(true)
end
function self.stepCamera(dt,held)
local x=(held.walkRight and 1 or 0)-(held.walkLeft and 1 or 0)
local y=(held.walkForward and 1 or 0)-(held.walkBack and 1 or 0)
local z=(held.walkUp and 1 or 0)-(held.walkDown and 1 or 0)
if s.preview or s.menu or s.navigation~="fly"or drag or(x==0 and y==0 and z==0)then
if cameraMoving then cameraMoving=false;ctx.save.request("camera_walk")end;return
end
local f,r=stage.forward,stage.right
local delta=M.unit({x=f.x*y+r.x*x,y=f.y*y+r.y*x,z=f.z*y+r.z*x+z});if not delta then return end
local fast=ctx.input.readKey("SHIFT")or ctx.input.readKey("LSHIFT")or ctx.input.readKey("RSHIFT")
local speed=clamp(distance(s.workingCamera,s.orbitTarget)*.3,3,120)*(fast and 4 or 1)*math.min(dt,.1)
for _,axis in ipairs({"x","y","z"})do
local movement=clamp(delta[axis]*speed,math.max(-9999-s.workingCamera[axis],-9999-s.orbitTarget[axis]),math.min(9999-s.workingCamera[axis],9999-s.orbitTarget[axis]))
s.workingCamera[axis]=s.workingCamera[axis]+movement;s.orbitTarget[axis]=s.orbitTarget[axis]+movement
end
cameraMoving=true;cameraChanged()
end
function self.axis(axis)
s.axis=axis
if drag then
self.transform({dx=0,dy=0,shift=false,ctrl=false})
end
self.guides();redraw(true)
end
local function snap(value,step)return math.floor(value/step+.5)*step end
local function planeVector(x,y,p,axis)
local origin,direction=stage.ray(x,y);if not direction or math.abs(direction[axis])<.0001 then return nil end
local t=(p[axis]-origin[axis])/direction[axis];if t<=0 then return nil end
return M.unit(M.sub(M.add(origin,direction,t),p))
end
function self.transform(event)
if not drag then return end
local m=s.selectedModel();if not m or m.id~=drag.id then self.finish(false);return end
local speed=event.shift and.1 or 1
drag.totalX=drag.totalX+(event.dx or 0)*speed;drag.totalY=drag.totalY+(event.dy or 0)*speed
if not drag.modal and not drag.changed and drag.totalX^2+drag.totalY^2<9 then return end
local original=drag.original;local rounding=s.snap or event.ctrl
if s.tool=="move"then
local delta=stage.dragDelta(original.position,drag.totalX,drag.totalY,s.axis)
for _,k in ipairs({"x","y","z"})do local value=original.position[k]+delta[k];m.position[k]=clamp(rounding and snap(value,.25)or value,-1000,1000)end
elseif s.tool=="rotate"then
local axis=s.axis=="screen"and"z"or s.axis
local start=planeVector(drag.startX,drag.startY,original.position,axis)
local finish=planeVector(drag.startX+drag.totalX,drag.startY+drag.totalY,original.position,axis)
local angle=(drag.totalX-drag.totalY)*.01
if start and finish then angle=M.atan2(M.cross(start,finish)[axis],M.dot(start,finish))end
if rounding then angle=snap(angle,math.pi/12)end
m.rotation=M.rotateWorldEuler(original.rotation,axis,angle)
else
local factor=math.exp(clamp((drag.totalX-drag.totalY)*.008,-8,8));local value=original.scale*factor
m.scale=clamp(rounding and snap(value,.1)or value,.01,100)
end
local ok=stage.setTransform(m.id,m);if not ok then self.finish(false);return end
drag.changed=true;self.guides();redraw(false)
end
function self.pointer(event)
if s.preview or ctx.session.isPaused()then self.finish(false);return end
if event.phase=="cancel"then self.finish(false);return end
if event.phase=="down"then
s.catalogMenu=false
ctx.ui.forms.close();ctx.ui.surface().blurInputs()
ctx.input.acquire()
if drag and drag.modal then if event.button=="LeftButton"then self.finish(true)elseif event.button=="RightButton"then self.finish(false)end;return end
if event.button=="MiddleButton"or event.button=="RightButton"then nav=s.navigation=="fly"and event.button=="RightButton"and"fly"or event.shift and"pan"or"orbit";return end
if event.button=="LeftButton"and s.navigation~="object"and s.navigation~="fly"then nav=s.navigation;return end
if event.button=="LeftButton"then
local axis=stage.hitGizmo(event.x,event.y)
if axis and s.selectedModel()then s.axis=axis else s.select(stage.pick(event.x,event.y),true)end
ctx.perf.note("studio.select",{id=s.selected,x=event.x,y=event.y,gizmo=axis,tool=s.tool})
self.guides();redraw(true);if s.navigation~="fly"then begin(event.x,event.y,false)end
end
elseif event.phase=="up"then
if not(drag and drag.modal)then if nav then ctx.save.request("navigation")end;self.finish(true)end
elseif event.phase=="wheel"then
if drag then return end
setOrbit(s.workingCamera.yaw,s.workingCamera.pitch,clamp(distance(s.workingCamera,s.orbitTarget)*math.exp(-event.delta*.14),.15,2000));ctx.save.request("zoom")
elseif event.phase=="move"then
if drag then self.transform(event)
elseif nav=="fly"then
local c=s.workingCamera;local radius=math.max(1,distance(c,s.orbitTarget))
c.yaw=wrap(c.yaw-event.dx*.006);c.pitch=clamp(c.pitch-event.dy*.006,-math.pi/2+.001,math.pi/2-.001)
local cp=math.cos(c.pitch)
s.orbitTarget={x=clamp(c.x+math.cos(c.yaw)*cp*radius,-9999,9999),y=clamp(c.y+math.sin(c.yaw)*cp*radius,-9999,9999),z=clamp(c.z+math.sin(c.pitch)*radius,-9999,9999)}
cameraChanged()
elseif nav=="orbit"then setOrbit(s.workingCamera.yaw-event.dx*.006,s.workingCamera.pitch-event.dy*.006,distance(s.workingCamera,s.orbitTarget))
elseif nav=="dolly"then setOrbit(s.workingCamera.yaw,s.workingCamera.pitch,clamp(distance(s.workingCamera,s.orbitTarget)*math.exp(event.dy*.012),.15,2000))
elseif nav=="pan"then
local delta=stage.dragDelta(s.orbitTarget,event.dx,event.dy,"screen")
for _,k in ipairs({"x","y","z"})do
local movement=clamp(-delta[k],math.max(-9999-s.orbitTarget[k],-9999-s.workingCamera[k]),math.min(9999-s.orbitTarget[k],9999-s.workingCamera[k]))
s.orbitTarget[k]=s.orbitTarget[k]+movement;s.workingCamera[k]=s.workingCamera[k]+movement
end
cameraChanged()
end
end
end
function self.active()return drag~=nil or nav~=nil end
function self.nudge(axis,direction)
self.finish(false)
local ok,why=s.updateSelected(function(m)
if s.tool=="move"then m.position[axis]=clamp(m.position[axis]+direction*.25,-1000,1000)
elseif s.tool=="rotate"then m.rotation[axis]=wrap(m.rotation[axis]+direction*math.pi/12)
else m.scale=clamp(m.scale+direction*.1,.01,100)end
end)
local m=s.selectedModel();if ok and m then stage.setTransform(m.id,m);ctx.save.request("nudge")elseif why then s.message=why end
self.guides();redraw(true)
end
function self.key(pressed)
if s.preview then return end
if pressed.focus and(ctx.input.readKey("SHIFT")or ctx.input.readKey("LSHIFT")or ctx.input.readKey("RSHIFT"))then self.navigation("fly");return end
if s.navigation=="fly"then return end
if pressed.move then self.tool("move",true)elseif pressed.rotate then self.tool("rotate",true)elseif pressed.scale then self.tool("scale",true)end
if pressed.axisX then self.axis("x")elseif pressed.axisY then self.axis("y")elseif pressed.axisZ then self.axis("z")end
if pressed.confirm then self.finish(true)end
if pressed.focus then self.finish(true);self.focus(false)end
if pressed.home then self.finish(true);self.focus(true)end
if pressed.front then self.view("front")elseif pressed.rightView then self.view("right")elseif pressed.top then self.view("top")end
end
return self
end
return V
end)()
local gameFactory=(function()
return function(ctx,modules)
local stage,ui,s,controls;local a={};local nextStatus,nextDraw,nextLog=0,0,10;local lastStatus,drawPending
local function clone(v)if type(v)~="table"then return v end;local out={};for k,n in pairs(v)do out[k]=clone(n)end;return out end
local function notify(message)if s then s.message=message end;ctx.ui.notify(message,ctx.snapshots.isViewer)end
local function fit(w,h,v)
local ratio=math.min(v.w/w,v.h/h);return{x=v.x+(v.w-w*ratio)/2,y=v.y+(v.h-h*ratio)/2,w=w*ratio,h=h*ratio}
end
local function layout()
local d=s.preview and s.shot or s.document
if s.preview then stage.setViewport({x=0,y=0,w=d.width,h=d.height});return end
local w,h=ctx.ui.window.canvasSize()
if s.canvasW~=w or s.canvasH~=h then s.canvasW,s.canvasH=w,h;ctx.ui.resizeCanvas(w,h)end
s.layout=modules.ui.layout(w,h,nil,s.focusView,s)
s.pageSize=s.layout.rows;s.reconcile()
s.framing=s.cameraView and fit(d.width,d.height,s.layout.viewport)or nil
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
if ok then ctx.save.request("studio_edit");render()else notify(err or"没有可执行的操作");draw()end
return ok,err
end
local function workspace()
ctx.ui.forms.close();ctx.ui.surface().blurInputs();controls.finish(false);s.catalogMenu=false;layout();draw()
end
a.menu=function(menu)s.menu=s.menu~=menu and menu or nil;workspace()end
a.closeMenu=function()s.menu=nil;draw()end
a.closePanel=function()s.menu=nil;workspace()end
a.workspace=function(id)s.workspace=id;s.menu=nil;s.properties=id=="animation"and"pose"or id=="rendering"and"output"or"object";s.focusView=false;workspace()end
a.toolbar=function()s.showTools=s.showTools==false;workspace()end
a.sidebar=function()s.sidebar=not s.sidebar;workspace()end
a.focusView=function()s.focusView=not s.focusView;workspace()end
a.search=function(value)
local ok,why=s.search(value);draw();return ok,why
end
a.category=function(id)s.category=id;s.catalogMenu=false;s.search(s.query or"");draw()end
a.catalogMenu=function()s.catalogMenu=not s.catalogMenu;draw()end
a.catalogPage=function(delta)s.catalogPage=math.max(1,math.min(math.max(1,math.ceil(#s.results/5)),s.catalogPage+delta));draw()end
a.import=function(r,drop)
controls.finish(false)
local position={x=0,y=0,z=0}
if#s.document.models>0 then position={x=math.max(-999,math.min(999,s.orbitTarget.x)),y=math.max(-999,math.min(999,s.orbitTarget.y+3)),z=0}end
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
a.save=function()local ok,why=ctx.save.flush("studio_manual");notify(ok and"项目已保存"or"保存失败："..tostring(why));draw()end
a.capture=function()
controls.finish(true);ctx.ui.forms.close();ctx.ui.surface().blurInputs()
local status=stage.status()
if status.pending>0 or#status.errors>0 then notify("模型尚未就绪，请等待加载或移除有问题的对象。");draw();return end
s.capture();s.preview=true;ctx.input.release();ctx.save.request("capture");render()
end
a.back=function()s.preview=false;ctx.session.resume();ctx.input.acquire();render()end
a.export=function()
if not s.shot or s.exported then return end
local status=stage.status();if status.pending>0 or#status.errors>0 then notify("预览尚未就绪，暂不能导出");draw();return end
local result=ctx.snapshots.publish("photo",s.shot,s.shotOperation)
if result.status=="complete"then s.exported=true;s.exportBytes=result.storage and result.storage.payloadBytes;notify("独立三维截图已放入 TRP3 背包，可直接交易。")
else notify(result.reason or result.status);s.preview=false;render()end
draw()
end
a.trade=function()local ok,why=ctx.trade.open();ctx.session.resume();notify(ok and"请将截图道具拖入 TRP3 交易窗口"or tostring(why));draw()end
a.log=function(button)
controls.finish(false);ctx.ui.forms.close()
if button~="RightButton"then ctx.perf.note("studio.diagnostic",stage.diagnostics());ctx.perf.saveLog()end
ctx.ui.showLog(button=="RightButton")
end
return{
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
stage.onPointer(function(event)if event.phase=="down"and s.menu then s.menu=nil;draw()end;controls.pointer(event)end);render();ctx.input.acquire()
end,
onFixedUpdate=function(dt,input)
if controls then
local ctrl=ctx.input.readKey("CTRL")or ctx.input.readKey("LCTRL")or ctx.input.readKey("RCTRL")
if not ctrl then controls.key(input.pressed)end
if not s.preview then
if input.pressed.workspaceFocus and ctrl then a.focusView()end
if input.pressed.toolbar then a.toolbar()end
if input.pressed.sidebar then a.sidebar()end
if input.pressed.scale and ctrl then a.save()end
if input.pressed.axisZ and ctrl then
if ctx.input.readKey("SHIFT")or ctx.input.readKey("LSHIFT")or ctx.input.readKey("RSHIFT")then a.redo()else a.undo()end
end
if input.pressed.render then a.capture()end
if input.pressed.hide then
if ctx.input.readKey("ALT")or ctx.input.readKey("LALT")or ctx.input.readKey("RALT")then a.showAll()
elseif s.selected and stage.isVisible(s.selected)then a.hide()end
end
if input.pressed.localView then a.localView()end
if not ctrl then controls.stepCamera(dt,input.held or{})end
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
if ctx.clock.now()>=nextLog and not(controls and controls.active())then
nextLog=ctx.clock.now()+10
ctx.perf.note("studio.diagnostic",stage.diagnostics());ctx.perf.saveLog()
end
if ctx.clock.now()<nextStatus then return end;nextStatus=ctx.clock.now()+.5
local status=stage.status();local label=table.concat(status.errors,"; ")
if label==""and status.pending>0 then label="正在载入模型："..status.pending end
if label~=lastStatus then
if label~=""then notify(label)elseif lastStatus and lastStatus~=""then notify("模型已就绪")end
lastStatus=label;draw()
end
end,
onSave=function()if not s then return{}end;local state=s.save();state.window=ctx.ui.window.state();state.blueprintCode=s.blueprint and s.blueprint.code;return state end,
onPause=function()if controls then controls.finish(false)end end,
onStop=function(reason)
if a.releaseLibrary then a.releaseLibrary()end
ctx.perf.note("studio.close",{reason=reason,scene=stage and stage.diagnostics()})
end,
onCloseRequested=function(reason)
if reason=="escape"and ctx.ui.forms.isOpen()then ctx.ui.forms.close();return end
if s and s.navigation=="fly"and not s.preview and reason=="escape"then controls.navigation("fly");return end
if controls and controls.active()and reason=="escape"then controls.finish(false);return end
if s and s.preview and reason=="escape"then a.back();return end
if s and reason=="escape"and s.menu then a.closePanel();return end
if s and reason=="escape"and s.focusView then a.focusView();return end
if s and reason=="escape"and s.sidebar then a.sidebar();return end
if ctx.snapshots.isViewer then ctx.session.stop(reason,{save=false});return end
local ok,why=ctx.save.flush("studio_close")
if ok then ctx.session.stop(reason,{save=false})else notify("保存失败，窗口已保留："..tostring(why));draw()end
end,
}
end
end)()
local function createGame(ctx)return gameFactory(ctx,gameModules)end
E.registerGame("blender_studio",{apiVersion=1,saveVersion=1,create=createGame})
args.custom.ig_status="ready"
G.TRP3_API.script.runWorkflow(args,"o","wf_open")