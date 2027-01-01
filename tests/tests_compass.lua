-- Tests for the COMPASS changes, one block each. Everything above the MAIN line runs before the add-on loads.
UISpecialFrames={}
IsControlKeyDown=function() return W.ctrl end
local cf0=CreateFrame
CreateFrame=function(kind,...) local o=cf0(kind,...)
  if kind=="EditBox" then BOX=o
    for _,k in ipairs{"SetAutoFocus","HighlightText"} do rawset(o,k,function() end) end
    rawset(o,"SetMaxLetters",function(s,n) s.max=n end)
    rawset(o,"SetFocus",function(s) s.focus=true end)
    rawset(o,"ClearFocus",function(s) if s.focus then s.focus=false if s.scripts.OnEditFocusLost then s.scripts.OnEditFocusLost(s) end end end)
  end return o end
CARGO={0,0} GetCursorPosition=function() return CARGO[1],CARGO[2] end
MOUSE=true IsMouseButtonDown=function() return MOUSE end
--MAIN
local n=0
local function eq(a,b,m) n=n+1; if a~=b then error(m..": got "..tostring(a).." want "..tostring(b),2) end end
local function ok(v,m) n=n+1; if not v then error(m,2) end end
local lines={}
rawset(GameTooltip,"SetText",function(_,t) lines={t} end) rawset(GameTooltip,"AddLine",function(_,t) lines[#lines+1]=t end)
local function tip() return table.concat(lines,"\n") end
local function spot(id) for i=1,36 do local s=_G["TrinketDeckSpot"..i]; if s.shown and s.id==id then return s end end error("no spot "..id) end
local function row(t) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel():find(t,1,true) then return b end end error("row "..t) end
local function leave(o) for _,f in ipairs(o.hooks.OnLeave or {}) do f(o) end if o.scripts.OnLeave then o.scripts.OnLeave(o) end end
local function shows(top,bottom,m) Run(.3)
  for b,id in pairs{[TrinketDeckTop]=top or false,[TrinketDeckBottom]=bottom or false} do
    eq(b.aim.shown,id~=false,m.." shown") eq(b.aimLit.shown,id~=false,m.." rim") if id then eq(b.aim.tex,1000+id,m.." picture") end end end
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(.5) -- worn 1,2; bags 3,4,5
local top,bottom=TrinketDeckTop,TrinketDeckBottom

-- COMPASS 1: where it goes
shows(nil,nil,"rest"); Hover(spot(3)); shows(3,nil,"hover"); W.shift=true; shows(nil,3,"shift moves it"); W.shift=false; shows(3,nil,"shift let go")
leave(spot(3)); shows(nil,nil,"gone"); Hover(spot(2)); shows(2,1,"trade places shows both"); ok(tip():find("On now, bottom slot"),"says it's on"); leave(spot(2))
Combat(true); Hover(spot(3)); ClickB(spot(3),"LeftButton"); shows(nil,nil,"lined up: no preview left"); Combat(false); Run(1); eq(W.worn[13],3,"went on"); leave(spot(3))
ClickB(top.lock,"LeftButton"); Hover(spot(4)); shows(nil,4,"locked top: aims at the bottom"); ok(tip():find("Click: bottom slot",1,true),"help says bottom")
ClickB(spot(4),"LeftButton"); Run(1); eq(W.worn[14],4,"plain click uses the free slot"); eq(W.worn[13],3,"locked one stays"); leave(spot(4))
ClickB(bottom.lock,"LeftButton"); Hover(spot(5)); shows(nil,nil,"both locked"); ok(tip():find("Both slots are locked",1,true),"says why"); ClickB(spot(5),"LeftButton"); Run(1); eq(W.worn[13],3,"both locked top"); eq(W.worn[14],4,"both locked bottom"); leave(spot(5))
ClickB(top.lock,"LeftButton"); ClickB(bottom.lock,"LeftButton"); Run(1)
local s=spot(5); s.scripts.OnDragStart(s); CARGO={300,200}; Run(.1); local ghost; for i=1,#ALLFRAMES do if ALLFRAMES[i].strata=="TOOLTIP" then ghost=ALLFRAMES[i] end end
ok(ghost and ghost.shown,"picture under the mouse"); eq(ghost.icon.tex,1005,"its picture"); eq(ghost.pic.pts[1][4],300,"follows x"); eq(ghost.pic.pts[1][5],200,"follows y")
W.over=bottom; shows(nil,5,"drag aims at the slot under it"); s.scripts.OnDragStop(s); W.over=nil; eq(ghost.shown,false,"dropped"); Run(1); eq(W.worn[14],5,"drag worked")
s=spot(4); s.scripts.OnDragStart(s); MOUSE=false; Run(.1); eq(ghost.shown,false,"never left hanging"); MOUSE=true; s.scripts.OnDragStop(s)

-- COMPASS 2: keys belong to trinkets
ClickB(row("Set keys"),"LeftButton"); Hover(spot(4)); KeyDown("PAGEDOWN"); KeyDown("ESCAPE"); local at=spot(4):GetName(); leave(spot(4))
eq(W.binds.PAGEDOWN,at,"key set"); eq(spot(4).key.text,"PD","short name")
local gone=TrinketDeckSpot1.id; for b=0,4 do for k,i in pairs(W.bag[b]) do if i==gone then W.bag[b][k]=nil end end end; ok(gone~=4,"another one is banked"); if W.worn[13]==gone then W.worn[13]=nil end
Fire("BAG_UPDATE_DELAYED"); Run(1); ok(spot(4):GetName()~=at,"the row shifted"); eq(W.binds.PAGEDOWN,spot(4):GetName(),"key followed")
local a,b=spot(4),spot(5); W.over=b; a.scripts.OnDragStart(a); a.scripts.OnDragStop(a); W.over=nil; Run(.5); eq(W.binds.PAGEDOWN,spot(4):GetName(),"key follows a drag"); eq(spot(4).key.text,"PD","label too")
local bag,where; for bb=0,4 do for k,i in pairs(W.bag[bb]) do if i==4 then bag,where=bb,k end end end; W.bag[bag][where]=nil; Fire("BAG_UPDATE_DELAYED"); Run(1); eq(W.binds.PAGEDOWN,nil,"no trinket, no key"); W.bag[bag][where]=4; Fire("BAG_UPDATE_DELAYED"); Run(1); eq(W.binds.PAGEDOWN,spot(4):GetName(),"back with the trinket")
W.bag[0][9]=gone; Fire("BAG_UPDATE_DELAYED"); Run(1)
TrinketHelperCharDB.rank={1,2,3,4,5}; TrinketHelperCharDB.keys={}; TrinketHelperCharDB.keyItem={}
for i,k in ipairs{"CTRL-SHIFT-PAGEDOWN","ALT-CTRL-SHIFT-F12","SHIFT-NUMPADMULTIPLY","CTRL-BACKSPACE","SHIFT-MOUSEWHEELDOWN"} do TrinketHelperCharDB.keys[k]="TrinketDeckSpot"..i end
TrinketHelperCharDB.ranked=true; Fire("BAG_UPDATE_DELAYED"); Run(1)
for i=1,5 do local t=_G["TrinketDeckSpot"..i]; local l=Rect(t.key); local L=Rect(t); ok(t.key.text~="","label "..i); if i~=5 then ok(l>=L,"key "..t.key.text.." stays in its tile"); end
  local _,ky=Rect(t.key); local _,ry,_,rh=Rect(t.rank); ok(ky>=ry+rh,"key clear of the rank number") end
TrinketHelperCharDB.keys={}; TrinketHelperCharDB.ranked=false; TrinketHelperCharDB.rank={}; ClickB(spot(1),"LeftButton"); Run(1); W.shift=true ClickB(spot(2),"LeftButton") W.shift=false; Run(8)

-- COMPASS 3: a pair is a two-way switch
TrinketHelperCharDB.sets[1]={[13]=3,[14]=4}; local p=TrinketDeckSet1
Hover(p); shows(3,4,"pair preview"); ok(tip():find("|T1003:",1,true),"picture in the help"); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],3,"pair on"); eq(W.worn[14],4,"pair on 2")
leave(p); Hover(p); ok(tip():find("put back what you wore",1,true),"says what a click does"); shows(1,2,"preview of going back"); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],1,"back"); eq(W.worn[14],2,"back 2")
ClickB(p,"LeftButton"); Run(.3); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],3,"a double-click still means on"); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],1,"and off again")
Combat(true); ClickB(p,"LeftButton"); eq(top.next.shown,true,"lined up"); ok(tip():find("call this swap off",1,true),"help kept up"); ClickB(p,"LeftButton"); eq(top.next.shown,false,"called off"); eq(bottom.next.shown,false,"both"); Combat(false); Run(1); eq(W.worn[13],1,"nothing went on")
ClickB(p,"LeftButton"); Run(2); ClickB(spot(5),"LeftButton"); Run(1); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],3,"own pick between: pair goes on, not back"); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],5,"back to that pick")
ClickB(top.lock,"LeftButton"); Run(.2); ClickB(p,"LeftButton"); Run(2); eq(W.worn[13],5,"lock respected"); eq(W.worn[14],4,"other half"); ClickB(top.lock,"LeftButton"); leave(p); Run(2)
TrinketHelperCharDB.rank={1,2,3,4}; TrinketHelperCharDB.ranked=true; Run(3); local r={W.worn[13],W.worn[14]}; ClickB(p,"LeftButton"); Run(3); eq(W.worn[13],3,"pair over ranked"); ClickB(p,"LeftButton"); Run(3); ok((W.worn[13]==1 or W.worn[14]==1) and (W.worn[13]==2 or W.worn[14]==2),"ranked chooses again"); eq(bottom.held.shown,false,"not held")
TrinketHelperCharDB.ranked=false; TrinketHelperCharDB.rank={}
TrinketHelperCharDB.sets[2]={[13]=3,[14]=77}; Hover(TrinketDeckSet2); ok(tip():find("(not with you)",1,true),"missing one is named"); leave(TrinketDeckSet2)

-- COMPASS 4: help never covers the panel or its windows, at three places and two sizes
local case=top.parent.bar.parent
local function covers(o) Hover(o); local pt=GameTooltip.pts[#GameTooltip.pts]; if not pt or type(pt[2])~="table" or #GameTooltip.pts~=1 then return true end
  local x=Rect(pt[2]); local l,r; for _,f in ipairs{case,TrinketDeckOptions,TrinketDeckRanks} do if f.shown then local a,_,w=Rect(f); l=math.min(l or a,a); r=math.max(r or a+w,a+w) end end
  leave(o); GameTooltip.pts={}; if pt[1]=="TOPLEFT" then return x<r or (x+320/SCALE)*SCALE>1600 end return x+1>l or (x-320/SCALE)*SCALE<0 end
for _,open in ipairs{"none","gear","ranks"} do
  if TrinketDeckOptions.shown then ClickB(TrinketDeckOptions.close,"LeftButton") end if TrinketDeckRanks.shown then ClickB(TrinketDeckRanks.close,"LeftButton") end
  for _,x in ipairs{-600,0,600} do
    TrinketHelperDB.pos={x=x,y=0}; Combat(true) Combat(false); TrinketDeckFrame.pts={{"CENTER",UIParent,"CENTER",x,0}}
    if open=="gear" then ClickB(TrinketDeckFrame.gear,"LeftButton") elseif open=="ranks" then ClickB(TrinketDeckRanked,"RightButton") end Run(.2)
    for _,o in ipairs{TrinketDeckSpot1,TrinketDeckSpot5,top,bottom,TrinketDeckSet1,TrinketDeckRanked,TrinketDeckFrame.gear,top.lock} do ok(not covers(o),"help covers "..open.." "..x.." "..tostring(o:GetName())) end
    if open=="gear" then for _,q in ipairs(TrinketDeckOptions.rows) do ok(not covers(q),"help covers settings "..x) end ClickB(TrinketDeckOptions.close,"LeftButton") end
    if open=="ranks" then for _,q in ipairs(TrinketDeckRanks.picks) do ok(not covers(q),"help covers ranks "..x) end ClickB(TrinketDeckRanks.close,"LeftButton") end
  end end
TrinketDeckFrame.pts={{"CENTER",UIParent,"CENTER",0,0}}

-- COMPASS 5: names for the pairs
W.ctrl=true; ClickB(TrinketDeckSet3,"RightButton"); W.ctrl=false; ok(BOX and BOX.shown,"box open"); eq(BOX.text,"Escape","starts with the old name"); eq(BOX.max,12,"twelve letters"); eq(TrinketHelperCharDB.sets[3],nil,"nothing saved by it")
BOX:SetText(" PvP|c "); BOX.scripts.OnEnterPressed(BOX); eq(BOX.shown,false,"closed"); eq(TrinketDeckSet3.label.text,"PvPc","named, codes stripped"); eq(TrinketDeckSet3.label.shown,true,"label back")
if not TrinketDeckOptions.shown then ClickB(TrinketDeckFrame.gear,"LeftButton") end W.shift=false
for _=1,3 do ClickB(row("After combat"),"RightButton") end eq(row("After combat").value.text,"PvPc","settings use it"); for _=1,3 do ClickB(row("After combat"),"LeftButton") end eq(row("After combat").value.text,"Off","off again")
W.ctrl=true; ClickB(TrinketDeckSet3,"RightButton"); BOX:SetText("Nope"); BOX.scripts.OnEscapePressed(BOX); eq(TrinketDeckSet3.label.text,"PvPc","Esc keeps it")
ClickB(TrinketDeckSet3,"RightButton"); BOX:SetText("Riding"); Combat(true); eq(BOX.shown,false,"a fight closes the box"); eq(TrinketDeckSet3.label.text,"Riding","and keeps what was typed"); ClickB(TrinketDeckSet3,"RightButton"); eq(BOX.shown,false,"not in combat"); Combat(false)
ClickB(TrinketDeckSet3,"RightButton"); BOX:SetText(""); BOX.scripts.OnEnterPressed(BOX); eq(TrinketDeckSet3.label.text,"Escape","empty gives the first name back"); W.ctrl=false
-- the pencil, and a sixth profile that can be added, used, and removed again
ClickB(TrinketDeckSet4.pen,"LeftButton"); eq(BOX.shown,true,"pencil opens it"); eq(BOX.text,"Travel","its name"); BOX:SetText("Hyjal"); BOX.scripts.OnEnterPressed(BOX); eq(TrinketDeckSet4.label.text,"Hyjal","renamed by pencil")
eq(TrinketDeckSet6.label.text,"Add profile","room for one more"); ClickB(TrinketDeckSet6,"LeftButton"); eq(BOX.shown,true,"asks for a name"); BOX:SetText("Naxx"); BOX.scripts.OnEnterPressed(BOX); eq(TrinketDeckSet6.label.text,"Naxx","sixth named"); eq(TrinketHelperCharDB.sets[6][13],W.worn[13],"saved what you wear")
ClickB(row("When I stealth"),"RightButton"); eq(row("When I stealth").value.text,"Naxx","settings offer it"); ClickB(TrinketDeckSet6.pen,"LeftButton"); BOX:SetText(""); BOX.scripts.OnEnterPressed(BOX); eq(TrinketDeckSet6.label.text,"Add profile","removed"); eq(TrinketHelperCharDB.stealthSet,nil,"and out of settings"); eq(TrinketHelperCharDB.sets[6],nil,"and its trinkets")
ClickB(TrinketDeckSet4.pen,"LeftButton"); BOX:SetText(""); BOX.scripts.OnEnterPressed(BOX); eq(TrinketDeckSet4.label.text,"Travel","first name back")
for i=1,3 do TrinketHelperCharDB.keys["SHIFT-F"..i]="TrinketDeckSet"..i end
for _,name in ipairs{"WWWWWWWWW","Nefarian!","mmmmmmmmm"} do W.ctrl=true; for i=1,3 do ClickB(_G["TrinketDeckSet"..i],"RightButton"); BOX:SetText(name); BOX.scripts.OnEnterPressed(BOX) end W.ctrl=false; Run(6)
  for i=1,3 do local b=_G["TrinketDeckSet"..i]; local x,_,w=Rect(b); local l=Rect(b.label); local k,_,kw=Rect(b.key); ok(l>=x-.5,name.." left"); ok(k+kw<=x+w+.5,name.." with its key stays on the button by "..(k+kw-x-w)) end end
TrinketHelperCharDB.keys={}; W.ctrl=true; for i=1,3 do ClickB(_G["TrinketDeckSet"..i],"RightButton"); BOX:SetText(""); BOX.scripts.OnEnterPressed(BOX) end W.ctrl=false; TrinketHelperDB.misfits=nil

-- COMPASS 6: settings that stay put, step back and close with Esc
local z=row("Size"); W.over=TrinketDeckOptions
local function mid() local x,y=z.slide.more:GetCenter() return math.floor(x*SCALE+.5),math.floor(y*SCALE+.5) end
local x0,y0=mid(); for i=1,9 do ClickB(z.slide.more,"LeftButton"); Run(.1); local x,y=mid(); ok(math.abs(x-x0)<=1 and math.abs(y-y0)<=1,"Size row stays under the mouse, step "..i) end
ok(tip():find(z.value.text,1,true),"help shows the new size"); local size=TrinketHelperDB.scale; ClickB(z.slide.less,"LeftButton"); ok(TrinketHelperDB.scale<size,"- makes it smaller")
W.over=nil; Run(.1); eq(TrinketDeckOptions.pts[1][2],TrinketDeckFrame,"back beside the panel")
local bagRow=row("Keep spares"); ClickB(bagRow,"RightButton"); eq(TrinketHelperCharDB.bag,2,"back from Any skips the quiver and the missing bag"); ClickB(bagRow,"LeftButton"); eq(TrinketHelperCharDB.bag,nil,"and forward again")
local esc={}; for _,name in ipairs(UISpecialFrames) do esc[name]=true end; ok(esc.TrinketDeckOptions and esc.TrinketDeckRanks,"Esc closes both windows")
print("passed "..n.." checks")
