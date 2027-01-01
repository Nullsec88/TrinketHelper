
-- The playable demo. Each case is a fresh game: returns its name, or nil after the last.
local function eq(a,b,m) assert(a==b,m..": got "..tostring(a).." want "..tostring(b)) end
local function L(b) ClickB(b,"LeftButton") end
local tour=function() return TrinketDeckTour end
local function row(n) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel()==n then return b end end end
local function step(n) for _=1,2500 do if tour().at==n and tour().shown then return end Run(.1) end error("no step "..n) end
local function login(own) W.worn={[13]=1,[14]=2} for b=0,4 do W.bag[b]={} end for i,id in ipairs(own or {3,4,5}) do W.bag[0][i]=id end W.usable={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true}
  TrinketHelperDB={style=STYLE} Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(2) end
local function start() L(TrinketDeckHelp) L(TrinketDeckCard.play) end
local function title() return tour().title.text end
local function snap() return ser(W.bag)..ser(W.worn)..W.equipCalls end
function ser(v) if type(v)~='table' then return tostring(v) end local k={} for a,b in pairs(v) do k[#k+1]=tostring(a)..'='..ser(b) end table.sort(k) return '{'..table.concat(k,',')..'}' end
local cases={
{"the question mark glows until used, opens the menu, and stops the demo",function() login(); Run(.5) eq(TrinketDeckFrame.help.halo.shown,true,"glows")
  L(TrinketDeckHelp) eq(TrinketDeckCard.shown,true,"menu") eq(TrinketHelperDB.toured,true,"noted") Run(.5) eq(TrinketDeckFrame.help.halo.shown,false,"calm")
  L(TrinketDeckHelp) eq(TrinketDeckCard.shown,false,"stopped") Run(1) eq(TrinketDeckTop.icon.tex,1001,"own trinkets") end},
{"nothing starts until you choose, and Not now leaves",function() login(); local was=snap() L(TrinketDeckHelp) Run(60) eq(TrinketDeckCard.shown,true,"waits") L(TrinketDeckCard.stop) eq(TrinketDeckCard.shown,false,"gone") Run(2) eq(snap(),was,"untouched") end},
{"played by you from start to end",function() login(); local was,char=snap(),ser(TrinketHelperCharDB) start() local spot=function(i) return _G["TrinketDeckSpot"..i] end
  step(2) eq(title(),"Your turn","asks") Run(1) L(spot(3)) Run(.3) eq(title(),"Nice!","praise") eq(TrinketDeckTop.icon.tex,1003,"on") step(3) W.shift=true L(spot(4)) W.shift=false Run(.3) eq(title(),"Nice!","shift")
  step(4) eq(tour().boss.shown,true,"boss") Run(1) assert(tour().boss.hp<1,"drains") step(5) L(spot(5)) Run(.3) eq(TrinketDeckTop.next.shown,true,"waits") step(6) Run(3) eq(tour().boss.left.text,"Down","boss down") eq(TrinketDeckTop.icon.tex,1005,"went on")
  step(7) eq(tour().boss.shown,false,"boss gone") L(TrinketDeckOrder) for i=1,4 do step(7+i) L(TrinketDeckRanks.adds[1]) end step(16) L(TrinketDeckRanks.power) Run(.4) eq(title(),"Nice!","ranked")
  step(17) Run(1) local hp=tour().boss.hp L(TrinketDeckTop.icon.tex==1001 and TrinketDeckTop or TrinketDeckBottom) Run(.6) assert(tour().boss.hp<hp-.2,"a hit: "..hp.." to "..tour().boss.hp)
  step(19) L(TrinketDeckSet4) Run(.4) eq(title(),"Nice!","profile") step(20) L(TrinketDeckSet4) Run(.4) eq(title(),"Nice!","back") step(24) L(TrinketDeckFrame.gear) Run(.4) eq(TrinketDeckOptions.shown,true,"settings")
  for _=1,900 do if TrinketDeckCard.shown then break end Run(.2) end eq(TrinketDeckCard.title.text,"You're ready","the end") eq(TrinketDeckTour.shown,false,"caption gone") eq(snap(),was,"bags") eq(ser(TrinketHelperCharDB),char,"lists")
  L(TrinketDeckCard.rows[1]) Run(.5) eq(TrinketDeckRanks.shown,true,"set my order") eq(TrinketDeckCard.shown,false,"card gone") end},
{"one part, then back to the menu, in any order",function() login(); L(TrinketDeckHelp) for _,n in ipairs{3,1,2,4} do L(TrinketDeckCard.rows[n]) eq(tour().shown,true,"part "..n) for _=1,900 do if TrinketDeckCard.shown then break end Run(.2) end
    if n~=4 then eq(TrinketDeckCard.play.shown,true,"menu after "..n) eq(TrinketDeckCard.rows[n].note.text,"Played","ticked "..n) end end eq(TrinketDeckCard.title.text,"You're ready","all four played") end},
{"Next does the step and goes on",function() login(); start() for n=1,36 do eq(tour().at,n,"step") if n==12 then eq(TrinketDeckRanks.rows[4].shown,true,"four ranked") end L(tour().next) if n%5==0 then Run(.3) end end
  eq(TrinketDeckCard.title.text,"You're ready","end") Run(60) eq(TrinketHelperDB.style,STYLE,"theme back") eq(TrinketDeckTour.shown,false,"nothing ticking") end},
{"Parts in the middle puts size, background, theme and names back",function() login(); start() for _=1,31 do L(tour().next) end Run(1.2) L(tour().parts) eq(TrinketHelperDB.scale,1,"size") eq(TrinketHelperDB.style,STYLE,"theme") eq(TrinketHelperDB.ground,1,"background") eq(TrinketDeckSet5.label.text,"Raid","name") Run(30) eq(TrinketDeckCard.shown,true,"menu stays") L(TrinketDeckCard.stop) end},
{"a real fight closes the menu and the last card",function() login(); L(TrinketDeckHelp) Combat(true) eq(TrinketDeckCard.shown,false,"menu") L(TrinketDeckHelp) eq(TrinketDeckCard.shown,false,"not in a fight") Combat(false) Run(2) start() for _=1,36 do L(tour().next) end eq(TrinketDeckCard.shown,true,"end card") Combat(true) eq(TrinketDeckCard.shown,false,"closed") Combat(false) end},
{"with animations off it still works",function() login(); TrinketHelperDB.motion=false start() for _=1,2500 do Run(.2) if TrinketDeckCard.shown then break end end eq(TrinketDeckCard.title.text,"You're ready","the end") eq(TrinketHelperDB.motion,false,"still off") end},
{"no trinkets of your own",function() login({}); W.worn={} Fire("BAG_UPDATE_DELAYED") Run(1) start() for _=1,2500 do Run(.2) if TrinketDeckCard.shown then break end end eq(TrinketDeckCard.title.text,"You're ready","the end") L(TrinketDeckCard.rows[3]) Run(.3) eq(row("Done")~=nil,true,"choosing keys") end},
{"folds to the two worn trinkets, in a fight too, and keeps working",function() login(); local F=TrinketDeckFrame L(TrinketDeckFold) eq(TrinketDeckMini.shown,true,"small") eq(F.gear.shown,false,"gear") eq(F.help.shown,false,"question mark") eq(TrinketDeckSet1.shown,false,"profiles") eq(TrinketDeckSpot1.parent.shown,false,"spares") eq(TrinketDeckRanked.shown and TrinketDeckOrder.shown and TrinketDeckTop.shown and TrinketDeckTop.lock.shown,true,"the rest stays")
  TrinketHelperCharDB.sets[1]={[13]=3,[14]=4} L(TrinketDeckSet1) Run(1) eq(W.worn[13],3,"a profile key still swaps") has=TrinketDeckMini.words.text assert(has and has~="","says what happened") Run(8) eq(TrinketDeckMini.words.text,"","then is quiet")
  Combat(true) L(TrinketDeckFold) eq(F.gear.shown,true,"unfolds in a fight") L(TrinketDeckFold) eq(TrinketDeckMini.shown,true,"folds in a fight") Combat(false) Run(1)
  L(TrinketHelperCharDB and TrinketDeckMinimapButton) end},
{"the demo unfolds the panel and folds it back",function() login(); L(TrinketDeckFold) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel()=="Demo" then L(b) break end end eq(TrinketDeckMini.shown,false,"open") PlayAll() Run(2) L(tour().stop) eq(TrinketDeckMini.shown,true,"small again") eq(TrinketHelperDB.mini,true,"saved") L(row("Set keys")) eq(TrinketDeckMini.shown,false,"keys need the buttons") end},
{"every empty spot drags, and trinkets don't",function() login(); local F=TrinketDeckFrame local moved=0 F.StartMoving=function() moved=moved+1 end local n=0
  for _,f in ipairs{F.gear,F.help,F.grab,TrinketDeckRanked,TrinketDeckOrder,TrinketDeckSet1,TrinketDeckSet6,TrinketDeckMini,TrinketDeckFold} do n=n+1 f.scripts.OnDragStart(f) eq(moved,n,"moves") f.scripts.OnDragStop(f) end
  local open=0 for i=1,#ALLFRAMES do local f=ALLFRAMES[i] if f.parent==F and f.kind=="Frame" and f.scripts.OnDragStart then open=open+1 end end eq(open,3,"surface, title and small panel") eq(TrinketDeckTop.scripts.OnDragStart,nil,"worn trinket")
  TrinketHelperDB.locked=true F.help.scripts.OnDragStart(F.help) eq(moved,n,"locked") TrinketHelperDB.locked=false Combat(true) F.help.scripts.OnDragStart(F.help) eq(moved,n,"not in a fight") Combat(false) end},
{"the title, question mark and gear keep clear of the trinkets and of each other",function() login(); local F=TrinketDeckFrame local function clear(a,b,gap,m) local x,y,w,h=Rect(a) local u,v,p,q=Rect(b) assert(x+w+gap<=u or u+p+gap<=x or y+h+gap<=v or v+q+gap<=y,m) end
  for _,fight in ipairs{false,true} do Combat(fight) Run(1) for _,n in ipairs{F.title,F.help,F.gear} do for _,t in ipairs{TrinketDeckTop,TrinketDeckBottom} do clear(n,t,7,"too close") end end clear(F.title,F.help,5,"title on the question mark") clear(F.title,F.gear,5,"title on the gear")
    local x,_,w=Rect(F.title) local u,_,p=Rect(F) assert(math.abs(x+w/2-u-p/2)<1,"centred") end Combat(false) end},
}
local c=cases[CASE]; if not c then return nil end c[2](); return c[1]
