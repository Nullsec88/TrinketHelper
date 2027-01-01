-- The living themes: swap, use, fold, hide, switch off and change theme, in every one of them.
local n=0
local function ok(v,m) n=n+1; if not v then error("LIVE "..m,2) end end
local function alpha(o) return o.r.SetAlpha and o.r.SetAlpha[1] or 1 end
for i=3,9 do W.bag[0][i+2]=i end W.size[0]=40
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(1)
local M,S=TrinketHelperThemes,TrinketHelperThemes.state
local top,bot=TrinketDeckTop,TrinketDeckBottom
local function spot(id) for i=1,36 do local s=_G["TrinketDeckSpot"..i]; if s.shown and s.id==id then return s end end error("no spot "..id) end
local function painted() local c=0; for _,f in ipairs(ALLFRAMES) do if f.zOn then c=c+1; assert(f.shown,"hidden but counted") end end return c end
local function style(i) ClickB(_G["TrinketDeckStyle"..i],"LeftButton"); Run(.3) end
local function rest(m) ok(alpha(top.icon)==1 and alpha(bot.icon)==1,m..": a trinket is left invisible"); ok(alpha(top.rim)==1 and alpha(top.base)==1,m..": its edge is left invisible"); ok(top.icon.shown,m..": icon") end
ok(#M.rows==20,"twenty of them"); for _,t in ipairs(M.rows) do ok(M.themes[t[4]] and M.about[t[1]],t[1].." is whole") end
local LETTER={warrior="w",paladin="p",hunter="h",razor="d",priest="i",shaman="s",mage="m",warlock="l",druid="u",float="float",rogue="rogue",strike="strike"}
for i=1,32 do
  local key=_G["TrinketDeckStyle"..i].style; local t=M.themes[LETTER[key] or M.rows[i-12][4]]; ok(t,key.." has its moves")
  style(i); ok(TrinketHelperDB.style==key,"picked "..key); ok(painted()>0 or not t.live,key.." paints something")
  local a=W.worn[13]==3 and 4 or 3; ClickB(spot(a),"LeftButton"); local moved
  for _=1,70 do Run(.05); if S.p[1]<1 then moved=true end end
  ok(moved,key.." plays the change"); ok(W.worn[13]==a,key.." still swaps"); rest(key)
  W.cd={}; Fire("BAG_UPDATE_COOLDOWN"); Run(.2); UseT(13,32); Run(.1); ok(S.u[1]<1,key.." plays the use "..W.worn[13].." "..W.time.." used "..S.used[1].." u "..S.u[1]); Run(3); ok(S.u[1]==1,key.." ends it"); rest(key)
  -- folded, and folded halfway through a change
  ClickB(TrinketDeckFold,"LeftButton"); Run(.3); ok(S.y1==136,key.." knows it's folded"); a=W.worn[14]==5 and 6 or 5; W.cd={}; TrinketHelperDB.mini=true
  ClickB(TrinketDeckFold,"LeftButton"); W.shift=true; ClickB(spot(a),"LeftButton"); W.shift=false; Run(.5); ClickB(TrinketDeckFold,"LeftButton"); Run(3); rest(key.." folded"); ClickB(TrinketDeckFold,"LeftButton"); Run(.2)
  -- a second change cuts the first one short
  a=W.worn[13]==7 and 8 or 7; ClickB(spot(a),"LeftButton"); Run(.5); ClickB(spot(a==7 and 8 or 7),"LeftButton"); Run(4); rest(key.." twice")
  -- off: one still picture, and no work after that
  TrinketHelperDB.motion=false; Run(.3); local was=painted(); ok(was>0 or not t.live,key.." still shows when it's off"); ok(S.p[1]==1 and S.u[1]==1,key.." rests"); ClickB(spot(W.worn[13]==7 and 8 or 7),"LeftButton"); Run(1); rest(key.." off"); TrinketHelperDB.motion=true
  TrinketHelperDB.ground=0; Run(1); rest(key.." clear"); TrinketHelperDB.ground=1
  -- changing theme halfway through
  ClickB(spot(W.worn[13]==3 and 4 or 3),"LeftButton"); Run(.6); style(3); Run(2.5); ok(i==3 or painted()==0,key.." leaves nothing behind, "..painted()); rest(key.." left early"); Run(24)
end
-- folded away, the spare trinkets draw nothing: not when their cooldown ends, and not what had already begun
local function onspots() local c=0 for _,f in ipairs(ALLFRAMES) do if (f.kind=="Texture" or f.kind=="Line") and f.shown then for _,p in ipairs(f.from and {f.from} or f.pts) do local r=p[2] while type(r)=="table" do if tostring(rawget(r,"name")):find("TrinketDeckSpot") and f.parent~=r and (f.zOn or f.parent==TrinketDeckFrame or f.parent.spare) then c=c+1 break end r=r.parent end end end end return c end
for i=1,32 do style(i); Run(.5); local s=TrinketDeckSpot1
  for k=1,6 do local b=_G["TrinketDeckSpot"..k]; if b.id then W.cd[b.id]={W.time-40,40.6} end end Fire("BAG_UPDATE_COOLDOWN"); Run(.9); ok(onspots()>0,i..": ready shows on the spares while you can see them"); ClickB(TrinketDeckFold,"LeftButton"); Run(.1); ok(onspots()==0,i..": still drawing on hidden trinkets, "..onspots())
  for k=1,6 do local b=_G["TrinketDeckSpot"..k]; if b.id then W.cd[b.id]={W.time-40,40.6} end end Fire("BAG_UPDATE_COOLDOWN"); for _=1,30 do Run(.05); ok(onspots()==0,i..": ready plays on hidden trinkets") end ClickB(TrinketDeckFold,"LeftButton"); W.cd={}; Fire("BAG_UPDATE_COOLDOWN"); Run(1) end
-- an empty slot, in every one
W.bag={[0]={},[1]={},[2]={},[3]={},[4]={}}; W.worn={}; Fire("BAG_UPDATE_DELAYED"); Run(1)
for i=1,32 do style(i); Run(.3) end
W.bag[0][1]=3; Fire("BAG_UPDATE_DELAYED"); Run(.5); ClickB(spot(3),"LeftButton"); Run(3); ok(W.worn[13]==3 or W.worn[14]==3,"into an empty slot"); rest("empty")
print("live "..n.." checks")
