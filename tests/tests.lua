TIP={opened=0}
local function tipName(k) return function(self,...) TIP.opened=TIP.opened+1; TIP.last=k; return true end end
for _,k in ipairs{"SetBagItem","SetInventoryItem","SetItemByID"} do rawset(GameTooltip,k,tipName(k)) end
function Low(b) W.shift=true; ClickB(b,"LeftButton"); W.shift=false end
local n=0
local function eq(a,b,m) n=n+1; if a~=b then error(m..": got "..tostring(a).." want "..tostring(b),2) end end
local function worn(a,b,m) eq(W.worn[13],a,m.." top"); eq(W.worn[14],b,m.." bottom") end
local function spot(id) for i=1,36 do local s=_G["TrinketDeckSpot"..i]; if s.shown and s.id==id then return s end end error("no spot "..id) end
local function row(t) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel():find(t,1,true) then return b end end error("row "..t) end
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(.5)
for i=1,5 do Hover(spot(i)) end Hover(TrinketDeckTop) Hover(TrinketDeckSet1)
eq(TrinketDeckSpot6.shown,false,"only trinkets listed")
local home=TrinketDeckSpot3.id
ClickB(spot(3),"LeftButton"); Run(1); worn(3,2,"left click"); eq(W.bag[0][3],1,"old one takes same bag spot")
eq(TrinketDeckSpot3.id,home,"panel spot stable")
Low(spot(4)); Run(1); worn(3,4,"right click")
ClickB(spot(4),"LeftButton"); Run(1); worn(4,3,"trade places")
eq(TrinketDeckTop.icon.r.SetAlpha==nil or TrinketDeckTop.icon.r.SetAlpha[1]==1,true,"icon visible after landing")
-- save sets
ClickB(TrinketDeckSet1,"RightButton"); ClickB(spot(1),"LeftButton"); Low(spot(2)); Run(1); worn(1,2,"two quick picks")
ClickB(TrinketDeckSet2,"RightButton"); ClickB(TrinketDeckSet1,"LeftButton"); Run(1); worn(4,3,"set")
ClickB(TrinketDeckSet1,"RightButton"); eq(TrinketHelperCharDB.sets[1][13],4,"no overwrite without shift")
-- combat queue
Combat(true); local c=W.equipCalls; ClickB(spot(5),"LeftButton"); Low(spot(1)); Run(3); eq(W.equipCalls,c,"nothing in combat"); worn(4,3,"in combat")
eq(TrinketDeckTop.next.shown,true,"queued icon")
Combat(false); eq(W.equipCalls,c+2,"both sent same instant"); Run(1); worn(5,1,"after combat")
-- cancel
Combat(true); ClickB(spot(3),"LeftButton"); ClickB(TrinketDeckTop.next,"LeftButton"); Low(spot(3)); Low(spot(3)); Combat(false); Run(1); worn(5,1,"cancelled")
-- Vanish: stealth fires while still in combat
TrinketHelperCharDB.stealthSet=1
Combat(true); W.stealth=true; Fire("UPDATE_STEALTH"); Run(.2); worn(5,1,"vanish waits"); Combat(false); Run(1); worn(4,3,"vanish set on")
W.stealth=false; Fire("UPDATE_STEALTH")
-- own pick beats the stealth rule
Combat(true); ClickB(spot(5),"LeftButton"); W.stealth=true; Fire("UPDATE_STEALTH"); Combat(false); Run(1); worn(5,3,"manual wins"); W.stealth=false; Fire("UPDATE_STEALTH")
-- after-combat pair
TrinketHelperCharDB.afterSet=2; Combat(true); Combat(false); Run(1.5); worn(1,2,"after combat pair"); TrinketHelperCharDB.afterSet=nil
-- overlap: B from other slot + new one
ClickB(spot(2),"LeftButton"); Low(spot(5)); Run(2); worn(2,5,"overlap")
-- dead
W.dead=true; ClickB(spot(1),"LeftButton"); Run(1); eq(W.worn[13],2,"dead"); W.dead=false; Fire("PLAYER_ALIVE"); Run(1); eq(W.worn[13],1,"alive")
-- refused
W.refuse=true; ClickB(spot(3),"LeftButton"); Run(8); eq(TrinketDeckTop.next.shown,false,"gives up"); W.refuse=false
-- keep in bag 2; bag 3 empty and bag 4 is a quiver are skipped
for _=1,3 do ClickB(row("Keep spares in"),"LeftButton") end eq(TrinketHelperCharDB.bag,2,"bag choice")
Run(5); for b=0,1 do for _,id in pairs(W.bag[b]) do assert(id>50,"spare left in bag "..b) end end
ClickB(row("Keep spares in"),"LeftButton"); eq(TrinketHelperCharDB.bag,nil,"skips quiver")
TrinketHelperCharDB.bag=2; ClickB(spot(3),"LeftButton"); Run(3); eq(W.worn[13],3,"swap with bag")
-- keys
ClickB(row("Set keys"),"LeftButton"); Hover(TrinketDeckSpot2); local kc
W.shift=true
for _,f in ipairs{1} do end
KeyDown("F"); W.shift=false; Hover(TrinketDeckTop); ClickB(TrinketDeckTop,"Button4"); eq(TrinketDeckTop.attr.type1,nil,"no use while binding")
KeyDown("ESCAPE"); eq(W.binds["SHIFT-F"],"TrinketDeckSpot2","key"); eq(W.binds["BUTTON4"],"TrinketDeckTop","mouse key"); eq(TrinketDeckTop.attr.type1,"macro","use back")
-- drag reorder
local a,b=TrinketDeckSpot1.id,TrinketDeckSpot4.id; W.over=TrinketDeckSpot4; TrinketDeckSpot1.scripts.OnDragStart(TrinketDeckSpot1); TrinketDeckSpot1.scripts.OnDragStop(TrinketDeckSpot1); eq(TrinketDeckSpot1.id,b,"reorder"); eq(TrinketDeckSpot4.id,a,"reorder2")
-- everything pressed in combat must not touch protected frames
Combat(true); for _,r in ipairs(TrinketDeckOptions.rows) do ClickB(r,"LeftButton"); Hover(r) end ClickB(TrinketDeckMinimapButton,"LeftButton"); ClickB(TrinketDeckMinimapButton,"RightButton"); Run(3); Combat(false); Run(3); eq(TrinketDeckFrame.shown,false,"hides after combat"); if not TrinketHelperDB.motion then ClickB(row("Animations"),"LeftButton") end ClickB(TrinketDeckMinimapButton,"LeftButton")
TrinketHelperCharDB.bag=nil; TrinketHelperCharDB.stealthSet=nil; TrinketHelperCharDB.afterSet=nil; Run(3)
-- the demo: the whole tour, which must never touch the real trinkets or settings
do
  local function snap() local t={W.worn[13],W.worn[14]} for b=0,4 do for k=1,20 do t[#t+1]=tostring(W.bag[b] and W.bag[b][k]) end end return table.concat(t," ",3)..tostring(t[1])..","..tostring(t[2]) end
  local function ser(v) if type(v)~="table" then return tostring(v) end local k={} for a,b in pairs(v) do if not tostring(a):find("^misfits") then k[#k+1]=tostring(a).."="..ser(b) end end table.sort(k) return "{"..table.concat(k,",").."}" end
  local function names() local t={} for i=1,6 do t[i]=tostring(_G["TrinketDeckSet"..i].label.text) end return table.concat(t,",") end
  W.worn={[13]=1,[14]=2}; for b=0,4 do W.bag[b]={} end W.bag[0]={[1]=3}; Fire("BAG_UPDATE_DELAYED"); Run(1)
  TrinketHelperDB.toured=true
  local bagsWere,charWas,dbWas,calls,namesWere=snap(),ser(TrinketHelperCharDB),ser(TrinketHelperDB),W.equipCalls,names()
  local function shown() local c=0 for i=1,36 do if _G["TrinketDeckSpot"..i].shown then c=c+1 end end return c end
  local function same(m) eq(shown(),3,m.." samples gone"); eq(TrinketDeckTop.attr.type1,"macro",m.." real use back"); eq(snap(),bagsWere,m.." bags"); eq(W.equipCalls,calls,m.." nothing put on"); eq(ser(TrinketHelperCharDB),charWas,m.." lists"); eq(ser(TrinketHelperDB),dbWas,m.." settings"); eq(names(),namesWere,m.." names"); eq(TrinketDeckTour.shown,false,m.." caption gone"); eq(TrinketDeckOptions.shown or TrinketDeckRanks.shown,false,m.." windows closed") end
  local function T() return TrinketDeckTour.part end
  eq(shown(),3,"only three owned"); ClickB(row("Demo"),"LeftButton") PlayAll(); eq(shown(),8,"samples fill the panel"); eq(TrinketDeckTop.attr.type1,nil,"no real use"); row("Stop demo")
  -- the full tour, looking in on the way
  local saw={}; local steps=0; local last
  for i=1,1800 do Run(.2); if not TrinketDeckTour.shown then break end
    if TrinketDeckTour.at~=last then last=TrinketDeckTour.at; steps=steps+1 end
    saw[T()]=true
    if TrinketDeckRanks.shown and TrinketDeckRanks.rows[4].shown then saw.list=true end
    if TrinketDeckSet5.label.text=="Hyjal" then saw.hyjal=true end if TrinketDeckOptions.shown then saw.options=true end
    if TrinketDeckTop.next.shown and T()=="Swapping" then saw.waits=true end if T()=="Ranked" and (TrinketDeckTop.next.shown or TrinketDeckBottom.next.shown) then saw.nextup=true end
    if TrinketHelperDB.ground==.4 then saw.fade=true end if TrinketHelperDB.scale~=tonumber(dbWas:match("scale=([%d%.]+)")) then saw.size=true end if TrinketHelperDB.style~=STYLE then saw.theme=true end end
  for _,k in ipairs{"Swapping","Ranked","Profiles","Settings","list","hyjal","options","waits","nextup","fade","size","theme"} do eq(saw[k],true,"tour shows "..k) end
  assert(steps>=34,"every step seen "..steps); same("full tour")
  -- skipping part by part
  ClickB(row("Demo"),"LeftButton") PlayAll(); Run(2); NextPart(); eq(T(),"Ranked","skip 1"); Run(3); NextPart(); eq(T(),"Profiles","skip 2"); eq(TrinketDeckRanks.shown,false,"list closed"); Run(11); NextPart(); eq(T(),"Settings","skip 3"); Run(6); NextPart(); same("skipped"); Run(60); same("nothing left ticking")
  -- clicking everything while it runs, then a real pull in the middle of typing a name
  ClickB(row("Demo"),"LeftButton") PlayAll(); Low(TrinketDeckSpot6); ClickB(TrinketDeckTop,"LeftButton"); ClickB(TrinketDeckTop,"RightButton"); Hover(TrinketDeckSpot7); ClickB(TrinketDeckSpot7,"RightButton") TrinketDeckSpot7.described=false TrinketDeckTop.described=false
  ClickB(TrinketDeckTop.lock,"LeftButton"); ClickB(TrinketDeckSet3,"LeftButton"); Run(3); NextPart(); NextPart(); Run(23)
  Combat(true); eq(TrinketDeckTop.next.shown,false,"nothing pretend lined up"); same("real pull"); Run(3); Combat(false); Run(2); same("after the pull"); Run(45); row("Demo")
  -- the settings part, stopped while another theme is on
  ClickB(row("Demo"),"LeftButton") PlayAll(); for _=1,3 do NextPart() end Run(12); assert(TrinketHelperDB.style~=STYLE,"another theme"); ClickB(TrinketDeckTour.stop,"LeftButton"); Run(1); same("stopped")
  -- worn slots empty and no trinkets at all: samples still make it work
  W.worn={}; W.bag[0]={}; Fire("BAG_UPDATE_DELAYED"); Run(1); ClickB(row("Demo"),"LeftButton") PlayAll(); eq(shown(),8,"all samples"); Run(60); ClickB(row("Stop demo"),"LeftButton"); eq(shown(),0,"none again"); Run(40)
end
-- ranked swap: 1 best .. 5; trinkets 1-4 are usable, 5 is passive
W.worn={[13]=4,[14]=5}; for b=0,4 do W.bag[b]={} end W.bag[0]={[1]=1,[2]=2,[3]=3}
for i=1,4 do W.usable[i]=true end Fire("BAG_UPDATE_DELAYED"); Run(1)
local function has(a,b,m) local x,y=W.worn[13],W.worn[14]; n=n+1; if not((x==a and y==b) or (x==b and y==a)) then error(m..": wearing "..tostring(x)..","..tostring(y),2) end end
ClickB(TrinketDeckRanked,"LeftButton"); eq(TrinketDeckRanks.shown,true,"empty list opens window")
for id=1,5 do for _,b in ipairs(TrinketDeckRanks.adds) do if b.id==id then ClickB(b,"LeftButton") break end end end
eq(#TrinketHelperCharDB.rank,5,"ranked five"); Run(2); has(1,2,"best two on")
Run(31); local calls=W.equipCalls; Run(20); eq(W.equipCalls,calls,"no flapping")
local function slotOf(id) return W.worn[13]==id and 13 or 14 end
-- use the best one mid-fight
Combat(true); UseT(slotOf(1),120); calls=W.equipCalls; Run(10); eq(W.equipCalls,calls,"waits in combat"); eq(_G[slotOf(1)==13 and "TrinketDeckTop" or "TrinketDeckBottom"].next.shown,true,"next is lined up")
Combat(false); Run(1); has(2,3,"next best took over")
Run(70); has(2,3,"still cooling"); Run(12); has(1,2,"best one came back")
-- comes ready mid-fight, waits, then returns
Run(31); UseT(slotOf(1),120); Run(2); has(2,3,"swapped out"); Combat(true); Run(110); has(2,3,"no swap in combat"); Combat(false); Run(1); has(1,2,"back after combat")
-- both used, passive fills in when the rest are down
Run(31); UseT(13,180); UseT(14,180); Run(2); has(3,4,"two replaced"); Run(31); UseT(13,180); UseT(14,180); Run(2); has(5,1,"passive plus highest cooling")
Run(200); has(1,2,"settles on best")
-- hand pick is held until used
Run(31); ClickB(spot(5),"LeftButton"); Run(20); eq(W.worn[13],5,"hand pick held"); eq(TrinketDeckTop.tag.text,"Held","tag")
eq(TrinketDeckTop.held.shown,true,"held button"); ClickB(TrinketDeckTop.held,"LeftButton"); Run(2); has(1,2,"handed back")
Run(31); ClickB(spot(4),"LeftButton"); Run(40); eq(W.worn[13],4,"held past equip lock"); UseT(13,120); Run(2); has(1,2,"released on use")
-- one slot only
Run(200); ClickB(TrinketDeckRanks.picks[2],"LeftButton"); eq(TrinketHelperCharDB.rankSlots,13,"top only"); local keep=W.worn[14]; UseT(14,120); Run(3); eq(W.worn[14],keep,"other slot untouched"); UseT(13,120); Run(2); eq(W.worn[14],keep,"still"); eq(W.worn[13],3,"top replaced")
TrinketHelperCharDB.rankSlots="both"; Run(200)
-- keep-on time per trinket, read from its text
W.tip[1]="|cff00ff00Use: Increases attack power by 280 for 20 sec. (2 Min Cooldown)|r"; W.tip[2]="Use: Your next 3 shots hit harder. Lasts 10 sec."
Fire("PLAYER_LOGIN_X"); W.newtips=true
Run(31)
-- the text came late and was read again (G21); one step up and one down sets the same time by hand
local rows=TrinketDeckRanks.rows
for i=1,2 do ClickB(rows[i].keep,"LeftButton") ClickB(rows[i].keep,"RightButton") end
eq(TrinketHelperCharDB.keep[1],20,"keep 1"); eq(TrinketHelperCharDB.keep[2],10,"keep 2")
has(1,2,"best"); UseT(slotOf(1),120); UseT(slotOf(2),120); Run(9); has(1,2,"both kept"); Run(4); has(1,3,"10 sec one left, 20 sec one stays"); Run(9); has(3,4,"20 sec one left")
Run(200); has(1,2,"back")
-- a working low trinket isn't pulled when a better one becomes ready
TrinketHelperCharDB.keep={[1]=0,[2]=0,[3]=20}; UseT(slotOf(1),50); Run(3); has(2,3,"3 on"); Run(13); UseT(slotOf(3),120); Run(10); has(3,1,"effect protected"); Run(12); has(1,2,"then 1"); TrinketHelperCharDB.keep={[1]=0,[2]=0} Run(200)
-- everything down: highest two go on and stay
TrinketHelperCharDB.rank={1,2,3,4}
Run(31); UseT(13,300); UseT(14,300); Run(2); has(3,4,"next two"); Run(32); UseT(13,300); UseT(14,300); Run(3); has(1,2,"all down, highest on"); calls=W.equipCalls; Run(30); eq(W.equipCalls,calls,"stays put"); Run(300); TrinketHelperCharDB.rank={1,2,3,4,5}; Run(2); has(1,2,"ok")
-- lock from the list: goes to the slot, stays, even on cooldown or changed elsewhere
ClickB(rows[4].lock,"LeftButton"); Run(2); eq(W.worn[13],4,"locked to top goes on"); eq(rows[4].lock.label.text,"Top","label"); UseT(13,300); Run(20); eq(W.worn[13],4,"stays on cooldown"); eq(W.worn[14],1,"other ranked")
ClickB(rows[4].lock,"LeftButton"); Run(3); eq(W.worn[14],4,"moved to bottom"); eq(W.worn[13],1,"top ranked")
for s0,i in pairs(W.bag[0]) do if i==5 then W.bag[0][s0]=W.worn[14]; W.worn[14]=5 break end end Fire("PLAYER_EQUIPMENT_CHANGED"); Run(3); eq(W.worn[14],4,"put back")
TrinketHelperCharDB.ranked=false; Low(spot(3)); Run(2); eq(W.worn[14],4,"locked with ranked off"); TrinketHelperCharDB.ranked=true
ClickB(rows[4].lock,"LeftButton"); eq(TrinketHelperCharDB.lock[14],nil,"unlocked"); Run(3); has(1,2,"ranked again"); Run(300)
-- blocked swaps keep trying
W.refuse=true; UseT(slotOf(1),300); Run(30); has(1,2,"blocked"); W.refuse=false; Run(10); has(2,3,"kept trying"); Run(300)
-- reorder, drag, remove
ClickB(TrinketDeckRanks.rows[5].up,"LeftButton"); eq(TrinketHelperCharDB.rank[4],5,"up"); W.over=TrinketDeckRanks.rows[1]; TrinketDeckRanks.rows[4].scripts.OnDragStop(TrinketDeckRanks.rows[4]); eq(TrinketHelperCharDB.rank[1],5,"drag to first"); Run(2); has(5,1,"new order worn")
ClickB(TrinketDeckRanks.rows[1].remove,"LeftButton"); Run(2); has(1,2,"removed"); for _,b in ipairs(TrinketDeckRanks.picks) do Hover(b) end Hover(TrinketDeckRanks.power) Hover(TrinketDeckRanks.close) Hover(TrinketDeckRanked)
-- stealth pair pauses ranking
TrinketHelperCharDB.sets[1]={[13]=4,[14]=5}; TrinketHelperCharDB.stealthSet=1; W.stealth=true; Fire("UPDATE_STEALTH"); Run(5); worn(4,5,"stealth pair"); W.stealth=false; Fire("UPDATE_STEALTH"); Run(3); has(1,2,"ranked resumes"); TrinketHelperCharDB.stealthSet=nil
-- lock
Run(200); local ls=slotOf(1); local lb=ls==13 and TrinketDeckTop or TrinketDeckBottom; local os=ls==13 and 14 or 13
ClickB(lb.lock,"LeftButton"); eq(lb.gripped,true,"lock tag"); UseT(ls,120); Run(5); eq(W.worn[ls],1,"locked stays though used")
UseT(os,120); Run(3); eq(W.worn[ls],1,"locked still"); eq(W.worn[os],3,"other slot still ranked")
if ls==13 then ClickB(spot(5),"LeftButton") else Low(spot(5)) end; Run(2); eq(W.worn[ls],1,"stray click blocked")
if ls==13 then Low(spot(1)) else ClickB(spot(1),"LeftButton") end; Run(2); eq(W.worn[ls],1,"can't trade away")
ClickB(TrinketDeckSet1,"LeftButton"); Run(2); eq(W.worn[ls],1,"pair leaves locked slot"); eq(W.worn[os],TrinketHelperCharDB.sets[1][os],"pair fills other")
hb=os==13 and TrinketDeckTop or TrinketDeckBottom; ClickB(hb.held,"LeftButton")
Combat(true); ClickB(lb.lock,"LeftButton"); Run(1); eq(lb.next.shown,true,"unlock in combat lines up"); ClickB(lb.lock,"LeftButton"); eq(lb.next.shown,false,"relock cancels"); Combat(false); Run(2); eq(W.worn[ls],1,"locked after fight")
Fire("PLAYER_LEAVING"); ClickB(lb.lock,"LeftButton"); Hover(lb.lock); Run(3); assert(W.worn[ls]~=1,"unlocked swaps"); Run(200); has(1,2,"after lock")
-- hidden panel still works; works in combat without touching protected frames
Run(200); ClickB(TrinketDeckMinimapButton,"LeftButton"); UseT(slotOf(1),120); Run(2); has(2,3,"hidden"); ClickB(TrinketDeckMinimapButton,"LeftButton"); Run(120)
Combat(true); for _=1,2 do ClickB(TrinketDeckRanked,"LeftButton"); ClickB(TrinketDeckRanked,"RightButton"); ClickB(TrinketDeckRanks.power,"LeftButton") ClickB(TrinketDeckRanks.power,"LeftButton") end Run(1); Combat(false); Run(2)
if TrinketHelperCharDB.ranked then ClickB(TrinketDeckRanked,"LeftButton") end calls=W.equipCalls; UseT(13,120); Run(5); eq(W.equipCalls,calls,"off means off")
W.cd={} W.usable={}
-- reading effect times (fresh ids)
W.tip[21]=W.tip[1]; W.tip[22]=W.tip[2]; W.tip[23]="Use: Absorbs damage for 1 min. (5 Min Cooldown)"; W.tip[24]="Equip: Increases hit for 30 sec."; TrinketHelperCharDB.rank={21,22,23,24}
for i=21,24 do W.bag[0][i]=i end Fire("BAG_UPDATE_DELAYED"); Run(1); if not TrinketDeckRanks.shown then ClickB(TrinketDeckRanked,"RightButton") end Run(1)
eq(rows[1].keep.label.text,"20s","read for"); eq(rows[2].keep.label.text,"10s","read lasts"); eq(rows[3].keep.label.text,"60s","read min"); eq(rows[4].keep.label.text,"0s","equip text ignored")
for i=1,4 do for _,k in ipairs{"keep","lock","up","down","remove"} do Hover(rows[i][k]) end end
TrinketHelperCharDB.rank={}
-- 13, then 40 trinkets
W.size[0]=60
for _,want in ipairs{13,40} do
  W.worn={[13]=1,[14]=2}; for b=0,4 do W.bag[b]={} end
  for id=3,want do W.bag[0][id]=id end
  Fire("BAG_UPDATE_DELAYED"); Run(1)
  local shown=0; for i=1,36 do if _G["TrinketDeckSpot"..i].shown then shown=shown+1 end end
  eq(shown,math.min(want,36),"spots shown for "..want)
  if want==13 then ClickB(TrinketDeckSpot13,"LeftButton"); local id=TrinketDeckSpot13.id; Run(1); eq(W.worn[13],id,"13th swaps") end
end
-- animations off: icons all visible, nothing in flight
ClickB(row("Animations"),"LeftButton"); eq(TrinketHelperDB.motion,false,"motion off"); ClickB(spot(9),"LeftButton"); Run(1); eq(W.worn[13],9,"swap still works"); eq(TrinketDeckTop.icon.r.SetAlpha[1],1,"icon shown"); eq(TrinketDeckTop.next.shown,false,"nothing lined up")
ClickB(row("Animations"),"LeftButton")
-- descriptions: never on hover, only on right-click, and a right-click never swaps
TIP.opened=0
local open={} for i=1,36 do local b=_G["TrinketDeckSpot"..i]; if b.shown then Hover(b); open[#open+1]=b end end Hover(TrinketDeckTop) Hover(TrinketDeckBottom)
if not TrinketDeckRanks.shown then ClickB(TrinketDeckRanked,"RightButton") end
for _,b in ipairs(TrinketDeckRanks.adds) do if b.shown then Hover(b); open[#open+1]=b end end
eq(TIP.opened,0,"hover never opens a description")
local t1,t2=W.worn[13],W.worn[14]; open[#open+1]=TrinketDeckTop; open[#open+1]=TrinketDeckBottom
local ranked=#TrinketHelperCharDB.rank
for i,b in ipairs(open) do ClickB(b,"RightButton"); eq(TIP.opened,i,"right-click opens one") end Run(1)
eq(W.worn[13],t1,"right-click swaps nothing (top)"); eq(W.worn[14],t2,"right-click swaps nothing (bottom)"); eq(#TrinketHelperCharDB.rank,ranked,"right-click adds nothing")
local n0=TIP.opened; ClickB(open[1],"RightButton"); eq(TIP.opened,n0,"second right-click closes it"); eq(open[1].described,false,"closed")
-- dragging a spare onto a worn trinket
local sp=spot(7); W.over=TrinketDeckBottom; sp.scripts.OnDragStart(sp); sp.scripts.OnDragStop(sp); W.over=nil; Run(1); eq(W.worn[14],7,"dropped on the bottom slot")
-- a key that uses Shift still means the top slot
W.shift=true; ClickB(spot(8),"TopSlot"); W.shift=false; Run(1); eq(W.worn[13],8,"shifted key goes to the top"); eq(W.worn[14],7,"bottom left alone")
-- the small picture cancels
Combat(true); ClickB(spot(9),"LeftButton"); ClickB(TrinketDeckTop.next,"LeftButton"); Combat(false); Run(1); eq(W.worn[13],8,"small picture cancels")
-- window close buttons and switches
if not TrinketDeckRanks.shown then ClickB(TrinketDeckRanked,"RightButton") end eq(TrinketDeckRanks.shown,true,"ranks open"); ClickB(TrinketDeckRanks.close,"LeftButton"); eq(TrinketDeckRanks.shown,false,"ranks X")
if not TrinketDeckOptions.shown then ClickB(TrinketDeckFrame.gear,"LeftButton") end
local sr=row("Sounds"); local was=TrinketHelperDB.sound; ClickB(sr,"LeftButton"); Run(.5); eq(TrinketHelperDB.sound,not was,"sound toggles"); eq(sr.switch.on,not was,"switch follows"); eq(sr.switch.at,was and 0 or 1,"knob arrived")
ClickB(row("Set keys"),"LeftButton"); eq(row("Done").back.r.SetVertexColor~=nil,true,"key mode"); ClickB(TrinketDeckOptions.close,"LeftButton"); eq(TrinketDeckOptions.shown,false,"settings X"); eq(TrinketDeckTop.attr.type1,"macro","key mode ended")
-- switching styles, live and from combat
if not TrinketDeckOptions.shown then ClickB(TrinketDeckFrame.gear,"LeftButton") end
for i,k in ipairs{"float","rogue","strike","float"} do
  local b=_G["TrinketDeckStyle"..((i-1)%3+1)]; Hover(b); ClickB(b,"LeftButton"); eq(TrinketHelperDB.style,k,"style"); Run(.5)
  ClickB(spot(10),"LeftButton"); Run(1); eq(W.worn[13],10,"swap in "..k); ClickB(spot(11),"LeftButton"); Run(1); eq(TrinketDeckTop.icon.r.SetAlpha[1],1,"icon back in "..k)
end
Combat(true); ClickB(TrinketDeckStyle2,"LeftButton"); Run(1); eq(TrinketDeckTop.w,78,"waits in combat"); Low(spot(9)); Run(1); Combat(false); Run(1); eq(TrinketDeckTop.w,70,"style on after combat"); eq(W.worn[14],9,"queued swap kept")
-- swap and restyle in the same breath
ClickB(spot(3),"LeftButton"); ClickB(TrinketDeckStyle3,"LeftButton"); Run(.15); ClickB(TrinketDeckStyle1,"LeftButton"); Run(1); eq(TrinketDeckTop.icon.r.SetAlpha[1],1,"never left invisible")
-- no trinkets at all
W.worn={}; for b=0,4 do W.bag[b]={} end Fire("BAG_UPDATE_DELAYED"); Run(1); ClickB(TrinketDeckSet3,"RightButton"); ClickB(TrinketDeckSet1,"LeftButton"); Run(1)
print("passed "..n.." checks")

-- background: steps down and back, only the main panel goes all the way, No panel is left alone
do local b=row("Background"); TrinketHelperDB.ground=1 ClickB(TrinketDeckStyle2,"LeftButton") Run(.5)
  local case=TrinketDeckTop.parent.bar.parent
  local function grounds(f) local o={} for i=1,#ALLFRAMES do local t=ALLFRAMES[i] if t.parent==f and (t.tex or ""):find("d_panel") then o[#o+1]=t end end return o end
  local g=grounds(case)[1]; assert(g,"rogue ground"); eq(g.r.SetAlpha[1],1,"solid"); ClickB(b.slide.less,"LeftButton"); eq(b.value.text,"95%","one step"); eq(g.r.SetAlpha[1],.95,"fades"); ClickB(b.slide.more,"LeftButton"); eq(b.value.text,"100%","back"); ClickB(b.slide.more,"LeftButton"); eq(b.value.text,"100%","stops at the end")
  local cursor=GetCursorPosition; local sl=b.slide; local function at(k) GetCursorPosition=function() return (sl:GetLeft()+6+52*k)*sl:GetEffectiveScale(),0 end end
  at(.5) sl.scripts.OnMouseDown(sl); eq(g.r.SetAlpha[1],.5,"half, while you drag"); at(-3) sl.scripts.OnUpdate(sl,.1); eq(b.value.text,"0%","all the way down"); sl.scripts.OnMouseUp(sl); eq(sl.scripts.OnUpdate,nil,"let go"); eq(TrinketHelperDB.ground,0,"kept")
  local z=row("Size"); sl=z.slide; local was=TrinketHelperDB.scale; at(1) sl.scripts.OnMouseDown(sl); eq(z.value.text,"150%","shows the size"); eq(TrinketHelperDB.scale,was,"waits until you let go"); sl.scripts.OnMouseUp(sl); eq(TrinketHelperDB.scale,1.5,"then resizes"); TrinketHelperDB.scale=was+.05; ClickB(sl.less,"LeftButton"); assert(math.abs(TrinketHelperDB.scale-was)<.001,"back"); TrinketHelperDB.scale=was; GetCursorPosition=cursor
  eq(g.r.SetAlpha[1],0,"clear"); eq(grounds(TrinketDeckOptions)[1].r.SetAlpha[1],.6,"window stays readable")
  Run(6) ClickB(TrinketDeckStyle3,"LeftButton") Run(.5); eq(TrinketDeckFrame.bar.r.SetAlpha[1],0,"strike bar"); eq(TrinketDeckFrame.slabs[1].r.SetAlpha[1],0,"strike slab")
  ClickB(TrinketDeckStyle1,"LeftButton") Run(.5); eq(b.value.text,"None","no panel"); eq(b.slide.shown,false,"no slider"); eq(b.slide.more.shown,false,"no buttons"); eq(TrinketHelperDB.ground,0,"no panel changes nothing"); eq(grounds(case)[1],nil,"no panel has none")
  TrinketHelperDB.ground=1 for i,k in ipairs{"float","rogue","strike"} do if k==STYLE then ClickB(_G["TrinketDeckStyle"..i],"LeftButton") end end Run(.5) end
