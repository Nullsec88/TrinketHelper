import sys; sys.path.insert(0,'tests'); from lupa import lua51; from letters import width
src=open('TrinketHelper/TrinketHelper.lua').read(); T=open('tests/tests_horizon.lua').read().split('local cases={')[0]
SER='''
for _,k in ipairs{'SetBagItem','SetInventoryItem','SetItemByID'} do rawset(GameTooltip,k,function() end) end
function ser(v) if type(v)~='table' then return tostring(v) end local k={} for a,b in pairs(v) do k[#k+1]=tostring(a)..'='..ser(b) end table.sort(k) return '{'..table.concat(k,',')..'}' end
'''
F='''
math.randomseed(SEED) TrinketHelperCharDB={rank={1,2,3,4},sets={[1]={[13]=3,[14]=4},[2]={[13]=1,[14]=5},[4]={[13]=5,[14]=6}},stealthSet=1,afterSet=2,mountSet=SEED%3==0 and 4 or nil,ranked=SEED%2==0} Login()
for n=1,150 do local r=math.random(19); LASTR=r local cw=ser(W.bag)..ser(W.worn)
 local shown={} if binding then end for i=1,36 do local b=_G["TrinketDeckSpot"..i] if b.shown then shown[#shown+1]=b end end
 if r<=3 then W.shift=math.random()<.5; ClickB(shown[math.random(#shown)],"LeftButton") W.shift=false
 elseif r==4 then Combat(not W.combat) elseif r==5 then W.stealth=not W.stealth Fire("UPDATE_STEALTH")
 elseif r==6 then if not W.combat and not row("Stop demo") then local l=W.bag[0]; for s,i in pairs(l) do if i<50 then byHand(i,math.random(13,14)) break end end end
 elseif r==7 then ClickB(TrinketDeckRanked,"LeftButton") elseif r==8 then Fire("READY_CHECK")
 elseif r==9 and not W.combat and W.time>1 then Run(1) Reload() elseif r==10 then ClickB(TrinketDeckTop.lock,"LeftButton")
 elseif r==11 then local q=_G["TrinketDeckSet"..math.random(6)] ClickB(math.random()<.3 and q.pen or q,"LeftButton") if TrinketDeckTour and TrinketDeckTour.shown and math.random()<.5 then NextPart() end elseif r==12 and W.worn[13] then UseT(13,120)
 elseif r==13 or r==14 then local p=row("Demo") if p then ClickB(p,"LeftButton") if row("Stop demo") then SIM=W.equipCalls BAGS=ser(W.bag)..ser(W.worn) end else ClickB(row("Stop demo"),"LeftButton") end
 elseif r==15 then for k=1,2 do ClickB(TrinketDeckTop,"LeftButton") ClickB(TrinketDeckBottom,"RightButton") end
 elseif r==16 then local a,b=shown[math.random(#shown)],shown[math.random(#shown)] a.scripts.OnDragStart(a) W.over=math.random()<.5 and b or TrinketDeckBottom Run(.2) a.scripts.OnDragStop(a) W.over=nil
 elseif r==17 then local q=TrinketDeckOptions.rows q=q[math.random(#q)] ClickB(q.slide and (math.random()<.5 and q.slide.less or q.slide.more) or q,"LeftButton") if W.over then end if TrinketDeckFrame.shown==false then TrinketHelperDB.shown=true end
 elseif r==19 then W.mounted=not W.mounted
 elseif r==18 then ClickB(_G["TrinketDeckStyle"..math.random(32)],"LeftButton") end
 local now=row("Stop demo")~=nil if now and not WAS then SIM=1 BAGS=ser(W.bag)..ser(W.worn) end WAS=now
 if now and SIM and not W.combat then PR=(PR or 0)+1 assert(ser(W.bag)..ser(W.worn)==BAGS or OUT,"practice touched real bags") assert(TrinketDeckTop.attr.type1==nil,"real use live in practice") end OUT=nil
 local hp=TrinketHelperDB.style for k=1,2 do if TrinketDeckCard and TrinketDeckCard.shown then local c=TrinketDeckCard ClickB(({c.stop,c.play.shown and c.play or c.rows[1],c.rows[1],c.rows[2],c.rows[3],c.rows[4]})[math.random(6)],"LeftButton") REST=true elseif TrinketDeckTour and TrinketDeckTour.shown and math.random()<.35 then local c=TrinketDeckTour ClickB(({c.next,c.next,c.next,c.parts,c.stop})[math.random(5)],"LeftButton") REST=true elseif math.random()<.06 then ClickB(TrinketDeckFold,"LeftButton") elseif math.random()<.04 then ClickB(TrinketDeckHelp,"LeftButton") REST=true end end if REST and not row("Stop demo") then WAS=false end REST=nil
 Run(math.random()*2) end
if row("Stop demo") then ClickB(row("Stop demo"),"LeftButton") end if W.combat then Combat(false) end W.stealth=false W.mounted=false Fire("UPDATE_STEALTH") Run(12)
local d={} for s=13,14 do assert(not d[W.worn[s]],"dup") d[W.worn[s]]=1 end
if not TrinketHelperCharDB.ranked then assert(not TrinketDeckTop.next.shown and not TrinketDeckBottom.next.shown,"stuck") end
'''
bad=0; pr=0
for seed in range(96):
    L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src
    L.execute(f"SEED={seed} STYLE='{['float','rogue','strike','warrior','paladin','hunter','razor','priest','shaman','mage','warlock','druid','lodestone','contour','fathom','starchart','escapement','tumbler','silk','alembic','gambit','obsidian','resonance','departures','crease','loom','invocation','sandglass','phosphor','fuse','lantern','maelstrom'][seed%32]}' ARTFILES=setmetatable({{}},{{__index=function() return true end}})"); L.execute(open('tests/stub.lua').read())
    try:
        L.execute(T+SER+F)
        pr+=L.globals().PR or 0
    except Exception as e: bad+=1; print(seed,L.globals().LASTR,str(e)[-900:])
print('bad',bad,'practice steps',pr)
