-- Game 21, COMPASS. One check per run, picked by CASE, each in a fresh game; returns its name, or nil when there are no more.
time=time or os.time
local function eq(a,b,m) if a~=b then error(m..": got "..tostring(a).." want "..tostring(b),2) end end
local function has(t,w,m) if not t:find(w,1,true) then error(m..": '"..t.."' lacks '"..w.."'",2) end end
IsControlKeyDown=function() return W.ctrl end
local BOX,KeyDown; local lines={}
local cf=CreateFrame
CreateFrame=function(kind,...) local o=cf(kind,...)
  if kind=="EditBox" then BOX=o; rawset(o,"SetFocus",function(s) s.focus=true end)
    rawset(o,"ClearFocus",function(s) if s.focus then s.focus=false if s.scripts.OnEditFocusLost then s.scripts.OnEditFocusLost(s) end end end) end
  local ss=o.SetScript; rawset(o,"SetScript",function(s,k,f) if k=="OnKeyDown" then KeyDown=function(key) assert(s.shown,"not choosing keys"); f(s,key) end end ss(s,k,f) end) return o end
rawset(GameTooltip,"SetText",function(_,t) lines={t} end) rawset(GameTooltip,"AddLine",function(_,t) lines[#lines+1]=t end)
local function tip() return table.concat(lines,"\n") end
local function L(b) ClickB(b,"LeftButton") end local function R(b) ClickB(b,"RightButton") end
local function low(b) W.shift=true L(b) W.shift=false end
local function spot(id) for i=1,36 do local s=_G["TrinketDeckSpot"..i]; if s.shown and s.id==id then return s end end error("no spot "..id,2) end
local function row(t) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel():find(t,1,true) then return b end end error("row "..t) end
local function status() for i=1,#ALLFRAMES do if ALLFRAMES[i].lines==2 and ALLFRAMES[i].parent.parent~=TrinketDeckMini then return ALLFRAMES[i].text end end end
local function worn(a,b,m) eq(W.worn[13],a,m..", top") eq(W.worn[14],b,m..", bottom") end
local function game(list,a,b,char) W.worn={[13]=a,[14]=b} W.bag={[0]={},[1]={},[2]={},[3]={},[4]={}} W.size[0]=30 for i,id in ipairs(list) do W.bag[0][i]=id end
  TrinketHelperDB={style=STYLE} TrinketHelperCharDB=char; assert(loadstring(ADDON))(); Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(1) end
local function step(n) for _=1,2000 do if TrinketDeckTour.at==n then return end Run(.2) end error("no step "..n) end
local many={3,4,5,6,7,8,9,10,11,12,13}

local cases={
{"the demo gives held trinkets back",function() game({3,4,5},1,2,{rank={1,2},ranked=true}); L(spot(5)) Run(2) worn(5,1,"held")
  L(row("Demo")) PlayAll() Run(3) L(row("Stop demo")) Run(3) worn(5,1,"still held after the demo") eq(TrinketDeckTop.held.shown,true,"marked") end},
{"hiding the panel stops the demo",function() game({3,4,5},1,2,{rank={1,2,3},ranked=true}); L(row("Demo")) PlayAll() Run(3) L(TrinketDeckMinimapButton) Run(.5)
  eq(TrinketDeckTour.shown,false,"no caption left behind") UseT(13,120) Run(5) eq(W.worn[13],3,"ranked works again") end},
{"the rename box lets go",function() game({3},1,2); L(TrinketDeckSet3.pen) BOX:SetText("PvP") W.over=BOX Fire("GLOBAL_MOUSE_DOWN") eq(BOX.shown,true,"a click in the box") W.over=nil Fire("GLOBAL_MOUSE_DOWN")
  eq(BOX.shown,false,"closed") eq(BOX.focus,false,"keyboard free") eq(TrinketDeckSet3.label.text,"PvP","kept") end},
{"a click elsewhere leaves the demo's typing alone",function() game({3},1,2); L(row("Demo")) PlayAll() step(21) Run(1.6) Fire("GLOBAL_MOUSE_DOWN") Run(2.4) eq(TrinketDeckSet5.label.text,"Hyjal","typed out") end},
{"a lock calls off the move to the other slot",function() game({3},1,2); local n,pick=0,PickupInventoryItem PickupInventoryItem=function(s) n=n+1 pick(s) end
  Combat(true) low(spot(1)) L(TrinketDeckTop.lock) eq(TrinketDeckBottom.next.shown,false,"called off") Combat(false) Run(3) worn(1,2,"stayed") eq(n,0,"never moved") end},
{"a drag drops what was picked up",function() game({3,4,5},1,2); local s=spot(4) s.scripts.OnDragStart(s) W.bag[0][1]=nil Fire("BAG_UPDATE_DELAYED") Run(.1) W.over=TrinketDeckTop s.scripts.OnDragStop(s) W.over=nil Run(1) eq(W.worn[13],4,"dropped") end},
{"Set order: key can be cleared",function() game({3},1,2); L(TrinketDeckFrame.gear) L(row("Set keys")) Hover(TrinketDeckOrder) KeyDown("F") R(TrinketDeckOrder) eq(TrinketDeckRanks.shown,false,"no window") KeyDown("ESCAPE") eq(W.binds.F,nil,"cleared")
  L(TrinketDeckOrder) eq(TrinketDeckRanks.shown,true,"still opens") end},
{"a removed sixth profile frees its key",function() game({3},1,2); L(TrinketDeckSet6) BOX:SetText("Naxx") BOX.scripts.OnEnterPressed(BOX) L(row("Set keys")) Hover(TrinketDeckSet6) KeyDown("F") Hover(TrinketDeckSet1) KeyDown("G") KeyDown("ESCAPE") eq(W.binds.F,"TrinketDeckSet6","set")
  L(TrinketDeckSet6.pen) BOX:SetText("") BOX.scripts.OnEnterPressed(BOX) eq(W.binds.F,nil,"free") eq(W.binds.G,"TrinketDeckSet1","others stay") end},
{"locked profile says so",function() game({3,4},1,2,{sets={[1]={[13]=3,[14]=4}}}); L(TrinketDeckTop.lock) L(TrinketDeckSet1) Run(2) worn(1,4,"half on") L(TrinketDeckSet1) has(status(),"top slot is locked","says why")
  L(TrinketDeckTop.lock) L(TrinketDeckSet1) Run(2) worn(3,4,"on") end},
{"nothing to go back to",function() game({3},1,nil,{sets={[1]={[13]=1,[14]=3}}}); L(TrinketDeckSet1) Run(2) worn(1,3,"on") Hover(TrinketDeckSet1) eq(tip():find("put back",1,true),nil,"no empty promise") L(TrinketDeckSet1) has(status(),"already on","true") end},
{"a locked trinket can't be cancelled",function() game({3},1,2,{rank={3}}); L(TrinketDeckOrder) Combat(true) L(TrinketDeckRanks.rows[1].lock) Run(.6) eq(TrinketDeckTop.next.shown,true,"lined up") Hover(TrinketDeckTop.next) has(tip(),"Locked in this slot","help")
  L(TrinketDeckTop.next) has(status(),"locked","says so") L(TrinketDeckTop.lock) Run(1) eq(TrinketDeckTop.next.shown,false,"the padlock frees it") end},
{"demo profile step wears something",function() game(many,1,2,{sets={[4]={[13]=1,[14]=3}},names={[6]="Naxx"}}); L(row("Demo")) PlayAll() step(19) Run(8.6) eq(TrinketDeckTop.icon.tex,1007,"on") step(20) Run(8.6) eq(TrinketDeckTop.icon.tex,1001,"and back") end},
{"demo shows Add profile, and your sixth returns",function() game(many,1,2,{names={[6]="Naxx"},sets={[6]={[13]=3}}}); L(row("Demo")) PlayAll() step(23) eq(TrinketDeckSet6.label.text,"Add profile","demo") L(row("Stop demo")) eq(TrinketDeckSet6.label.text,"Naxx","back") eq(TrinketHelperCharDB.sets[6][13],3,"trinkets too") end},
{"the hand stays on its row",function() game(many,1,2); local P for i=1,#ALLFRAMES do if ALLFRAMES[i].ring then P=ALLFRAMES[i] end end
  L(row("Demo")) PlayAll() for i=1,#ALLFRAMES do if ALLFRAMES[i].ring and ALLFRAMES[i].art and ALLFRAMES[i].strata=="TOOLTIP" then P=ALLFRAMES[i] end end
  for n,name in pairs{[31]="Size",[32]="Background"} do step(n) Run(2.5) local x,y=row(name):GetCenter() assert(math.abs(P.x-x)<2 and math.abs(P.y-y)<2,name.." missed by "..math.abs(P.y-y)) if n==32 then break end end end},
{"twin preview",function() game({1,3},1,2); W.shift=true Hover(spot(1)) Run(.3) eq(TrinketDeckBottom.aim.shown,true,"bottom") eq(TrinketDeckTop.aim.shown,false,"top stays") L(spot(1)) W.shift=false Run(2) worn(1,1,"both on") end},
{"twins gather",function() game({3},1,2,{bag=1}); W.bag[1][4]=3 Run(.1) UseT(13,1) W.bag[0][5]=4 Fire("BAG_UPDATE_DELAYED") L(spot(4)) Run(9) for s,id in pairs(W.bag[0]) do error("left in the backpack: "..id) end end},
{"description after adding",function() game({3,4},1,2); L(TrinketDeckOrder) local b=TrinketDeckRanks.adds[1] R(b) L(b) local n=0 rawset(GameTooltip,"SetInventoryItem",function() n=n+1 end) rawset(GameTooltip,"SetBagItem",function() n=n+1 end) R(b) eq(n,1,"opens") end},
{"Esc takes a new profile back",function() game({3},1,2); L(TrinketDeckSet6) BOX.scripts.OnEscapePressed(BOX) eq(TrinketDeckSet6.label.text,"Add profile","gone") eq(TrinketHelperCharDB.sets[6],nil,"trinkets") L(TrinketDeckSet6) BOX.scripts.OnEnterPressed(BOX) L(TrinketDeckSet6.pen) BOX.scripts.OnEscapePressed(BOX) eq(TrinketDeckSet6.label.text,"Profile 6","a real one stays") end},
{"the demo works while dead",function() game({3},1,2); W.dead=true L(row("Demo")) PlayAll() step(2) Run(8.6) eq(TrinketDeckTop.icon.tex,1003,"swapped") end},
{"a pick while dead",function() game({3},1,2); W.dead=true L(spot(3)) has(status(),"alive again","says why") Run(7) has(status(),"alive again","keeps saying") W.dead=false Fire("PLAYER_ALIVE") Run(1) worn(3,2,"on") end},
{"a lined-up spare's help says a click cancels",function() game({3,4},1,2); Combat(true) Hover(spot(3)) L(spot(3)) has(tip(),"cancel","after a click") Hover(spot(4)) Hover(spot(3)) has(tip(),"Lined up for the top slot","top") L(spot(3)) eq(TrinketDeckTop.next.shown,false,"and it does") low(spot(4)) Hover(spot(4)) has(tip(),"Lined up for the bottom slot","bottom") has(tip(),"Shift-click: cancel","how")
  low(spot(4)) eq(TrinketDeckBottom.next.shown,false,"called off") L(TrinketDeckTop.lock) L(spot(4)) Hover(spot(4)) has(tip(),"  Click: cancel","one slot locked") L(spot(4)) eq(TrinketDeckBottom.next.shown,false,"a plain click does it") end},
{"help keeps up with what is worn",function() game({3,4},1,2); Hover(spot(3)) L(spot(3)) Run(2) worn(3,2,"on") has(tip(),"On now, top slot","spare") eq(tip():find("Lined up",1,true),nil,"not waiting any more")
  Hover(TrinketDeckTop) has(tip(),"Trinket3","worn") L(TrinketDeckSet1) W.shift=true Hover(TrinketDeckSet1) R(TrinketDeckSet1) W.shift=false has(tip(),"Trinket3","saved profile") end},
{"help stays shut while renaming, dragging or reading a description",function() game({3,4},1,2); local shown=false rawset(GameTooltip,"Show",function() shown=true end) rawset(GameTooltip,"Hide",function() shown=false end)
  W.ctrl=true Hover(TrinketDeckSet1) R(TrinketDeckSet1) W.ctrl=false eq(shown,false,"hidden") Fire("BAG_UPDATE_DELAYED") eq(shown,false,"renaming") BOX.scripts.OnEscapePressed(BOX)
  local s=spot(3) Hover(s) s.scripts.OnDragStart(s) eq(shown,false,"lifted") Fire("BAG_UPDATE_DELAYED") eq(shown,false,"dragging") s.scripts.OnDragStop(s) Hover(s) lines={} R(s) Fire("BAG_UPDATE_DELAYED") eq(tip(),"","description stays") end},
{"help on the ranked list, padlocks and Set keys keeps up",function() game({3,4},1,2,{rank={1,2,3}}); L(TrinketDeckOrder) local r=TrinketDeckRanks.rows[1]
  Hover(r.keep) has(tip(),"0 sec (from its description)","keep") L(r.keep) has(tip(),"5 sec (set by you)","keep after a click") Hover(r.lock) has(tip(),"Not locked","lock") L(r.lock) has(tip(),"Locked in the top slot","lock after a click")
  Hover(TrinketDeckRanks.power) has(tip(),"Off","power") L(TrinketDeckRanks.power) has(tip(),"swap: On","power after a click") Hover(TrinketDeckBottom.lock) has(tip(),"Unlocked","padlock") L(TrinketDeckBottom.lock) has(tip(),"Click: unlock","padlock after a click")
  local shown=true rawset(GameTooltip,"Hide",function() shown=false end) local x=TrinketDeckRanks.rows[3] Hover(x.remove) rawset(GameTooltip,"Show",function() shown=true end) L(x.remove) eq(shown,false,"no help for a row that is gone")
  L(TrinketDeckFrame.gear) local b=row("Set keys") Hover(b) L(b) eq(lines[1],"Done","Set keys") L(b) eq(lines[1],"Set keys","and back") end},
{"clicking a trinket already in that slot says so",function() game({3},1,2); Hover(spot(1)) has(tip(),"Shift-click: bottom slot","help") eq(tip():find("Click: top slot",1,true),nil,"no empty promise") L(spot(1)) has(status(),"already on (top)","top") low(spot(2)) has(status(),"already on (bottom)","bottom")
  L(TrinketDeckTop.lock) L(spot(2)) has(status(),"already on (bottom)","other slot locked") Combat(true) L(TrinketDeckTop.lock) L(spot(3)) L(spot(1)) has(status(),"cancelled","still calls off a swap") end},
{"Set keys brings a hidden panel back",function() game({3},1,2); L(TrinketDeckMinimapButton) eq(TrinketDeckFrame.shown,false,"hidden") R(TrinketDeckMinimapButton) L(row("Set keys")) eq(TrinketDeckFrame.shown,true,"something to point at") Hover(TrinketDeckSet1) KeyDown("F") KeyDown("ESCAPE") eq(W.binds.F,"TrinketDeckSet1","set")
  L(TrinketDeckMinimapButton) R(TrinketDeckMinimapButton) Combat(true) L(row("Set keys")) has(status(),"can't be changed in combat","in a fight") Combat(false) eq(TrinketDeckFrame.shown,false,"stays as it was") end},
{"going back in a fight says so",function() game({3,4},1,2,{sets={[2]={[13]=3,[14]=4}}}); L(TrinketDeckSet2) Run(2) worn(3,4,"on") Combat(true) L(TrinketDeckSet2) has(status(),"What you wore before goes back","going back") eq(status():find("Fight:",1,true),nil,"not Fight again") Combat(false) Run(2) worn(1,2,"back") end},
{"going back with Ranked on says who chooses",function() game({3,4,5},1,2,{ranked=true,rank={5,1,2},sets={[2]={[13]=3,[14]=4}}}); Run(2) L(TrinketDeckSet2) Run(2) worn(3,4,"on") Hover(TrinketDeckSet2) has(tip(),"let ranked swap choose","help") L(TrinketDeckSet2) has(status(),"Ranked swap is choosing","status") Run(3) assert(W.worn[13]==5 or W.worn[14]==5,"ranked chose") end},
{"Keep on with an effect over two minutes",function() W.tip[3]="Use: Increases defense for 10 min. (1 Hour Cooldown)" game({3},1,2,{rank={3}}); L(TrinketDeckOrder) local b=TrinketDeckRanks.rows[1].keep eq(b.label.text,"600s","read") L(b) eq(b.label.text,"600s","adding never takes off") R(b) eq(b.label.text,"595s","takes off 5") L(b) eq(b.label.text,"600s","and adds 5") end},
{"Size in a fight says it waits",function() game({3},1,2); L(TrinketDeckFrame.gear) Combat(true) L(row("Size").slide.more) has(status(),"when combat ends","says so") Combat(false) eq(TrinketHelperDB.scale,1.05,"kept") Run(7) L(row("Size").slide.more) eq(status():find("new size",1,true),nil,"not said when it's instant") end},
{"a rule for an empty profile says so",function() game({3},1,2,{sets={[2]={[13]=3}}}); L(TrinketDeckFrame.gear) for _,name in ipairs{"When I stealth, wear","After combat, wear"} do L(row(name)) has(status(),"Opener has nothing saved",name) L(row(name)) eq(status():find("Fight has no",1,true),nil,"a saved one is fine") end end},
{"nothing left to add to the ranked list",function() game({},1,2); L(TrinketDeckOrder) has(TrinketDeckRanks.addTitle.text,"Click your best","two to add") L(TrinketDeckRanks.adds[1]) has(TrinketDeckRanks.addTitle.text,"Click to add","one left") L(TrinketDeckRanks.adds[1]) has(TrinketDeckRanks.addTitle.text,"on the list","all in") end},
{"no trinkets at all",function() game({},nil,nil); L(TrinketDeckOrder) has(TrinketDeckRanks.addTitle.text,"no trinkets","says so") end},
{"both of two the same can be locked",function() game({3},1,1); L(TrinketDeckTop.lock) L(TrinketDeckBottom.lock) eq(TrinketHelperCharDB.lock[13],1,"top stays") eq(TrinketHelperCharDB.lock[14],1,"bottom too") L(TrinketDeckBottom.lock) eq(TrinketHelperCharDB.lock[14],nil,"bottom off") eq(TrinketHelperCharDB.lock[13],1,"top still on")
  L(TrinketDeckBottom.lock) W.worn[14]=2 Fire("PLAYER_EQUIPMENT_CHANGED") local n,pick=0,PickupInventoryItem PickupInventoryItem=function(s) n=n+1 pick(s) end Run(8) worn(1,2,"one sold: the other stays put") eq(n,0,"and nothing trades places forever") end},
{"stealth begun during the demo counts",function() game({3,4},1,2,{sets={[1]={[13]=3,[14]=4}},stealthSet=1}); L(row("Demo")) PlayAll() Run(3) W.stealth=true Fire("UPDATE_STEALTH") Run(1) worn(1,2,"not during the demo") L(row("Stop demo")) Run(2) worn(3,4,"the stealth profile") end},
{"already in stealth before the demo: nothing new",function() game({3,4},1,2,{sets={[1]={[13]=3,[14]=4}},stealthSet=1}); W.stealth=true Fire("UPDATE_STEALTH") Run(2) worn(3,4,"on") L(spot(1)) Run(2) worn(1,4,"own pick") L(row("Demo")) PlayAll() Run(3) L(row("Stop demo")) Run(2) worn(1,4,"own pick stays") end},
{"the demo's Size and Background steps always show a change",function() game(many,1,2); TrinketHelperDB.scale=1.5 TrinketHelperDB.ground=.4 L(row("Demo")) PlayAll() step(31) Run(2) eq(math.floor(TrinketHelperDB.scale*10+.5),14,"size moves") step(32) Run(2) eq(TrinketHelperDB.scale,1.5,"back") eq(TrinketHelperDB.ground,0,"background moves") step(33) Run(2) eq(TrinketHelperDB.ground,.4,"back")
  TrinketHelperDB.ground=.4 L(row("Stop demo")) TrinketHelperDB.ground=0 L(row("Demo")) PlayAll() step(32) Run(2) eq(TrinketHelperDB.ground,1,"from clear to solid") L(row("Stop demo")) eq(TrinketHelperDB.ground,0,"yours again") eq(TrinketHelperDB.scale,1.5,"size too") end},
{"the demo doesn't stop spares moving to their bag",function() game({3,4},1,2); L(TrinketDeckFrame.gear) L(row("Keep spares in")) L(row("Keep spares in")) eq(TrinketHelperCharDB.bag,1,"bag 1") L(row("Demo")) PlayAll() Run(4) for s,id in pairs(W.bag[1]) do error("moved during the demo") end L(row("Stop demo")) Run(4) for s,id in pairs(W.bag[0]) do error("left behind: "..id) end end},
{"clicking away without a new name isn't a rename",function() game({3},1,2); L(TrinketDeckSet3.pen) Fire("GLOBAL_MOUSE_DOWN") eq(status():find("Renamed",1,true),nil,"no claim") eq(TrinketHelperCharDB.names[3],nil,"nothing saved") eq(TrinketDeckSet3.label.shown,true,"label back") L(TrinketDeckSet3.pen) BOX:SetText("PvP") Fire("GLOBAL_MOUSE_DOWN") has(status(),"Renamed to PvP","a real one") end},
{"the demo's Background step is true without a panel",function() game(many,1,2); L(row("Demo")) PlayAll() step(32) local words=TrinketDeckTour.words.text if STYLE=="float" then has(words,"has none","No panel") else has(words,"down to clear","others") end end},
{"Sounds: the help is complete",function() game({3},1,2); W.sounds=0 PlaySound=function() W.sounds=W.sounds+1 end L(TrinketDeckFrame.gear) L(row("Lock panel")) assert(W.sounds>0,"settings click too") Hover(row("Sounds")) has(tip(),"button","says so") end},
{"only Enter on an empty name removes a profile",function() game({3},1,2,{names={[2]="Boss",[6]="Naxx"},sets={[6]={[13]=3}}}); L(TrinketDeckSet6.pen) BOX:SetText("") Combat(true) Combat(false) eq(TrinketDeckSet6.label.text,"Naxx","attacked while typing") eq(TrinketHelperCharDB.sets[6][13],3,"trinkets kept") L(TrinketDeckSet2.pen) BOX:SetText(" ") Fire("GLOBAL_MOUSE_DOWN") eq(TrinketDeckSet2.label.text,"Boss","clicked away")
  L(TrinketDeckSet6.pen) BOX:SetText("") L(TrinketDeckSet2.pen) eq(TrinketDeckSet6.label.text,"Naxx","another pencil") BOX.scripts.OnEscapePressed(BOX) L(TrinketDeckSet6.pen) BOX:SetText("") BOX.scripts.OnEnterPressed(BOX) eq(TrinketDeckSet6.label.text,"Add profile","Enter removes") 
  L(TrinketDeckSet6) BOX:SetText("") Combat(true) Combat(false) eq(TrinketDeckSet6.label.text,"Profile 6","a new one stays too") end},
{"taking a key from another button says so",function() game({3},1,2); L(TrinketDeckFrame.gear) L(row("Set keys")) Hover(TrinketDeckSet1) KeyDown("F") eq(status(),"F set.","new") Hover(TrinketDeckSet2) KeyDown("F") has(status(),"Opener","from a profile") KeyDown("F") eq(status(),"F set.","same again") Hover(spot(3)) KeyDown("F") has(status(),"Fight","to a spare") Hover(TrinketDeckTop) KeyDown("F") has(status(),"Trinket3","from a spare")
  Hover(TrinketDeckRanked) KeyDown("F") has(status(),"top slot","from a slot") KeyDown("ESCAPE") eq(W.binds.F,"TrinketDeckRanked","moved") end},
{"two the same: the demo shows each trinket once",function() game({3,4,5,6,7,8,9},1,1); L(row("Demo")) PlayAll() Run(1) local seen={} for i=1,36 do local s=_G["TrinketDeckSpot"..i] if s.shown then assert(not seen[s.id],"twice in the row: "..s.id) seen[s.id]=true end end L(row("Stop demo")) Run(1) worn(1,1,"yours again") end},
{"no picture of a swap that isn't coming",function() game(many,1,2); L(row("Demo")) PlayAll() step(5) Run(8.6) eq(TrinketDeckTop.next.shown,true,"lined up in the demo") L(TrinketDeckFrame.gear) L(STYLE=="mage" and TrinketDeckStyle1 or TrinketDeckStyle10) L(row("Stop demo")) Run(2) eq(TrinketDeckTop.next.shown,false,"gone") eq(TrinketDeckTop.lit.shown,false,"no outline") end},
{"the demo's caption keeps off the window beside it",function() for i,x in ipairs{0,600} do TrinketDeckTour=nil
  W.time=W.time+20 game(many,1,2) TrinketHelperDB.pos={x=x,y=300} TrinketHelperDB.style=STYLE W.pos=1 L(TrinketDeckFrame.gear) L(row("Size").slide.more) L(row("Demo")) PlayAll()
  for _,n in ipairs{8,28} do step(n) Run(1) local w=n==8 and TrinketDeckRanks or TrinketDeckOptions eq(w.shown,true,"open") local a,_,b=Rect(TrinketDeckTour) local c,_,d=Rect(w) assert(a+b<=c or c+d<=a,"step "..n.." at "..x..": overlaps by "..math.min(a+b-c,c+d-a)) end if i==1 then L(row("Stop demo")) end end end},
}
local case=cases[CASE]
if not case then return nil end
local good,why=pcall(case[2]) if not good then error(case[1].." | "..why,0) end
for _,m in ipairs(TrinketHelperDB.misfits or {}) do error(case[1].." misfit "..m.key) end
return case[1]
