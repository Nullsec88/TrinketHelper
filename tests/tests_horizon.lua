-- HORIZON checks. One case per run, picked by CASE; returns its name, or nil when there are no more.
time=time or os.time
local function eq(a,b,m) if a~=b then error(m..": got "..tostring(a).." want "..tostring(b),2) end end
local cf=CreateFrame
CreateFrame=function(...) local o=cf(...); local ss=o.SetScript; rawset(o,'SetScript',function(s,k,f) if k=='OnKeyDown' then KeyDown=function(key) f(s,key) end end ss(s,k,f) end) return o end
-- events with a payload, as the game sends them
local function FireWith(e,...) for i=1,#ALLFRAMES do local f=ALLFRAMES[i]; if f.ev[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,...) end end end
local function Login(ev) assert(loadstring(ADDON))(); Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(.5) end
local function Reload() Fire("PLAYER_LOGOUT"); for i=1,#ALLFRAMES do ALLFRAMES[i].ev={}; ALLFRAMES[i].scripts={} end W.timers={}; Login() end
local function spot(id) for i=1,36 do local s=_G["TrinketDeckSpot"..i]; if s.shown and s.id==id then return s end end error("no spot "..id,2) end
local function row(t) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel():find(t,1,true) then return b end end end
local function low(b) W.shift=true; ClickB(b,"LeftButton"); W.shift=false end
local function worn(a,b,m) eq(W.worn[13],a,m.." top"); eq(W.worn[14],b,m.." bottom") end
local function status() for i=1,#ALLFRAMES do if ALLFRAMES[i].lines and ALLFRAMES[i].parent.parent~=TrinketDeckMini then return ALLFRAMES[i] end end end
local function byHand(id,slot) -- put on from the character window: nothing the add-on did
  for b=0,4 do for s,i in pairs(W.bag[b]) do if i==id then W.bag[b][s],W.worn[slot]=W.worn[slot],id; FireWith("PLAYER_EQUIPMENT_CHANGED",slot,false); Fire("BAG_UPDATE_DELAYED"); return end end end error("not in bags") end
local function bind(b,key) ClickB(row("Set keys"),"LeftButton"); Hover(b); KeyDown(key); KeyDown("ESCAPE") end
TrinketHelperDB={style=STYLE}

local cases={
{"1 keys follow their trinket",function() Login()
  bind(spot(4),"F"); bind(spot(5),"G"); local was=W.binds.F; eq(was,spot(4).name,"bound")
  local away=W.bag[0][3]; W.bag[0][3]=nil; Fire("BAG_UPDATE_DELAYED"); Run(.5) -- trinket 3 goes to the bank
  eq(W.binds.F,spot(4).name,"key F still means trinket 4"); eq(W.binds.G,spot(5).name,"key G still means trinket 5"); eq(spot(4).key.text,"F","label moved along")
  W.shift=false; ClickB(_G[W.binds.F],"TopSlot"); Run(1); eq(W.worn[13],4,"pressing F")
  W.bag[0][3]=away; Fire("BAG_UPDATE_DELAYED"); Run(.5); eq(W.binds.F,spot(4).name,"after it's back") end},
{"1 a banked trinket keeps its key; drag; in combat; no trinket",function() Login()
  bind(spot(3),"F"); bind(TrinketDeckTop,"T"); W.bag[0][3]=nil; Fire("BAG_UPDATE_DELAYED"); Run(.5); eq(W.binds.F,nil,"free while away"); eq(W.binds.T,"TrinketDeckTop","other keys stay")
  W.bag[0][7]=3; Fire("BAG_UPDATE_DELAYED"); Run(.5); eq(W.binds.F,spot(3).name,"back again")
  local a,b=spot(3),spot(5); W.over=b; a.scripts.OnDragStart(a); a.scripts.OnDragStop(a); W.over=nil; Run(.5); eq(spot(3),b,"dragged"); eq(W.binds.F,b.name,"follows a drag")
  Combat(true); W.bag[0][8]=nil; W.bag[1][1]=nil; Fire("BAG_UPDATE_DELAYED"); Run(1); Combat(false); Run(1); eq(W.binds.F,spot(3).name,"settles after combat")
  ClickB(row("Set keys"),"LeftButton"); Hover(spot(3)); ClickB(spot(3),"RightButton"); KeyDown("ESCAPE"); Run(1); eq(W.binds.F,nil,"cleared stays cleared")
  bind(TrinketDeckSet1,"F"); Run(1); eq(W.binds.F,"TrinketDeckSet1","key given to a pair") end},
{"1 keys saved by the older version are taken over",function() TrinketHelperCharDB={order={1,2,3,4,5},keys={F="TrinketDeckSpot4"}}; Login(); Run(3)
  W.bag[0][3]=nil; Fire("BAG_UPDATE_DELAYED"); Run(.5); eq(W.binds.F,spot(4).name,"old key follows") end},
{"2 a trinket put on outside the panel is held",function() TrinketHelperCharDB={rank={1,2},ranked=true}; Login(); worn(1,2,"start")
  byHand(5,13); Run(5); worn(5,1,"stays on, best one fills the other"); eq(TrinketDeckTop.held.shown,true,"marked held")
  ClickB(TrinketDeckTop.held,"LeftButton"); Run(2); eq(W.worn[13]+W.worn[14],3,"handed back") end},
{"2 the add-on's own swaps are not mistaken for yours",function() TrinketHelperCharDB={rank={1,2,3,4},ranked=true}; Login()
  for i=1,4 do UseT(13,120); Run(3); UseT(14,120); Run(3); eq(TrinketDeckTop.held.shown,false,"top "..i); eq(TrinketDeckBottom.held.shown,false,"bottom "..i); Run(130) end
  worn(W.worn[13],W.worn[14],"x"); assert(W.worn[13]+W.worn[14]==3,"best two back") end},
{"3 a cast doesn't throw the swap away",function() Login()
  local real=C_Item.EquipItemByName; C_Item.EquipItemByName=function(...) if W.cast then W.tried=(W.tried or 0)+1 return end return real(...) end
  UnitCastingInfo=function(u) assert(u=="player"); return W.cast end UnitChannelInfo=function() end
  W.cast="Hearthstone"; ClickB(spot(3),"LeftButton"); Run(10); eq(TrinketDeckTop.next.shown,true,"still lined up"); eq(status().text,"Lined up. Goes on when your cast ends.","says why"); eq(W.tried,nil,"doesn't knock on the door")
  eq(status().whole,nil,"fits"); W.cast=nil; Run(1); worn(3,2,"on after the cast") end},
{"4 a broken Vanish forgets the stealth pair",function() TrinketHelperCharDB={sets={[1]={[13]=3,[14]=4},[2]={[13]=5,[14]=2}},stealthSet=1,afterSet=2}; Login()
  Combat(true); W.stealth=true; Fire("UPDATE_STEALTH"); eq(TrinketDeckTop.next.shown,true,"lined up"); W.stealth=false; Fire("UPDATE_STEALTH"); eq(TrinketDeckTop.next.shown,false,"dropped"); Run(3)
  Combat(false); Run(2); worn(5,2,"after combat pair") end},
{"4 a good Vanish and your own picks still work",function() TrinketHelperCharDB={sets={[1]={[13]=3,[14]=4}},stealthSet=1}; Login()
  Combat(true); W.stealth=true; Fire("UPDATE_STEALTH"); Combat(false); Run(1); worn(3,4,"vanish"); W.stealth=false; Fire("UPDATE_STEALTH")
  Combat(true); ClickB(spot(5),"LeftButton"); W.stealth=true; Fire("UPDATE_STEALTH"); W.stealth=false; Fire("UPDATE_STEALTH"); Combat(false); Run(1); eq(W.worn[13],5,"own pick kept") end},
{"5 a reload mid-fight keeps the line-up",function() Login(); Combat(true); ClickB(spot(3),"LeftButton"); low(spot(4))
  -- the panel is built while the game still allows it, as it does on a reload
  W.combat=false; UnitAffectingCombat=function() return W.fight end; W.fight=true; Reload(); eq(TrinketDeckTop.next.shown,true,"top still lined up"); worn(1,2,"not yet")
  W.fight=false; Fire("PLAYER_REGEN_ENABLED"); Run(1); worn(3,4,"on after the fight"); eq(TrinketHelperCharDB.kept,nil,"used up") end},
{"5 a reload keeps a held trinket; an old line-up is dropped",function() TrinketHelperCharDB={rank={1,2},ranked=true}; Login()
  ClickB(spot(5),"LeftButton"); Run(2); worn(5,1,"held"); Reload(); Run(5); worn(5,1,"still held"); UseT(13,120); Run(3); worn(2,1,"released on use")
  Run(130); W.combat=true; ClickB(spot(3),"LeftButton"); Fire("PLAYER_LOGOUT"); W.combat=false; TrinketHelperCharDB.kept.at=TrinketHelperCharDB.kept.at-3600; local kept=TrinketHelperCharDB.kept
  for i=1,#ALLFRAMES do ALLFRAMES[i].ev={}; ALLFRAMES[i].scripts={} end W.timers={}; Login(); Run(2); worn(2,1,"an hour later") end},
{"6 ready check",function() TrinketHelperCharDB={sets={[2]={[13]=3,[14]=4}}}; Login(); Run(6)
  Fire("READY_CHECK"); eq(status().text,"Ready check: your Fight trinkets aren't on.","pair"); Run(8); eq(status().text,"Ready check: your Fight trinkets aren't on.","stays readable"); Run(6); assert(not status().text:find("Ready"),"goes away")
  ClickB(TrinketDeckSet2,"LeftButton"); Run(7); local t=status().text; Fire("READY_CHECK"); eq(status().text,t,"quiet when all is well")
  C_Item.GetItemNameByID=function() return "Talisman of Ephemeral Power" end
  UseT(13,900); Run(6); Fire("READY_CHECK"); assert(status().text:find("^Ready check: Talisman of Ephemeral Power is ready in 14:5"),status().text); Run(1); eq(status().whole,nil,"fits")
  Run(20); Combat(true); Fire("READY_CHECK"); assert(not status().text:find("Ready"),"quiet in a fight") end},
{"nothing sticks out in any case above",function() Login(); Fire("READY_CHECK"); Run(1); eq(#(TrinketHelperDB.misfits or {}),0,"misfits") end},
}
local case=cases[CASE]
if not case then return nil end
case[2]()
for _,m in ipairs(TrinketHelperDB.misfits or {}) do error(case[1].." misfit "..m.key) end
return case[1]
