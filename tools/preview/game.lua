-- The pretend game, set up for the page rather than for the tests.
LETTERS=function(t,f,s,p) local k=t.."\1"..f.."\1"..s.."\1"..p local w=WIDE[k] if not w then w=MEASURE(t,f,s) WIDE[k]=w end return w end WIDE={}
local make=CreateFrame
CreateFrame=function(kind,...) local o=make(kind,...)
  if kind=="Cooldown" then
    rawset(o,"SetCooldown",function(s,a,b) s.cdstart,s.cdlen=a,b end) rawset(o,"Clear",function(s) s.cdlen=0 end)
    rawset(o,"SetSwipeTexture",function(s,t) s.swipe=t end) rawset(o,"SetCountdownFont",function(s,f) s.countfont=f end) rawset(o,"SetDrawSwipe",function(s,v) s.noswipe=not v end)
  end
  rawset(o,"IsMouseOver",function(s) if not W.mx then return false end local x,y,w,h=RectNow(s) return W.mx>=x and W.my>=y and W.mx<x+w and W.my<y+h end)
  return o end
local lines={}
rawset(GameTooltip,"SetText",function(_,t) lines={"1\t1\t1\t"..tostring(t)} end)
rawset(GameTooltip,"AddLine",function(_,t,r,g,b) lines[#lines+1]=(r or 1).."\t"..(g or 1).."\t"..(b or 1).."\t"..tostring(t) end)
rawset(GameTooltip,"Show",function() TIP(table.concat(lines,"\n")) end) rawset(GameTooltip,"Hide",function() TIPHIDE() end)
for _,k in ipairs{"SetBagItem","SetInventoryItem","SetItemByID"} do rawset(GameTooltip,k,function() lines={"1\t1\t1\tOne of your trinkets"} return true end) end
W.worn={[13]=3,[14]=1} W.size[0]=16 for b=0,4 do W.bag[b]={} end for i,id in ipairs{2,4,5,6} do W.bag[0][i]=id end W.time=100
-- Made-up trinkets with real effects, to show what Auto ranking does with them.
local KIND={[1]={"Arcane trinket","Equip: Chance on hit to deal 69 to 81 Arcane damage. Deals 2 times as much damage to Naga and Satyrs."},[2]={"Fire trinket","Equip: Melee and Ranged attacks have a chance to deal 112 to 168 Fire damage. Deals 3 times as much damage to Orcs."},
 [3]={"Attack power trinket","Equip: +48 Attack Power."},[4]={"Undead trinket","Equip: +150 Attack Power when fighting Undead and Demons."},[5]={"Attack speed trinket","Use: Increases your attack speed by 20% for 15 sec. (2 Min Cooldown)"},[6]={"Mount trinket","Equip: Increases mount speed by 3%."}}
C_Item.GetItemNameByID=function(id) return KIND[id] and KIND[id][1] or "Your trinket" end UnitClass=function() return "Hunter","HUNTER" end for id,k in pairs(KIND) do W.tip[id]=k[2] end
function GO(name,map) W.foe=nil if map==0 then W.place=nil W.zone=name else W.place={name,"party",map} end end
function FIGHT(kind,name,id,school) Foe(kind,name,id) Combat(true) Hit(1) if school then Hit(school,true) end Combat(false) end C_Item.GetItemIconByID=function(id) return id>6 and id%6+1 or id end
TrinketHelperCharDB={sets={[4]={[13]=6,[14]=4}},mountSet=4,rank={1,3}}
TrinketHelperDB={style="hunter",toured=true,version="0.15.0"}
C_AddOns={GetAddOnMetadata=function(_,k) return k=="Version" and "0.15.0" or nil end} GetAddOnMetadata=C_AddOns.GetAddOnMetadata
