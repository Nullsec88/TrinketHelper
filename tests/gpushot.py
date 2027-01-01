import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys; sys.path.insert(0,ROOT+'/tests'); sys.argv=['x']
from rendergpu import *
ts=['priest','paladin','hunter','rogue','strike','float']; o=Image.new('RGB',(330*3,330*2))
for c,t in enumerate(ts):
    scene(f"TrinketHelperDB={{style='{t}',toured=true}} "+'Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); W.worn={[13]=1,[14]=2} for b=0,4 do W.bag[b]={} end W.bag[0][1]=3 Fire("BAG_UPDATE_DELAYED") Run(7) for i=1,300 do Run(.05) if TrinketDeckFrame.title.line.r.SetAlpha[1]>.93 then break end end','/tmp/o.png',(11,10,(0,0,330,330))); o.paste(Image.open('/tmp/o.png'),(c%3*330,c//3*330))
o=o.resize((o.width*2,o.height*2),Image.NEAREST); o.save('/tmp/gpu.png')
