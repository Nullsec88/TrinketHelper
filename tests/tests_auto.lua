-- Auto ranking: reading trinkets, suggesting, switching on, and giving your own order back.
local T={[1]="Equip: Chance on hit to deal 69 to 81 Arcane damage. Deals 2 times as much damage to Naga and Satyrs.",
 [2]="Equip: +48 Attack Power.",[3]="Equip: Melee and Ranged attacks have a chance to deal 112 to 168 Fire damage. Deals 3 times as much damage to Orcs.",
 [4]="Equip: +150 Attack Power when fighting Undead and Demons.",[5]="Equip: Increases mount speed by 3%."}
for id,t in pairs(T) do W.tip[id]=t end
Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD")
UnitClass=function() return "Hunter","HUNTER" end
local tip,ranks=TrinketHelperTip,TrinketDeckRanks
local C,DB=TrinketHelperCharDB,TrinketHelperDB
local function Words() local all={} for _,f in ipairs(ALLFRAMES) do if f.kind=="FontString" and f:IsVisible() and f.text then all[#all+1]=f.text end end return table.concat(all,"\n") end
local function Has(w) assert(Words():find(w,1,true),"no words: "..w.."\n"..Words()) end
Run(6) assert(not tip.shown,"nothing to say with nothing known")
-- City of Dalaran: arcane does nothing there
C.rank={1,2,5}
W.place={"City of Dalaran","party",2959} Run(2) assert(not tip.shown,"not at once") Run(3)
assert(tip.shown,"should suggest in Dalaran") Has("City of Dalaran") Has("immune to arcane") Has("Try Trinket3")
assert(tip.icons[1].id==1 and tip.icons[2].id==3,"swap 1 for 3, got "..tostring(tip.icons[2].id))
Hover(tip.icons[2]) for i=1,3 do Hover(tip.buttons[i]) end
-- Not now: not again here
ClickB(tip.buttons[3],"LeftButton") assert(not tip.shown) Run(5) assert(not tip.shown,"asked twice")
-- leave and come back: fair to ask again. Just swap.
W.place=nil Run(6) assert(not tip.shown) W.place={"City of Dalaran","party",2959} Run(6) assert(tip.shown)
ClickB(tip.buttons[2],"LeftButton") Run(2) assert(W.worn[13]==3,"just swap") assert(not C.auto and not C.ranked and not tip.shown)
-- On for the dungeon
ClickB(TrinketDeckOrder,"LeftButton") assert(ranks.shown) ClickB(ranks.auto,"LeftButton") Run(2)
assert(C.auto and C.ranked,"auto on") assert(#C.rank==3 and C.rank[1]==1,"your order is kept") Has("Auto")
local on={[W.worn[13]]=true,[W.worn[14]]=true} assert(on[3] and on[2],"best two in Dalaran: "..W.worn[13].." "..W.worn[14])
assert(ranks.rows[1].id==nil and ranks.rows[1].label.text=="Trinket3",tostring(ranks.rows[1].label.text)) Has("City of Dalaran") Has("Immune here")
Hover(ranks.rows[1]) Hover(ranks.auto) assert(not ranks.rows[1].up.shown) 
-- next dungeon: it moves along without asking. Alcaz Prison has naga
W.place={"Alcaz Prison","party",2994} Run(6) assert(not tip.shown and C.auto.place==2994)
-- Stratholme: undead
W.place={"Stratholme","party",329} Run(6) on={[W.worn[13]]=true,[W.worn[14]]=true} assert(on[4],"the undead one goes on in Stratholme: "..W.worn[13].." "..W.worn[14])
-- in a fight nothing swaps
-- leaving asks, and Keep it on keeps it
W.place=nil W.dead=true Run(6) assert(not tip.shown,"a corpse run isn't leaving") W.dead=false Run(6) assert(tip.shown) Has("Keep Auto ranking on?")
ClickB(tip.buttons[2],"LeftButton") assert(C.auto and not tip.shown) Run(5) assert(not tip.shown)
W.zone="Azshara" Run(6) assert(tip.shown,"a new zone asks again") ClickB(tip.buttons[1],"LeftButton") Run(1)
assert(not C.auto and not C.ranked,"back to how it was") assert(C.rank[1]==1 and #C.rank==3) assert(ranks.rows[1].label.text=="Trinket1")
-- was ranked before: stays ranked after
ClickB(ranks.power,"LeftButton") assert(C.ranked) ClickB(ranks.auto,"LeftButton") ClickB(ranks.auto,"LeftButton") assert(C.ranked and not C.auto)
ClickB(ranks.power,"LeftButton") ClickB(TrinketDeckOrder,"LeftButton") Run(1)
-- farming naga outdoors: the tablet should be suggested over attack power
W.zone="Dustwallow" Run(4) W.worn[13],W.worn[14]=2,5 for b=0,4 do for s,i in pairs(W.bag[b]) do if i==2 or i==5 or i==3 or i==4 or i==1 then W.bag[b][s]=nil end end end W.bag[0][1]=1 Fire("PLAYER_EQUIPMENT_CHANGED",13) Fire("BAG_UPDATE_DELAYED") Run(4) tip:Hide()
local function Kill(...) Foe(...) Combat(true) Hit(1) Run(1) Combat(false) Run(2) end
Kill("Humanoid","Strashaz Warrior",900) assert(not tip.shown,"one enemy says too little") Kill("Humanoid","Strashaz Siren",901) Run(2)
assert(tip.shown,"naga should bring up the tablet") Has("2 times as hard") Has("Naga") ClickB(tip.buttons[1],"LeftButton") Run(2) assert(C.auto) assert(W.worn[13]==1 or W.worn[14]==1)
-- or pick the enemy yourself: orcs put the fire one first, wherever you are
ClickB(TrinketDeckRanked,"LeftButton") assert(not C.auto and not C.ranked,"off") W.bag[0][2]=3 W.bag[0][3]=4 Fire("BAG_UPDATE_DELAYED") Run(1)
if not ranks.shown then ClickB(TrinketDeckOrder,"LeftButton") end ClickB(ranks.auto.pick,"LeftButton") assert(TrinketHelperFoes.shown and not ranks.shown) ClickB(TrinketHelperFoes.close,"LeftButton") assert(ranks.shown and not TrinketHelperFoes.shown) ClickB(ranks.auto.pick,"LeftButton") ClickB(TrinketDeckFrame.gear,"LeftButton") assert(not TrinketHelperFoes.shown,"settings take its place") ClickB(TrinketDeckOrder,"LeftButton") ClickB(ranks.auto.pick,"LeftButton")
local function FoeB(k) for _,b in ipairs(TrinketHelperFoes.list) do if b.kind==k then return b end end end assert(FoeB("Orc").made and FoeB("Naga").made and not FoeB("Gnome").made,"lit for what you carry") for _,b in ipairs(TrinketHelperFoes.list) do Hover(b) end
ClickB(FoeB("Orc"),"LeftButton") Run(3) assert(not TrinketHelperFoes.shown and C.auto.foe=="Orc" and C.ranked) assert(ranks.rows[1].label.text=="Trinket3") assert(ranks.rows[1].why.text=="x3 Orc",ranks.rows[1].why.text) Has("Orcs") assert(W.worn[13]==3 or W.worn[14]==3)
ClickB(ranks.auto.pick,"LeftButton") ClickB(FoeB("Undead"),"LeftButton") Run(2) assert(ranks.rows[1].label.text=="Trinket4","undead first: "..ranks.rows[1].label.text)
W.place={"City of Dalaran","party",2959} Run(6) assert(tip.shown and C.auto.foe=="Undead","a pick is not dropped without asking") Has("still set to undead") ClickB(tip.buttons[2],"LeftButton") Run(1) assert(C.auto.foe=="Undead")
ClickB(ranks.auto.pick,"LeftButton") ClickB(FoeB(nil),"LeftButton") Run(2) assert(not C.auto.foe) Has("City of Dalaran") ClickB(ranks.auto,"LeftButton") assert(not C.auto and not C.ranked,"picking twice still remembers how it was") W.place=nil W.zone="Dustwallow" for s=1,3 do W.bag[0][s]=nil end Run(6) ClickB(TrinketDeckRanked,"LeftButton") ranks:Hide()
-- learns an immunity from the game's own word, and remembers that enemy
ClickB(TrinketDeckRanked,"LeftButton") assert(not C.auto and not C.ranked,"Ranked off turns both off") Run(2)
W.zone="Winterspring" W.worn[13],W.worn[14]=1,5 W.bag[0][1]=2 Fire("BAG_UPDATE_DELAYED") Run(5)
for i=1,2 do Foe("Elemental","Blue Thing",777) Combat(true) Hit(1) Hit(64,true) Run(1) assert(not tip.shown,"never in a fight") Combat(false) Run(2) end
assert(tip.shown,"immune mobs") Has("immune to arcane") assert(DB.cant[777]==64) ClickB(tip.buttons[3],"LeftButton")
-- a bubble is not an immunity
Foe("Humanoid","Paladin",778) Combat(true) Hit(1,true) Hit(64,true) Combat(false) assert(not DB.cant[778])
-- hidden identity: no error, no guess
W.place={"Alcaz Prison","party",2994} Run(1) Foe("Humanoid","Strashaz",1,true) Combat(true) Hit(1) Hit(64) Combat(false) Run(5)
-- tips off
tip:Hide() W.place=nil Run(1) for _,r in ipairs(TrinketDeckOptions.rows) do if r.title=="Trinket tips" then ClickB(r,"LeftButton") end end assert(DB.tips==false)
W.worn[13]=1 W.place={"City of Dalaran","party",2959} Run(6) assert(not tip.shown,"tips are off")
-- after a reload with auto on, it comes back
-- odd wording must never stop it: a use that gives a speed but no time
local odd=TrinketHelperDamage.Read({"Use: Transform into a frenzy fish which grants water breathing and increases your swim speed by 25%. Can only be used while swimming."}) assert(type(odd)=="table")
print("auto ranking fine")
