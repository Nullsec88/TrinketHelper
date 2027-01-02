
-- The playable demo. Each case is a fresh game: returns its name, or nil after the last.
local function eq(a,b,m) assert(a==b,m..": got "..tostring(a).." want "..tostring(b)) end
local function L(b) ClickB(b,"LeftButton") end
local tour=function() return TrinketDeckTour end
local function row(n) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel():find(n,1,true) then return b end end end
local function step(n) for _=1,2500 do if tour().at==n and tour().shown then return end Run(.1) end error("no step "..n) end
local function login(own) W.worn={[13]=1,[14]=2} for b=0,4 do W.bag[b]={} end for i,id in ipairs(own or {3,4,5}) do W.bag[0][i]=id end W.usable={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true}
  TrinketHelperDB={style=STYLE} Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(2) end
local function start() L(TrinketDeckHelp) end
local function title() return tour().title.text end
local function snap() return ser(W.bag)..ser(W.worn)..W.equipCalls end
function ser(v) if type(v)~='table' then return tostring(v) end local k={} for a,b in pairs(v) do k[#k+1]=tostring(a)..'='..ser(b) end table.sort(k) return '{'..table.concat(k,',')..'}' end
local cases={
{"the question mark glows until used, starts the demo at once, and stops it",function() login(); Run(.5) eq(TrinketDeckFrame.help.halo.shown,true,"glows")
  L(TrinketDeckHelp) eq(tour().shown,true,"started") eq(tour().at,1,"first step") eq(TrinketDeckCard.shown,false,"no menu") eq(TrinketHelperDB.toured,true,"noted") Run(.5) eq(TrinketDeckFrame.help.halo.shown,false,"calm")
  L(TrinketDeckHelp) eq(tour().shown,false,"stopped") Run(1) eq(TrinketDeckTop.icon.tex,1001,"own trinkets") end},
{"quick to the point: the profile within ten seconds, all of it within two minutes",function() login(); start() local t=W.time step(3) assert(W.time-t<12,"profiles after "..W.time-t) step(7) assert(W.time-t<40,"mounting after "..W.time-t) step(11) assert(W.time-t<65,"ranked after "..W.time-t) for _=1,900 do if TrinketDeckCard.shown then break end Run(.2) end assert(W.time-t<125,"all in "..W.time-t) end},
{"the Parts menu waits, and Not now leaves",function() login(); local was=snap() start() L(tour().parts) Run(60) eq(TrinketDeckCard.shown,true,"waits") L(TrinketDeckCard.stop) eq(TrinketDeckCard.shown,false,"gone") Run(2) eq(snap(),was,"untouched") end},
{"played by you from start to end",function() login(); local was,char=snap(),ser(TrinketHelperCharDB) start() local function two() return TrinketDeckTop.icon.tex..","..TrinketDeckBottom.icon.tex end
  local function glow() for _,o in ipairs(ALLFRAMES) do if o.rings and o.plate then local p=o.pts[1] return p and p[2] end end end
  step(2) eq(title(),"Your turn","asks") Run(1) L(TrinketDeckSpot3) Run(.3) eq(title(),"Nice!","praise") eq(TrinketDeckTop.icon.tex,1003,"on")
  step(3) Run(1) local a=glow() assert(a and a.id,"points at a spare "..tostring(a and (a.name or a.kind))) local ida=a.id L(a) step(4) Run(1) local b=glow() local idb=b.id W.shift=true L(b) W.shift=false step(5) local pair=two() Run(.5)
  L(TrinketDeckSet6) step(6) Run(20) for _,o in ipairs(ALLFRAMES) do if o.kind=="EditBox" and o.shown then BOX=o end end eq(TrinketDeckSet6.label.text,"Riding","named")
  step(7) local before=two() L(TrinketDeckFrame.gear) step(8) Run(.5) eq(row("When I mount").value.text,"Off","not set yet") L(row("When I mount")) eq(row("When I mount").value.text,"Riding","one click") Run(.3) eq(title(),"Nice!","set")
  step(9) Run(2) eq(tour().road.shown,true,"the ride") eq(two(),pair,"riding pair on") step(10) Run(2) eq(two(),before,"the two from before")
  step(11) eq(tour().road.shown,false,"ride gone") L(TrinketDeckOrder) for i=1,3 do step(11+i) L(TrinketDeckRanks.adds[1]) end step(15) L(TrinketDeckRanks.power) Run(.4) eq(title(),"Nice!","ranked")
  step(18) Run(1) local hp=tour().boss.hp L(TrinketDeckTop.icon.tex==1001 and TrinketDeckTop or TrinketDeckBottom) Run(.6) assert(tour().boss.hp<hp-.2,"a hit")
  step(19) Run(4) step(20) Run(2.5) eq(two(),pair,"riding, with Ranked on") step(21) Run(3) assert(two():find("1002") and (two():find("1001") or two():find("1003")),"Ranked took over again: "..two())
  for _=1,900 do if TrinketDeckCard.shown then break end Run(.2) end eq(TrinketDeckCard.title.text,"You're ready","the end") eq(TrinketDeckTour.shown,false,"caption gone") eq(snap(),was,"bags") eq(ser(TrinketHelperCharDB),char,"lists")
  L(TrinketDeckCard.rows[1]) Run(.5) eq(TrinketDeckRanks.shown,true,"set my order") eq(TrinketDeckCard.shown,false,"card gone") end},
{"Esc while naming: the demo goes on with one just like it",function() login(); start() step(5) L(TrinketDeckSet6) step(6) Run(.5) for _,o in ipairs(ALLFRAMES) do if o.kind=="EditBox" and o.shown then o.scripts.OnEscapePressed(o) end end step(9) Run(2) eq(TrinketDeckSet6.label.text,"Riding","made") assert(TrinketDeckTop.icon.tex~=1001,"on") end},
{"your own name for it is used in the words",function() login(); start() step(5) L(TrinketDeckSet6) step(6) Run(.5) for _,o in ipairs(ALLFRAMES) do if o.kind=="EditBox" and o.shown then o:SetText("Saddle") o.scripts.OnEnterPressed(o) end end step(8) assert(tour().words.text:find("Saddle"),tour().words.text) step(20) assert(tour().words.text:find("Saddle"),"later too") end},
{"one part, then back to the menu, in any order",function() login(); start() L(tour().parts) for _,n in ipairs{3,1,2,4} do L(TrinketDeckCard.rows[n]) eq(tour().shown,true,"part "..n) for _=1,900 do if TrinketDeckCard.shown then break end Run(.2) end
    if n~=4 then eq(TrinketDeckCard.play.shown,true,"menu after "..n) eq(TrinketDeckCard.rows[n].note.text,"Played","ticked "..n) end end eq(TrinketDeckCard.title.text,"You're ready","all four played") end},
{"Next does the step and goes on",function() login(); start() for n=1,21 do eq(tour().at,n,"step") if n==15 then eq(TrinketDeckRanks.rows[3].shown,true,"three ranked") end L(tour().next) if n%5==0 then Run(.3) end end
  eq(TrinketDeckCard.title.text,"You're ready","end") Run(60) eq(TrinketHelperDB.style,STYLE,"theme back") eq(TrinketDeckTour.shown,false,"nothing ticking") end},
{"Parts in the middle puts size, background, theme and names back",function() login(); start() for _=1,7 do L(tour().next) end Run(1.2) L(row("Size").slide.more) L(STYLE=="mage" and TrinketDeckStyle1 or TrinketDeckStyle10) Run(.3) L(tour().parts) eq(TrinketHelperDB.scale,1,"size") eq(TrinketHelperDB.style,STYLE,"theme") eq(TrinketHelperDB.ground,1,"background") eq(TrinketDeckSet6.label.text,"Add profile","name") Run(30) eq(TrinketDeckCard.shown,true,"menu stays") L(TrinketDeckCard.stop) end},
{"a real fight closes the menu and the last card",function() login(); start() L(tour().parts) Combat(true) eq(TrinketDeckCard.shown,false,"menu") L(TrinketDeckHelp) eq(tour().shown,false,"not in a fight") Combat(false) Run(2) start() for _=1,21 do L(tour().next) end eq(TrinketDeckCard.shown,true,"end card") Combat(true) eq(TrinketDeckCard.shown,false,"closed") Combat(false) end},
{"on a real mount during the demo: yours is sorted out afterwards",function() login(); TrinketHelperCharDB.sets[4]={[13]=3,[14]=4} TrinketHelperCharDB.mountSet=4 Run(4) start() Run(2) W.mounted=true Run(3) eq(W.worn[13],1,"not during the demo") L(tour().stop) Run(3) eq(W.worn[13],3,"on afterwards") W.mounted=false Run(3) eq(W.worn[13],1,"and back") end},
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
