import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys; sys.argv=['x']; sys.path.insert(0,ROOT+'/tests')
from render2 import *
def grid(rows,out):
    im=[]
    for i,(st,code,at) in enumerate(rows):
        f=f'/tmp/sh{i}.png'; scene(f"TrinketHelperDB={{style='{st}'}} "+setup+code,f,at); im.append(Image.open(f))
    w,h=im[0].size; n=len(im)//3+(len(im)%3>0); o=Image.new('RGB',(w*3,h*n)); [o.paste(x,((i%3)*w,(i//3)*h)) for i,x in enumerate(im)]; o.save(out)
def demo(n): return f' local go; for _,b in ipairs(TrinketDeckOptions.rows) do if b.title=="Demo" then go=b end end ClickB(go,"LeftButton") for i=1,2000 do Run(.2) if TrinketDeckTour.at=={n} then break end end Run(1.7) '
mid=(40,70,(0,0,388,240))
T=dict(warrior=.36,paladin=.45,hunter=.7,razor=.55,priest=.4,shaman=.45,mage=.5,warlock=.5,druid=.55)
grid([(s,f' Run(1) ClickB(TrinketDeckSpot4,"LeftButton") for i=1,60 do Run(.02) if TrinketDeckTop.changing then break end end Run({t})',mid) for s,t in T.items()],'/tmp/moves.png')
