-- "When I mount, wear". Uses the set-up of tests_horizon.lua.
local S={[1]={[13]=3,[14]=4},[2]={[13]=1,[14]=2},[4]={[13]=5,[14]=3}}
local function game(c) c=c or {} c.sets=c.sets or CopyTable(S) if c.mountSet==nil then c.mountSet=4 end TrinketHelperCharDB=c Login() Run(4) end
local function ride(on,t) W.mounted=on Run(t or 3) end
local cases={
{"on with the mount, back off it",function() game() worn(1,2,"start") ride(true) worn(5,3,"riding") ride(false) worn(1,2,"back") eq(TrinketHelperCharDB.walk,nil,"forgotten") ride(true) worn(5,3,"again") ride(false) worn(1,2,"and back") end},
{"off means nothing happens, and so does an empty profile",function() game({mountSet=false}) TrinketHelperCharDB.mountSet=nil ride(true) worn(1,2,"off") ride(false) TrinketHelperCharDB.mountSet=5 ride(true) worn(1,2,"empty") ride(false) worn(1,2,"still") end},
{"your own pick while riding stays",function() game() ride(true) ClickB(spot(4),"LeftButton") Run(2) worn(4,3,"picked") ride(false) worn(4,2,"kept, the other goes back") end},
{"a pick already waiting wins over the mount",function() game() UnitCastingInfo=function() return W.cast end UnitChannelInfo=function() end W.cast="Mount" ClickB(spot(4),"LeftButton") ride(true,1) W.cast=nil Run(2) worn(4,2,"own pick") ride(false) worn(4,2,"nothing to undo") end},
{"attacked while riding: yours go back after the fight",function() game() ride(true) Combat(true) ride(false) worn(5,3,"no swaps in a fight") eq(TrinketDeckTop.next.shown,true,"lined up") Combat(false) Run(2) worn(1,2,"back") end},
{"attacked while riding, with an after combat pair",function() game({afterSet=1}) ride(true) Combat(true) ride(false) Combat(false) Run(2) worn(3,4,"after combat pair") Run(5) worn(3,4,"stays") end},
{"a fight on the mount doesn't take the pair off",function() game({afterSet=1}) ride(true) Combat(true) Run(2) Combat(false) Run(2) worn(5,3,"still riding") ride(false) worn(1,2,"back") end},
{"ranked pauses while you ride and takes over after",function() game({ranked=true,rank={1,2,3,4,5}}) worn(1,2,"ranked") ride(true,20) worn(5,3,"riding") ride(false) worn(1,2,"ranked again") end},
{"ranked, and one held by hand before you got on",function() game({ranked=true,rank={1,2,3,4,5}}) ClickB(spot(4),"LeftButton") Run(2) worn(4,1,"held") ride(true) worn(5,3,"riding") ride(false) worn(4,1,"held again") Run(20) worn(4,1,"and stays") end},
{"a locked slot is left alone",function() game({lock={[13]=1}}) ride(true) worn(1,3,"only the other") ride(false) worn(1,2,"back") end},
{"works across a reload on the mount, and off it",function() game() ride(true) Reload() Run(5) worn(5,3,"still on") ride(false) worn(1,2,"back") ride(true) Fire("PLAYER_LOGOUT") W.mounted=false Reload() Run(6) worn(1,2,"got off while away") end},
{"off and straight back on",function() game() ride(true) W.mounted=false Run(.55) W.mounted=true Run(4) worn(5,3,"riding") ride(false) worn(1,2,"the first two, not the travel ones") end},
{"a flight master's bird isn't a mount",function() game() W.taxi=true ride(true) worn(1,2,"flying") W.taxi=false ride(false) worn(1,2,"landed") end},
{"already wearing it: nothing to put back",function() game() W.worn[13],W.worn[14]=5,3 W.bag[0]={[1]=1,[2]=2,[3]=4} Fire("BAG_UPDATE_DELAYED") Run(1) ride(true) worn(5,3,"same") ride(false) worn(5,3,"same") end},
{"the setting starts with Travel and goes all the way round",function() game({mountSet=false}) TrinketHelperCharDB.mountSet=nil ClickB(TrinketDeckFrame.gear,"LeftButton") Run(1) local r=row("When I mount") eq(r.value.text,"Off","off") local seen="" for _=1,6 do ClickB(r,"LeftButton") seen=seen..r.value.text.." " end eq(seen,"Travel Raid Opener Fight Escape Off ","left") seen="" for _=1,6 do ClickB(r,"RightButton") seen=seen..r.value.text.." " end eq(seen,"Escape Fight Opener Raid Travel Off ","right")
  local q=row("When I stealth") seen="" for _=1,6 do ClickB(q,"LeftButton") seen=seen..q.value.text.." " end eq(seen,"Opener Fight Escape Travel Raid Off ","stealth as before") end},
{"the demo never touches it",function() game() ride(true) ClickB(row("Demo"),"LeftButton") PlayAll() Run(3) ride(false,2) worn(5,3,"waits for the demo") ClickB(row("Stop demo"),"LeftButton") Run(3) worn(1,2,"back") eq(TrinketHelperCharDB.mountSet,4,"kept") end},
}
local case=cases[CASE] if not case then return nil end case[2]()
for _,m in ipairs(TrinketHelperDB.misfits or {}) do error(case[1].." misfit "..m.key) end
return case[1]
