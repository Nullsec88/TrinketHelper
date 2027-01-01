-- PIXEL, game 21. One case per finding, each in a fresh game. CASE and STYLE come from outside.
local function ok(v,m) if not v then error(m,2) end end
local function alpha(o) return o.r.SetAlpha and o.r.SetAlpha[1] or 1 end
local function login() W.size[0]=40; for i=6,14 do W.bag[0][i+4]=i end Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(1.5) end
local function style(key) for i=1,32 do local b=_G["TrinketDeckStyle"..i]; if b.style==key then ClickB(b,"LeftButton") end end end
local function row(name) for _,b in ipairs(TrinketDeckOptions.rows) do if b.title==name then return b end end end
local function worn(id) for _=1,100 do Run(.05); if W.worn[13]==id then return end end error("never went on") end
local top=function() return TrinketDeckTop end
local cases={
 function() -- a tile's flip and shake never outlive the move that made them
  if STYLE~="fuse" and STYLE~="strike" then return "skip" end
  login(); ClickB(TrinketDeckSpot4,"LeftButton"); worn(TrinketDeckSpot4.id); local b=top()
  for _=1,200 do Run(.02); if (b.flip or 1)<.8 or math.abs(b.dx or 0)>.5 then break end end
  ok((b.flip or 1)<.8 or math.abs(b.dx)>.5,"never caught mid-move"); ClickB(b.lock,"LeftButton"); Run(3)
  ok(math.abs((b.flip or 1)-1)<.01,"tile left squashed to "..tostring(b.flip)); ok(math.abs(b.dx or 0)<.01,"tile left "..tostring(b.dx).." to the side") end,
 function() -- Rogue's kit: turning Ranked (or animations) off puts the drop back
  if STYLE~="rogue" then return "skip" end
  login(); local function y() local p=TrinketDeckFrame.drop.pts; return p[#p][5] end
  for _,how in ipairs{"ranked","motion"} do
   TrinketHelperCharDB.rank={1,2}; if not TrinketHelperCharDB.ranked then ClickB(TrinketDeckRanked,"LeftButton") end
   for _=1,80 do Run(.05); if y()<-5 then break end end ok(y()<-5,"never caught falling")
   if how=="ranked" then ClickB(TrinketDeckRanked,"LeftButton") else ClickB(row("Animations"),"LeftButton") end Run(1)
   ok(y()==1,how..": drop left hanging at "..y()) end end,
 function() -- animations off: nothing stays frozen halfway through a throb or a float
  login(); Combat(true); ClickB(TrinketDeckSpot4,"LeftButton"); Run(1.35); local b=top(); ClickB(row("Animations"),"LeftButton"); Run(.5)
  ok(math.abs(b.dy or 0)<.01,"tile frozen "..tostring(b.dy).." off its line"); ok(math.abs(b.next.scale-1)<.001,"next picture frozen at "..b.next.scale)
  ok(math.abs(b.next.dy or 0)<.01,"next picture frozen "..tostring(b.next.dy).." off"); ok(alpha(b.lit)==1,"outline frozen at "..alpha(b.lit)) end,
 function() -- changing theme mid-swap: the old theme's running light doesn't show on the new one
  if STYLE=="float" or STYLE=="rogue" or STYLE=="strike" then return "skip" end
  login(); ClickB(TrinketDeckSpot4,"LeftButton"); for _=1,40 do Run(.05); if top().changing then break end end ok(top().changing,"no swap seen")
  style("float"); ok(not top().trace.shown and not top().stem.shown,"old rim light still on"); Run(.05); ok(not top().trace.shown,"old rim light still on") end,
 function() -- a theme picked in the demo, settings opened mid-animation: a finished move isn't started again
  login(); ClickB(row("Demo"),"LeftButton"); for _=1,2000 do Run(.2); if TrinketDeckTour.at==8 then break end end
  local rows=TrinketDeckOptions.rows; ClickB(STYLE=="mage" and TrinketDeckStyle1 or TrinketDeckStyle10,"LeftButton"); Run(.55); ClickB(TrinketDeckOptions.close,"LeftButton"); ClickB(TrinketDeckFrame.gear,"LeftButton"); Run(2)
  for i,b in ipairs(rows) do ok(alpha(b)==1,"settings row "..i.." stuck at "..alpha(b)) end end,
 function() -- a class theme's rings around a worn trinket are drawn below the title, Ranked and the profile names
  if STYLE=="float" or STYLE=="rogue" or STYLE=="strike" then return "skip" end
  login(); ClickB(TrinketDeckSpot4,"LeftButton"); local seen=0
  for _=1,60 do Run(.05); for _,o in ipairs(ALLFRAMES) do if o.kind=="Texture" and o.shown and type(o.tex)=="string" and o.pts[1] and o.pts[1][2]==top() and o.tex:find("ring") then seen=seen+1
   ok(not o.parent.strata,"ring is on a higher layer"); for _,w in ipairs{TrinketDeckRanked,TrinketDeckOrder,TrinketDeckSet1,TrinketDeckFrame.title.parent} do ok(o.parent:GetFrameLevel()<w:GetFrameLevel(),"ring is over the words") end end end end
  return seen>0 and "ok" or "skip" end,
 function() -- the dark cooldown shade waits until the new picture is on
  if STYLE=="float" or STYLE=="rogue" or STYLE=="strike" then return "skip" end
  for i=1,20 do W.usable[i]=true end login(); ClickB(TrinketDeckSpot4,"LeftButton"); local n=0
  for _=1,60 do Run(.05); if top().changing then n=n+1; ok(not top().veil.shown,"shade over the change") end end ok(n>5,"no change seen"); for _,t in ipairs(TrinketHelperThemes.rows) do if t[1]==STYLE and TrinketHelperThemes.themes[t[4]].cool then ok(not top().veil.shown,"two shades") return end end ok(top().veil.shown,"no shade afterwards"); ok(alpha(top().veil)==.7,"shade at "..alpha(top().veil)) end,
 function() -- Held has an outline where there's no bar behind it, and stays so after a theme change and back
  login(); if STYLE=="strike" then return "skip" end
  ok(top().tag.r.SetFont[3]=="OUTLINE","no outline"); style("strike"); ok(top().tag.r.SetFont[3]=="","outline on Strike's bar"); style(STYLE); ok(top().tag.r.SetFont[3]=="OUTLINE","no outline any more") end,
 function() -- help says the new state straight after a click
  login(); TrinketHelperCharDB.rank={1,2,3}; ClickB(TrinketDeckRanked,"RightButton"); Run(1); local said; GameTooltip.SetText=function(_,t) said=t end
  local function check(b,a,c) W.over=b; b.scripts.OnEnter(b); ok(said:find(a),"first: "..said); ClickB(b,"LeftButton"); ok(said:find(c),"after the click: "..said) end
  check(top().lock,"Unlocked","^Locked"); check(TrinketDeckRanks.rows[3].lock,"Not locked","Locked in"); check(TrinketDeckRanks.rows[1].keep," 0 sec"," 5 sec"); check(TrinketDeckRanks.power,"Off","On") end,
 function() -- changing theme gives a locked trinket, and a lined-up spare, the new theme's outline
  login(); ClickB(top().lock,"LeftButton"); Run(1); W.dead=true; ClickB(TrinketDeckSpot5,"LeftButton"); Run(1)
  local function c(o) local v=o.r.SetVertexColor; return table.concat({v[1],v[2],v[3]},",") end
  local a,b,s=c(top().lit),c(TrinketDeckBottom.lit),c(TrinketDeckSpot5.lit); ok(top().lit.shown and TrinketDeckSpot5.lit.shown,"not lit")
  style(STYLE=="hunter" and "mage" or "hunter"); Run(1); local a2,s2=c(top().lit),c(TrinketDeckSpot5.lit); style(STYLE); Run(1)
  ok(a2~=a,"locked outline kept its old colour"); ok(s2~=s,"spare's outline kept its old colour"); ok(c(top().lit)==a and c(TrinketDeckSpot5.lit)==s,"not back to the first") end,
 function() -- the demo's hand lands on the mount row, at any size
  login(); for _=1,4 do ClickB(row("Size").slide.more,"LeftButton") end Run(1); ClickB(row("Demo"),"LeftButton"); for _=1,8000 do Run(.05); if TrinketDeckTour.at==8 then break end end
  local hand; for _,o in ipairs(ALLFRAMES) do if o.kind=="Texture" and type(o.tex)=="string" and o.tex:find("F_hand") then hand=o.parent end end
  Run(1.2); local s=row("When I mount, wear"); local x,y=s:GetCenter(); local p=hand.pts[1]; ok(math.abs(p[4]-x)<1 and math.abs(p[5]-y)<1,"hand is "..math.floor(p[4]-x+.5)..","..math.floor(p[5]-y+.5).." off the row") end,
 function() -- after the panel's size changes, profile names are measured again and stay off their key and pencil
  TrinketHelperCharDB={names={[2]="Hyjal bosses",[4]="Stormrage",[5]="Blackwing",[6]="Profile 6"},keys={["CTRL-ALT-F12"]="TrinketDeckSet2",["ALT-F10"]="TrinketDeckSet4"}} login()
  for _=1,8 do ClickB(row("Size").slide.more,"LeftButton"); Run(.5); for i=1,6 do local b=_G["TrinketDeckSet"..i]; local key=(b.key.text or "")~=""
   local x,_,w=Rect(b.label); local bx=Rect(b); local over=math.max(x+w-(bx+b.w-15),key and bx+5+WidthOf(b.key)+2-x or bx+15-x); ok(over<=.01 or b.label.r.SetFont[2]<=7,b.label.text.." is "..over.." too wide at "..TrinketHelperDB.scale) end end end,
 function() -- Strike: the red bar in the demo's caption stays off the words under the title
  if STYLE~="strike" then return "skip" end login(); ClickB(row("Demo"),"LeftButton") PlayAll(); Run(1); local c=TrinketDeckTour; local bar
  for _,o in ipairs(ALLFRAMES) do if o.parent==c and o.kind=="Texture" and o.shown and type(o.tex)=="string" and o.tex:find("e_btn") then bar=o end end
  local _,y,_,h=Rect(bar); local _,w=Rect(c.words); ok(y+h<=w,"the bar covers "..(y+h-w).." of the first line"); local _,t,_,th=Rect(c.title); ok(t>=y and t+th<=y+h,"title sticks out of the bar") end,
 function() -- Rogue's kit and Strike: the dark cooldown shape waits until the new trinket has landed
  if STYLE~="rogue" and STYLE~="strike" then return "skip" end
  for i=1,20 do W.usable[i]=true end login(); ClickB(TrinketDeckSpot4,"LeftButton"); worn(TrinketDeckSpot4.id); for k=1,15 do Run(.05); ok(not top().wipe.shown,"shade over the landing at "..k*.05) end
  Run(1); ok(top().wipe.shown,"no shade afterwards"); ok(top().icon.r.SetAlpha[1]==1,"no picture") end,
 function() -- a profile with a long key: the name isn't squeezed to nothing and never lies over the key
  TrinketHelperCharDB={keys={["ALT-CTRL-SHIFT-F12"]="TrinketDeckSet1",["CTRL-F11"]="TrinketDeckSet2",["CTRL-NUMPAD7"]="TrinketDeckSet3"}} login()
  for i=1,3 do local b=_G["TrinketDeckSet"..i]; local x,_,w=Rect(b.label); local kx,_,kw=Rect(b.key); local size=b.label.r.SetFont[2]
   ok(x>=kx+kw,b.label.text.." lies "..(kx+kw-x).." over its key"); ok(x+w<=(Rect(b))+b.w-(i==1 and 11 or 14.9),b.label.text.." runs into the pencil"); if i>1 then ok(size>=9,b.label.text.." squeezed to "..size) end end end,
 function() -- Strike has no panel behind Ranked, so its On must stand out from any ground (4.5 to 1 on dark, 2 to 1 on mid grey)
  if STYLE~="strike" then return "skip" end login(); TrinketHelperCharDB.rank={1,2}; ClickB(TrinketDeckRanked,"LeftButton"); Run(.5); ok(TrinketDeckRanked.state.text=="On","not on")
  local function lum(c) local o=0; for i,w in ipairs{.2126,.7152,.0722} do local v=c[i]; o=o+w*(v<=.03928 and v/12.92 or ((v+.055)/1.055)^2.4) end return o end
  local a=lum(TrinketDeckRanked.state.r.SetTextColor); local k=(a+.05)/(lum{.45,.45,.45}+.05); ok(k>=2,"contrast is only "..k) end,
}
local f=cases[CASE]; if not f then return nil end
return f() or "ok"
