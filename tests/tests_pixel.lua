-- Team Pixel: one block per change. Runs in a fresh game, in every style.
local n=0
local function eq(a,b,m) n=n+1; if a~=b then error("PIXEL "..m..": got "..tostring(a).." want "..tostring(b),2) end end
local function ok(v,m) n=n+1; if not v then error("PIXEL "..m,2) end end
local function spot(id) for i=1,36 do local s=_G["TrinketDeckSpot"..i]; if s.shown and s.id==id then return s end end error("no spot "..id) end
local function Leave(o) for _,f in ipairs(o.hooks.OnLeave or {}) do f(o) end if o.scripts.OnLeave then o.scripts.OnLeave(o) end end
local function alpha(o) return o.r.SetAlpha and o.r.SetAlpha[1] or 1 end
local top,bot=TrinketDeckTop,TrinketDeckBottom
W.tip[1]="Use: Increases attack power by 280 for 20 sec. (2 Min Cooldown)"
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(1); top,bot=TrinketDeckTop,TrinketDeckBottom
-- 1: the fuse
eq(top.fuse.shown,false,"1 no fuse at rest"); Combat(true); UseT(13,120); Run(.3)
eq(top.fuse.shown,true,"1 fuse lit"); eq(top.fuseText.text,"20","1 seconds"); eq(top.cooldown.r.SetHideCountdownNumbers[1],true,"1 one number at a time"); eq(top.wipe.shown,false,"1 bright while it works")
local side=STYLE=="strike" and "w" or "h"; local was=top.fuse[side]; Run(10); ok(top.fuse[side]<was*.7,"1 burns down"); eq(top.fuseText.text,"10","1 ten left"); eq(bot.fuse.shown,false,"1 other slot dark")
Run(10); eq(top.fuse.shown,false,"1 out"); eq(top.fuseText.shown,false,"1 number gone"); eq(top.cooldown.r.SetHideCountdownNumbers[1],false,"1 cooldown number back"); if STYLE=="rogue" or STYLE=="strike" then eq(top.wipe.shown,true,"1 cooldown shows now") elseif STYLE~="float" then eq(top.veil.shown,true,"1 dimmed now") end
Combat(false); UseT(14,120); Run(1); eq(bot.fuse.shown,false,"1 no effect time, no fuse")
ClickB(spot(3),"LeftButton"); Run(1); eq(top.fuse.shown,false,"1 not on the wrong trinket"); W.cd={}; Fire("BAG_UPDATE_COOLDOWN"); Run(1)
-- 2: dragging; now worn 3,2
local d; for i=1,#ALLFRAMES do if ALLFRAMES[i].aim and ALLFRAMES[i].line then d=ALLFRAMES[i] end end
local mx,my=400,300; GetCursorPosition=function() return mx,my end
local s4=spot(4); s4.scripts.OnDragStart(s4); Run(.2); eq(d.shown,true,"2 picture follows"); eq(d.icon.tex,1004,"2 right picture")
ok(d.pic.pts[1][4]==400 and d.pic.pts[1][5]==300,"2 at the mouse"); mx=420; Run(.1); eq(d.pic.pts[1][4],420,"2 keeps up"); eq(d.aim.shown,false,"2 no target yet")
W.over=bot; Run(.1); eq(d.aim.shown,true,"2 target lit"); eq(d.aim.pts[1][2],bot,"2 on the bottom slot"); s4.scripts.OnDragStop(s4); eq(d.shown,false,"2 let go"); W.over=nil; Run(1); eq(W.worn[14],4,"2 swap done"); eq(alpha(s4),1,"2 tile back")
s4=spot(5); s4.scripts.OnDragStart(s4); Run(.2); s4.scripts.OnDragStop(s4); Run(.05); eq(d.shown,true,"2 missed: glides home"); Run(.5); eq(d.shown,false,"2 home"); eq(W.worn[13],3,"2 nothing swapped")
s4.scripts.OnDragStart(s4); Run(.1); ClickB(TrinketDeckMinimapButton,"LeftButton"); s4.scripts.OnDragStop(s4); Run(.3); eq(d.shown,false,"2 hiding the panel ends it"); ClickB(TrinketDeckMinimapButton,"LeftButton"); Run(.2)
-- 3: the preview in the merged add-on is Compass's; the padlock shake is Pixel's
Combat(true); Combat(false); ClickB(top.lock,"LeftButton"); Run(.6); s4=spot(5); s4.scripts.OnDragStart(s4); W.over=top; Run(.05); ok(top.lock.art.pts[1][2]~=0,"3 padlock shakes"); eq(top.aim.shown,false,"3 locked: no preview"); W.over=nil; Run(.5); ok(math.abs(top.lock.art.pts[1][2])<1e-6,"3 and settles"); s4.scripts.OnDragStop(s4); Run(.5); ClickB(top.lock,"LeftButton"); Run(.5)
-- 4: ranked rows glide
TrinketHelperCharDB.rank={1,2,5}; ClickB(TrinketDeckRanked,"RightButton"); Run(1); local rows=TrinketDeckRanks.rows
local function y(i) return rows[i].pts[1][3]+72+(i-1)*26 end
eq(y(3),0,"4 still when opened"); ClickB(rows[3].up,"LeftButton"); Run(.05); ok(y(2)<-2,"4 up comes from below"); ok(y(3)>2,"4 the other from above"); ok(alpha(rows[2].flash)>.2,"4 mover lit"); eq(rows[3].flash,nil,"4 other not"); Run(1); ok(math.abs(y(2))<1e-6 and math.abs(y(3))<1e-6,"4 in place"); eq(alpha(rows[2].flash),0,"4 light out")
ClickB(rows[1].remove,"LeftButton"); Run(.05); ok(y(1)<-2,"4 rest move up"); Run(1); ok(math.abs(y(1))<1e-6,"4 settled"); ClickB(TrinketDeckRanks.close,"LeftButton"); TrinketHelperCharDB.rank={2,5,1}; ClickB(TrinketDeckRanked,"RightButton"); Run(.05); eq(y(1),0,"4 reopened without moving"); 
rows[1].scripts.OnDragStart(rows[1]); W.over=rows[3]; Run(.1); eq(d.line.shown,true,"2 line on a row"); eq(d.line.pts[1][3],"BOTTOMLEFT","2 lands below"); rows[1].scripts.OnDragStop(rows[1]); W.over=nil; eq(TrinketHelperCharDB.rank[3],2,"2 row moved"); eq(d.shown,false,"2 row let go"); Run(1)
ClickB(TrinketDeckRanks.close,"LeftButton"); TrinketHelperCharDB.rank={}
-- 5: trading places crosses over; the lined-up picture grows in; the cog turns by the clock
local function flying() for i=1,#ALLFRAMES do local f=ALLFRAMES[i]; if f.shade and f.icon and f.lit and f.shown and f.pts[1] and (f.pts[1][2]==top or f.pts[1][2]==bot) and f~=d then return f end end end
ClickB(spot(W.worn[14]),"LeftButton"); local f; for _=1,20 do Run(.05); f=flying(); if f or (STYLE~="float" and STYLE~="strike") then break end end
if STYLE=="float" or STYLE=="strike" then ok(f,"5 crossing"); ok(f.h>=T_H,"5 full size all the way") end Run(1); eq(alpha(top.icon),1,"5 top visible"); eq(alpha(bot.icon),1,"5 bottom visible")
Combat(true); ClickB(spot(5),"LeftButton"); Run(.05); if STYLE~="strike" then ok(top.next.scale<.95,"5 grows in, got "..top.next.scale) end Run(1); ClickB(top.next,"LeftButton"); Combat(false); Run(.5)
Hover(TrinketDeckFrame.gear); TrinketDeckFrame.gear.angle=0; Run(1); ok(math.abs(TrinketDeckFrame.gear.angle+3)<.31,"5 cog speed "..TrinketDeckFrame.gear.angle); Leave(TrinketDeckFrame.gear)
-- 6: saving a pair
local function toButton() local c=0 for i=1,#ALLFRAMES do local f=ALLFRAMES[i]; if f.shade and f.shown and f.pts[1] and f.pts[1][2]==TrinketDeckSet3 then c=c+1 end end return c end
ClickB(TrinketDeckSet3,"RightButton"); Run(.05); eq(toButton(),2,"6 both fly in"); Run(1); eq(toButton(),0,"6 arrived"); eq(TrinketHelperCharDB.sets[3][13],W.worn[13],"6 saved")
-- everything with animations off
TrinketHelperDB.motion=false; TrinketHelperCharDB.sets[3]=nil; ClickB(TrinketDeckSet3,"RightButton"); eq(toButton(),0,"off: no flight"); Hover(spot(5)); Run(.1); eq(top.aim.shown,true,"off: preview still there"); Leave(spot(5)); s4=spot(5); s4.scripts.OnDragStart(s4); Run(.1); eq(d.shown,true,"off: drag still shown"); s4.scripts.OnDragStop(s4); eq(d.shown,false,"off: just goes")
W.cd={}; ClickB(spot(1),"LeftButton"); Run(1); UseT(13,120); Run(.3); eq(top.fuse.shown,true,"off: fuse still burns"); TrinketHelperDB.motion=true
-- three trinkets, then none, then each style in turn
W.bag={[0]={},[1]={},[2]={},[3]={},[4]={}}; W.worn={}; Fire("BAG_UPDATE_DELAYED"); Run(1); Hover(TrinketDeckSet2); Run(.2); eq(top.fuse.shown,false,"empty slot: no fuse"); Leave(TrinketDeckSet2)
for i=1,12 do ClickB(_G["TrinketDeckStyle"..i],"LeftButton"); Run(.5) end
print("pixel "..n.." checks")
