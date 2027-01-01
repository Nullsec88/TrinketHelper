-- A character that has never run the add-on. KIND 1: no trinkets at all. 2: one worn. 3: two worn, one spare. 4: thirteen.
local function eq(a,b,m) if a~=b then error(m..": got "..tostring(a).." want "..tostring(b),2) end end
W.worn={} W.bag={[0]={},[1]={},[2]={},[3]={},[4]={}} W.size[0]=30
if KIND>1 then W.worn[13]=1 end if KIND>2 then W.worn[14]=2; W.bag[0][1]=3 end if KIND>3 then for i=4,13 do W.bag[0][i]=i end end
Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(1)
for i=1,6 do eq(_G["TrinketDeckSet"..i].label.text,({"Opener","Fight","Escape","Travel","Raid","Add profile"})[i],"profile name "..i) end
local function opens(w,b,click,m) ClickB(b,click); Run(.6); eq(w.shown,true,m.." opens"); eq(w.r.SetAlpha==nil or w.r.SetAlpha[1]==1,true,m.." can be seen"); ClickB(w.close,"LeftButton"); eq(w.shown,false,m.." closes") end
for s=1,32 do ClickB(_G["TrinketDeckStyle"..s],"LeftButton") Run(.5)
  opens(TrinketDeckOptions,TrinketDeckFrame.gear,"LeftButton","settings"); opens(TrinketDeckRanks,TrinketDeckRanked,"RightButton","ranked") end
for i=1,5 do for _,b in ipairs{"LeftButton","RightButton"} do ClickB(_G["TrinketDeckSet"..i],b) Run(.5) end Hover(_G["TrinketDeckSet"..i]) end
for _,k in ipairs{"TrinketDeckTop","TrinketDeckBottom"} do Hover(_G[k]) ClickB(_G[k].lock,"LeftButton") Run(.3) ClickB(_G[k].lock,"LeftButton") end
for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel()=="Demo" then ClickB(b,"LeftButton") PlayAll() break end end Run(300)
Combat(true) Run(1) Combat(false) Run(1) Fire("READY_CHECK") Run(1) for _,m in ipairs(TrinketHelperDB.misfits or {}) do print("MIS",m.key,m.what,m.over) end eq(#(TrinketHelperDB.misfits or {}),0,"words fit")

-- a theme picked in combat waits for combat to end; using a trinket meanwhile must be safe
for s=1,12 do for _,to in ipairs{1,2,3,7} do ClickB(_G["TrinketDeckStyle"..s],"LeftButton") Run(125) Combat(true) Run(.5) ClickB(_G["TrinketDeckStyle"..to],"LeftButton") Run(.3) for _,q in ipairs{13,14} do if W.worn[q] then UseT(q,120) end end Run(1) Combat(false) Run(1) end end
