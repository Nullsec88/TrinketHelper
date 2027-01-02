SCALE=1 GEN=0 PPU=PPU or 1.167
function WidthOf(f) local a=f.r.SetFont; local t=f.text; if not a or t==nil or t=="" then return 0 end return LETTERS((tostring(t):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")),a[1]:match("art\\(.+)$") or "C_Text.ttf",a[2],PPU*SCALE) end
local AT={LEFT={0,.5},RIGHT={1,.5},TOP={.5,0},BOTTOM={.5,1},CENTER={.5,.5},TOPLEFT={0,0},TOPRIGHT={1,0},BOTTOMLEFT={0,1},BOTTOMRIGHT={1,1}}
local busy={}
function Rect(o)
  if o==UIParent then return 0,0,1600/SCALE,900/SCALE end
  if busy[o] then error("anchor loop") end busy[o]=true
  local xs,ys={},{}
  for _,p in ipairs(o.pts) do
    local a={unpack(p)}; local pt=table.remove(a,1); local rel,rp=o.parent or UIParent,pt
    if type(a[1])=="table" then rel=table.remove(a,1) end if type(a[1])=="string" then rp=table.remove(a,1) end
    local rx,ry,rw,rh=Rect(rel); local X=rx+rw*AT[rp][1]+(a[1] or 0); local Y=ry+rh*AT[rp][2]-(a[2] or 0)
    xs[AT[pt][1]]=X ys[AT[pt][2]]=Y
  end
  local w,h=o.w,o.h
  if o.kind=="FontString" then w=w or WidthOf(o); h=h or (o.r.SetFont and o.r.SetFont[2] or 1) end
  local function ax(d,n) if d[0] and d[1] then return d[0],d[1]-d[0] end n=n or 0; if d[0] then return d[0],n elseif d[1] then return d[1]-n,n elseif d[.5] then return d[.5]-n/2,n end return 0,n end
  local x,W=ax(xs,w); local y,H=ax(ys,h); busy[o]=nil
  return x,y,W,H
end
Enum={UITextureSliceMode={Tiled=1}}
-- Simulated client: bags, worn slots, combat, server delay, protected-call checks.
W={time=0,combat=false,stealth=false,dead=false,worn={[13]=1,[14]=2},bag={},timers={},errors={},equipCalls=0,cursor=nil,lag=0.1}
for b=0,4 do W.bag[b]={} end
W.size={[0]=16,[1]=12,[2]=12,[3]=0,[4]=8}; W.fam={[4]=1}
W.bag[0][3]=3; W.bag[2][5]=4; W.bag[1][1]=5; W.bag[0][1]=99
local lock={}
local frames={}
local protectedM={Show=1,Hide=1,SetShown=1,SetPoint=1,ClearAllPoints=1,SetScale=1,SetSize=1,SetAttribute=1,StartMoving=1,SetHeight=1}
local function obj(kind,name,parent)
  local o={kind=kind,name=name,parent=parent,scripts={},hooks={},ev={},shown=true,attr={}}
  local m={}
  function m:SetScript(k,f) self.scripts[k]=f end
  function m:GetScript(k) return self.scripts[k] end
  function m:HookScript(k,f) self.hooks[k]=self.hooks[k] or {}; table.insert(self.hooks[k],f) end
  function m:GetName() return self.name end
  function m:RegisterEvent(e) self.ev[e]=true end
  function m:Show() self.shown=true end function m:Hide() self.shown=false end
  function m:SetShown(v) assert(type(v)=="boolean","SetShown "..tostring(v)); self.shown=v end
  function m:IsShown() return self.shown end
  function m:SetText(t) self.text=t end function m:GetText() if self.text=="" then return nil end return self.text end -- the real game gives nil for empty words
  function m:SetTexture(t,wrap) self.tex=t; self.wrap=wrap=="REPEAT"; if type(t)=="string" and t:find("TrinketHelper") then assert(ARTFILES[t:match("art\\(.+)$")],"missing art "..t) end end
  function m:SetAttribute(k,v) self.attr[k]=v end
   function m:GetWidth() return self.w or 140 end function m:GetHeight() return self.h or 20 end function m:GetAlpha() local a=self.r.SetAlpha return a and a[1] or 1 end 
  function m:GetFrameLevel() return 1 end 
  function m:IsMouseOver() return W.over==self end
  function m:Play() self.playing=true end function m:Stop() self.playing=false end
  function m:IsPlaying() return self.playing end
  function m:CreateTexture() return obj("Texture",nil,self) end
  function m:CreateFontString() return obj("FontString",nil,self) end
  function m:CreateAnimationGroup() return obj("AG",nil,self) end
  function m:CreateAnimation() return obj("Anim",nil,self) end
  function m:SetInventoryItem() return true end
  o.r={} o.pts={} o.idx=#frames+1
  function m:SetPoint(...) for i=1,#self.pts do if self.pts[i][1]==(...) then self.pts[i]={...} GEN=GEN+1 return end end self.pts[#self.pts+1]={...} end
  function m:ClearAllPoints() self.pts={} end
  function m:SetAllPoints(t) t=t or self.parent; self.pts={{"TOPLEFT",t,"TOPLEFT",0,0},{"BOTTOMRIGHT",t,"BOTTOMRIGHT",0,0}} end
  function m:SetSize(w,h) assert(w==w and h==h and w>0 and h>0,"bad size "..tostring(w).."x"..tostring(h)); self.w,self.h=w,h; for _,f in ipairs(self.hooks.OnSizeChanged or {}) do f(self,w,h) end end function m:GetSize() return self.w or 0,self.h or 0 end function m:SetRotation(a) self.rot=a end function m:ClearTextureSlice() self.r.SetTextureSliceMargins=nil end function m:SetTextureSliceMode(x) self.tiled=x==1 end function m:SetWidth(w) self.w=w end function m:SetHeight(h) self.h=h end
  function m:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel()+1) or 0 end
  function m:SetFrameLevel(l) self.level=l end function m:SetFrameStrata(x) self.strata=x end
  function m:CreateTexture(_,layer,_,sub) local t=obj("Texture",nil,self); t.layer,t.sub=layer or "ARTWORK",sub or 0; return t end
  function m:CreateFontString(_,layer) local t=obj("FontString",nil,self); t.layer,t.sub=layer,0; return t end
  function m:SetAutoFocus() end function m:HighlightText() end function m:SetMaxLetters() end function m:SetFocus() self.focus=true; FOCUSED=self end function m:ClearFocus() self.focus=false end
  function m:AddMaskTexture(x) self.masks=self.masks or {}; self.masks[#self.masks+1]=x; self.r.AddMaskTexture={x} end
  function m:CreateLine(_,layer,_,sub) local t=obj('Line',nil,self); t.layer,t.sub=layer or 'ARTWORK',sub or 0; return t end function m:SetStartPoint(...) self.from={...} end function m:SetEndPoint(...) self.to={...} end function m:SetThickness(w) assert(w>0) self.thick=w end
  function m:CreateMaskTexture() return obj("Mask",nil,self) end
  function m:SetPushedTexture() end
  function m:IsVisible() local x=self; while x do if not x.shown then return false end x=x.parent end return true end
  function m:Show() if not self.shown then self.shown=true; for _,f in ipairs(self.hooks.OnShow or {}) do f(self) end end end
  function m:SetShown(v) assert(type(v)=="boolean","SetShown "..tostring(v)); if v then self:Show() else self:Hide() end end
  for _,k in ipairs{"SetVertexColor","SetTextColor","SetAlpha","SetTexCoord","SetBlendMode","SetTextureSliceMargins","SetFont","SetShadowColor","SetShadowOffset","SetJustifyH","SetDesaturated","SetSwipeColor","SetHorizTile","SetHideCountdownNumbers","SetReverse"} do m[k]=function(self,...) self.r[k]={...} for i=1,select("#",...) do if k=="SetVertexColor" or k=="SetTextColor" or k=="SetAlpha" then assert(type((select(i,...)))=="number",k.." needs numbers") end end end end
  for _,k in ipairs{"EnableMouseWheel","SetClampRectInsets","SetScale","StartMoving","StopMovingOrSizing","EnableMouse","SetLooping","SetFromAlpha","SetToAlpha","SetDuration","SetSmoothing","SetCooldown","Clear","SetOwner","AddLine","SetBagItem","RegisterForClicks","RegisterForDrag","SetMovable","SetClampedToScreen","EnableKeyboard","SetVertTile","SetSwipeTexture","SetUseCircularEdge","SetDrawBling","SetCountdownFont","SetDrawEdge","SetDrawSwipe","SetScaleFrom","SetScaleTo","SetOrigin","SetOffset","SetDegrees","SetOrder","SetStartDelay"} do m[k]=m[k] or function() end end
  function m:GetParent() return self.parent end
  function m:SetScale(k) SCALE=k; GEN=GEN+1 end function m:GetEffectiveScale() return SCALE end
  function m:GetCenter() local x,y,w,h=Rect(self); return x+w/2,-(y+h/2) end
  function m:GetLeft() return (Rect(self)) end function m:GetRight() local x,_,w=Rect(self); return x+w end
  function m:GetTop() local _,y=Rect(self); return -y end function m:GetBottom() local _,y,_,h=Rect(self); return -(y+h) end
  function m:GetPoint(i) local p=self.pts[i or 1]; if p then return unpack(p) end end
  function m:GetJustifyH() return self.r.SetJustifyH and self.r.SetJustifyH[1] or "CENTER" end
  function m:SetWordWrap(v) self.wraps=v end function m:SetMaxLines(n) self.maxLines=n end function m:SetJustifyV() end
  function m:GetUnboundedStringWidth() return WidthOf(self) end
  function m:GetStringHeight() local w=self.w or 1e9 local n=math.max(1,math.ceil(WidthOf(self)/(w*.93))) return n*(self.r.SetFont and self.r.SetFont[2] or 11)*1.15 end
  function m:GetStringWidth() local x,y,w=Rect(self); return math.min(WidthOf(self), w>0 and w or 1e9) end
  setmetatable(o,{__index=function(t,k)
    local f=m[k]
    if f and t.prot and protectedM[k] then return function(...) assert(not W.combat,"PROTECTED "..k.." in combat"); return f(...) end end
    return f end})
  if name then _G[name]=o end
  frames[#frames+1]=o; return o
end
function CreateFrame(k,n,p,t) local o=obj(k,n,p); if t and t:find("Secure") then o.prot=true; p.prot=true end return o end
CreateFont=function(n) return obj("Font",n) end
UIParent=obj("Frame","UIParent"); Minimap=obj("Frame","Minimap"); GameTooltip=obj("Tip","GameTooltip") UIParent.w=1600
function Fire(e,...) for i=1,#frames do local f=frames[i]; if f.ev[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,...) end end end
function ClickB(o,b) if o.scripts.OnClick then o.scripts.OnClick(o,b,false) end for _,f in ipairs(o.hooks.PostClick or {}) do f(o,b,false) end end
function Hover(o) for _,f in ipairs(o.hooks.OnEnter or {}) do f(o) end if o.scripts.OnEnter then o.scripts.OnEnter(o) end end
function At(d,f) table.insert(W.timers,{t=W.time+d,f=f}) end
RUNS,RUNAT={},0
function Run(sec) local stop=W.time+sec; while W.time<stop do W.time=W.time+0.05
  local due={}; for i=#W.timers,1,-1 do if W.timers[i].t<=W.time+1e-6 then table.insert(due,1,table.remove(W.timers,i)) end end
  for _,x in ipairs(due) do x.f() end
  for i=RUNAT+1,#frames do local f=frames[i]; if f.kind=="Frame" or f.kind=="Button" then RUNS[#RUNS+1]=f end end RUNAT=#frames for i=1,#RUNS do local f=RUNS[i]; local u=rawget(f,"scripts").OnUpdate; if u and f~=TrinketDeckFrame and f.shown then u(f,0.05) end end
  local m=TrinketDeckFrame; if m and m.shown and m.scripts.OnUpdate then m.scripts.OnUpdate(m,0.05) end end end
C_Timer={After=At,NewTicker=function(d,f) local t={}; function t:Cancel() self.off=true end
  local function go() if t.off then return end f(); if not t.off then At(d,go) end end At(d,go); return t end}
GetTime=function() return W.time end
InCombatLockdown=function() return W.combat end UnitAffectingCombat=function() return W.combat end
UnitIsDeadOrGhost=function() return W.dead end IsStealthed=function() return W.stealth end
GetInventoryItemID=function(_,s) return W.worn[s] end
W.cd={} W.usable={}
local function CD(id) local c=W.cd[id]; if c and c[1]+c[2]>W.time then return c[1],c[2],1 end return 0,0,1 end
function UseT(slot,d) W.cd[W.worn[slot]]={W.time,d}; Fire("BAG_UPDATE_COOLDOWN") end
GetInventoryItemCooldown=function(_,s) if W.worn[s] then return CD(W.worn[s]) end return 0,0,1 end
IsInventoryItemLocked=function(s) return lock["w"..s] end
local function moved() Fire("PLAYER_EQUIPMENT_CHANGED"); Fire("BAG_UPDATE_DELAYED") end
C_Item={GetItemInfoInstant=function(id) return id,"","",id<50 and "INVTYPE_TRINKET" or "",1000+id end,
 GetItemNameByID=function(id) return "Trinket"..id end,
 EquipItemByName=function(link,slot) assert(not W.combat,"equip in combat"); W.equipCalls=W.equipCalls+1
  if W.refuse then return end
  local id=tonumber(link); for b=0,4 do for s,i in pairs(W.bag[b]) do if i==id and lock["w"..slot] then W.lockedAsks=(W.lockedAsks or 0)+1 return end if i==id and not lock[b.."."..s] then lock[b.."."..s]=true; lock["w"..slot]=true
   At(W.lag,function() W.bag[b][s],W.worn[slot]=W.worn[slot],id; if W.usable[id] then local c,d=CD(id); if c+d<W.time+30 then W.cd[id]={W.time,30} end end lock[b.."."..s]=nil; lock["w"..slot]=nil; moved() end) return end end end W.lockedAsks=(W.lockedAsks or 0)+1 end}
C_Container={GetContainerNumSlots=function(b) return W.size[b] end,
 GetContainerItemInfo=function(b,s) local i=W.bag[b][s]; if i then return {itemID=i,hyperlink=tostring(i),iconFileID=1,isBound=true,isLocked=lock[b.."."..s]} end end,
 GetContainerFreeSlots=function(b) local r={} for s=1,W.size[b] do if not W.bag[b][s] then r[#r+1]=s end end return r end,
 GetContainerNumFreeSlots=function(b) return #C_Container.GetContainerFreeSlots(b),W.fam[b] or 0 end,
 GetContainerItemCooldown=function(b,s) return CD(W.bag[b][s]) end,
 PickupContainerItem=function(b,s) if W.cursor then local c=W.cursor; W.cursor=nil; W.bag[b][s],W.bag[c[1]][c[2]]=W.bag[c[1]][c[2]],W.bag[b][s]; At(.05,moved) else W.cursor={b,s} end end}
PickupInventoryItem=function(s) assert(not W.combat); if W.cursor then local c=W.cursor.w; W.cursor=nil; lock.w13=true lock.w14=true; At(W.lag,function() W.worn[s],W.worn[c]=W.worn[c],W.worn[s]; lock.w13=nil lock.w14=nil; moved() end) else W.cursor={w=s} end end
GetCursorInfo=function() return W.cursor and "item" end
SOUNDKIT={} PlaySound=function() end CreateColor=function() return {} end STANDARD_TEXT_FONT="f"
IsShiftKeyDown=function() return W.shift end IsControlKeyDown=function() end IsAltKeyDown=function() end
GetBindingAction=function() return "" end GetBindingName=function(x) return x end
W.binds={}
ClearOverrideBindings=function() assert(not W.combat); W.binds={} end
SetOverrideBindingClick=function(_,_,k,n,b) assert(not W.combat); W.binds[k]=n end
wipe=function(t) for k in pairs(t) do t[k]=nil end return t end
SlashCmdList={}
GetCursorPosition=function() return 0,0 end
function Combat(v) if v then Fire("PLAYER_REGEN_DISABLED"); W.combat=true else W.combat=false; Fire("PLAYER_REGEN_ENABLED") end end

W.tip={} C_TooltipInfo={GetItemByID=function(id) return {lines={{leftText="Trinket"..id},{leftText=W.tip[id]}}} end}

ALLFRAMES=frames
CopyTable=function(t) local o={} for k,v in pairs(t) do o[k]=type(v)=="table" and CopyTable(v) or v end return o end

-- the demo starts by itself; its Parts button opens a menu. NextPart jumps to the part after this one
function PlayAll() if TrinketDeckCard and TrinketDeckCard.shown and TrinketDeckCard.play.shown then ClickB(TrinketDeckCard.play,"LeftButton") end end
function NextPart() local at={["The panel"]=1,Profiles=2,Mounting=3,Ranked=4}; local n=at[TrinketDeckTour.part]; if not TrinketDeckTour.shown then return end
  if n==4 then return ClickB(TrinketDeckTour.stop,"LeftButton") end ClickB(TrinketDeckTour.parts,"LeftButton") ClickB(TrinketDeckCard.rows[n+1],"LeftButton") end
SetItemRef=function() end hooksecurefunc=hooksecurefunc or function(n,f) local o=_G[n] _G[n]=function(...) o(...) f(...) end end
IsMounted=function() return W.mounted or false end UnitOnTaxi=function() return W.taxi or false end

-- Where you are and what you've targeted. W.place={name,kind,map} W.foe={kind=,name=,id=,hidden=}
strsplit=function(sep,s) local t={} for x in (s..sep):gmatch("(.-)"..sep) do t[#t+1]=x end return unpack(t) end
W.zone="Durotar" GetRealZoneText=function() return W.place and W.place[1] or W.zone end
GetInstanceInfo=function() local p=W.place if p then return p[1],p[2],1,"Normal",5,0,false,p[3] end return "Kalimdor","none",0,"",0,0,false,1 end
UnitLevel=function() return W.level or 60 end
local SECRET={} issecretvalue=function(v) return v==SECRET end
UnitExists=function() return W.foe~=nil end UnitCanAttack=function() return W.foe~=nil end UnitIsPlayer=function() return false end
UnitCreatureType=function() return W.foe.hidden and SECRET or W.foe.kind end UnitName=function() return W.foe and (W.foe.hidden and SECRET or W.foe.name) or "You" end
W.guid=0 UnitGUID=function() return W.foe.hidden and SECRET or "Creature-0-1-2-3-"..(W.foe.id or 1).."-"..W.foe.n end
function Foe(kind,name,id,hidden) W.guid=W.guid+1; W.foe=kind and {kind=kind,name=name,id=id,hidden=hidden,n=W.guid} or nil; Fire("PLAYER_TARGET_CHANGED") end
function Hit(school,immune) Fire("UNIT_COMBAT","target",immune and "IMMUNE" or "WOUND","",SECRET,school or 1) end

-- The game loads the living themes before the main file.
do local f=assert(io.open((ROOTDIR or "").."TrinketHelper/Themes.lua")); local src=f:read("*a"); f:close(); assert(loadstring(src,"@Themes.lua"))() end
for _,n in ipairs{"Dungeons","Damage"} do local f=assert(io.open((ROOTDIR or "").."TrinketHelper/"..n..".lua")); local src=f:read("*a"); f:close(); assert(loadstring(src,"@"..n..".lua"))() end
geterrorhandler=function() return function(e) error(e,0) end end
-- Painting every step of the long tests takes most of their time, so they paint every sixth. tests_live.lua paints them all.
if not PAINTALL then local T,n,sum=TrinketHelperThemes,0,0; local live=T.Live; T.Live=function(dt,m) n=n+1; sum=sum+dt; if n%6==0 or not m then live(sum,m); sum=0 end end end
