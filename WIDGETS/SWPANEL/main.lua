-- SwitchPanel V2.7 | EdgeTX 2.12.x colour radios
-- Read-only control/status: no channel, switch, timer or special-function writes.
-- Optional audio uses the radio's native WAV playback.
local NAME, ROOT, MAX = "SwPanel", "/WIDGETS/SWPANEL/", 14
local floor, min, max = math.floor, math.min, math.max
local function clamp(v,a,b) return max(a,min(b,v)) end
local palette = {
  {"GREEN",22,131,66}, {"RED",207,41,47}, {"AMBER",225,151,19},
  {"BLUE",39,103,208}, {"CYAN",25,185,204}, {"WHITE",239,242,245},
  {"GREY",102,111,125}, {"PURPLE",135,73,186}, {"ORANGE",234,106,27},
  {"YELLOW",241,214,47}, {"BLACK",15,18,22}, {"PINK",222,82,143}
}
-- Appearance choices are independent of the existing switch/alert palette.
-- Index zero means the original instrument colours.
local themeExtra={{"CHARCOAL",36,40,43},{"NAVY",13,30,56},{"SILVER",193,204,212}}
local intensityNames={"ORIGINAL","MEDIUM","RICH","HIGH"}
local DEFAULT_INTENSITY=3
local MAX_BORDER=10
local C, P, ink, A = nil,nil,nil,nil
local themeColors,themeNames,themeInk,themeLum={},{},{},{}
local function initColors()
  if C then return end
  C={bg=lcd.RGB(16,19,23), panel=lcd.RGB(38,45,53),
     line=lcd.RGB(65,73,83), text=lcd.RGB(245,246,247),
     muted=lcd.RGB(174,185,196), orange=lcd.RGB(255,174,60),
     error=lcd.RGB(255,95,85)}
  P,ink={},{}
  -- Dedicated annunciator display palette; retain existing setup palette
  -- and all saved color indexes. Each color is rendered as a dim lamp
  -- housing, illuminated text/rim and a readable segmented gauge fill.
  A={recess=lcd.RGB(21,24,26), face=lcd.RGB(8,12,14),
    edge=lcd.RGB(61,75,81), text=lcd.RGB(176,193,201),
    title=lcd.RGB(171,188,197), track=lcd.RGB(29,40,43),
    white=lcd.RGB(245,248,250), lamp={}, housings={{},{},{},{}}, fuel={}, fuelHigh={}, fuelLow={}}
  local factors={.15,.42,.58,.73}
  local caps={999,74,93,112}
  for i,p in ipairs(palette) do
    local r,g,b=p[2],p[3],p[4]
    P[i]=lcd.RGB(r,g,b)
    local lum=0.299*r+0.587*g+0.114*b
    ink[i]=lum>145 and lcd.RGB(14,18,22) or C.text
    A.lamp[i]=lcd.RGB(clamp(floor(r*1.25+50),0,255),
      clamp(floor(g*1.25+50),0,255),clamp(floor(b*1.25+50),0,255))
    -- Precompute all intensity choices, limiting luminance so the
    -- unchanged illuminated legend remains legible (including white/yellow).
    for level=1,4 do
      local k=min(factors[level],(caps[level]-12)/max(1,lum))
      A.housings[level][i]=lcd.RGB(floor(9+r*k),floor(12+g*k),floor(14+b*k))
    end
    local scale=min(1,105/max(1,lum))
    local fr,fg,fb=floor(r*scale),floor(g*scale),floor(b*scale)
    A.fuel[i]=lcd.RGB(fr,fg,fb)
    -- Precomputed highlights and bottom shadows: no gradients or RGB math
    -- in refresh. The middle retains the selected alert colour.
    A.fuelHigh[i]=lcd.RGB(floor(fr+(255-fr)*.47),floor(fg+(255-fg)*.47),floor(fb+(255-fb)*.47))
    A.fuelLow[i]=lcd.RGB(floor(fr*.49),floor(fg*.49),floor(fb*.49))
    themeColors[i],themeNames[i],themeInk[i],themeLum[i]=P[i],p[1],ink[i],lum
  end
  for i,p in ipairs(themeExtra) do
    local idx=#palette+i
    local r,g,b=p[2],p[3],p[4]
    local lum=.299*r+.587*g+.114*b
    themeColors[idx],themeNames[idx],themeLum[idx]=lcd.RGB(r,g,b),p[1],lum
    themeInk[idx]=lum>145 and lcd.RGB(14,18,22) or C.text
  end
  themeNames[0]="ORIGINAL"
  -- Black has a neutral contrasting legend on the charcoal housing.
  A.lamp[11]=lcd.RGB(175,186,191)
  for level=1,4 do
    A.housings[level][11]=lcd.RGB(8+(level-1)*4,11+(level-1)*4,13+(level-1)*4)
  end
end
local function copy(t)
  local r={}
  for k,v in pairs(t) do r[k]=type(v)=="table" and copy(v) or v end
  return r
end
local function validText(v)
  return type(v)=="string" and #v>=1 and #v<=16 and string.match(v,"^[A-Za-z0-9 /+_.%-]+$") and string.match(v,"%S")
end
-- Store an absolute, validated track path. Only immediate WAV files in a
-- voice-language directory are accepted; no arbitrary paths or delimiters.
local function validAudio(path)
  if path==nil then return true end
  if type(path)~="string" or #path>120 then return false end
  local lang,name=string.match(path,"^/SOUNDS/([%w_-]+)/([^/]+)$")
  return lang~=nil and #lang<=12 and #name<=96 and #name>4
    and not string.find(name,'[%c|\\:<>%*%?"]')
    and string.lower(string.sub(name,-4))==".wav"
end
local function audioName(path)
  return path and string.match(path,"([^/]+)$") or "NO AUDIO"
end
local function validColor(v) return type(v)=="number" and v==floor(v) and v>=1 and v<=#palette end
local function validThemeColor(v)
  return type(v)=="number" and v==floor(v) and v>=0 and v<=#palette+#themeExtra
end
local function validIntensity(v)
  return type(v)=="number" and v==floor(v) and v>=1 and v<=#intensityNames
end
local function validBorder(v)
  return type(v)=="number" and v==floor(v) and v>=0 and v<=MAX_BORDER
end
local function defaultAppearance()
  return {text=0,background=0,intensity=DEFAULT_INTENSITY,borderColor=0,borderWidth=0}
end
local function defaults()
  return {switches={},appearance=defaultAppearance(),fuel={source=0,name="FUEL",percent=true,time=false,
    low=30,critical=15,normalColor=1,lowColor=3,criticalColor=2}}
end
local function isButton(s)
  return type(s)=="string" and string.match(s,"^SW[1-6]$")~=nil
end
local function validSource(s)
  return type(s)=="string" and (string.match(s,"^S[A-H]$")~=nil or isButton(s))
end
local function validSwitch(s)
  if not validSource(s.source) or not validText(s.name)
      or (s.count~=2 and s.count~=3) or (isButton(s.source) and s.count~=2) or #s.positions~=s.count then return false end
  local seen={}
  for _,p in ipairs(s.positions) do
    if (p.raw~=-1 and p.raw~=0 and p.raw~=1) or (isButton(s.source) and p.raw==0) or seen[p.raw] or
       not validText(p.label) or not validColor(p.color) or not validAudio(p.audio) then return false end
    seen[p.raw]=true
  end
  return true
end
local function validConfig(cfg)
  local appearance=cfg.appearance
  if appearance and (type(appearance)~="table" or not validThemeColor(appearance.text)
      or not validThemeColor(appearance.background)
      or (appearance.intensity~=nil and not validIntensity(appearance.intensity))
      or not validThemeColor(appearance.borderColor)
      or not validBorder(appearance.borderWidth)) then return false end
  local f=cfg.fuel
  if f.source~=0 and f.source~=1 and f.source~=2 then return false end
  if not validText(f.name) or type(f.low)~="number" or type(f.critical)~="number" or
     f.critical<0 or f.low>100 or f.low<=f.critical or
     not validColor(f.normalColor) or not validColor(f.lowColor) or
     not validColor(f.criticalColor) or #cfg.switches>MAX then return false end
  local seen={}
  for _,s in ipairs(cfg.switches) do
    if not validSwitch(s) or seen[s.source] then return false end
    seen[s.source]=true
  end
  return true
end
-- Inert text format, no load()/execution. Two alternating files tolerate a torn write.
local function configBody(cfg,gen)
  local f=cfg.fuel
  local lines={"SWP1|"..gen,
    table.concat({"F",f.source,f.name,f.percent and 1 or 0,f.time and 1 or 0,
      f.low,f.critical,f.normalColor,f.lowColor,f.criticalColor},"|")}
  local appearance=cfg.appearance
  local intensity=appearance and appearance.intensity or DEFAULT_INTENSITY
  local borderColor=appearance and appearance.borderColor or 0
  local borderWidth=appearance and appearance.borderWidth or 0
  local custom=appearance and (appearance.text~=0 or appearance.background~=0 or intensity~=DEFAULT_INTENSITY or borderColor~=0 or borderWidth~=0)
  if custom then
    if borderColor~=0 or borderWidth~=0 then
      lines[1]="SWP5|"..gen
      lines[#lines+1]=table.concat({"A",appearance.text,appearance.background,intensity,borderColor,borderWidth},"|")
    elseif intensity~=DEFAULT_INTENSITY then
      lines[1]="SWP4|"..gen
      lines[#lines+1]=table.concat({"A",appearance.text,appearance.background,intensity},"|")
    else
      lines[1]="SWP3|"..gen
      lines[#lines+1]=table.concat({"A",appearance.text,appearance.background},"|")
    end
  end
  for _,s in ipairs(cfg.switches) do
    lines[#lines+1]=table.concat({"S",s.source,s.count,s.name},"|")
    for _,p in ipairs(s.positions) do
      if p.audio then
        if not custom then lines[1]="SWP2|"..gen end
        lines[#lines+1]=table.concat({"P",p.raw,p.label,p.color,p.audio},"|")
      else
        lines[#lines+1]=table.concat({"P",p.raw,p.label,p.color},"|")
      end
    end
  end
  return table.concat(lines,"\n").."\n"
end
-- Same on-disk SWP1/SWP2/SWP3/SWP4/SWP5 checksum, but only a bounded slice per callback.
-- The old full checksum was repeated during verification and could exhaust
-- EdgeTX's Lua instruction budget while saving a model.
local CHECK_BYTES=256
local function checksumStep(job)
  local last=min(#job.body,job.at+CHECK_BYTES-1)
  local sum=job.sum
  for i=job.at,last do sum=(sum+string.byte(job.body,i)*i)%65521 end
  job.sum,job.at=sum,last+1
  return job.at>#job.body
end
-- Parse no more than eight records per callback, retaining the validated
-- configuration only after the checksum and schema checks have completed.
local function parseStep(job)
  for i=1,8 do
    local line=job.lines()
    if not line then
      return true,job.gen and job.fSeen and ((job.format~="SWP3" and job.format~="SWP4" and job.format~="SWP5") or job.appSeen) and validConfig(job.cfg)
    end
    local a={}
    for token in string.gmatch(line,"[^|]+") do a[#a+1]=token end
    if (a[1]=="SWP1" or a[1]=="SWP2" or a[1]=="SWP3" or a[1]=="SWP4" or a[1]=="SWP5") and #a==2 and not job.gen then
      job.format=a[1]
      job.gen=tonumber(a[2])
      if not job.gen or job.gen<1 or job.gen~=floor(job.gen) then return true,false end
    elseif a[1]=="F" and #a==10 and job.gen and not job.fSeen then
      if (a[4]~="0" and a[4]~="1") or (a[5]~="0" and a[5]~="1") then return true,false end
      job.cfg.fuel={source=tonumber(a[2]),name=a[3],percent=a[4]=="1",time=a[5]=="1",
        low=tonumber(a[6]),critical=tonumber(a[7]),normalColor=tonumber(a[8]),
        lowColor=tonumber(a[9]),criticalColor=tonumber(a[10])}
      job.fSeen=true
    elseif a[1]=="A" and ((#a==3 and job.format=="SWP3") or (#a==4 and job.format=="SWP4") or (#a==6 and job.format=="SWP5")) and job.fSeen and not job.appSeen and not job.sw then
      local intensity=DEFAULT_INTENSITY
      if job.format=="SWP4" or job.format=="SWP5" then intensity=tonumber(a[4]) end
      local bc,bw=0,0
      if job.format=="SWP5" then bc,bw=tonumber(a[5]),tonumber(a[6]) end
      job.cfg.appearance={text=tonumber(a[2]),background=tonumber(a[3]),intensity=intensity,borderColor=bc,borderWidth=bw}
      if not validThemeColor(job.cfg.appearance.text) or not validThemeColor(job.cfg.appearance.background)
        or not validIntensity(intensity) or not validThemeColor(bc) or not validBorder(bw) then return true,false end
      job.appSeen=true
    elseif a[1]=="S" and #a==4 and job.fSeen and #job.cfg.switches<MAX then
      job.sw={source=a[2],count=tonumber(a[3]),name=a[4],positions={}}
      job.cfg.switches[#job.cfg.switches+1]=job.sw
    elseif a[1]=="P" and (#a==4 or (#a==5 and (job.format=="SWP2" or job.format=="SWP3" or job.format=="SWP4" or job.format=="SWP5"))) and job.sw and #job.sw.positions<3 then
      job.sw.positions[#job.sw.positions+1]={raw=tonumber(a[2]),label=a[3],color=tonumber(a[4]),audio=a[5]}
    else return true,false end
  end
  return false
end
local function modelKey()
  local info=model.getInfo()
  if not info or type(info.filename)~="string" or info.filename=="" then return nil end
  -- Hex encoding keeps all distinct model filenames unique, including punctuation.
  local key={}
  for i=1,#info.filename do key[i]=string.format("%02x",string.byte(info.filename,i)) end
  return ROOT.."m_"..table.concat(key)
end
local function readRaw(path)
  local h=io.open(path,"r")
  if not h then return nil end
  local raw=io.read(h,8192)
  io.close(h)
  return raw
end
local function loadJob(raw,slot)
  if type(raw)~="string" then return nil end
  local body,sig=string.match(raw,"^(.*\n)END|(%d+)\n$")
  if not body then return nil end
  return {body=body,sig=tonumber(sig),slot=slot,at=1,sum=0,stage="checksum"}
end
-- Shared store. Do not parse both SD slots in create() or block a refresh.
-- If there is saved data, finish loading before permitting any edits.
local cache={}
local function getStore()
  local path=modelKey()
  if not path then return {cfg=defaults(),gen=0,slot="b",path=nil} end
  if cache[path] then return cache[path] end
  local st={cfg=defaults(),gen=0,slot="b",path=path}
  local a=loadJob(readRaw(path..".a"),"a")
  local b=loadJob(readRaw(path..".b"),"b")
  if a or b then
    st.loading={}
    if a then st.loading[#st.loading+1]=a end
    if b then st.loading[#st.loading+1]=b end
    st.loadIndex=1
  end
  cache[path]=st
  return st
end
local function stepLoad(st)
  local j=st.loading and st.loading[st.loadIndex]
  if not j then st.loading=nil; return end
  local done,valid
  if j.stage=="checksum" then
    if checksumStep(j) then
      if j.sum~=j.sig then done=true
      else
        j.stage="parse"; j.cfg=defaults(); j.lines=string.gmatch(j.body,"[^\n]+")
      end
    end
  else
    done,valid=parseStep(j)
  end
  if done then
    if valid and (j.gen>st.gen or (j.gen==st.gen and j.slot=="a")) then
      st.cfg,st.gen,st.slot=j.cfg,j.gen,j.slot
    end
    st.loadIndex=st.loadIndex+1
    if not st.loading[st.loadIndex] then st.loading=nil end
  end
end
-- A save is a small transaction spread over callbacks: validate/build,
-- incremental checksum, write the inactive slot, read back exact bytes.
-- Readback needs no second/third checksum or reparse: the payload was
-- already validated and exact byte equality proves it is intact.
local function finishSave(st,j,ok,err)
  if ok then st.cfg,st.gen,st.slot=j.cfg,j.gen,j.slot end
  st.saving=nil
  j.owner.saveResult={ok=ok,error=err,previous=j.previous,after=j.after}
end
local function stepSave(st)
  local j=st.saving
  if not j then return end
  if j.stage=="build" then
    if not validConfig(j.cfg) then finishSave(st,j,false,"Invalid configuration"); return end
    j.body=configBody(j.cfg,j.gen); j.at=1; j.sum=0
    j.stage="checksum"
  elseif j.stage=="checksum" then
    if checksumStep(j) then j.stage="write" end
  else
    local path=st.path.."."..j.slot
    local payload=j.body.."END|"..j.sum.."\n"
    local h=io.open(path,"w")
    if not h then finishSave(st,j,false,"Cannot write SD card"); return end
    local ok=io.write(h,payload)
    io.close(h)
    if not ok then finishSave(st,j,false,"SD card write failed"); return end
    if readRaw(path)~=payload then finishSave(st,j,false,"Save verification failed"); return end
    finishSave(st,j,true)
  end
end
-- Resolve real switch source IDs once: SA..SH plus SW1..SW6.
-- EdgeTX 2.12 getSwitchInfo verifies customizable switch sources where available.
local physicalNames={"SA","SB","SC","SD","SE","SF","SG","SH",
  "SW1","SW2","SW3","SW4","SW5","SW6"}
local function compatibleSource(name,id)
  if type(getSwitchInfo)~="function" then return true end
  local info=getSwitchInfo(id)
  if type(info)~="table" or info.type==0 then return false end
  if isButton(name) and info.isCustomisableSwitch==false then return false end
  return true
end
local function sourceId(name)
  for _,candidate in ipairs({name,string.lower(name)}) do
    local info=getFieldInfo(candidate)
    if type(info)=="table" and type(info.id)=="number" and info.id>0 and compatibleSource(name,info.id) then return info.id end
  end
  if type(getSourceIndex)=="function" then
    local id=getSourceIndex(name)
    if type(id)=="number" and id>0 and compatibleSource(name,id) then return id end
  end
end
local function resolveSources()
  local ids,used={},{}
  for _,s in ipairs(physicalNames) do
    local id=sourceId(s)
    if id and not used[id] then
      ids[s]=id; used[id]=true
    end
  end
  -- On radios exposing custom switch names in the source iterator, use the
  -- canonical getFieldInfo(id).name to recover their default SW1..SW6 IDs.
  local missing=false
  for i=1,6 do if not ids["SW"..i] then missing=true; break end end
  local first,last
  for _,id in pairs(ids) do
    first=first and min(first,id) or id
    last=last and max(last,id) or id
  end
  if missing and first and type(sources)=="function" and type(getSwitchInfo)=="function" then
    for id,_ in sources(max(1,first-32),last+32) do
      if type(id)=="number" and id>0 and not used[id] then
        local si=getSwitchInfo(id)
        if type(si)=="table" and si.isCustomisableSwitch==true and si.type~=0 then
          local field=getFieldInfo(id)
          local name=type(field)=="table" and type(field.name)=="string" and string.upper(field.name) or nil
          if name and isButton(name) and not ids[name] then ids[name]=id; used[id]=true end
        end
      end
    end
  end
  -- Last-resort switch-position lookup on firmware where SWx is a switch
  -- condition but not directly available by name as a mixer value source.
  if type(getSwitchIndex)=="function" and type(getSwitchValue)=="function" and type(CHAR_DOWN)=="string" then
    for i=1,6 do
      local name="SW"..i
      if not ids[name] then
        local pos=getSwitchIndex(name..CHAR_DOWN)
        if type(pos)=="number" and pos>0 then ids[name]={position=pos} end
      end
    end
  end
  return ids
end
local function rawPosition(ids,source)
  local id=ids[source]
  if id==nil then return nil end
  if type(id)=="table" then
    local active=getSwitchValue(id.position)
    if active==true then return 1 elseif active==false then return -1 end
    return nil
  end
  local v
  if type(getSourceValue)=="function" then v=getSourceValue(id) else v=getValue(id) end
  if type(v)~="number" then return nil end
  if v<=-700 then return -1 elseif v>=700 then return 1
  elseif not isButton(source) and v>=-300 and v<=300 then return 0 end
  return nil
end
local function rawName(v,source)
  if isButton(source) then
    if v==-1 then return "INACTIVE" elseif v==1 then return "ACTIVE" end
    return "UNAVAILABLE"
  end
  if v==-1 then return "-100% (UP)" elseif v==0 then return "0% (MID)"
  elseif v==1 then return "+100% (DOWN)" end
  return "UNAVAILABLE"
end
local function matchPosition(w,s)
  local v=rawPosition(w.ids,s.source)
  if v~=nil then
    for _,p in ipairs(s.positions) do if p.raw==v then return p.label,p.color end end
  end
  return "UNKNOWN",7
end
-- Native WAV playback; do not write EdgeTX special functions. The radio's
-- usual WAV volume applies. A disappearing file must not stop the widget.
local function requestAudio(path)
  if not path or not validAudio(path) or type(playFile)~="function" then return false end
  local ok=pcall(playFile,path)
  return ok
end
-- One audio monitor per model, shared by all widget instances. Sampling in
-- refresh AND background keeps it active on other main views. A stable
-- transition into a captured position triggers once (not on startup,
-- return from a long suspension, save, or mere recovery of missing data).
local function audioTick(w)
  local st=w.store
  local now=getTime()
  local editing=st.setupAt and now-st.setupAt>=0 and now-st.setupAt<35
  if editing then
    if st.audioMonitor then st.audioMonitor.last=nil end
    return
  end
  local a=st.audioMonitor
  if not a or a.cfg~=st.cfg then
    a={cfg=st.cfg,entries={}}
    for _,sw in ipairs(st.cfg.switches) do
      local tracks={}
      for _,p in ipairs(sw.positions) do
        if p.audio then tracks[p.raw]=p.audio end
      end
      if next(tracks) then
        a.entries[#a.entries+1]={source=sw.source,tracks=tracks}
      end
    end
    st.audioMonitor=a
  end
  if #a.entries==0 then return end
  local dt=a.last and now-a.last or nil
  if dt and dt>=0 and dt<5 then return end
  a.last=now
  local reset=not dt or dt<0 or dt>500
  for _,e in ipairs(a.entries) do
    local v=rawPosition(w.ids,e.source)
    if reset then
      e.stable=v; e.candidate=nil; e.since=nil
    elseif v==nil then
      -- Do not replay on transient missing readings or invalid values.
      e.candidate=nil; e.since=nil
    elseif e.stable==nil then
      e.stable=v
    elseif v==e.stable then
      e.candidate=nil; e.since=nil
    elseif e.candidate~=v then
      e.candidate=v; e.since=now
    elseif now-e.since>=10 then
      e.stable=v; e.candidate=nil; e.since=nil
      if e.tracks[v] then requestAudio(e.tracks[v]) end
    end
  end
end
local function timerData(f)
  if f.source==0 then return nil end
  local t=model.getTimer(f.source-1)
  if not t or type(t.start)~="number" or t.start<=0 or type(t.value)~="number" then
    return nil,nil,"SET TIMER"
  end
  -- model.getTimer.value is current timer value; require countdown display.
  if t.showElapsed==true or t.showElapsed==1 then return nil,nil,"USE COUNTDOWN" end
  local seconds=clamp(t.value,0,t.start)
  return clamp(floor(seconds*100/t.start+0.5),0,100),floor(seconds)
end
-- Fit native font to a rectangle, truncating only when the smallest font will not fit.
local fonts={XXLSIZE or 0,DBLSIZE or 0,MIDSIZE or 0,0,SMLSIZE or 0}
local function rect(x,y,w,h,c)
  x,y,w,h=floor(x),floor(y),floor(w),floor(h)
  if w>0 and h>0 then lcd.drawFilledRectangle(x,y,w,h,c) end
end
local function outline(x,y,w,h,c,t)
  if w>0 and h>0 then lcd.drawRectangle(floor(x),floor(y),floor(w),floor(h),c,t or 1) end
end
-- Truncate long WAV names/labels using binary search, not one byte at a time.
local function fixedText(str,flag,width)
  local text=tostring(str)
  local tw,th=lcd.sizeText(text,flag)
  if tw<=width then return text,tw,th end
  local lo,hi=1,#text-1
  local best,bw,bh="",0,th
  while lo<=hi do
    local mid=floor((lo+hi)/2)
    local cut=string.sub(text,1,mid).."~"
    local a,b=lcd.sizeText(cut,flag)
    if a<=width then best,bw,bh=cut,a,b; lo=mid+1
    else hi=mid-1 end
  end
  return best,bw,bh
end
local function fitText(x,y,w,h,str,color,align,largest)
  if w<=0 or h<=0 then return end
  str=tostring(str)
  local flag,tw,th
  for i=largest or 1,#fonts do
    local f=fonts[i]
    local a,b=lcd.sizeText(str,f)
    if a<=w and b<=h then flag,tw,th=f,a,b break end
  end
  if flag==nil then
    flag=fonts[#fonts]
    str,tw,th=fixedText(str,flag,w)
    if th>h or str=="" then return end
  end
  local xx=x
  if align=="center" then xx=x+(w-tw)/2 elseif align=="right" then xx=x+w-tw end
  lcd.drawText(floor(xx),floor(y+(h-th)/2),str,flag+color)
end
local function drawFixed(x,y,w,h,text,flag,color,align)
  if w<=0 or h<=0 then return end
  local t,tw,th=fixedText(text,flag,w)
  if t=="" or th>h then return end
  local xx=align=="center" and x+(w-tw)/2 or x
  lcd.drawText(floor(xx),floor(y+(h-th)/2),t,flag+color)
end
-- Use measured labels, NOT a sample string or a preferred font height,
-- to decide the minimum space needed. Some radio fonts have different
-- measured heights for uppercase, lowercase and descenders.
local function minimumPanelRow(w,cfg)
  local cached=w.minimumRowCache
  if cached and cached.switches==cfg.switches and cached.fuel==cfg.fuel then return cached.h,cached.flag end
  local flag=fonts[#fonts]
  -- On different radio/font sets NORMAL can be smaller than SMLSIZE.
  local _,sh=lcd.sizeText("UNKNOWN",flag)
  local _,nh=lcd.sizeText("UNKNOWN",0)
  if nh<sh then flag=0 end
  local h=0
  for _,sw in ipairs(cfg.switches) do
    local _,nh=lcd.sizeText(sw.name,flag); h=max(h,nh)
    for _,p in ipairs(sw.positions) do local _,ph=lcd.sizeText(p.label,flag); h=max(h,ph) end
  end
  if #cfg.switches>0 then local _,uh=lcd.sizeText("UNKNOWN",flag); h=max(h,uh) end
  if cfg.fuel.source~=0 then
    local _,fh=lcd.sizeText(cfg.fuel.name,flag)
    local _,ph=lcd.sizeText("100%",flag)
    h=max(h,fh,ph)
  end
  h=max(1,h)
  w.minimumRowCache={switches=cfg.switches,fuel=cfg.fuel,h=h,flag=flag}
  return h,flag
end
local function panelFont(cfg,lw,rw,maxH)
  -- Choose a shared font that fits every configured label and state.
  -- Including all states prevents font/row height from changing during flight.
  for i=2,#fonts do
    local flag=fonts[i]
    local h=0
    local ok=true
    for _,sw in ipairs(cfg.switches) do
      local nw,nh=lcd.sizeText(sw.name,flag)
      h=max(h,nh)
      if nw>lw or h>maxH then ok=false; break end
      for _,p in ipairs(sw.positions) do
        local pw,ph=lcd.sizeText(p.label,flag)
        h=max(h,ph)
        if pw>rw or h>maxH then ok=false; break end
      end
      if not ok then break end
    end
    if ok and cfg.fuel.source~=0 then
      local fw,fh=lcd.sizeText(cfg.fuel.name,flag)
      local pw,ph=lcd.sizeText("100%",flag)
      h=max(h,fh,ph)
      if fw>lw or (cfg.fuel.percent and pw>rw) then ok=false end
    end
    if #cfg.switches>0 then
      local uw,uh=lcd.sizeText("UNKNOWN",flag)
      h=max(h,uh)
      if uw>rw then ok=false end
    end
    if ok and h<=maxH then return flag,max(1,h) end
  end
  -- Caller tries the tight layout using the actual minimum font.
  return nil,nil
end
-- Calculate layout once per zone/model change. Reserve fuel space first,
-- then shrink font/row spacing and optional heading padding before splitting.
local function panelLayout(w,cfg,iw,ih,height,full,smallH)
  local saved=w.panelFontCache
  if saved and saved.switches==cfg.switches and saved.fuel==cfg.fuel
      and saved.iw==iw and saved.ih==ih and saved.height==height and saved.full==full then return saved end
  local gap=max(2,min(5,floor(height/85)))
  local hd=(full or height>=120) and min(43,max(smallH+5,floor(height*.12))) or 0
  local foot=full and max(smallH+4,22) or 0
  local hg,fg=gap,gap
  local n=#cfg.switches
  local fuelRows=cfg.fuel.source~=0 and 1 or 0
  local lines=n+fuelRows
  local room=ih-(hd>0 and hd+hg or 0)-(foot>0 and foot+fg or 0)
  local gaps=max(0,lines-1)
  local cols,rows=1,n
  local cw,lw=iw,floor(iw*.43)
  local flag,rh=fonts[#fonts],smallH
  local ok=lines==0
  if lines>0 and iw>=45 then
    -- Fast path: try the actual single-column font sizes at normal
    -- spacing. Most layouts fit here, without a separate metrics scan.
    local maxH=floor((room-gaps*gap)/lines)
    flag,rh=panelFont(cfg,lw-2,cw-lw-4,maxH)
    ok=flag~=nil
    if not ok then
      -- Only the tight layout needs a separate minimum-height scan;
      -- when wrapping is unavoidable, use the minimum font to fill
      -- the first column before putting overflow in column two.
      local minH,minFlag=minimumPanelRow(w,cfg)
      if room<lines*minH and hd>0 and not full then
        local _,titleH=lcd.sizeText("Switch Annunciator",minFlag)
        local compact=max(1,titleH)
        if ih-compact-1>=lines*minH then
          hg=1
          hd=min(hd,ih-hg-lines*minH)
          room=ih-hd-hg
        end
      end
      if room>=lines*minH then
        if gaps>0 then gap=min(gap,max(0,floor((room-lines*minH)/gaps))) end
      elseif n>0 then
        local cap=floor((room+gap)/(minH+gap))-fuelRows
        if cap<1 then gap=0; cap=floor(room/minH)-fuelRows end
        if cap>=1 then
          cols=math.ceil(n/cap)
          rows=min(n,cap)
        end
      end
      cw=floor((iw-(cols-1)*max(2,gap))/cols)
      lw=floor(cw*.43)
      flag,rh=minFlag,minH
      ok=(cols==1 or cw>=85) and (rows+fuelRows)*rh+max(0,rows+fuelRows-1)*gap<=room
    end
  end
  saved={switches=cfg.switches,fuel=cfg.fuel,iw=iw,ih=ih,height=height,full=full,
    gap=gap,colGap=max(2,gap),hd=hd,hg=hg,foot=foot,fg=fg,room=room,cols=cols,rows=rows,
    cw=cw,lw=lw,flag=flag,rh=rh,ok=ok}
  w.panelFontCache=saved
  return saved
end
-- Flat face with an optional solid, inset border. Two fills keep drawing
-- inexpensive and give exact pixel thickness on normal-sized zones.
local function annunciatorFrame(x,y,width,height,face,appearance)
  local short=min(width,height)
  local t=min(appearance and appearance.borderWidth or 0,max(0,floor((short-1)/2)))
  if t>0 then
    rect(x,y,width,height,themeColors[appearance.borderColor] or A.edge)
    rect(x+t,y+t,width-2*t,height-2*t,face)
  else
    rect(x,y,width,height,face)
  end
  return t
end
-- Segmented fuel display, proportional even within the last partial
-- segment, so e.g. 91% shows nine full lamps and one partially lit lamp.
local function segmentedGauge(x,y,w,h,pc,color)
  if w<=0 or h<=0 then return end
  rect(x,y,w,h,A.face)
  local margin=(h>=4 and w>=4) and 1 or 0
  local ix,iy=x+margin,y+margin
  local iw,ih=w-2*margin,h-2*margin
  if iw>0 and ih>0 then
    local count=iw>=80 and 10 or iw>=35 and 5 or 1
    local gap=count>1 and clamp(floor(iw/100)+1,1,3) or 0
    local usable=iw-(count-1)*gap
    local active=pc and color
    local lit=active and A.fuel[color]
    local high=active and A.fuelHigh[color]
    local low=active and A.fuelLow[color]
    local bevel=ih>=8 and min(3,max(1,floor(ih*.16))) or 0
    for i=1,count do
      local left=floor((i-1)*usable/count)
      local right=floor(i*usable/count)
      local sx=ix+left+(i-1)*gap
      local sw=right-left
      -- All segment coordinates are already integral and inside the gauge.
      if sw>0 then
        lcd.drawFilledRectangle(sx,iy,sw,ih,A.track)
        if active then
          local progress=clamp(pc*count/100-(i-1),0,1)
          local fill=floor(sw*progress+0.5)
          if fill>0 then
            lcd.drawFilledRectangle(sx,iy,fill,ih,lit)
            -- Raised instrument lens: illuminated upper facet and a dark
            -- lower facet. Clip both to the actual proportional fill.
            if bevel>0 and fill>=3 then
              lcd.drawFilledRectangle(sx,iy,fill,bevel,high)
              lcd.drawFilledRectangle(sx,iy+ih-bevel,fill,bevel,low)
            end
          end
        end
      end
    end
  end
  outline(x,y,w,h,A.edge)
end
local function statusPanel(w,x,y,width,height,full)
  local cfg=w.store.cfg
  if width<=0 or height<=0 then return end
  local appearance=cfg.appearance
  local selectedText=appearance and themeColors[appearance.text]
  local face=appearance and themeColors[appearance.background] or A.face
  local text=selectedText or A.text
  local heading=selectedText or A.title
  local frame=annunciatorFrame(x,y,width,height,face,appearance)
  local housings=A.housings[appearance and appearance.intensity or DEFAULT_INTENSITY]
  local pad=max(frame+2,clamp(floor(min(width,height)*0.025),2,12))
  local ix,iy,iw,ih=x+pad,y+pad,width-2*pad,height-2*pad
  local _,smallH=lcd.sizeText("Mg",SMLSIZE or 0)
  local layout=panelLayout(w,cfg,iw,ih,height,full,smallH)
  local hd,foot=layout.hd,layout.foot
  local gap,cols,rows=layout.gap,layout.cols,layout.rows
  local cw,lw=layout.cw,layout.lw
  local flag,rh=layout.flag,layout.rh
  if full then
    fitText(ix+iw*.16,iy,iw*.59,hd,"Switch Annunciator",heading,"center",2)
    local sx,sw=floor(ix+iw*.76),floor(iw*.24)
    rect(sx,iy,sw,hd,A.recess)
    outline(sx,iy,sw,hd,A.edge)
    fitText(sx,iy,sw,hd,"SETUP",A.text,"center",3)
  elseif hd>0 then fitText(ix,iy,iw,hd,"Switch Annunciator",heading,"center",3) end
  if hd>0 then
    rect(ix,iy+hd,iw,1,A.edge)
    iy=iy+hd+layout.hg; ih=ih-hd-layout.hg
  end
  if full then
    fitText(ix,iy+ih-foot,iw,foot,"RTN: EXIT  |  SETUP: EDIT MODEL",text,"center",4)
    ih=ih-foot-layout.fg
  end
  local fuel=cfg.fuel.source~=0
  if #cfg.switches==0 and not fuel then
    fitText(ix,iy,iw,ih,"OPEN FULL SCREEN TO SET UP",text,"center",3)
    return
  end
  if not layout.ok then
    fitText(ix,iy,iw,ih,"USE LARGER ZONE",C.error,"center",5)
    return
  end
  -- Align actual measured text and the coloured rectangle; no extra padding.
  for i,sw in ipairs(cfg.switches) do
    local col=floor((i-1)/rows)
    local row=(i-1)%rows
    local bx=ix+col*(cw+layout.colGap)
    local by=iy+row*(rh+gap)
    local state,color=matchPosition(w,sw)
    local str,tw,th=fixedText(state,flag,cw-lw-4)
    local name,_,nh=fixedText(sw.name,flag,lw-2)
    if name~="" and nh<=rh then
      lcd.drawText(bx,floor(by+(rh-nh)/2),name,flag+text)
    end
    if str~="" and th<=rh then
      local ybar=floor(by+(rh-th)/2)
      -- The row coordinates and dimensions are already integral.
      lcd.drawFilledRectangle(bx+lw,ybar,cw-lw,th,housings[color])
      lcd.drawRectangle(bx+lw,ybar,cw-lw,th,A.lamp[color],th>=12 and cw-lw>=8 and 2 or 1)
      lcd.drawText(floor(bx+lw+(cw-lw-tw)/2),ybar,str,flag+A.lamp[color])
    end
  end
  if fuel then
    local f=cfg.fuel
    local fy=iy+rows*(rh+gap)
    local pc,_,err=timerData(f)
    local details=pc and (f.percent and (pc.."%") or "") or err or ""
    -- Same left label / right bar layout as the switch rows. The gauge
    -- uses the full available width to the right of the first label column.
    -- The legacy time setting is deliberately ignored.
    drawFixed(ix,fy,lw-2,rh,f.name,flag,text,"left")
    local gx,gw=ix+lw,iw-lw
    local txt,tw,th=fixedText(details,flag,gw-4)
    if th<=0 or details=="" then _,th=lcd.sizeText("Mg",flag) end
    th=min(rh,th)
    local gy=floor(fy+(rh-th)/2)
    local col=pc and (pc<=f.critical and f.criticalColor or
      pc<=f.low and f.lowColor or f.normalColor) or nil
    segmentedGauge(gx,gy,gw,th,pc,col)
    if txt~="" and details~="" then
      -- Keep the segments visible; render percentage directly over the gauge.
      lcd.drawText(floor(gx+(gw-tw)/2),gy,txt,flag+A.white+(SHADOWED or 0))
    end
  end
end
-- Configuration screen uses a virtual 800x480 canvas, scaled to LCD_W/LCD_H.
local function px(v) return floor(v*LCD_W/800) end
local function py(v) return floor(v*LCD_H/480) end
local function box(x,y,w,h,c)
  if LCD_W==800 and LCD_H==480 then
    if w>0 and h>0 then lcd.drawFilledRectangle(x,y,w,h,c) end
  else
    local ax,ay=px(x),py(y)
    rect(ax,ay,px(x+w)-ax,py(y+h)-ay,c)
  end
end
local function border(x,y,w,h,c,t)
  if LCD_W==800 and LCD_H==480 then
    if w>0 and h>0 then lcd.drawRectangle(x,y,w,h,c,t or 1) end
  else
    local ax,ay=px(x),py(y)
    outline(ax,ay,px(x+w)-ax,py(y+h)-ay,c,t)
  end
end
local function label(x,y,w,h,s,col,align,largest)
  -- Compact setup labels: NORMAL first, SMLSIZE for tighter areas.
  largest=max(4,largest or 4)
  if LCD_W==800 and LCD_H==480 then
    fitText(x,y,w,h,s,col or C.text,align or "left",largest)
  else
    local ax,ay=px(x),py(y)
    fitText(ax,ay,px(x+w)-ax,py(y+h)-ay,s,col or C.text,align or "left",largest)
  end
end
local function button(w,x,y,bw,bh,s,fn,color)
  -- Convert geometry once. Most MK3 screens are the native 800x480 canvas.
  local ax,ay,aw,ah=x,y,bw,bh
  if LCD_W~=800 or LCD_H~=480 then
    ax,ay=px(x),py(y)
    aw,ah=px(x+bw)-ax,py(y+bh)-ay
  end
  if aw>0 and ah>0 then
    lcd.drawFilledRectangle(ax,ay,aw,ah,color or C.panel)
    lcd.drawRectangle(ax,ay,aw,ah,C.line)
    fitText(ax+4,ay,aw-8,ah,s,C.text,"center",4)
  end
  w.buttons[#w.buttons+1]={x=x,y=y,w=bw,h=bh,fn=fn}
end
local function say(w,s) w.message=s end
local function page(w,p)
  if w.page=="audio" and p~="audio" then w.track=nil end
  w.page=p; w.message=nil
end
local function title(w,s)
  box(0,0,800,480,C.bg)
  fitText(px(20),py(10),px(780)-px(20),py(58)-py(10),s,C.orange,"left",3)
  box(20,62,760,2,C.line)
end
local function footer(w)
  if w.message then label(20,380,760,32,w.message,C.error,"left",4) end
end
local function commit(w,cfg,after)
  local st=w.store
  if not st.path then say(w,"Model filename unavailable"); return end
  if st.loading or st.saving then say(w,"Please wait"); return end
  st.saving={owner=w,cfg=cfg,gen=st.gen+1,slot=st.slot=="a" and "b" or "a",
    stage="build",previous=w.page,after=after}
  page(w,"saving")
end
local function cfgClone(w) return copy(w.store.cfg) end
local function beginSwitch(w,i)
  w.editIndex=i
  w.draft=i and copy(w.store.cfg.switches[i]) or {count=2,source=nil,name="",positions={}}
  w.step=1
  if i then page(w,"define") else page(w,"type") end
end
local function occupied(w,s)
  for i,v in ipairs(w.store.cfg.switches) do
    if i~=w.editIndex and v.source==s then return true end
  end
  return false
end
local function startCapture(w)
  page(w,"detect")
  w.baseline={}
  for s,_ in pairs(w.ids) do w.baseline[s]=rawPosition(w.ids,s) end
  w.detected=nil
  w.captureSince=nil
end
local function chooseSource(w,found)
  if occupied(w,found) then say(w,found.." already configured."); return end
  if not w.ids[found] then say(w,found.." unavailable."); return end
  if isButton(found) and w.draft.count~=2 then
    say(w,"SW1-SW6 require 2-position. Cancel and select 2 POS."); return
  end
  w.draft.source=found
  w.draft.positions={}
  for j=1,w.draft.count do
    local last=j==w.draft.count
    w.draft.positions[j]={raw=nil,label=j==1 and "OFF" or last and "ON" or "MID",
      color=j==1 and 1 or last and 2 or 3}
  end
  page(w,"define")
end
local function pollCapture(w)
  local found,count,newActive,activeCount,normalCount=nil,0,nil,0,0
  for s,_ in pairs(w.ids) do
    local v=rawPosition(w.ids,s)
    if v~=nil and w.baseline[s]~=nil and v~=w.baseline[s] then
      count=count+1; found=s
      if isButton(s) then
        if v==1 then newActive=s; activeCount=activeCount+1 end
      else normalCount=normalCount+1 end
    end
  end
  -- Selecting a different button in a mutually exclusive group changes two
  -- states: the old button falls and the new button rises. Prefer the rise.
  if count>1 and normalCount==0 and activeCount==1 then found=newActive
  elseif count~=1 then found=nil end
  if found then
    if w.detected~=found then w.detected=found; w.captureSince=getTime() end
    if w.captureSince and getTime()-w.captureSince>=12 then chooseSource(w,found) end
  else
    w.detected=nil; w.captureSince=nil
    if count>1 then say(w,"Move one switch, or use SELECT SOURCE.")
    else w.message=nil end
  end
end
local function keyboard(w,initial,heading,done,returnPage)
  w.kb={text=initial,heading=heading,done=done,returnPage=returnPage,lower=false}
  page(w,"keyboard")
end
local function colorPicker(w,initial,done,returnPage)
  w.pick={initial=initial,done=done,returnPage=returnPage}
  page(w,"colors")
end
local function voiceFolder()
  local lang="en"
  if type(getGeneralSettings)=="function" then
    local ok,settings=pcall(getGeneralSettings)
    local voice=ok and type(settings)=="table" and settings.voice or nil
    if type(voice)=="string" and #voice<=12 and string.match(voice,"^[%w_-]+$") then
      lang=voice
    end
  end
  return "/SOUNDS/"..lang
end
-- Scan in small chunks while the picker is visible, not while flying.
-- Limit cached track names for predictable Lua memory usage.
local AUDIO_LIMIT=512
local function startAudioPicker(w,p)
  local a={folder=voiceFolder(),items={},selected=p.audio,index=1,position=p}
  w.track=a
  page(w,"audio")
  if type(dir)~="function" then a.error="Audio file listing unavailable."; return end
  local ok,it,state,control=pcall(dir,a.folder)
  if not ok or type(it)~="function" then a.error="Cannot open voice folder."; return end
  a.it,a.state,a.control=it,state,control
end
local function scanTracks(a)
  if not a.it then return end
  for i=1,8 do
    local ok,name=pcall(a.it,a.state,a.control)
    if not ok or name==nil or name=="" then
      a.it=nil; a.state=nil; a.control=nil
      if not ok then a.error="Cannot read voice folder." end
      table.sort(a.items)
      return
    end
    a.control=name
    if type(name)=="string" and validAudio(a.folder.."/"..name) then
      if #a.items>=AUDIO_LIMIT then
        a.it=nil; a.state=nil; a.control=nil; a.limited=true
        table.sort(a.items)
        return
      end
      a.items[#a.items+1]=name
    end
  end
end
local function drawAudio(w)
  local a=w.track
  title(w,"POSITION AUDIO")
  label(20,69,760,30,a.folder,C.muted,"left",4)
  label(20,99,760,33,"SELECTED: "..audioName(a.selected),C.orange,"left",3)
  if a.it then
    label(20,150,760,192,"READING WAV FILES... "..#a.items,C.muted,"center",3)
  elseif #a.items==0 then
    label(20,150,760,192,a.error or "No WAV files found in this folder.",C.muted,"center",3)
  else
    local first=(a.index-1)*5+1
    for i=first,min(first+4,#a.items) do
      local path=a.folder.."/"..a.items[i]
      local y=139+(i-first)*46
      button(w,20,y,760,41,a.items[i],function()
        a.selected=path; w.message=nil
      end,a.selected==path and P[4] or C.panel)
    end
  end
  local pages=max(1,math.ceil(#a.items/5))
  if not a.it and pages>1 then
    button(w,20,373,105,40,"PREV",function() a.index=max(1,a.index-1); w.message=nil end)
    button(w,675,373,105,40,"NEXT",function() a.index=min(pages,a.index+1); w.message=nil end)
  end
  local info=w.message or (a.it and "Scanning..." or a.error or
    (a.index.." / "..pages.."   |   "..#a.items..(a.limited and "+ WAV tracks (first 512)" or " WAV tracks")))
  label(132,373,536,40,info,w.message and C.orange or C.muted,"center",4)
  button(w,20,422,166,46,"NO AUDIO",function()
    a.position.audio=nil; page(w,"position")
  end)
  button(w,195,422,184,46,"PREVIEW",function()
    if not a.selected then say(w,"Select a WAV track first."); return end
    if requestAudio(a.selected) then say(w,"Preview requested.")
    else say(w,"Audio playback unavailable.") end
  end)
  button(w,388,422,169,46,"CANCEL",function() page(w,"position") end)
  button(w,566,422,214,46,"USE TRACK",function()
    if not a.selected then say(w,"Select a track or NO AUDIO."); return end
    a.position.audio=a.selected; page(w,"position")
  end)
end
local function drawMenu(w)
  title(w,"Switch Annunciator  |  MODEL SETUP")
  local cfg=w.store.cfg
  label(20,70,760,35,#cfg.switches.." SWITCHES CONFIGURED",C.muted,"left",3)
  local first=(w.listPage-1)*4+1
  for i=first,min(first+3,#cfg.switches) do
    local idx=i; local s=cfg.switches[i]; local y=112+(i-first)*62
    button(w,20,y,465,52,string.format("%02d  %s  (%s / %d POS)",i,s.name,s.source,s.count),
      function() beginSwitch(w,idx) end)
    button(w,495,y,77,52,"UP",function()
      if idx>1 then local c=cfgClone(w); c.switches[idx],c.switches[idx-1]=c.switches[idx-1],c.switches[idx]; commit(w,c) end
    end)
    button(w,580,y,92,52,"DOWN",function()
      if idx<#cfg.switches then local c=cfgClone(w); c.switches[idx],c.switches[idx+1]=c.switches[idx+1],c.switches[idx]; commit(w,c) end
    end)
    button(w,680,y,100,52,"DEL",function() w.deleteIndex=idx; page(w,"delete") end)
  end
  if #cfg.switches==0 then label(20,120,760,200,"ADD YOUR FIRST SWITCH",C.muted,"center",2) end
  if #cfg.switches>4 then
    button(w,20,365,100,42,"PREV",function() w.listPage=max(1,w.listPage-1) end)
    local pages=math.ceil(#cfg.switches/4)
    label(130,365,150,42,w.listPage.." / "..pages,C.muted,"center",4)
    button(w,290,365,100,42,"NEXT",function() w.listPage=min(pages,w.listPage+1) end)
  end
  if #cfg.switches<MAX then button(w,20,422,190,46,"+ ADD SWITCH",function() beginSwitch(w,nil) end) end
  button(w,220,422,140,46,"APPEARANCE",function()
    w.appearanceDraft=copy(cfg.appearance or defaultAppearance()); page(w,"appearance")
  end)
  button(w,370,422,180,46,"FUEL GAUGE",function() w.fuelDraft=copy(cfg.fuel); page(w,"fuel") end)
  button(w,560,422,220,46,"DONE",function() page(w,"panel") end)
  if w.message then label(405,365,375,44,w.message,C.error,"left",4) end
end
local function drawType(w)
  title(w,"DEFINE SWITCH "..string.format("%02d",#w.store.cfg.switches+1))
  label(20,85,760,60,"SELECT THE SWITCH TYPE",C.text,"center",2)
  button(w,40,168,350,120,"2 POSITION",function() w.draft.count=2; startCapture(w) end)
  button(w,410,168,350,120,"3 POSITION",function() w.draft.count=3; startCapture(w) end)
  label(20,305,760,48,"SW1-SW6 buttons: select 2 POSITION.",C.muted,"center",3)
  button(w,20,422,240,46,"CANCEL",function() page(w,"menu") end)
end
local function drawDetect(w)
  title(w,"CAPTURE PHYSICAL SWITCH")
  label(30,100,740,85,"MOVE THE DESIRED SWITCH",C.text,"center",2)
  label(30,190,740,55,"Hold the new position until detected.",C.muted,"center",3)
  label(30,256,740,60,w.detected and ("DETECTED: "..w.detected) or "WAITING FOR SA-SH / SW1-SW6",C.orange,"center",2)
  footer(w)
  button(w,20,422,240,46,"CANCEL",function() page(w,"menu") end)
  button(w,275,422,245,46,"SELECT SOURCE",function() page(w,"selectSource") end)
  button(w,530,422,250,46,"RESTART",function() startCapture(w) end)
end
local function drawSelectSource(w)
  title(w,"SELECT SOURCE  |  LIVE STATE")
  for i,s in ipairs(physicalNames) do
    local name=s
    local x=20+((i-1)%4)*193
    local y=76+math.floor((i-1)/4)*75
    local raw=rawPosition(w.ids,name)
    local used=occupied(w,name)
    local available=w.ids[name]~=nil and raw~=nil and not used
    local col=raw==1 and P[2] or raw==-1 and P[1] or raw==0 and P[3] or C.line
    box(x,y,180,65,available and col or C.panel)
    border(x,y,180,65,C.line)
    label(x+3,y,174,31,name,C.text,"center",3)
    label(x+3,y+31,174,32,used and "USED" or rawName(raw,name),C.text,"center",5)
    if available then
      w.buttons[#w.buttons+1]={x=x,y=y,w=180,h=65,fn=function() chooseSource(w,name) end}
    end
  end
  footer(w)
  button(w,20,422,240,46,"< BACK",function() startCapture(w) end)
end
local function drawDefine(w)
  local d=w.draft
  title(w,"DEFINE "..(w.editIndex and string.format("SWITCH %02d",w.editIndex) or "NEW SWITCH"))
  label(20,78,200,44,"SWITCH",C.muted)
  label(225,78,310,44,(d.source or "?").." / "..d.count.." POS",C.text)
  button(w,550,78,230,44,"RECAPTURE",function() startCapture(w) end)
  label(20,135,200,54,"NAME",C.muted)
  button(w,225,135,555,54,d.name~="" and d.name or "ENTER NAME",function()
    keyboard(w,d.name,"SWITCH NAME",function(v) d.name=v end,"define")
  end)
  label(20,213,760,50,"Capture each position, description, color and optional audio.",C.muted,"left",3)
  label(20,275,760,55,"CURRENT: "..rawName(rawPosition(w.ids,d.source),d.source),C.orange,"left",2)
  footer(w)
  button(w,20,422,240,46,"CANCEL",function() page(w,"menu") end)
  button(w,530,422,250,46,"POSITIONS >",function()
    if not validText(d.name) then say(w,"Enter a switch name.")
    else w.step=1; page(w,"position") end
  end)
end
local function drawPosition(w)
  local d=w.draft; local p=d.positions[w.step]
  title(w,d.name.."  |  POSITION "..w.step.." OF "..d.count)
  local live=rawPosition(w.ids,d.source)
  label(20,77,760,46,"MOVE "..d.source.." TO THIS POSITION",C.muted,"left",3)
  label(20,126,760,43,"CURRENT: "..rawName(live,d.source),C.orange,"left",2)
  label(20,175,365,54,"SAVED: "..(p.raw~=nil and rawName(p.raw,d.source) or "NOT CAPTURED"),C.text,"left",3)
  button(w,405,175,375,54,"CAPTURE CURRENT",function()
    local v=rawPosition(w.ids,d.source)
    if v==nil then say(w,"Switch position unavailable."); return end
    for j,other in ipairs(d.positions) do
      if j~=w.step and other.raw==v then say(w,"Already captured in position "..j); return end
    end
    p.raw=v; w.message=nil
  end)
  label(20,238,200,50,"DESCRIPTION",C.muted)
  button(w,225,238,555,50,p.label,function()
    keyboard(w,p.label,"POSITION DESCRIPTION",function(v) p.label=v end,"position")
  end)
  label(20,300,200,52,"COLOR",C.muted)
  button(w,225,300,300,52,"SELECT COLOR",function()
    colorPicker(w,p.color,function(v) p.color=v end,"position")
  end)
  box(540,300,240,52,P[p.color])
  label(544,300,232,52,p.label,ink[p.color],"center",3)
  label(20,358,200,42,"AUDIO",C.muted)
  button(w,225,358,555,42,p.audio and audioName(p.audio) or "NO AUDIO  |  SELECT WAV",function()
    startAudioPicker(w,p)
  end)
  if w.message then label(20,400,760,21,w.message,C.error,"left",5) end
  button(w,20,422,235,46,"< BACK",function()
    if w.step>1 then w.step=w.step-1; page(w,"position") else page(w,"define") end
  end)
  button(w,535,422,245,46,w.step==d.count and "SAVE SWITCH" or "NEXT >",function()
    if p.raw==nil then say(w,"Capture the physical position first."); return end
    if not validText(p.label) then say(w,"Enter a position description."); return end
    if w.step<d.count then w.step=w.step+1; page(w,"position") return end
    if not validSwitch(d) then say(w,"Check all positions and labels."); return end
    local c=cfgClone(w)
    if w.editIndex then c.switches[w.editIndex]=copy(d) else c.switches[#c.switches+1]=copy(d) end
    commit(w,c,function()
      w.listPage=math.ceil((w.editIndex or #c.switches)/4); page(w,"menu")
    end)
  end)
end
-- Keyboard geometry and text metrics are cached. No repeated construction of
-- 45 button closures, borders, or multi-font measurements per refresh.
local function buildKeyboard(w)
  local k=w.kb
  k.keys={}
  local function key(x,y,bw,bh,caption,fn)
    local ax,ay,aw,ah=x,y,bw,bh
    if LCD_W~=800 or LCD_H~=480 then
      ax,ay=px(x),py(y)
      aw,ah=px(x+bw)-ax,py(y+bh)-ay
    end
    local flag,tw,th=fonts[#fonts],0,0
    for n=4,#fonts do
      local a,b=lcd.sizeText(caption,fonts[n])
      if a<=aw-4 and b<=ah-2 then flag,tw,th=fonts[n],a,b; break end
    end
    -- Only the actual drawn key is touch-active; gaps are intentionally inert.
    local index=#k.keys+1
    k.keys[index]={x=x,y=y,w=bw,h=bh,fn=fn,
      ax=ax,ay=ay,aw=aw,ah=ah,caption=caption,
      tx=floor(ax+(aw-tw)/2),ty=floor(ay+(ah-th)/2),flag=flag,index=index,
      textFits=tw>0 and th>0}
  end
  local rows={"1234567890","QWERTYUIOP","ASDFGHJKL","ZXCVBNM-+./"}
  for r,row in ipairs(rows) do
    local n=#row
    for j=1,n do
      local x=20+floor((j-1)*760/n)
      local nextx=20+floor(j*760/n)
      local ch=string.sub(row,j,j)
      if k.lower then ch=string.lower(ch) end
      key(x+2,151+(r-1)*53,nextx-x-4,49,ch,function()
        if #k.text<16 then k.text=k.text..ch; w.message=nil end
      end)
    end
  end
  key(20,364,118,50,k.lower and "ABC" or "abc",function()
    k.lower=not k.lower
    k.keys=nil -- rebuild only when the displayed keyboard case changes
  end)
  key(142,364,114,50,"SPACE",function()
    if #k.text<16 then k.text=k.text.." "; w.message=nil end
  end)
  key(260,364,168,50,"BACKSPACE",function() k.text=string.sub(k.text,1,-2); w.message=nil end)
  key(432,364,166,50,"CLEAR",function() k.text=""; w.message=nil end)
  key(602,364,178,50,"CANCEL",function() page(w,k.returnPage) end)
  key(20,420,760,48,"OK",function()
    local v=string.match(k.text,"^%s*(.-)%s*$")
    if not validText(v) then say(w,"Enter at least one character."); return end
    k.done(v); page(w,k.returnPage)
  end)
  k.screenW,k.screenH=LCD_W,LCD_H
end
local function drawKeyboard(w)
  local k=w.kb
  if not k.keys or k.screenW~=LCD_W or k.screenH~=LCD_H then buildKeyboard(w) end
  title(w,k.heading)
  box(20,71,760,72,C.panel)
  label(30,71,730,72,k.text.."_",C.text,"left",2)
  local now=getTime()
  for i,b in ipairs(k.keys) do
    local flash=k.flashKey==i and k.flashUntil and now<k.flashUntil
    local focused=k.focus==i
    local fill=flash and C.orange or C.panel
    if b.aw>0 and b.ah>0 then
      lcd.drawFilledRectangle(b.ax,b.ay,b.aw,b.ah,fill)
      if b.textFits then lcd.drawText(b.tx,b.ty,b.caption,b.flag+(flash and P[11] or C.text)) end
      if focused and not flash then lcd.drawRectangle(b.ax,b.ay,b.aw,b.ah,C.orange) end
    end
  end
  w.buttons=k.keys
  if w.message then label(400,10,380,48,w.message,C.error,"right",5) end
end
local function drawColors(w)
  local pick=w.pick
  title(w,"SELECT COLOR")
  for i,p in ipairs(palette) do
    local idx=i; local x=20+((i-1)%4)*193; local y=82+floor((i-1)/4)*102
    box(x,y,180,86,P[i])
    border(x,y,180,86,i==pick.initial and C.orange or C.line)
    label(x+3,y,174,86,p[1],ink[i],"center",3)
    w.buttons[#w.buttons+1]={x=x,y=y,w=180,h=86,fn=function() pick.done(idx); page(w,pick.returnPage) end}
  end
  button(w,20,422,240,46,"CANCEL",function() page(w,pick.returnPage) end)
end
local function drawAppearance(w)
  local d=w.appearanceDraft
  local selected=themeColors[d.text]
  local text=selected or A.text
  local heading=selected or A.title
  local face=themeColors[d.background] or A.face
  title(w,"PANEL APPEARANCE")
  label(20,70,230,34,"HEADING / LABELS",C.muted)
  button(w,260,70,520,34,themeNames[d.text],function()
    w.themeField="text"; page(w,"themeColors")
  end)
  label(20,108,230,34,"BACKGROUND",C.muted)
  button(w,260,108,520,34,themeNames[d.background],function()
    w.themeField="background"; page(w,"themeColors")
  end)
  label(20,146,230,34,"STATUS INTENSITY",C.muted)
  local level=d.intensity or DEFAULT_INTENSITY
  button(w,260,146,95,34,"-",function() d.intensity=max(1,level-1) end)
  label(355,146,330,34,intensityNames[level],C.text,"center")
  button(w,685,146,95,34,"+",function() d.intensity=min(#intensityNames,level+1) end)
  label(20,184,230,34,"BORDER COLOR",C.muted)
  button(w,260,184,520,34,themeNames[d.borderColor],function()
    w.themeField="borderColor"; page(w,"themeColors")
  end)
  -- Show the selected border colour even while the border is OFF.
  box(268,191,34,20,themeColors[d.borderColor] or A.edge)
  border(268,191,34,20,C.muted)
  label(20,222,230,34,"BORDER THICKNESS",C.muted)
  local bw=d.borderWidth
  button(w,260,222,95,34,"-",function() d.borderWidth=max(0,bw-1) end)
  label(355,222,330,34,bw==0 and "OFF (0 px)" or (bw.." px"),C.text,"center")
  button(w,685,222,95,34,"+",function() d.borderWidth=min(MAX_BORDER,bw+1) end)
  -- Live preview uses the same flat frame and real pixel thickness as
  -- the instrument. All sample contents fit inside the border.
  local x,y,pw,ph=px(20),py(264),px(780)-px(20),py(386)-py(264)
  local t=annunciatorFrame(x,y,pw,ph,face,d)
  local inset=t+3
  local ix,iy,iw,ih=x+inset,y+inset,pw-2*inset,ph-2*inset
  local rh=floor((ih-4)/3)
  local lw=floor(iw*.43)
  fitText(ix,iy,iw,rh,"Switch Annunciator",heading,"center",4)
  rect(ix,iy+rh,iw,1,A.edge)
  local sy=iy+rh+2
  fitText(ix,sy,lw-2,rh,"Mags",text,"left",4)
  rect(ix+lw,sy,iw-lw,rh,A.housings[level][1])
  outline(ix+lw,sy,iw-lw,rh,A.lamp[1],rh>=12 and 2 or 1)
  fitText(ix+lw,sy,iw-lw,rh,"OFF",A.lamp[1],"center",4)
  local fy=sy+rh+2
  fitText(ix,fy,lw-2,rh,"FUEL",text,"left",4)
  segmentedGauge(ix+lw,fy,iw-lw,rh,75,1)
  fitText(ix+lw,fy,iw-lw,rh,"75%",A.white,"center",4)
  local tl=themeLum[d.text] or 189
  local bl=themeLum[d.background] or 12
  -- Do not silently alter the user's choices.
  local note=math.abs(tl-bl)<65 and "LOW CONTRAST: choose a more distinct text/background." or
    "Switch-position and fuel alert colours stay independent."
  label(20,388,760,30,w.message or note,w.message and C.error or math.abs(tl-bl)<65 and C.orange or C.muted,"left",4)
  button(w,20,422,220,46,"RESET DEFAULT",function() w.appearanceDraft=defaultAppearance() end)
  button(w,260,422,240,46,"CANCEL",function() page(w,"menu") end)
  button(w,520,422,260,46,"SAVE",function()
    local c=cfgClone(w); c.appearance=copy(w.appearanceDraft)
    commit(w,c,function() page(w,"menu") end)
  end)
end
local function drawThemeColors(w)
  local d=w.appearanceDraft
  local field=w.themeField
  title(w,field=="text" and "SELECT HEADING / LABEL COLOR" or field=="borderColor" and "SELECT BORDER COLOR" or "SELECT BACKGROUND COLOR")
  for idx=0,#palette+#themeExtra do
    local i=idx
    local x=20+(i%4)*193
    local y=76+floor(i/4)*83
    local fill=themeColors[i] or (field=="text" and A.title or field=="borderColor" and A.edge or A.face)
    local fg=themeInk[i] or (field=="text" and A.face or A.text)
    box(x,y,180,72,fill)
    border(x,y,180,72,d[field]==i and C.orange or C.line)
    label(x+3,y,174,72,themeNames[i],fg,"center",3)
    w.buttons[#w.buttons+1]={x=x,y=y,w=180,h=72,fn=function()
      d[field]=i; page(w,"appearance")
    end}
  end
  button(w,20,422,240,46,"CANCEL",function() page(w,"appearance") end)
end
local function drawFuel(w)
  local f=w.fuelDraft
  title(w,"FUEL GAUGE SETUP")
  for i=0,2 do
    local val=i
    button(w,20+i*257,77,247,44,i==0 and "DISABLED" or "TIMER "..i,function() f.source=val end,
      f.source==i and P[1] or C.panel)
  end
  label(20,133,145,45,"NAME",C.muted)
  button(w,170,133,435,45,f.name,function()
    keyboard(w,f.name,"FUEL GAUGE NAME",function(v) f.name=v end,"fuel")
  end)
  button(w,615,133,165,45,"%"..(f.percent and " ON" or " OFF"),function() f.percent=not f.percent end)
  label(20,193,290,44,"LOW: "..f.low.."%",C.muted)
  button(w,315,193,85,44,"-",function() if f.low-5>f.critical then f.low=f.low-5 end end)
  button(w,410,193,85,44,"+",function() if f.low<100 then f.low=min(100,f.low+5) end end)
  label(20,245,290,44,"CRITICAL: "..f.critical.."%",C.muted)
  button(w,315,245,85,44,"-",function() f.critical=max(0,f.critical-5) end)
  button(w,410,245,85,44,"+",function() if f.critical+5<f.low then f.critical=f.critical+5 end end)
  local keys={"normalColor","lowColor","criticalColor"}
  local names={"NORMAL","LOW","CRITICAL"}
  for i,key in ipairs(keys) do
    local k=key; local x=20+(i-1)*257
    box(x,310,247,52,P[f[k]])
    label(x,310,247,52,names[i],ink[f[k]],"center",3)
    w.buttons[#w.buttons+1]={x=x,y=310,w=247,h=52,fn=function()
      colorPicker(w,f[k],function(v) f[k]=v end,"fuel")
    end}
  end
  local pc,_,err=timerData(f)
  label(20,368,760,44,w.message or (f.source==0 and "GAUGE DISABLED" or pc and ("LIVE: "..pc.."%") or err),w.message and C.error or C.orange,"left",4)
  button(w,20,422,240,46,"CANCEL",function() page(w,"menu") end)
  button(w,530,422,250,46,"SAVE",function()
    local c=cfgClone(w); c.fuel=copy(f); c.fuel.time=false
    commit(w,c,function() page(w,"menu") end)
  end)
end
local function drawDelete(w)
  title(w,"DELETE SWITCH?")
  local i=w.deleteIndex
  local s=w.store.cfg.switches[i]
  label(20,125,760,170,s and s.name or "SWITCH",C.text,"center",2)
  footer(w)
  button(w,20,422,300,46,"CANCEL",function() page(w,"menu") end)
  button(w,480,422,300,46,"DELETE",function()
    local c=cfgClone(w); table.remove(c.switches,i)
    commit(w,c,function() w.listPage=min(w.listPage,max(1,math.ceil(#c.switches/4))); page(w,"menu") end)
  end)
end
local drawers={menu=drawMenu,type=drawType,detect=drawDetect,selectSource=drawSelectSource,define=drawDefine,position=drawPosition,
  keyboard=drawKeyboard,colors=drawColors,fuel=drawFuel,delete=drawDelete,audio=drawAudio,
  appearance=drawAppearance,themeColors=drawThemeColors}
local function create(zone,options)
  return {zone=zone,store=getStore(),ids=resolveSources(),page="panel",listPage=1,buttons={}}
end
local function update(w,options) end
-- Slightly larger target than the drawn SETUP box. Only active in
-- fullscreen; normal widget-zone touches remain handled by EdgeTX.
local function setupButton(w)
  return {x=575,y=0,w=225,h=74,fn=function() w.listPage=1; page(w,"menu") end}
end
local function renderFull(w)
  w.buttons={}
  if w.page=="panel" then
    statusPanel(w,0,0,LCD_W,LCD_H,true)
    w.buttons[1]=setupButton(w)
  else
    local draw=drawers[w.page]
    if draw then draw(w) else page(w,"panel") end
  end
  w.drawnPage=w.page
end
local function activate(w,b)
  if w.page=="keyboard" then
    w.kb.flashKey=b.index; w.kb.flashUntil=getTime()+12
    w.kb.focus=nil
  end
  b.fn()
end
local function touchPoint(touch)
  if type(touch)~="table" or type(touch.x)~="number" or type(touch.y)~="number" then return nil end
  if touch.x<0 or touch.y<0 or touch.x>=LCD_W or touch.y>=LCD_H then return nil end
  return touch.x*800/LCD_W,touch.y*480/LCD_H
end
local function findHit(w,x,y)
  if not x then return nil end
  for _,b in ipairs(w.buttons) do
    if x>=b.x and x<b.x+b.w and y>=b.y and y<b.y+b.h then return b end
  end
end
local function matches(event,code)
  return code~=nil and event==code
end
-- Use touch-down everywhere, not only for typing. Keep the previously
-- proven 120/240 ms keyboard timings; other controls have shorter
-- 80/180 ms timings. Debounce survives page changes and missing releases.
local function nearby(x,y,a,b)
  return x~=nil and a~=nil and math.abs(x-a)<=22 and math.abs(y-b)<=22
end
local function touchPress(w,x,y,now)
  local b=findHit(w,x,y)
  if not b then return end
  local last=w.lastTouch
  local dt=last and now-last.at or 999
  local keyboard=w.page=="keyboard"
  local delay=keyboard and 12 or 8
  local repeatDelay=keyboard and 24 or 18
  local same=last and ((last.page==w.page and last.bx==b.x and last.by==b.y) or nearby(x,y,last.x,last.y))
  if dt>=0 and (dt<delay or (same and dt<repeatDelay)) then return end
  w.lastTouch={at=now,page=w.page,bx=b.x,by=b.y,x=x,y=y}
  activate(w,b)
end
-- Suppress a contact that began while no interactive controls were
-- available (saving/loading or moving to a newly captured page).
local function discardTouch(w,event,touch)
  if matches(event,EVT_TOUCH_FIRST) or matches(event,EVT_TOUCH_SLIDE) then
    w.touchGesture={at=getTime(),claimed=true,block=true}
  elseif matches(event,EVT_TOUCH_TAP) then
    local x,y=touchPoint(touch)
    if x then w.lastRelease={at=getTime(),x=x,y=y} end
    w.touchGesture=nil
  elseif matches(event,EVT_TOUCH_BREAK) and w.touchGesture then
    w.touchGesture.at=getTime()
  end
end
local function handleInput(w,event,touch)
  if matches(event,EVT_TOUCH_FIRST) then
    local now=getTime()
    local x,y=touchPoint(touch)
    w.lastRelease=nil
    -- A new FIRST replaces the previous contact even if the firmware
    -- never supplied its TAP/BREAK. Coordinates can be absent on MK3.
    if not x and w.touchGesture and w.touchGesture.claimed and now-w.touchGesture.at>=0 and now-w.touchGesture.at<8 then
      return
    end
    w.touchGesture={at=now,x=x,y=y,claimed=x~=nil}
    if x then touchPress(w,x,y,now) end
    return
  elseif matches(event,EVT_TOUCH_TAP) then
    local now=getTime()
    local x,y=touchPoint(touch)
    local g=w.touchGesture
    w.touchGesture=nil
    -- A TAP from a FIRST that already acted must never activate the
    -- underlying screen. A coordinate-less FIRST is not claimed and its
    -- subsequent valid TAP is a useful fallback. Also allow a distinct
    -- later TAP-only contact after a missing release.
    if g and g.claimed then
      local dt=now-g.at
      if dt>=0 and dt<100 and (g.block or g.slid or not x or not g.x or nearby(x,y,g.x,g.y) or dt<20) then
        if x then w.lastRelease={at=now,x=x,y=y} end
        return
      end
    end
    local r=w.lastRelease
    if r and now-r.at>=0 and now-r.at<18 and nearby(x,y,r.x,r.y) then return end
    if x then touchPress(w,x,y,now); w.lastRelease={at=now,x=x,y=y} end
    return
  elseif matches(event,EVT_TOUCH_SLIDE) then
    local g=w.touchGesture or {claimed=true}
    g.slid=true; g.claimed=true; g.at=getTime()
    w.touchGesture=g
    return
  elseif matches(event,EVT_TOUCH_BREAK) then
    -- BREAK is release only, never activation. Keep the marker in
    -- case a duplicate TAP is dispatched after BREAK.
    if w.touchGesture then w.touchGesture.at=getTime() end
    return
  elseif touch then
    return
  end
  if w.page=="keyboard" then
    local k=w.kb
    local n=k.keys and #k.keys or 0
    if n>0 then
      if matches(event,EVT_VIRTUAL_NEXT) or matches(event,EVT_ROT_RIGHT) or matches(event,EVT_VIRTUAL_NEXT_REPT) then
        k.focus=(k.focus or 0)%n+1; return
      elseif matches(event,EVT_VIRTUAL_PREV) or matches(event,EVT_ROT_LEFT) or matches(event,EVT_VIRTUAL_PREV_REPT) then
        k.focus=((k.focus or 1)-2)%n+1; return
      elseif matches(event,EVT_VIRTUAL_ENTER) then
        local focus=k.focus or 1
        activate(w,k.keys[focus])
        if w.page=="keyboard" then k.focus=focus end
        return
      end
    end
  end
  if matches(event,EVT_VIRTUAL_ENTER) and w.page=="panel" then
    w.listPage=1; page(w,"menu")
  elseif matches(event,EVT_VIRTUAL_EXIT) then
    if w.page=="panel" then lcd.exitFullScreen(); return true
    elseif w.page=="menu" then page(w,"panel")
    elseif w.page=="keyboard" then page(w,w.kb.returnPage)
    elseif w.page=="colors" then page(w,w.pick.returnPage)
    elseif w.page=="themeColors" then page(w,"appearance")
    elseif w.page=="audio" then page(w,"position")
    else page(w,"menu") end
  end
end
local function busyFrame(w,event,message)
  local x,y,width,height=0,0,LCD_W,LCD_H
  if event==nil then x,y,width,height=w.zone.x or 0,w.zone.y or 0,w.zone.w,w.zone.h end
  rect(x,y,width,height,A.face)
  fitText(x,y,width,height,message,A.text,"center",4)
  w.drawnPage=nil
end
local function refresh(w,event,touch)
  initColors()
  local st=w.store
  if event~=nil and w.page~="panel" then st.setupAt=getTime() end
  -- Never combine an SD transaction step with an expensive screen draw.
  if st.loading then
    discardTouch(w,event,touch); stepLoad(st); busyFrame(w,event,"Loading switches..."); return
  end
  if st.saving then
    discardTouch(w,event,touch); stepSave(st); busyFrame(w,event,"Saving switches..."); return
  end
  if w.saveResult then
    local r=w.saveResult; w.saveResult=nil
    if event~=nil then
      page(w,r.previous)
      if r.ok and r.after then r.after()
      elseif not r.ok then say(w,r.error) end
    else
      page(w,"panel")
    end
    w.drawnPage=nil
    -- Draw the result without also handling a stale touch event.
    if event~=nil then discardTouch(w,event,touch); renderFull(w); return end
  end
  audioTick(w)
  if event==nil then
    -- Returning from fullscreen abandons only unsaved edits.
    w.track=nil; w.page="panel"; w.drawnPage=nil; w.touchGesture=nil; w.lastTouch=nil; w.lastRelease=nil
    statusPanel(w,w.zone.x or 0,w.zone.y or 0,w.zone.w,w.zone.h,false)
    return
  end
  if w.page=="detect" then pollCapture(w) end
  if w.page=="audio" and w.track then scanTracks(w.track) end
  -- Initial/changed page only draws once. Earlier code rendered twice in a
  -- single callback when opening fullscreen, spending the CPU budget twice.
  if not w.drawnPage or w.drawnPage~=w.page then
    if not w.drawnPage and w.page=="panel" then
      -- SETUP can be pressed on the very first fullscreen frame,
      -- without drawing the panel twice or dropping the initial FIRST.
      w.buttons={setupButton(w)}
      if handleInput(w,event,touch) then return end
    else
      discardTouch(w,event,touch)
    end
    renderFull(w)
    return
  end
  if handleInput(w,event,touch) then return end
  if st.saving then busyFrame(w,event,"Saving switches..."); return end
  renderFull(w)
end
local function background(w)
  local st=w.store
  if st.loading then stepLoad(st)
  elseif st.saving then stepSave(st)
  else audioTick(w) end
end
return {name=NAME,options={},create=create,update=update,refresh=refresh,background=background}
