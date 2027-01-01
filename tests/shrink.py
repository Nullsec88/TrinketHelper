import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# pictures the game would have to shrink a lot: thin lines in them break up
import sys,glob,os; sys.path.insert(0,ROOT+'/tests'); from lupa import lua51; from letters import width; from PIL import Image
A=ROOT+'/TrinketHelper/art/'; size={os.path.basename(f)[:-4]:Image.open(f).size for f in glob.glob(A+'*.tga')}; worst={}
for st in 'float rogue strike warrior paladin hunter razor priest shaman mage warlock druid'.split():
    L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.execute('ARTFILES={}'); [L.execute(f"ARTFILES['{n}']=true ARTFILES['{n}.tga']=true") for n in size]; [L.execute(f"ARTFILES['{os.path.basename(f)}']=true") for f in glob.glob(A+'*.ttf')]
    L.execute(open(ROOT+'/tests/stub.lua').read()); L.execute(f"TrinketHelperDB={{style='{st}'}}"); L.execute(open(ROOT+'/TrinketHelper/TrinketHelper.lua').read())
    L.execute('''function LOOK() local o={} for i=1,#ALLFRAMES do local t=ALLFRAMES[i] if t.kind=="Texture" and type(t.tex)=="string" and t.tex:find("TrinketHelper") and not t.r.SetTextureSliceMargins and not t.wrap and t.shown then local p,ok=t.parent,true while p do if not p.shown then ok=false end p=p.parent end if ok then local _,_,w,h=Rect(t) o[#o+1]=t.tex:match("art.(.+)$").."|"..w.."|"..h end end end return table.concat(o,"\\n") end''')
    def look():
        for l in L.eval('LOOK()').split('\n'):
            if not l: continue
            n,w,h=l.split('|'); w,h=float(w),float(h)
            if w<2 or h<2 or n not in size or n in('F_mote','white','smoke'): continue
            k=max(size[n][0]/w,size[n][1]/h)
            if k>worst.get(n,(0,))[0]: worst[n]=(k,round(w),round(h),size[n],st)
    L.execute('Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(2)'); look()
    L.execute('ClickB(TrinketDeckFrame.gear,"LeftButton") Run(1)'); look(); L.execute('ClickB(TrinketDeckFrame.gear,"LeftButton") ClickB(TrinketDeckSpot3,"LeftButton")')
    for _ in range(20): L.execute('Run(.1)'); look()
    L.execute('ClickB(TrinketDeckHelp,"LeftButton") PlayAll()')
    for _ in range(60): L.execute('Run(1)'); look()
bad=sorted(((v,k) for k,v in worst.items() if v[0]>2.3),reverse=True)
for v,k in bad: print(k,*v)
print(len(bad),'pictures shrunk more than 2.3 times')
