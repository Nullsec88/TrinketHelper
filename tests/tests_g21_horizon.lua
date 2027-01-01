-- HORIZON, Game 21. Runs after the helpers at the top of tests_horizon.lua.
local cases={
{"Feign Death is not death",function() Login(); Combat(true); ClickB(spot(3),"LeftButton")
  -- vanilla clients: feigning counts as dead (TrinketMenu.lua line 462, ItemRack.lua line 1550)
  W.dead=true; UnitIsFeignDeath=function() return true end; Combat(false); Run(1); worn(3,2,"while feigning")
  -- and where that call knows nothing about yourself, your buffs do
  Combat(true); ClickB(spot(4),"LeftButton"); UnitIsFeignDeath=function() return false end; UnitIsGhost=function() return false end
  C_UnitAuras={GetPlayerAuraBySpellID=function(id) return id==5384 and {} or nil end}; Combat(false); Run(1); worn(4,2,"by the buff")
  C_UnitAuras=nil; ClickB(spot(5),"LeftButton"); Run(2); worn(4,2,"really dead"); W.dead=false; Run(1); worn(5,2,"alive again") end},
{"a trinket the game refuses doesn't block the ranking",function()
  local real,n=C_Item.EquipItemByName,0; C_Item.EquipItemByName=function(l,s) if tonumber(l)==5 then n=n+1 return end return real(l,s) end
  TrinketHelperCharDB={rank={5,3,4},ranked=true}; Login(); Run(120)
  eq(W.worn[13]==4 or W.worn[14]==4,true,"the next in line went on"); assert(n<130,"asked "..n.." times in 2 minutes")
  C_Item.EquipItemByName=real; Run(600); eq(W.worn[13]==5 or W.worn[14]==5,true,"tried again later") end},
{"a held trinket is still held after the demo",function() TrinketHelperCharDB={rank={1,2},ranked=true}; Login()
  ClickB(spot(5),"LeftButton"); Run(3); worn(5,1,"held"); ClickB(row("Demo"),"LeftButton") PlayAll(); Run(3); ClickB(row("Stop demo"),"LeftButton"); Run(4); worn(5,1,"after the demo")
  ClickB(row("Demo"),"LeftButton") PlayAll(); Run(3); Reload(); Run(4); worn(5,1,"after a reload in the demo"); UseT(13,120); Run(3); worn(2,1,"used, so ranked again") end},
{"a lock takes the trinket out of the other slot's line",function() Login(); Combat(true); low(spot(3)); ClickB(TrinketDeckRanked,"RightButton")
  for i=1,36 do local b=TrinketDeckRanks.adds[i]; if b.id==3 then ClickB(b,"LeftButton") break end end
  ClickB(TrinketDeckRanks.rows[1].lock,"LeftButton"); eq(TrinketDeckTop.next.shown,true,"top"); eq(TrinketDeckBottom.next.shown,false,"bottom")
  local p,n=PickupInventoryItem,0; PickupInventoryItem=function(s) n=n+1; return p(s) end
  Combat(false); Run(4); worn(3,2,"after the fight"); eq(n,0,"swaps back and forth") end},
{"a swap still goes on if combat ends late",function() Login(); Combat(true); ClickB(spot(3),"LeftButton"); W.combat=false
  local late=true; UnitAffectingCombat=function() return late end; Fire("PLAYER_REGEN_ENABLED"); Run(1); late=false; Run(2); worn(3,2,"on") end},
{"the title follows the fight",function() Login(); local t=TrinketDeckFrame.title; eq(t.plain,"Trinket Helper","calm")
  Fire("PLAYER_REGEN_DISABLED"); W.combat=true; Run(.5); eq(t.plain,"In combat","fight") -- the flag came just after the event
  Fire("PLAYER_REGEN_ENABLED"); W.combat=false; Run(.5); eq(t.plain,"Trinket Helper","calm again") end},
{"the bind popup asks once and takes no for an answer",function() local asked,popup=0
  local info,real=C_Container.GetContainerItemInfo,C_Item.EquipItemByName
  C_Container.GetContainerItemInfo=function(b,s) local i=info(b,s); if i and i.itemID==5 then i.isBound=false end return i end
  C_Item.EquipItemByName=function(l,s) if tonumber(l)==5 then asked=asked+1; popup=function() real("5",s) end return end return real(l,s) end
  StaticPopup_Visible=function(w) return w=="EQUIP_BIND" and popup and "StaticPopup1" or nil end
  Login(); ClickB(spot(5),"LeftButton"); Run(6); eq(asked,1,"asked while open"); popup=nil; Run(8); eq(asked,1,"asked after No"); worn(1,2,"unchanged"); eq(TrinketDeckTop.next.shown,false,"called off")
  ClickB(spot(5),"LeftButton"); Run(1); local yes=popup; popup=nil; yes(); Run(2); worn(5,2,"after Okay"); eq(asked,2,"asked again on a new click")
  ClickB(spot(1),"LeftButton"); Run(2); TrinketHelperCharDB.rank={5,1,2}; ClickB(TrinketDeckRanked,"LeftButton"); Run(3); popup=nil; Run(60); worn(1,2,"ranked takes the next"); eq(asked,3,"ranked asked once") end},
{"Set order takes part in choosing keys",function() Login(); ClickB(TrinketDeckMinimapButton,"RightButton"); ClickB(row("Set keys"),"LeftButton")
  Hover(TrinketDeckOrder); KeyDown("G"); eq(W.binds.G,"TrinketDeckOrder","bound"); ClickB(TrinketDeckOrder,"RightButton")
  eq(TrinketDeckRanks.shown,false,"list stays shut"); eq(W.binds.G,nil,"cleared"); eq(TrinketDeckOptions.shown,true,"settings stay open"); KeyDown("ESCAPE")
  ClickB(TrinketDeckOrder,"LeftButton"); eq(TrinketDeckRanks.shown,true,"opens as usual") end},
{"reads every way an effect's length is written",function() W.tip[1]="Use: Your next 5 damage or healing spells cast within 20 seconds will grant a bonus of up to 40 damage and up to 75 healing. (1 Min Cooldown)"
  W.tip[2]="Use: Expires after 6 damage or healing spells or 15 seconds, whichever comes first. (1 Min Cooldown)"
  TrinketHelperCharDB={rank={1,2,3,4},ranked=true}; Login(); ClickB(TrinketDeckRanked,"RightButton"); eq(TrinketDeckRanks.rows[1].keep.label.text,"20s","within"); eq(TrinketDeckRanks.rows[2].keep.label.text,"15s","or")
  UseT(13,60); Run(15); worn(1,2,"effect still running"); Run(8); worn(3,2,"then the next") end},
{"an effect text that loads late still counts",function() W.tip[1]="Use:"; TrinketHelperCharDB={rank={1,2,3},ranked=true}; Login(); Run(2); ClickB(TrinketDeckRanked,"RightButton")
  eq(TrinketDeckRanks.rows[1].keep.label.text,"0s","not loaded"); W.tip[1]="Use: Hits harder for 20 sec. (2 Min Cooldown)"; Run(7); eq(TrinketDeckRanks.rows[1].keep.label.text,"20s","loaded") end},
{"nothing is picked up while a spell waits for a target",function() local aim,hit=true,0; SpellIsTargeting=function() return aim end
  -- as in the character window (PaperDollFrame.lua): a click there is only PickupInventoryItem, and that uses the waiting spell
  local w,b=PickupInventoryItem,C_Container.PickupContainerItem
  PickupInventoryItem=function(s) if aim then aim=false; hit=hit+1; return end return w(s) end
  C_Container.PickupContainerItem=function(x,s) if aim then aim=false; hit=hit+1; return end return b(x,s) end
  Login(); aim=true; ClickB(spot(2),"LeftButton"); Run(3); eq(hit,0,"swap"); eq(GetCursorInfo(),nil,"cursor"); aim=false; Run(2); worn(2,1,"swapped after")
  aim=true; ClickB(row("Keep spares in"),"LeftButton"); Run(5); eq(hit,0,"bag move"); aim=false; Run(4); eq(W.bag[1][1],nil,"spare moved") end},
{"after a yes, the same trinket goes on again later",function() local bound,popup=false
  local info,real=C_Container.GetContainerItemInfo,C_Item.EquipItemByName
  C_Container.GetContainerItemInfo=function(b,s) local i=info(b,s); if i and i.itemID==5 then i.isBound=bound end return i end
  C_Item.EquipItemByName=function(l,s) if tonumber(l)==5 and not bound then popup=function() bound=true real("5",s) end return end return real(l,s) end
  StaticPopup_Visible=function(w) return w=="EQUIP_BIND" and popup and "StaticPopup1" or nil end
  Login(); ClickB(spot(5),"LeftButton"); Run(3); local yes=popup; popup=nil; yes(); Run(2); worn(5,2,"after Okay")
  Run(40); ClickB(spot(1),"LeftButton"); Run(3); worn(1,2,"off"); Run(40); ClickB(spot(5),"LeftButton"); Run(3); worn(5,2,"on again") end},
{"feigning is not called dead",function() Login(); UnitIsDeadOrGhost=function() return true end; UnitIsFeignDeath=function() return true end
  local real,said=InCombatLockdown,nil; W.lag=3; ClickB(spot(3),"LeftButton"); for i=1,10 do Run(.2); assert(not (TrinketDeckFrame.status or {text=""}).text:find("alive"),"says dead") end
  for _,f in ipairs(ALLFRAMES) do if type(f.text)=="string" then assert(not f.text:find("alive again"),"says dead: "..f.text) end end end},
}
local c=cases[CASE]; if not c then return nil end c[2](); return c[1]
