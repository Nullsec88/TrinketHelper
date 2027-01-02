import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
"""Does every word fit, in every style, window, message, size and screen?  python3 tests/fit.py [file.lua]"""
import os,sys; sys.path.insert(0,ROOT+'/tests'); os.chdir(ROOT)
from lupa import lua51; from letters import width
SRC=sys.argv[1] if len(sys.argv)>1 else 'TrinketHelper/TrinketHelper.lua'
from PIL import Image; import functools
@functools.lru_cache(None)
def ink(name):   # the part of a picture you can really see, as shares of its size
    im=Image.open(ROOT+'/TrinketHelper/art/'+name+'.tga').getchannel('A').point(lambda v:255 if v>110 else 0); b=im.getbbox()
    return ','.join(str(v) for v in ((b[0]/im.width,b[1]/im.height,b[2]/im.width,b[3]/im.height) if b else (.5,.5,.5,.5)))
CHECK=r'''
-- Rogue's kit has stitching 9.5 in from the edge. Nothing drawn may touch it.
local THREAD,SKIP=16,{d_panel=1,d_stitch=1,d_grain=1,white=1,smoke=1,drop=1,d_ring=1,ring=1,F_ring=1,d_wipe=1}
function CheckThread()
  if TrinketHelperDB.style~="rogue" then return end
  for i=1,#ALLFRAMES do local f=ALLFRAMES[i]
    if f.kind=="Texture" and type(f.tex)=="string" and f.layer~="HIGHLIGHT" then local name=f.tex:match("art\\(.+)$")
      local o=f; local seen=true; local root; while o do if not o.shown then seen=false end if o==TrinketDeckFrame or o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes then root=o end o=o.parent end
      if name and seen and root and not SKIP[name] and not name:find("^L_") and name~="F_mote" and name~="F_blade" then -- drifting light and mist may cross it
        local x,y,w,h=Rect(f); local a,b,c,d=INK(name):match("([^,]+),([^,]+),([^,]+),([^,]+)")
        local l,t,r2,bt=x+w*a,y+h*b,x+w*c,y+h*d; local X,Y,WW,HH=Rect(root); if root==TrinketDeckFrame then local bench=select(1,Rect(root)); local cs; for k=1,#ALLFRAMES do local q=ALLFRAMES[k]; if q.stitch and q.parent==TrinketDeckFrame then cs=q end end X,Y,WW,HH=Rect(cs) end
        local over=math.max(X+THREAD-l,r2-(X+WW-THREAD),Y+THREAD-t,bt-(Y+HH-THREAD)); if over>0 then Bad("on the stitching",name,nil,over) end
      end end end
end
FOUND={} CHECKED=0
local function vis(o) while o do if not o.shown then return false end o=o.parent end return true end
local function up(o,f) while o do if f(o) then return o end o=o.parent end end
local function span(f)
  local x,y,w,h=Rect(f); local real=math.min(WidthOf(f),w>0 and w or 1e9); local j=f.r.SetJustifyH and f.r.SetJustifyH[1] or "CENTER"
  if f.wraps then real=w>0 and math.min(w,WidthOf(f)) or real end
  if real<w then if j=="LEFT" then elseif j=="RIGHT" then x=x+w-real else x=x+(w-real)/2 end end
  return x,x+real,y,y+h end
function Bad(what,a,b,over) local k=WHERE.." | "..what.." | "..tostring(a)..(b and " <> "..tostring(b) or ""); if not FOUND[k] or FOUND[k]<over then FOUND[k]=math.floor(over*10+.5)/10 end end
function CheckUI(where)
  WHERE=STYLE.."/"..where; local words,buttons={},{}
  for i=1,#ALLFRAMES do local f=ALLFRAMES[i]
    if f.kind=="FontString" and f.text~=nil and tostring(f.text)~="" and vis(f) and f.r.SetFont and up(f,function(o) return o==TrinketDeckFrame or o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes or o==TrinketDeckTour or (TrinketDeckCard and o==TrinketDeckCard) or (TrinketHelperWhatsNew and o==TrinketHelperWhatsNew) or (TrinketHelperLink and o==TrinketHelperLink) end) then words[#words+1]=f
    elseif f.kind=="Button" and vis(f) and up(f,function(o) return o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes end) then buttons[#buttons+1]=f end end
  CheckThread()
  local spans={}
  for i,f in ipairs(words) do CHECKED=CHECKED+1
    local l,r,t,b=span(f); spans[i]={l,r,t,b}
    local win=up(f,function(o) return o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes or (TrinketDeckTour and o==TrinketDeckTour) or (TrinketDeckCard and o==TrinketDeckCard) or (TrinketHelperWhatsNew and o==TrinketHelperWhatsNew) or (TrinketHelperLink and o==TrinketHelperLink) end)
    if win then local x,y,w,h=Rect(win); if l<x+17 or r>x+w-17 then Bad("outside window",f.text,nil,math.max(x+17-l,r-x-w+17)) end if t<y+8 or b>y+h-8 then Bad("above/below window",f.text,nil,math.max(y+8-t,b-y-h+8)) end
    else local x,_,w=Rect(TrinketDeckFrame); local e=(STYLE=="float" or STYLE=="strike") and -1 or 14; if l<x+e or r>x+w-e then Bad("outside panel",f.text,nil,math.max(x+e-l,r-x-w+e)) end end
    local btn=up(f.parent,function(o) return o.kind=="Button" and o.back~=nil end)
    if btn and btn.back.shown then local x,y,w,h=Rect(btn); if l<x+2.5 or r>x+w-2.5 then Bad("outside its button",f.text,nil,math.max(x+2.5-l,r-x-w+2.5)) end end
    if f.lines and WidthOf(f)>(select(3,Rect(f)))*f.lines*.9 then Bad("needs too many lines",f.text,nil,WidthOf(f)-(select(3,Rect(f)))*f.lines*.9) end
    if f.whole then Bad("had to be shortened",f.whole,nil,1) end
  end
  for i=1,#words do for j=i+1,#words do local a,b=spans[i],spans[j]
    local x=math.min(a[2],b[2])-math.max(a[1],b[1]); local y=math.min(a[4],b[4])-math.max(a[3],b[3])
    local wa=up(words[i],function(o) return o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes or o==TrinketDeckTour or (TrinketDeckCard and o==TrinketDeckCard) or (TrinketHelperWhatsNew and o==TrinketHelperWhatsNew) or (TrinketHelperLink and o==TrinketHelperLink) or o==TrinketDeckFrame end); local wb=up(words[j],function(o) return o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes or o==TrinketDeckTour or (TrinketDeckCard and o==TrinketDeckCard) or (TrinketHelperWhatsNew and o==TrinketHelperWhatsNew) or (TrinketHelperLink and o==TrinketHelperLink) or o==TrinketDeckFrame end)
    if wa==wb and x>1 and y>3 then Bad("words on words",words[i].text,words[j].text,x) end end end
  for i,f in ipairs(words) do for _,b in ipairs(buttons) do if not up(f,function(o) return o==b end) then
    local x,y,w,h=Rect(b); local s=spans[i]; local ox=math.min(s[2],x+w)-math.max(s[1],x); local oy=math.min(s[4],y+h)-math.max(s[3],y)
    if ox>1 and oy>3 then Bad("words under a button",f.text,b.label and b.label.text or "button",ox) end end end end
  for _,b in ipairs(buttons) do local win=up(b,function(o) return o==TrinketDeckOptions or o==TrinketDeckRanks or o==TrinketHelperTip or o==TrinketHelperFoes end); local x,y,w,h=Rect(win); local p,q,m,n=Rect(b); if p<x+14 or p+m>x+w-14 or q+n>y+h-8 then Bad("button outside window",b.label and b.label.text or "?",nil,1) end end
end
'''
RUN=r'''
W.size[0]=60; for i=6,16 do W.bag[0][i+4]=i end
local LONG={"Talisman of Ephemeral Power","Badge of the Swarmguard","Highborne Relic","Slayer's Crest","Blackhand's Breadth","Mark of the Champion","Hand of Justice"}
C_Item.GetItemNameByID=function(id) return LONG[(id-1)%#LONG+1] end
Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(1)
TrinketHelperDB.scale=PANEL
-- the size is put on by the Size row, as he would
local function row(t) for _,b in ipairs(TrinketDeckOptions.rows) do if b.getLabel():find(t,1,true) then return b end end end
if PANEL~=1 then TrinketHelperDB.scale=PANEL==.8 and .85 or PANEL-.05; ClickB(row("Size").slide[PANEL==.8 and "less" or "more"],"LeftButton") end
CheckUI("resting") Hover(TrinketDeckTop)
local st; for i=1,#ALLFRAMES do local f=ALLFRAMES[i]; if f.lines or f.maxLines then st=f end end
if not st then for i=1,#ALLFRAMES do local f=ALLFRAMES[i]; if f.kind=="FontString" and tostring(f.text or ""):find("Shift%-click") then st=f end end end
for _,m in ipairs(SAYS) do st:SetText(m); Run(.3); CheckUI("message") end
ClickB(TrinketDeckSet1,"RightButton") Run(6)
TrinketHelperCharDB.keys={["CTRL-SHIFT-F12"]="TrinketDeckTop",["ALT-F1"]="TrinketDeckSet1",["SHIFT-F2"]="TrinketDeckSet2",["CTRL-F3"]="TrinketDeckSet3",["SHIFT-F"]="TrinketDeckSpot3"}
ClickB(TrinketDeckRanked,"LeftButton") Run(1) CheckUI("empty ranking") if TrinketDeckRanks.shown==false then ClickB(TrinketDeckRanked,"RightButton") Run(1) end CheckUI("empty ranking")
TrinketHelperCharDB.rank={1,2,3,4,5,6,7,8,9,10} TrinketHelperCharDB.keep={[1]=120,[2]=20} W.cd[1]={W.time,1790} W.cd[2]={W.time,95} Fire("BAG_UPDATE_COOLDOWN") Run(2) CheckUI("full ranking")
ClickB(TrinketDeckRanks.rows[1].lock,"LeftButton") Run(1) ClickB(TrinketDeckRanks.rows[2].lock,"LeftButton") ClickB(TrinketDeckRanks.rows[2].lock,"LeftButton") Run(1) CheckUI("locked ranking")
ClickB(TrinketDeckFrame.gear,"LeftButton") Run(1) CheckUI("settings")
TrinketHelperDB.newest="0.12.0" ClickB(row("What's new"),"LeftButton") Run(.3) for i=1,#TrinketHelperNotes do CheckUI("what's new "..i) ClickB(TrinketHelperWhatsNew.older,"LeftButton") end ClickB(TrinketHelperWhatsNew.done,"LeftButton") Run(1) CheckUI("settings with an update") ClickB(row("Get 0.12"),"LeftButton") CheckUI("link") ClickB(TrinketHelperLink.done,"LeftButton") TrinketHelperDB.newest=nil Run(.3)
for _=1,3 do ClickB(row("When I stealth"),"LeftButton") ClickB(row("After combat"),"LeftButton") Run(.3) CheckUI("settings") end
for _=1,3 do ClickB(row("Keep spares"),"LeftButton") Run(.3) CheckUI("settings") end
ClickB(row("Set keys"),"LeftButton") Run(.4) CheckUI("setting keys") KeyDown("ESCAPE")
Combat(true) ClickB(TrinketDeckSpot5,"LeftButton") Run(1) CheckUI("combat") Combat(false) Run(1)
ClickB(TrinketDeckFold,"LeftButton") ClickB(TrinketDeckSet4,"LeftButton") Run(1) CheckUI("folded") ClickB(TrinketDeckFold,"LeftButton") Run(6)
-- auto ranking: the card in every wording, and the list with the longest reasons
local X=" damage. Deals 3 times as much damage to " W.tip={"Equip: Chance on hit to deal 300 to 400 Arcane damage.","Equip: Chance on hit to deal 300 to 400 Fire"..X.."Undead.","Equip: Chance on hit to deal 300 to 400 Nature"..X.."Elementals.","Equip: +150 Attack Power when fighting Elementals.","Equip: Chance on hit to deal 69 to 81 Arcane"..X.."Mechanical units.","Equip: +9 Attack Power.","Equip: +9 Hit",[8]="Equip: Chance on hit to deal 60 to 70 Fire"..X.."Dinosaurs.",[9]="Equip: Increases mount speed by 3%."}
for i=10,16 do W.tip[i]="Equip: +"..i.." Attack Power." end UnitClass=function() return "Hunter","HUNTER" end
if TrinketHelperCharDB.ranked then ClickB(TrinketDeckRanked,"LeftButton") end TrinketHelperCharDB.lock={} W.place=nil Run(4) W.worn[13],W.worn[14]=1,5 for s=1,60 do local i=W.bag[0][s] if i==1 or i==5 then W.bag[0][s]=nil end end Fire("BAG_UPDATE_DELAYED")
W.place={"Excavation Site: Wetlands","party",2998} Run(6) if TrinketHelperTip.shown then CheckUI("tip wetlands") ClickB(TrinketHelperTip.buttons[3],"LeftButton") end
W.place={"City of Dalaran","party",2959} Run(6) assert(TrinketHelperTip.shown,"no card") CheckUI("tip immune") ClickB(TrinketHelperTip.buttons[1],"LeftButton") Run(1)
if not TrinketDeckRanks.shown then ClickB(TrinketDeckRanked,"RightButton") end Run(1) CheckUI("auto ranking") W.place={"Excavation Site: Wetlands","party",2998} Run(6) CheckUI("auto ranking, long name") ClickB(TrinketDeckRanks.auto.pick,"LeftButton") Run(1) CheckUI("pick enemy") ClickB(TrinketHelperFoes.close,"LeftButton") Run(.3)
W.place=nil W.zone="Stranglethorn Vale" Run(6) assert(TrinketHelperTip.shown,"no way back") CheckUI("tip leaving") ClickB(TrinketDeckFold,"LeftButton") Run(1) CheckUI("tip leaving, folded") ClickB(TrinketDeckFold,"LeftButton") ClickB(TrinketHelperTip.buttons[1],"LeftButton") Run(1) ClickB(TrinketDeckFrame.gear,"LeftButton") Run(6)
ClickB(row("Demo"),"LeftButton") Run(.6) CheckUI("demo menu") PlayAll() local seen for i=1,900 do Run(.4) if not TrinketDeckTour.shown then break end local at=TrinketDeckTour.at..TrinketDeckTour.words.text if at~=seen then seen=at Run(.4) CheckUI("demo "..TrinketDeckTour.at) end end Run(.6) assert(TrinketDeckCard.shown,"no end card") CheckUI("demo end") ClickB(TrinketDeckCard.stop,"LeftButton")
'''
import re
src=open(SRC).read()
NAME="Talisman of Ephemeral Power"
says=["Click: top slot.  Shift-click: bottom.","No spare trinkets in your bags.","Demo over. Your own trinkets are back.","A swap is still going on. Try again in a moment.",f"You used {NAME}.",f"{NAME} isn't ready yet.","Lined up. Goes on when combat drops.","Fight: Lined up. Goes on when combat drops.",f"{NAME} is on (bottom).",f"{NAME} isn't in your bags.",f"{NAME} is locked in the bottom slot.",f"{NAME} is unlocked.","The bottom slot is locked. Click its padlock to unlock.","Put on two trinkets, then right-click Opener to save them.","Hold Shift and right-click to save over Opener.","Opener saved with what you're wearing.","CTRL-SHIFT-F12 set. It replaces: Toggle Character Frame","Point at a button and press a key. Esc when done.",
  "What you wore before goes back on when combat drops.","WWWWW has nothing saved. Right-click it to save two.",f"CTRL-SHIFT-F12 set. It was on {NAME}.",f"{NAME} is already on (bottom)."]
for l in src.split('\n'):
    if 'Say(' in l and '..' not in l: says+=re.findall(r'"([A-Z][^"]{8,})"',l)
says=sorted(set(says))
def one(job):
    style,ppu,panel=job; L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read())
    L.globals().LETTERS=width; L.globals().INK=ink; L.execute(f"PPU={ppu} PANEL={panel} STYLE='{style}' ARTFILES=setmetatable({{}},{{__index=function() return true end}})"); L.globals().SAYS=L.table_from(says)
    r('tests/stub.lua'); L.execute("local cf=CreateFrame; CreateFrame=function(...) local o=cf(...); local ss=o.SetScript; rawset(o,'SetScript',function(s,k,f) if k=='OnKeyDown' then KeyDown=function(key) f(s,key) end end ss(s,k,f) end) return o end")
    L.execute(f"TrinketHelperDB={{style='{style}'}}"); L.execute(CHECK); r("TrinketHelper/Changelog.lua"); L.execute(src); L.execute(RUN)
    return L.globals().CHECKED,[(k,v,ppu,panel) for k,v in L.globals().FOUND.items()]+[(style+' watch: '+m.key+' '+str(m.what),m.over,ppu,panel) for m in (L.globals().TrinketHelperDB.misfits or L.table()).values()]
if __name__=='__main__':
    from multiprocessing import Pool
    ALL=('float','rogue','strike','warrior','paladin','hunter','razor','priest','shaman','mage','warlock','druid')
    LIVE=('lodestone','contour','fathom','starchart','escapement','tumbler','silk','alembic','gambit','obsidian','resonance','departures','crease','loom','invocation','sandglass','phosphor','fuse','lantern','maelstrom')
    if os.environ.get('ONLY'): ALL=tuple(x for x in ALL+LIVE if x in os.environ['ONLY'].split(','))
    else: ALL+=LIVE
    jobs=[(s,a,b) for s in ALL for a in (.9,1.167,1.5) for b in (.8,1,1.5)]
    bad={}; n=0
    with Pool() as P:
        for c,f in P.imap_unordered(one,jobs):
            n+=c
            for k,*v in f: bad.setdefault(k,[]).append(tuple(v))
    print(f"{n} words measured in {len(ALL)} themes, {len(says)} messages, {len(bad)} problems")
    for k,v in sorted(bad.items()): print('  ',k,'| worst',max(v),'| in',len(v),'of 9')
    sys.exit(bool(bad))
